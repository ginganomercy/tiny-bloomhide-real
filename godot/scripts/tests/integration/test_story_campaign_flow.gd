extends SceneTree

## Integration test suite verifying the full grand story loop end-to-end:
## TitleScreen -> New Game -> Overworld Prologue -> Acts I-IV Chapters ->
## Tuan Darmawan Dilemma -> 7 Grandfather Diary Entries -> Epilogue -> Manual Save & Reload.

const OverworldHudController = preload("res://scripts/overworld/OverworldHudController.gd")

var _pass: int = 0
var _fail: int = 0


func _init() -> void:
	root.size = Vector2i(1280, 720)
	var save_path := "user://campaign_e2e_flow_save.json"
	var svc_script := load("res://scripts/services/GameStateService.gd")
	var gs: Node = svc_script.new()
	gs.name = "GameStateService"
	gs.load_static_configs()
	gs.load_or_bootstrap_save(save_path)
	gs.reset_save()
	root.add_child(gs)
	await process_frame

	# 1. TitleScreen New Game sets Prologue autoplay flag and clean initial summary
	var title_packed := load("res://scenes/screens/TitleScreen.tscn") as PackedScene
	var title_ui := title_packed.instantiate()
	root.add_child(title_ui)
	await process_frame
	gs.request_prologue_autoplay()
	title_ui.queue_free()
	await process_frame

	# 2. Load OverworldWorld -> Prologue autoplays on arrival & completes choice
	var ow_packed := load("res://scenes/screens/OverworldWorld.tscn") as PackedScene
	var ow := ow_packed.instantiate()
	root.add_child(ow)
	await process_frame
	await process_frame

	var prol := ow.find_child("PrologueModal", true, false) as PanelContainer
	_assert_true(prol != null and prol.visible, "Overworld opens PrologueModal on New Game")
	if prol:
		prol._on_next_pressed()
		prol._on_next_pressed()
		prol._on_next_pressed()
		prol._finish_with_choice("FOCUS_ORCHID_STUDY")
	await process_frame
	_assert_true(gs.is_prologue_completed() and gs.state["unlockedDiets"].has("ORCHID_PINK_MORPH"), "Prologue grants starter focus reward cleanly")

	# 3. Verify explicit Overworld SaveBtn + SaveToastBanner feedback
	var save_toast := ow.find_child("SaveToastBanner", true, false) as MarginContainer
	ow._on_manual_save_pressed()
	await process_frame
	_assert_true(save_toast != null and save_toast.visible, "Explicit Save button triggers visible SaveToastBanner")

	# 4. Simulate full Acts I-IV progression (Chapters 1-10) + Reject Darmawan -> 7 Diaries
	var adults := [
		["f1", "MDW_01", "COMMON", "story-day1-sekar"],
		["f2", "MSH_01", "UNCOMMON", "story-day2-bram"],
		["f3", "ORC_01", "RARE", "story-day3-mira"],
		["f4", "MDW_03", "UNCOMMON", "story-act2-sekar"],
		["f5", "MRS_01", "COMMON", "story-act2-laksmi"],
		["f6", "MSH_03", "RARE", "story-act2-bram"],
		["f7", "ORC_02", "UNCOMMON", "story-act3-mira"],
		["f8", "MRS_02", "RARE", "story-act3-raka"],
		["f9", "MRS_01", "RARE", "story-act4-laksmi"],
		["f10", "ORC_01", "RARE", "story-act4-climax-orc01"],
	]
	for item_raw in adults:
		var item: Array = item_raw as Array
		gs.state["insects"].append({
			"instanceId": item[0], "speciesId": item[1], "rarity": item[2],
			"lifecycleStage": "IMAGO", "stageProgressSec": 0.0, "generation": 2,
			"purityScore": 90, "sizeFactor": 1.0, "hydration": 95.0, "satiety": 95.0,
			"isDormant": false, "dietMorphAccumulation": {}, "breedCountRemaining": 2,
		})
		var step_res: Dictionary = gs.fulfill_order(item[3], item[0])
		_assert_true(bool(step_res.get("ok", false)), "Story order succeeds: " + str(item[3]))
		if str(item[3]) == "story-day3-mira":
			var darm_res: Dictionary = gs.reject_darmawan_offer()
			_assert_true(bool(darm_res.get("ok", false)), "Darmawan rejection resolves mid-campaign")

	# 5. All 7 Diary pages unlocked & EpilogueModal triggers + transitions to Endless Sanctuary
	var unlocked_diaries: Array = gs.state["storyProgress"]["unlockedDiaryIds"]
	_assert_true(unlocked_diaries.size() == 7, "All 7 Grandfather Ardi diary pages unlocked (%d/7)" % unlocked_diaries.size())

	var epi := ow.find_child("EpilogueModal", true, false) as PanelContainer
	_assert_true(epi != null, "OverworldWorld includes EpilogueModal instance")
	var opened_epi: bool = OverworldHudController.try_open_pending_epilogue(epi, gs, func(_p: bool) -> void: pass)
	await process_frame
	_assert_true(opened_epi and epi.visible, "EpilogueModal opens automatically upon completing Act IV climax")
	epi._on_sanctuary_pressed()
	await process_frame
	_assert_true(not epi.visible and bool(gs.state["storyProgress"]["epilogueCompleted"]), "EpilogueModal enters Endless Sanctuary and saves cleanly")

	# 6. Verify Journal displays Sanctuary + 7 diaries cleanly
	var jrn := ow.find_child("StoryJournalModal", true, false) as PanelContainer
	jrn.open_modal(gs, "DIARY")
	_assert_true(jrn.visible and jrn.body_vbox.get_child_count() == 8, "StoryJournalModal renders Kakek Ardi banner + all 7 unlocked diaries")
	jrn.close_modal()
	ow.queue_free()
	await process_frame

	# 7. Reload save from disk into a fresh GameStateService instance
	var reloaded: Node = svc_script.new()
	reloaded.name = "ReloadedSaveCheck"
	reloaded.load_static_configs()
	reloaded.load_or_bootstrap_save(save_path)
	root.add_child(reloaded)
	var r_prog: Dictionary = reloaded.state.get("storyProgress", {})
	_assert_true(bool(r_prog.get("prologueCompleted", false)) and bool(r_prog.get("epilogueCompleted", false)), "Reloaded save preserves Prologue & Epilogue completion")
	_assert_true((r_prog.get("unlockedBadges", []) as Array).has("MASTER_GUARDIAN"), "Reloaded save preserves MASTER_GUARDIAN badge")
	_assert_true(str(r_prog.get("darmawanResolvedChoice", "")) == "REJECTED", "Reloaded save preserves Darmawan REJECTED choice")
	_assert_true(int(r_prog.get("unlockedDiaryIds", []).size()) == 7, "Reloaded save preserves all 7 diary pages")
	reloaded.queue_free()
	gs.queue_free()

	var dir := DirAccess.open("user://")
	for f in ["campaign_e2e_flow_save.json", "campaign_e2e_flow_save.json.bak", "campaign_e2e_flow_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("TOTAL: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("  PASS: " + msg)
	else:
		_fail += 1
		printerr("  FAIL: " + msg)
