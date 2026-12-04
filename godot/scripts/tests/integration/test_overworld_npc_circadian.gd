extends SceneTree

## Headless verification suite for Sprint 10 Overworld NPCs, InkDialogueBox quest delivery,
## educational signposts, & Day/Dusk/Night CircadianLighting2D + nocturnal fireflies.

func _fail(msg: String) -> void:
	push_error("VERIFY_SPRINT10_FAIL: " + msg)
	quit(1)


func _init() -> void:
	root.size = Vector2i(1280, 720)
	var svc_script := load("res://scripts/services/GameStateService.gd")
	var svc: Node = svc_script.new()
	svc.name = "GameStateService"
	svc.load_static_configs()
	svc.load_or_bootstrap_save("user://sprint10_test_save.json")
	svc.reset_save()
	root.add_child(svc)

	var ow_res := load("res://scenes/screens/OverworldWorld.tscn") as PackedScene
	var ow := ow_res.instantiate()
	root.add_child(ow)
	await process_frame
	await process_frame

	# 1. Verify OverworldNpc2D spawns & TopNavRow remains compact (<= 950px)
	var top_nav := ow.find_child("TopNavRow", true, false) as Control
	if top_nav == null or top_nav.get_minimum_size().x > 950.0:
		_fail("Overworld TopNavRow too wide: %f" % (top_nav.get_minimum_size().x if top_nav else -1.0))
		return

	var sekar := ow.find_child("NPC_sekar", true, false) as OverworldNpc2D
	if sekar == null:
		_fail("NPC_sekar OverworldNpc2D missing")
		return
	var laksmi := ow.find_child("NPC_laksmi", true, false) as OverworldNpc2D
	var raka := ow.find_child("NPC_raka", true, false) as OverworldNpc2D
	if laksmi == null or raka == null:
		_fail("Expanded cast NPC_laksmi or NPC_raka missing from VALLEY_HUB")
		return

	# 2. Interact with Bu Sekar -> opens InkDialogueBox with Day 1 multi-page quest, choices, & faces player
	var dlg := ow.find_child("InkDialogueBox", true, false) as InkDialogueBoxController
	var player := ow.find_child("PlayerOverworld2D", true, false) as PlayerOverworld2D
	player.global_position = sekar.global_position + Vector2(-32.0, 0.0)
	ow.interact_with_npc(sekar)
	await process_frame

	if not dlg.visible or sekar.facing_name != "LEFT" or dlg.active_order_id != "story-day1-sekar":
		_fail("NPC_sekar dialogue failed! visible=%s facing=%s order=%s" % [str(dlg.visible), sekar.facing_name, dlg.active_order_id])
		return
	if is_instance_valid(dlg.next_page_btn) and dlg.next_page_btn.visible:
		dlg._on_next_page_pressed()
		await process_frame
		if not is_instance_valid(dlg.choices_box) or not dlg.choices_box.visible:
			_fail("Multi-page final page should display branching ChoicesBox")
			return
		dlg._on_branch_choice_selected("SEKAR_PROMISE", "Aku berjanji kebun Lembah Kabut akan mekar lagi.", 2)
		if int(svc.state["storyProgress"]["npcTrust"].get("NPC_sekar", 0)) < 2:
			_fail("Branch dialogue choice did not grant trust score")
			return

	# Deliver starter MDW_01 directly from Overworld InkDialogueBox
	dlg._on_deliver_pressed()
	await process_frame
	if int(svc.state["storyProgress"]["currentDay"]) != 2 or not (svc.state["unlockedDiets"] as Array).has("ORCHID_PINK_MORPH"):
		_fail("Direct overworld NPC story delivery failed to advance Day 1 -> Day 2")
		return

	dlg._on_close_pressed()
	await process_frame
	if dlg.visible or not player.is_physics_processing():
		_fail("Dialogue close did not resume player movement")
		return

	# 3. Verify Signpost modal opens cleanly
	dlg.open_signpost("Papan Penunjuk Ekologi", "Padang Semanggi — Habitat Penyerbuk Diurnal")
	if not dlg.visible or dlg.portrait_rect.visible:
		_fail("Signpost mode should show box without NPC portrait")
		return
	dlg._on_close_pressed()

	# 4. Verify Circadian Cycle (DAY -> DUSK -> NIGHT) updates tint, lights & supports nocturnal MRS_01
	var circ := ow.find_child("CircadianLighting2D", true, false) as CircadianLighting2D
	ow._on_cycle_time_phase_pressed() # DAY -> DUSK
	if circ.current_phase != "DUSK":
		_fail("Expected phase DUSK, got " + circ.current_phase)
		return
	ow._on_cycle_time_phase_pressed() # DUSK -> NIGHT
	if circ.current_phase != "NIGHT" or circ.canvas_mod.color.b <= circ.canvas_mod.color.r:
		_fail("Expected cool twilight/night tint on NIGHT phase")
		return

	var night_enc: Dictionary = svc.preview_expedition_encounter("LANTERN_MARSH", "BIOLUMINESCENT", circ.current_phase)
	if not bool(night_enc.get("ok", false)) or str(night_enc.get("speciesId", "")) != "MRS_01":
		_fail("Night encounter in LANTERN_MARSH should surface nocturnal MRS_01")
		return

	var dir := DirAccess.open("user://")
	for f in ["sprint10_test_save.json", "sprint10_test_save.json.bak", "sprint10_test_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("SPRINT_10_NPC_DIALOGUE_AND_CIRCADIAN_OK")
	quit(0)
