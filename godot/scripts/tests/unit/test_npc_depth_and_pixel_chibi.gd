extends SceneTree

## Unit suite for Sprints 59-64: Native 32x48 Pixel Chibi uniqueness (anti copy-paste),
## NPC deepProfile Heart Events, Show Specimen trust bonding, Daily Chatter rotation,
## StoryJournal villager dossier, and HEART_READY overworld indicator.

const WorldBuilder = preload("res://scripts/overworld/OverworldWorldBuilder.gd")

var _pass: int = 0
var _fail: int = 0


func _init() -> void:
	await process_frame
	print("=== unit/test_npc_depth_and_pixel_chibi.gd ===")

	# 1. Verify native 32x48 Pixel Chibi sprite rows are visually distinct per villager
	var npc_img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/pixel/npc_overworld_sheet.png"))
	_assert_true(npc_img != null and npc_img.get_width() == 128 and npc_img.get_height() == 288, "npc_overworld_sheet.png loads at 128x288")
	if npc_img != null:
		var row_sigs: Array[PackedByteArray] = []
		for r in range(6):
			var front := npc_img.get_region(Rect2i(0, r * 48, 32, 48))
			row_sigs.append(front.get_data())
		var all_unique := true
		for i in range(6):
			for j in range(i + 1, 6):
				if row_sigs[i] == row_sigs[j]:
					all_unique = false
		_assert_true(all_unique, "All 6 NPC pixel sprites have unique silhouettes/props (no copy-paste clones)")

	var pl_img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/pixel/player_naturalist_sheet.png"))
	_assert_true(pl_img != null and pl_img.get_width() == 128 and pl_img.get_height() == 192, "player_naturalist_sheet.png loads at 128x192")
	if pl_img != null:
		var f0 := pl_img.get_region(Rect2i(0, 0, 32, 48)).get_data()
		var f1 := pl_img.get_region(Rect2i(32, 0, 32, 48)).get_data()
		_assert_true(f0 != f1, "Player walk frames (col 0 vs col 1) show distinct animation pixels")

	# 2. Initialize or reuse GameStateService & InkDialogueBox for Deep Bonding tests
	var gs: Node = root.get_node_or_null("GameStateService")
	if gs == null:
		var gs_script := load("res://scripts/services/GameStateService.gd")
		gs = gs_script.new()
		gs.name = "GameStateService"
		root.add_child(gs)
	gs.load_static_configs()
	gs.load_or_bootstrap_save("user://npc_depth_test_save.json")
	gs.reset_save()
	await process_frame

	var dlg_packed := load("res://scenes/ui/InkDialogueBox.tscn") as PackedScene
	var dlg := dlg_packed.instantiate() as InkDialogueBoxController
	root.add_child(dlg)
	await process_frame

	# Show starter MDW_01 (Bu Sekar's favorite) -> +2 trust once per day
	dlg.open_npc_dialogue(gs, "NPC_sekar", "DAY")
	await process_frame
	var trust_before: int = int(gs.state["storyProgress"]["npcTrust"].get("NPC_sekar", 0))
	if is_instance_valid(dlg.show_specimen_btn) and dlg.show_specimen_btn.visible:
		dlg.show_specimen_select.select(0)
		dlg._on_show_specimen_pressed()
		await process_frame
	var trust_after_fav: int = int(gs.state["storyProgress"]["npcTrust"].get("NPC_sekar", 0))
	_assert_true(trust_after_fav >= trust_before + 2, "Showing favorite MDW_01 to NPC_sekar grants +2 trust (%d -> %d)" % [trust_before, trust_after_fav])

	# Repeat Show Specimen same day must NOT farm extra trust
	dlg._on_show_specimen_pressed()
	await process_frame
	var trust_repeat: int = int(gs.state["storyProgress"]["npcTrust"].get("NPC_sekar", 0))
	_assert_true(trust_repeat == trust_after_fav, "Repeat Show Specimen on same day is idempotent (no trust exploit)")

	# Heart Event trigger -> advance to last page -> rewards granted once
	_assert_true(is_instance_valid(dlg.heart_event_btn) and dlg.heart_event_btn.visible, "HeartEventBtn appears once NPC_sekar trust >= 1")
	var coins_pre_ev: int = int(gs.state.get("coins", 0))
	dlg._on_heart_event_pressed()
	await process_frame
	while is_instance_valid(dlg.next_page_btn) and dlg.next_page_btn.visible:
		dlg._on_next_page_pressed()
		await process_frame
	var viewed_evs: Array = gs.state["storyProgress"].get("viewedHeartEvents", [])
	_assert_true(viewed_evs.has("SEKAR_HEART_1") and int(gs.state.get("coins", 0)) > coins_pre_ev, "Completing SEKAR_HEART_1 records viewedHeartEvents and awards coins")

	# Rotating Daily Chatter changes text cleanly
	dlg._on_chatter_pressed()
	await process_frame
	var chat1: String = dlg.body_label.text
	dlg._on_chatter_pressed()
	await process_frame
	var chat2: String = dlg.body_label.text
	_assert_true(not chat1.is_empty() and not chat2.is_empty() and chat1 != chat2, "Daily Chatter rotates across distinct NPC personal lines")

	# 3. Verify HEART_READY badge for Pak Bram when trust >= 1 and Chapter 1 belongs to Sekar
	gs.state["storyProgress"]["npcTrust"]["NPC_bram"] = 1
	var bram_actor := OverworldNpc2D.new()
	bram_actor.setup("NPC_bram", 1, "DOWN", Vector2(200, 200))
	root.add_child(bram_actor)
	WorldBuilder.refresh_npc_quest_badges([bram_actor], gs)
	_assert_true(bram_actor._quest_state == "HEART_READY", "NPC_bram shows HEART_READY badge when Heart Event is unlocked")

	# 4. Verify StoryJournalModal renders Dossier tab cleanly
	var journal_packed := load("res://scenes/ui/StoryJournalModal.tscn") as PackedScene
	var journal := journal_packed.instantiate() as StoryJournalModalController
	root.add_child(journal)
	await process_frame
	journal.open_modal(gs, "NPCS")
	await process_frame
	_assert_true(journal.body_vbox.get_child_count() >= 7, "StoryJournal NPCS Dossier renders Player + Ardi + 6 Villager profile cards")

	print("NPC_DEPTH_AND_PIXEL_CHIBI_OK: passed=%d, failed=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  [PASS] " + label)
	else:
		_fail += 1
		print("  [FAIL] " + label)
