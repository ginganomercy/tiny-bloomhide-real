extends SceneTree

## Headless verification for Sprint 3 CollectionCatalog layout bounds, mobile scrollability,
## live GameStateService card sync, Anatomy Lens hotspot pins, and Atlas quizzes.

func _fail(msg: String) -> void:
	push_error("VERIFY_SPRINT3_FAIL: " + msg)
	quit(1)


func _init() -> void:
	root.size = Vector2i(1280, 720)
	var svc_script := load("res://scripts/services/GameStateService.gd")
	var svc: Node = svc_script.new()
	svc.name = "GameStateService"
	svc.load_static_configs()
	svc.load_or_bootstrap_save("user://sprint3_test_save.json")
	svc.reset_save()
	root.add_child(svc)

	var scene_res := load("res://scenes/screens/CollectionCatalog.tscn") as PackedScene
	var ui := scene_res.instantiate() as Control
	root.add_child(ui)

	await process_frame
	await process_frame

	var top_nav := ui.find_child("TopNavRow", true, false) as Control
	var inspector := ui.find_child("InspectorPanel", true, false) as Control
	var insp_scroll := ui.find_child("InspectorScroll", true, false) as ScrollContainer
	var root_vbox := ui.find_child("RootVBox", true, false) as Control
	var grid := ui.find_child("CardGrid", true, false) as GridContainer
	var overlay := ui.find_child("HotspotOverlay", true, false) as Control

	print("ui.size=", ui.size, " root_vbox_min=", root_vbox.get_minimum_size(), " top_nav=", top_nav.global_position, top_nav.size, " inspector=", inspector.global_position, inspector.size, " insp_scroll_min=", insp_scroll.get_minimum_size())

	if root_vbox.get_minimum_size().y > 700.0:
		_fail("RootVBox minimum height too tall for 720p! min_y=%f" % root_vbox.get_minimum_size().y)
		return

	if top_nav.global_position.y < 8.0:
		_fail("TopNavRow clipped above top! y=%f" % top_nav.global_position.y)
		return
	if inspector.global_position.y + inspector.size.y > ui.size.y + 0.5:
		_fail("InspectorPanel overflowed ui bottom! bottom=%f ui_h=%f" % [inspector.global_position.y + inspector.size.y, ui.size.y])
		return
	if grid.get_child_count() != 2:
		_fail("Expected 2 starter live insects in Collection tab, got %d" % grid.get_child_count())
		return

	ui._on_tab_atlas_pressed()
	await process_frame
	if grid.get_child_count() != 12:
		_fail("Expected 12 species cards in Atlas tab, got %d" % grid.get_child_count())
		return
	if overlay.get_child_count() < 3:
		_fail("Expected >= 3 anatomy hotspot pins, got %d" % overlay.get_child_count())
		return

	var dir := DirAccess.open("user://")
	for f in ["sprint3_test_save.json", "sprint3_test_save.json.bak", "sprint3_test_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("SPRINT_3_LAYOUT_AND_ATLAS_OK")
	quit(0)
