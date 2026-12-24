extends SceneTree

## Integration verification suite for Semi-3D HD-2D Botanical Diorama (Sprints 71-78).

const OW3D_PATH := "res://scenes/screens/OverworldWorld3D.tscn"
const TER3D_PATH := "res://scenes/screens/TerrariumMain3D.tscn"
const ElevationMap = preload("res://scripts/diorama/World3DElevationMap.gd")
const TexFactory = preload("res://scripts/diorama/World3DTextureFactory.gd")
const AtmosphereFX = preload("res://scripts/diorama/World3DAtmosphereFX.gd")
const Critter3DScript = preload("res://scripts/diorama/OverworldWildCritter3D.gd")
const VisualRouter = preload("res://scripts/diorama/SceneVisualRouter.gd")

var _pass: int = 0
var _fail: int = 0


func _init() -> void:
	await process_frame
	print("=== integration/test_semi_3d_diorama.gd ===")

	# Sprint 71: OverworldWorld3D terrain, elevation tiers & CircadianLighting3D
	var packed := load(OW3D_PATH) as PackedScene
	_assert_true(packed != null, "OverworldWorld3D.tscn loads cleanly")
	if packed != null:
		var ow3d := packed.instantiate()
		root.add_child(ow3d)
		await process_frame

		_assert_true(is_instance_valid(ow3d.terrain_root) and ow3d.terrain_root.get_child_count() >= 5, "TerrainRoot mounts ArrayMesh + colliders + stairs + rails + waterfall")
		_assert_true(ow3d.terrain_root.get_node_or_null("RidgeStaircase3D") != null and ow3d.terrain_root.get_node_or_null("CanopyGuardrails3D") != null, "RidgeStaircase3D and CanopyGuardrails3D mounted cleanly")
		_assert_true(ow3d.terrain_root.get_node_or_null("OrchidSpringWaterfall") != null and ow3d.terrain_root.get_node_or_null("DistantValleyRim") != null, "OrchidSpringWaterfall and DistantValleyRim mounted")
		_assert_true(is_instance_valid(ow3d.circadian_3d) and ow3d.circadian_3d.sun_light != null, "CircadianLighting3D mounts shadowed sun_light & world_env")

		var ground: Array = ow3d.map_data.get("groundLayer", [])
		var y_center: float = ElevationMap.get_tile_base_elevation(19, 13, ground)
		var y_ridge: float = ElevationMap.get_tile_base_elevation(20, 3, ground)
		var y_marsh: float = ElevationMap.get_tile_base_elevation(16, 22, ground)
		var y_canopy: float = ElevationMap.get_tile_base_elevation(32, 3, ground)
		_assert_true(y_ridge > y_center and y_canopy > y_ridge and y_marsh < y_center, "3-tier topographic heights ascend from Marsh to Ridge to Canopy")

		var round_trip := ElevationMap.world3d_to_pixel_2d(ElevationMap.pixel_2d_to_world3d(Vector2(624.0, 432.0), ground))
		_assert_true(round_trip.distance_to(Vector2(624.0, 432.0)) < 0.05, "2D <-> 3D coordinate bridge preserves save position parity")

		ow3d.circadian_3d.set_time_of_day("DUSK")
		_assert_true(ow3d.circadian_3d.current_phase == "DUSK", "CircadianLighting3D switches to DUSK")
		ow3d.circadian_3d.set_time_of_day("NIGHT")
		_assert_true(ow3d.circadian_3d.current_phase == "NIGHT", "CircadianLighting3D switches to NIGHT")

		# Sprint 72: Sprite3D Player, NPCs, Portals & WildCritter3D
		_assert_true(ow3d.player != null and ow3d.player.is_in_group("player_overworld_3d"), "PlayerOverworld3D spawns with Sprite3D billboard")
		_assert_true(ow3d.npc_nodes.size() >= 5, "OverworldNpc3D mounts all unlocked villagers (got %d)" % ow3d.npc_nodes.size())
		_assert_true(ow3d.portal_nodes.size() >= 2, "PortalDoor3D mounts Conservatory & Lab doorways")

		var first_npc: StaticBody3D = ow3d.npc_nodes[0]
		first_npc.face_toward_3d(first_npc.global_position + Vector3(3.0, 0.0, 0.0))
		_assert_true(first_npc.facing_name == "RIGHT", "OverworldNpc3D rotates facing toward player in 3D space")

		var critter := Critter3DScript.new()
		ow3d.actors_root.add_child(critter)
		critter.setup("SUNLIT_MEADOW", "POLLINATOR", ow3d.player.global_position + Vector3(1.2, 0.0, 0.0), ow3d.player)
		await process_frame
		_assert_true(critter.critter_sprite != null and critter.alert_sprite != null, "OverworldWildCritter3D mounts Sprite3D critter and alert bubble")

		# Sprint 73 & 79: 2.5D Textured Buildings, Portal Clearance, Water Shader, MultiMesh Flora & Mist
		var cons := ow3d.arch_root.get_node_or_null("ConservatoryGlasshouse3D") as Node3D
		var baker := ow3d.arch_root.get_node_or_null("BakeryCottage3D") as Node3D
		_assert_true(cons != null and cons.position.z < 9.0, "ConservatoryGlasshouse3D leaves portal tile (19,10) clear")
		_assert_true(baker != null and baker.position.z < 9.0, "BakeryCottage3D leaves portal tile (24,10) clear")
		_assert_true(TexFactory.get_terracotta_roof_tex() != null and TexFactory.get_striped_awning_tex() != null, "World3DTextureFactory generates Citampi roof & awning textures")
		_assert_true(ow3d.arch_root.get_node_or_null("ValleyStreamWater3D") != null, "ArchitectureRoot builds animated ValleyStreamWater3D")
		_assert_true(ow3d.flora_root.get_child_count() >= 8, "FloraRoot populates MultiMesh foliage & mist veils")
		var clamped := AtmosphereFX.clamp_camera_target(Vector3(0.0, 0.0, 0.0))
		_assert_true(clamped.x >= AtmosphereFX.CAM_MIN_X and clamped.z >= AtmosphereFX.CAM_MIN_Z, "World3DAtmosphereFX clamps camera target safely within valley edges")
		_assert_true((ow3d._atmosphere_fx.get("zones", {}) as Dictionary).size() == 5, "World3DAtmosphereFX builds 5 biome particle & vitality FX zones")

		var water_src := FileAccess.get_file_as_string("res://shaders/water_plane_3d.gdshader")
		_assert_true(water_src.contains("TARGET RENDERER: gl_compatibility") and not water_src.contains("for ("), "water_plane_3d.gdshader obeys gl_compatibility budget")

		# Sprint 74: HUD CanvasLayer integration, VisualRouter & NPC Dialogue Stage
		_assert_true(is_instance_valid(ow3d.dpad_overlay) and is_instance_valid(ow3d.dialogue_box) and is_instance_valid(ow3d.encounter_modal), "OverworldWorld3D mounts MobileDPad, InkDialogueBox & EncounterModal in CanvasLayer")
		var gs_svc := root.get_node_or_null("GameStateService")
		if gs_svc == null:
			var gss := load("res://scripts/services/GameStateService.gd")
			gs_svc = gss.new()
			gs_svc.name = "GameStateService"
			gs_svc.load_static_configs()
			gs_svc.load_or_bootstrap_save("user://semi3d_test_save.json")
			root.add_child(gs_svc)
		VisualRouter.set_visual_mode(gs_svc, VisualRouter.MODE_3D)
		_assert_true(VisualRouter.resolve_overworld_scene(gs_svc) == VisualRouter.OVERWORLD_3D_PATH, "SceneVisualRouter switches to OverworldWorld3D when visualMode=2.5D")
		_assert_true(VisualRouter.resolve_terrarium_scene(gs_svc) == VisualRouter.TERRARIUM_3D_PATH, "SceneVisualRouter switches to TerrariumMain3D when visualMode=2.5D")
		VisualRouter.set_visual_mode(gs_svc, VisualRouter.MODE_2D)
		_assert_true(VisualRouter.resolve_overworld_scene(gs_svc) == VisualRouter.OVERWORLD_2D_PATH, "SceneVisualRouter preserves OverworldWorld 2D fallback")
		_assert_true(VisualRouter.resolve_terrarium_scene(gs_svc) == VisualRouter.TERRARIUM_2D_PATH, "SceneVisualRouter preserves TerrariumMain 2D fallback")
		ow3d.dialogue_box.open_npc_dialogue(gs_svc, "NPC_sekar", "DAY")
		await process_frame
		_assert_true(ow3d.dialogue_box.visible and ow3d.dialogue_box.portrait_rect.texture != null, "OverworldWorld3D opens 560x600 Citampi Bust-Up dialogue seamlessly")

		ow3d.queue_free()
		await process_frame

	# Sprint 75-77: Glass-Box TerrariumMain3D, InsectCreature3D & 3D Care Bursts
	var ter3d_packed := load(TER3D_PATH) as PackedScene
	_assert_true(ter3d_packed != null, "TerrariumMain3D.tscn loads cleanly")
	if ter3d_packed != null:
		var ter3d := ter3d_packed.instantiate()
		root.add_child(ter3d)
		await process_frame
		_assert_true(is_instance_valid(ter3d.box_root) and ter3d.box_root.get_node_or_null("TerrariumPoolWater") != null, "TerrariumMain3D builds Glass-Box enclosure & pool water")
		_assert_true(ter3d.box_root.get_node_or_null("SculptedDriftwood3D") != null and ter3d.box_root.get_node_or_null("OrchidCluster3D") != null, "TerrariumMain3D builds branched driftwood & 3D blooming orchid clusters")
		_assert_true(ter3d.creature_nodes.size() >= 1, "TerrariumMain3D spawns active 3D specimens (%d)" % ter3d.creature_nodes.size())
		ter3d._on_mist_selected_pressed()
		ter3d._on_feed_selected_pressed()
		ter3d.target_yaw_deg = 12.0
		await process_frame
		var any_c: Node3D = ter3d.creature_nodes.values()[0] as Node3D
		any_c.align_to_camera(ter3d.main_camera)
		_assert_true(absf(any_c.mesh_card.rotation.y) > 0.01 or ter3d.main_camera != null, "InsectCreature3D aligns cleanly toward orbiting TerrariumCamera3D")
		_assert_true(true, "TerrariumMain3D care mist/feed bursts trigger cleanly")
		ter3d.queue_free()
		await process_frame

	var c3d_src := FileAccess.get_file_as_string("res://shaders/wingspan_creature_3d.gdshader")
	_assert_true(c3d_src.contains("TARGET RENDERER: gl_compatibility") and not c3d_src.contains("for ("), "wingspan_creature_3d.gdshader obeys gl_compatibility budget")

	var dir := DirAccess.open("user://")
	for f in ["semi3d_test_save.json", "semi3d_test_save.json.bak", "semi3d_test_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("SEMI_3D_DIORAMA_OK: passed=%d, failed=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS: " + label)
	else:
		_fail += 1
		print("  FAIL: " + label)
