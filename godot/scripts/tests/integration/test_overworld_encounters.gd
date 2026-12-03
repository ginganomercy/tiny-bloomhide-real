extends SceneTree

## Headless verification suite for Sprint 9 Tall Grass Encounters, Wild Critters,
## Integrated OverworldEncounterModal capture, & PortalDoor2D Conservatory anchors.

func _fail(msg: String) -> void:
	push_error("VERIFY_SPRINT9_FAIL: " + msg)
	quit(1)


func _init() -> void:
	root.size = Vector2i(1280, 720)
	var svc_script := load("res://scripts/services/GameStateService.gd")
	var svc: Node = svc_script.new()
	svc.name = "GameStateService"
	svc.load_static_configs()
	svc.load_or_bootstrap_save("user://sprint9_test_save.json")
	svc.reset_save()
	root.add_child(svc)

	var ow_res := load("res://scenes/screens/OverworldWorld.tscn") as PackedScene
	var ow := ow_res.instantiate()
	root.add_child(ow)
	await process_frame
	await process_frame

	# 1. Verify EncounterGrassZone step cooldown & biome filtering
	var tracker := ow.get("encounter_tracker") as EncounterGrassZone
	var stone_check: Dictionary = tracker.evaluate_step(Vector2i(19, 13), -1, false, 0.01)
	if bool(stone_check.get("triggered", false)):
		_fail("Should not trigger grass encounter on courtyard stone")
		return

	var meadow_res: Dictionary = tracker.evaluate_step(Vector2i(30, 9), 8, false, 0.05)
	if not bool(meadow_res.get("triggered", false)) or str(meadow_res.get("biomeId", "")) != "SUNLIT_MEADOW":
		_fail("Expected grass encounter trigger on SUNLIT_MEADOW tall grass (tile 30,9, decor 8)")
		return

	# Immediately after encounter, cooldown should suppress triggers until MIN_STEPS_BETWEEN_ENCOUNTERS
	var cooldown_res: Dictionary = tracker.evaluate_step(Vector2i(31, 9), 8, false, 0.0)
	if bool(cooldown_res.get("triggered", false)):
		_fail("Expected encounter cooldown to block immediate consecutive step trigger")
		return

	# 2. Verify Integrated OverworldEncounterModal opens, pauses player, captures specimen & resumes player
	var player := ow.find_child("PlayerOverworld2D", true, false) as PlayerOverworld2D
	var modal := ow.find_child("OverworldEncounterModal", true, false) as OverworldEncounterModalController
	var pre_coins: int = int(svc.state.get("coins", 0))
	var pre_vit: int = int(svc.state.get("biomeVitality", {}).get("SUNLIT_MEADOW", 52))
	var pre_count: int = (svc.get_owned_insects() as Array).size()

	var trig: Dictionary = ow.trigger_zone_encounter("SUNLIT_MEADOW", "POLLINATOR", true)
	if not bool(trig.get("ok", false)) or not modal.visible or player.is_physics_processing():
		_fail("OverworldEncounterModal did not open or failed to pause player movement")
		return

	var target_sp: String = str(modal.active_encounter.get("speciesId", ""))
	modal.select_clue_species(target_sp, target_sp)
	var cap: Dictionary = modal.swing_with_needle(0.50)
	if not bool(cap.get("ok", false)):
		_fail("Overworld modal capture failed: " + str(cap.get("message", "")))
		return

	if (svc.get_owned_insects() as Array).size() != pre_count + 1:
		_fail("Captured specimen not added to GameStateService")
		return
	if int(svc.state.get("coins", 0)) != pre_coins - 40:
		_fail("Overworld capture did not deduct 40 coins")
		return
	if int(svc.state.get("biomeVitality", {}).get("SUNLIT_MEADOW", -1)) != pre_vit - 2:
		_fail("Overworld capture did not update SUNLIT_MEADOW BiomeVitality")
		return

	modal._on_close_pressed()
	await process_frame
	if modal.visible or not player.is_physics_processing():
		_fail("Closing modal failed to restore player movement")
		return

	# 3. Verify PortalDoor2D Conservatory anchor places player safely 1 tile outside doorway (624, 368)
	var door := ow.find_child("DOOR_TERRARIUM", true, false) as PortalDoor2D
	if door == null:
		_fail("DOOR_TERRARIUM PortalDoor2D missing")
		return
	var ret_pos: Vector2 = ow.compute_portal_return_pos(door.portal_data)
	if ret_pos.distance_to(Vector2(624.0, 368.0)) > 1.0:
		_fail("Unexpected DOOR_TERRARIUM return anchor: " + str(ret_pos))
		return

	var dir := DirAccess.open("user://")
	for f in ["sprint9_test_save.json", "sprint9_test_save.json.bak", "sprint9_test_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("SPRINT_9_OVERWORLD_ENCOUNTERS_OK")
	quit(0)
