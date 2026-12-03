extends SceneTree

## Headless verification suite for Sprint 11 5th Biome AMBER_CANOPY,
## 12-species expanded roster, & real-time Overworld Ecosystem Restoration Visuals.

func _fail(msg: String) -> void:
	push_error("VERIFY_SPRINT11_FAIL: " + msg)
	quit(1)


func _init() -> void:
	root.size = Vector2i(1280, 720)
	var svc_script := load("res://scripts/services/GameStateService.gd")
	var svc: Node = svc_script.new()
	svc.name = "GameStateService"
	svc.load_static_configs()
	svc.load_or_bootstrap_save("user://sprint11_test_save.json")
	svc.reset_save()
	root.add_child(svc)

	# 1. Verify all 12 species registered including AMBER_CANOPY inhabitants
	if svc.get_all_species().size() != 12:
		_fail("Expected 12 species in species_catalog.json, got %d" % svc.get_all_species().size())
		return
	for sp_id in ["MDW_03", "MSH_02", "ORC_02", "MRS_02", "AMB_01", "AMB_02"]:
		if svc.get_species_def(sp_id).is_empty():
			_fail("Missing expanded species %s in GameStateService" % sp_id)
			return

	# 2. Verify AMBER_CANOPY expedition encounter succeeds & drops AMB_01 or AMB_02
	var enc: Dictionary = svc.preview_expedition_encounter("AMBER_CANOPY", "CAMOUFLAGE", "NIGHT")
	if not bool(enc.get("ok", false)) or not str(enc.get("speciesId", "")) in ["AMB_01", "AMB_02"]:
		_fail("AMBER_CANOPY encounter failed or returned wrong species: " + str(enc))
		return

	# 3. Verify Overworld restoration visuals flip dynamically when BiomeVitality crosses 80%
	var ow := (load("res://scenes/screens/OverworldWorld.tscn") as PackedScene).instantiate()
	root.add_child(ow)
	await process_frame
	await process_frame

	var rnodes: Dictionary = ow.get("restoration_nodes")
	if not rnodes.has("AMBER_CANOPY"):
		_fail("Missing restoration visual container for AMBER_CANOPY")
		return

	# Initially AMBER_CANOPY vitality is 15 (DEPLETED): depletedTint visible, particles off
	var amb_fx: Dictionary = rnodes["AMBER_CANOPY"]
	if not (amb_fx["depletedTint"] as ColorRect).visible or (amb_fx["particles"] as CPUParticles2D).visible:
		_fail("Expected depleted visual active and restored particles hidden at vitality=15")
		return

	# Restore AMBER_CANOPY vitality to 85% (FLOURISHING >= 80%) and trigger state_changed
	svc.state["biomeVitality"]["AMBER_CANOPY"] = 85
	svc.state_changed.emit()
	await process_frame

	if (amb_fx["depletedTint"] as ColorRect).visible or not (amb_fx["particles"] as CPUParticles2D).visible or not (amb_fx["indicator"] as Sprite2D).visible:
		_fail("Living restoration visuals did not activate on Overworld when AMBER_CANOPY reached 85%")
		return

	var dir := DirAccess.open("user://")
	for f in ["sprint11_test_save.json", "sprint11_test_save.json.bak", "sprint11_test_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("SPRINT_11_AMBER_CANOPY_AND_12_SPECIES_OK")
	quit(0)
