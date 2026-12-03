extends SceneTree

## Headless verification suite for Sprint 6 Clean Terrarium UI & Encyclopedia Deep-Link.

func _fail(msg: String) -> void:
	push_error("VERIFY_SPRINT6_FAIL: " + msg)
	quit(1)


func _init() -> void:
	root.size = Vector2i(1280, 720)
	var svc_script := load("res://scripts/services/GameStateService.gd")
	var svc: Node = svc_script.new()
	svc.name = "GameStateService"
	svc.load_static_configs()
	svc.load_or_bootstrap_save("user://sprint6_test_save.json")
	svc.reset_save()
	root.add_child(svc)

	# 1. Verify TerrariumMain HUD is compact (< 78px dock) and free of long biology paragraphs
	var ter_res := load("res://scenes/screens/TerrariumMain.tscn") as PackedScene
	var ter_ui := ter_res.instantiate()
	root.add_child(ter_ui)
	await process_frame
	await process_frame

	var dock := ter_ui.find_child("BottomDock", true, false) as Control
	var climate_lbl := ter_ui.find_child("ClimateReasonLabel", true, false) as Label
	if dock == null or dock.size.y > 78.0:
		_fail("Terrarium BottomDock too tall! size.y=%f" % (dock.size.y if dock else -1.0))
		return
	if climate_lbl == null or climate_lbl.text.length() > 64:
		_fail("Terrarium ClimateReasonLabel should stay concise <= 64 chars, got %d" % (climate_lbl.text.length() if climate_lbl else -1))
		return

	# 2. Verify deep-link from GameStateService opens CollectionCatalog directly in ATLAS tab with target species
	svc.request_atlas_species("ORC_01")
	ter_ui.queue_free()
	await process_frame

	var cat_res := load("res://scenes/screens/CollectionCatalog.tscn") as PackedScene
	var cat_ui := cat_res.instantiate() as Control
	root.add_child(cat_ui)
	await process_frame
	await process_frame

	if str(cat_ui.get("active_tab")) != "ATLAS" or str(cat_ui.get("selected_key")) != "ORC_01":
		_fail("CollectionCatalog did not honor pending_atlas_species_id deep-link for ORC_01")
		return

	var habitat_lbl := cat_ui.find_child("HabitatGuideLabel", true, false) as Label
	if habitat_lbl == null or habitat_lbl.text.find("ORCHID_MIST_RIDGE") == -1:
		_fail("Atlas HabitatGuideLabel missing enriched biome & care details")
		return

	var dir := DirAccess.open("user://")
	for f in ["sprint6_test_save.json", "sprint6_test_save.json.bak", "sprint6_test_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("SPRINT_6_CLEAN_UI_AND_ENCYCLOPEDIA_OK")
	quit(0)
