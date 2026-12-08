extends SceneTree

## Unit verification for Sprint 40: Multi-act StoryCampaignService, v1->v2 migration,
## Prologue choices, 7 Diary pages, Act summaries, and branching dialogue persistence.

const StoryCampaignService = preload("res://scripts/services/domains/StoryCampaignService.gd")
const OverworldHudController = preload("res://scripts/overworld/OverworldHudController.gd")
const OrderShopPresenter = preload("res://scripts/scenes/breeding/OrderShopPresenter.gd")

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	await process_frame
	print("=== unit/test_story_campaign_service.gd ===")

	var gs_script := load("res://scripts/services/GameStateService.gd")
	var gs: Node = gs_script.new()
	gs.name = "GameStateService"
	gs.load_static_configs()
	gs.load_or_bootstrap_save("user://story_campaign_unit_test.json")
	gs.reset_save()
	root.add_child(gs)

	_assert_true(int(gs.story_script.get("schemaVersion", 0)) == 2, "GameStateService loads v2 campaign_story.json")
	_assert_true(gs.story_script.get("chapters", []).size() >= 10, "Campaign defines >= 10 chapters across Acts I-IV")
	_assert_true(not gs.is_prologue_completed(), "Fresh Day 1 save starts with prologueCompleted = false")

	# Test Prologue completion reward
	var p_res: Dictionary = gs.complete_prologue("FOCUS_ORCHID_STUDY")
	_assert_true(bool(p_res.get("ok", false)) and gs.is_prologue_completed(), "Prologue completes and unlocks gameplay")
	_assert_true(int(gs.state.get("coins", 0)) == 400, "FOCUS_ORCHID_STUDY grants +50 starter coins")
	_assert_true(gs.state.get("unlockedDiets", []).has("ORCHID_PINK_MORPH"), "FOCUS_ORCHID_STUDY unlocks ORCHID_PINK_MORPH diet")

	# Test v1 -> v2 migration
	var legacy_v1 := {
		"schemaVersion": 1,
		"coins": 900,
		"storyProgress": {
			"currentDay": 2,
			"completedChapterIds": ["DAY_1_SEKAR_POLLINATORS"],
			"npcTrust": {"NPC_sekar": 1},
		}
	}
	var sc := StoryCampaignService.new()
	sc.ensure_story_progress_v2(legacy_v1)
	_assert_true(legacy_v1["storyProgress"].has("unlockedDiaryIds"), "v1 migration preserves state and seeds unlockedDiaryIds")
	_assert_true(legacy_v1["storyProgress"]["completedChapterIds"].has("DAY_1_SEKAR_POLLINATORS"), "v1 migration keeps completedChapterIds")

	# Test dialogue choice trust delta & idempotency
	var d_res: Dictionary = gs.record_dialogue_choice("DAY_1_SEKAR_POLLINATORS", "NPC_sekar", "SEKAR_PROMISE", 2)
	_assert_true(bool(d_res.get("ok", false)) and int(d_res.get("trustScore", 0)) == 2, "Branch choice increments NPC trust (+2)")
	var d_dup: Dictionary = gs.record_dialogue_choice("DAY_1_SEKAR_POLLINATORS", "NPC_sekar", "SEKAR_PROMISE", 2)
	_assert_true(int(d_dup.get("trustScore", 0)) == 2, "Repeated choice key does not double-grant trust")

	# Test Act overview & Diary listing
	var acts: Array = gs.get_campaign_acts()
	_assert_true(acts.size() == 4, "Campaign overview reports 4 acts")
	var diaries: Array = gs.get_diary_entries()
	_assert_true(diaries.size() == 7 and bool((diaries[0] as Dictionary).get("unlocked", false)), "7 Diary pages returned with page 1 unlocked")

	# Test PrologueModal interactive scene instantiation & slide step-through
	var prol_packed := load("res://scenes/ui/PrologueModal.tscn") as PackedScene
	_assert_true(prol_packed != null, "PrologueModal.tscn loads cleanly")
	if prol_packed:
		gs.reset_save()
		gs.request_prologue_autoplay()
		_assert_true(gs.consume_prologue_autoplay() and not gs.consume_prologue_autoplay(), "Prologue autoplay flag consumes once cleanly")
		var prol := prol_packed.instantiate() as PrologueModalController
		root.add_child(prol)
		await process_frame
		prol.open_modal(gs, false)
		_assert_true(prol.visible and prol.progress_label.text.contains("1 / 4"), "Prologue opens at slide 1 / 4")
		prol._on_next_pressed()
		prol._on_next_pressed()
		prol._on_next_pressed()
		_assert_true(prol.progress_label.text.contains("4 / 4") and prol.choices_box.visible, "Slide 4/4 displays starter focus choices")
		prol._finish_with_choice("FOCUS_POLLINATORS")
		_assert_true(not prol.visible and gs.is_prologue_completed(), "Prologue choice completes prologue and closes modal")
		prol.queue_free()

	# Test StoryJournalModal instantiation & 4-tab switching
	var jrn_packed := load("res://scenes/ui/StoryJournalModal.tscn") as PackedScene
	_assert_true(jrn_packed != null, "StoryJournalModal.tscn loads cleanly")
	if jrn_packed:
		var jrn := jrn_packed.instantiate() as StoryJournalModalController
		root.add_child(jrn)
		await process_frame
		jrn.open_modal(gs, "MISSION")
		_assert_true(jrn.visible and jrn.body_vbox.get_child_count() >= 1, "Journal opens on MISSION tab")
		jrn.switch_tab("ACTS")
		_assert_true(jrn.body_vbox.get_child_count() == 5, "Journal ACTS tab renders 4 act cards + Epilogue card")
		jrn.switch_tab("NPCS")
		_assert_true(jrn.body_vbox.get_child_count() == 8, "Journal NPCS tab renders Protagonist + Kakek Ardi + 6 valley cast cards")
		jrn.switch_tab("DIARY")
		_assert_true(jrn.body_vbox.get_child_count() == 8, "Journal DIARY tab renders Kakek Ardi intro + 7 diary pages")
		jrn.close_modal()
		_assert_true(not jrn.visible, "Journal closes cleanly")
		jrn.queue_free()

	# Test Sprint 45: Act II-III progression, nocturnal LANTERN_MARSH cue, Shop portraits, & Darmawan consequences
	gs.reset_save()
	var make_adult := func(iid: String, sp_id: String, rarity: String) -> Dictionary:
		return {
			"instanceId": iid, "speciesId": sp_id, "rarity": rarity,
			"lifecycleStage": "IMAGO", "stageProgressSec": 0.0, "generation": 2,
			"purityScore": 85, "sizeFactor": 1.0, "hydration": 90.0, "satiety": 90.0,
			"isDormant": false, "dietMorphAccumulation": {}, "breedCountRemaining": 2,
		}
	var prog: Dictionary = gs.state["storyProgress"]
	prog["completedChapterIds"] = ["DAY_1_SEKAR_POLLINATORS", "DAY_2_BRAM_HOLLOW", "DAY_3_MIRA_EVIDENCE"]
	prog["currentDay"] = 4
	prog["darmawanUnlocked"] = true
	gs.state["insects"] = [
		make_adult.call("s45-ch4", "MDW_03", "UNCOMMON"),
		make_adult.call("s45-ch5", "MRS_01", "COMMON"),
		make_adult.call("s45-ch6", "MSH_03", "RARE"),
		make_adult.call("s45-ch7", "ORC_02", "UNCOMMON"),
		make_adult.call("s45-ch8", "MRS_02", "RARE"),
		make_adult.call("s45-darm", "ORC_01", "RARE"),
	]
	var r4: Dictionary = gs.fulfill_order("story-act2-sekar", "s45-ch4")
	_assert_true(bool(r4.get("ok", false)) and gs.state["unlockedDiets"].has("AMBER_GOLD_MORPH"), "Act II Ch4 unlocks AMBER_GOLD_MORPH diet")

	var night_cue: String = OverworldHudController.get_phase_story_prompt(gs, "NIGHT")
	_assert_true(night_cue.contains("Rawa Lentera") and night_cue.contains("BIOLUMINESCENT"), "Night phase cue guides Act II Ch5 LANTERN_MARSH mission")

	var r5: Dictionary = gs.fulfill_order("story-act2-laksmi", "s45-ch5")
	_assert_true(bool(r5.get("ok", false)) and gs.state["storyProgress"]["unlockedDiaryIds"].has("DIARY_PAGE_4"), "Act II Ch5 Nenek Laksmi unlocks DIARY_PAGE_4")
	_assert_true(ResourceLoader.exists(str(OrderShopPresenter.NPC_PORTRAITS.get("NPC_laksmi", ""))) and ResourceLoader.exists(str(OrderShopPresenter.NPC_PORTRAITS.get("NPC_raka", ""))), "OrderShopPresenter registers Laksmi & Raka portraits")

	var r6: Dictionary = gs.fulfill_order("story-act2-bram", "s45-ch6")
	_assert_true(bool(r6.get("ok", false)) and gs.state["storyProgress"]["unlockedDiaryIds"].has("DIARY_PAGE_5"), "Act II Ch6 Pak Bram unlocks DIARY_PAGE_5")

	var r7: Dictionary = gs.fulfill_order("story-act3-mira", "s45-ch7")
	_assert_true(bool(r7.get("ok", false)) and gs.state["unlockedDiets"].has("AZURE_MIST_MORPH") and gs.state["storyProgress"]["unlockedDiaryIds"].has("DIARY_PAGE_6"), "Act III Ch7 unlocks AZURE_MIST_MORPH & DIARY_PAGE_6")

	var r8: Dictionary = gs.fulfill_order("story-act3-raka", "s45-ch8")
	_assert_true(bool(r8.get("ok", false)) and int(gs.state["storyProgress"]["currentDay"]) == 9, "Act III Ch8 Raka completion advances to Day 9 Act IV")

	var pre_marsh: int = int(gs.state["biomeVitality"].get("LANTERN_MARSH", 35))
	var pre_mira: int = int(gs.state["storyProgress"]["npcTrust"].get("NPC_mira", 0))
	var rej: Dictionary = gs.reject_darmawan_offer()
	_assert_true(bool(rej.get("ok", false)) and int(gs.state["biomeVitality"].get("LANTERN_MARSH", 0)) == mini(100, pre_marsh + 10), "Rejecting Darmawan boosts biome vitality +10%")
	_assert_true(int(gs.state["storyProgress"]["npcTrust"].get("NPC_mira", 0)) == pre_mira + 2, "Rejecting Darmawan increases Dr. Mira trust by +2")

	var dlg_packed := load("res://scenes/ui/InkDialogueBox.tscn") as PackedScene
	if dlg_packed:
		var dlg := dlg_packed.instantiate() as InkDialogueBoxController
		root.add_child(dlg)
		await process_frame
		dlg.open_npc_dialogue(gs, "NPC_sekar", "DAY")
		_assert_true(dlg._pages.size() >= 2 and dlg._pages[1].contains("menolak Tuan Darmawan"), "Village NPC dialogue reflects Darmawan REJECTED choice")
		dlg.queue_free()

	# Test Sprint 46: Act IV Ch9-10 Climax (ORC_01 RARE+) -> DIARY_PAGE_7 + EpilogueModal -> Endless Sanctuary
	gs.state["insects"].append(make_adult.call("s46-ch9", "MRS_01", "RARE"))
	gs.state["insects"].append(make_adult.call("s46-ch10", "ORC_01", "RARE"))
	var r9: Dictionary = gs.fulfill_order("story-act4-laksmi", "s46-ch9")
	_assert_true(bool(r9.get("ok", false)) and int(gs.state["storyProgress"]["currentDay"]) == 10, "Act IV Ch9 advances to Day 10 climax")
	var r10: Dictionary = gs.fulfill_order("story-act4-climax-orc01", "s46-ch10")
	_assert_true(bool(r10.get("ok", false)) and bool(gs.state["storyProgress"]["epilogueUnlocked"]), "Act IV Ch10 ORC_01 RARE+ unlocks Epilogue")
	_assert_true(gs.state["storyProgress"]["unlockedDiaryIds"].has("DIARY_PAGE_7"), "Act IV Ch10 unlocks DIARY_PAGE_7")
	_assert_true(gs.get_active_story_chapter().is_empty(), "No blocking story chapters remain after climax")

	var epi_packed := load("res://scenes/ui/EpilogueModal.tscn") as PackedScene
	_assert_true(epi_packed != null, "EpilogueModal.tscn loads cleanly")
	if epi_packed:
		var epi := epi_packed.instantiate() as PanelContainer
		root.add_child(epi)
		await process_frame
		var opened: bool = OverworldHudController.try_open_pending_epilogue(epi, gs, func(_p: bool) -> void: pass)
		_assert_true(opened and epi.visible and epi.title_label.text.contains("Festival"), "EpilogueModal opens automatically on pending epilogue")
		_assert_true(epi.body_label.text.contains("membatalkan lelang"), "Conserver path shows bodyConserver epilogue")
		epi._on_sanctuary_pressed()
		_assert_true(not epi.visible and bool(gs.state["storyProgress"]["epilogueCompleted"]), "Sanctuary CTA marks epilogueCompleted cleanly")
		_assert_true(gs.state["storyProgress"]["unlockedBadges"].has("MASTER_GUARDIAN"), "Sanctuary transition grants MASTER_GUARDIAN badge")
		_assert_true(gs.ensure_regular_orders().size() > 0, "Endless Sanctuary keeps regular commissions active post-epilogue")
		epi.queue_free()

	gs.queue_free()
	var dir := DirAccess.open("user://")
	for f in ["story_campaign_unit_test.json", "story_campaign_unit_test.json.bak", "story_campaign_unit_test.json.tmp"]:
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
