extends SceneTree

## Headless verification suite for Sprint 8 Pokémon-style 4-Directional Overworld:
## - OverworldWorld.tscn mounts VALLEY_HUB tiles, collisions, NPCs, portals, & MobileDPadOverlay
## - PlayerOverworld2D moves cleanly in 4 directions (UP, DOWN, LEFT, RIGHT)
## - Collision grid blocks walking through trees/walls
## - Player position & facing persist cleanly to GameStateService save

func _fail(msg: String) -> void:
	push_error("VERIFY_SPRINT8_FAIL: " + msg)
	quit(1)


func _init() -> void:
	root.size = Vector2i(1280, 720)
	var svc_script := load("res://scripts/services/GameStateService.gd")
	var svc: Node = svc_script.new()
	svc.name = "GameStateService"
	svc.load_static_configs()
	svc.load_or_bootstrap_save("user://sprint8_test_save.json")
	svc.reset_save()
	root.add_child(svc)

	var ow_res := load("res://scenes/screens/OverworldWorld.tscn") as PackedScene
	var ow := ow_res.instantiate()
	root.add_child(ow)
	await process_frame
	await process_frame

	var player := ow.find_child("PlayerOverworld2D", true, false) as PlayerOverworld2D
	if player == null:
		_fail("PlayerOverworld2D missing from OverworldWorld.tscn")
		return

	var up_btn := ow.find_child("UpBtn", true, false) as Button
	if up_btn == null or up_btn.custom_minimum_size.x < 52.0 or up_btn.custom_minimum_size.y < 52.0:
		_fail("Mobile D-Pad UpBtn missing or smaller than 52x52px")
		return

	# 1. Verify initial spawn at tile (19, 13) -> (624, 432)
	if player.global_position.distance_to(Vector2(624.0, 432.0)) > 2.0:
		_fail("Unexpected spawn position: %s" % str(player.global_position))
		return

	# 2. Verify 4-directional cardinal movement across physics frames
	var p0: Vector2 = player.global_position
	player.set_virtual_direction(Vector2i(0, -1))
	for _i in range(8):
		await physics_frame
	player.set_virtual_direction(Vector2i.ZERO)
	if not (player.global_position.y < p0.y - 8.0 and player.facing_name == "UP"):
		_fail("UP movement failed: p0=%s now=%s facing=%s" % [str(p0), str(player.global_position), player.facing_name])
		return

	var p_up: Vector2 = player.global_position
	player.set_virtual_direction(Vector2i(1, 0))
	for _i in range(8):
		await physics_frame
	player.set_virtual_direction(Vector2i.ZERO)
	if not (player.global_position.x > p_up.x + 8.0 and player.facing_name == "RIGHT"):
		_fail("RIGHT movement failed: p_up=%s now=%s facing=%s" % [str(p_up), str(player.global_position), player.facing_name])
		return

	var p_right: Vector2 = player.global_position
	player.set_virtual_direction(Vector2i(0, 1))
	for _i in range(8):
		await physics_frame
	player.set_virtual_direction(Vector2i.ZERO)
	if not (player.global_position.y > p_right.y + 8.0 and player.facing_name == "DOWN"):
		_fail("DOWN movement failed: p_right=%s now=%s facing=%s" % [str(p_right), str(player.global_position), player.facing_name])
		return

	var p_down: Vector2 = player.global_position
	player.set_virtual_direction(Vector2i(-1, 0))
	for _i in range(8):
		await physics_frame
	player.set_virtual_direction(Vector2i.ZERO)
	if not (player.global_position.x < p_down.x - 8.0 and player.facing_name == "LEFT"):
		_fail("LEFT movement failed: p_down=%s now=%s facing=%s" % [str(p_down), str(player.global_position), player.facing_name])
		return

	# 3. Verify solid tile collision blocks walking through row 0 oak perimeter wall
	player.global_position = Vector2(304.0, 44.0)
	player.set_virtual_direction(Vector2i(0, -1))
	for _i in range(15):
		await physics_frame
	player.set_virtual_direction(Vector2i.ZERO)
	if player.global_position.y < 30.0:
		_fail("Player walked through solid oak perimeter wall at y=%f" % player.global_position.y)
		return

	# 4. Verify overworld position persists cleanly
	player.global_position = Vector2(880.0, 400.0)
	player.set_facing_by_name("RIGHT")
	ow.call("_persist_position")
	var saved_pos: Dictionary = svc.get_overworld_position()
	if str(saved_pos.get("facing", "")) != "RIGHT" or absf(float(saved_pos.get("x", 0.0)) - 880.0) > 1.0:
		_fail("Overworld position persistence failed: " + str(saved_pos))
		return

	var dir := DirAccess.open("user://")
	for f in ["sprint8_test_save.json", "sprint8_test_save.json.bak", "sprint8_test_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("SPRINT_8_OVERWORLD_MOVEMENT_OK")
	quit(0)
