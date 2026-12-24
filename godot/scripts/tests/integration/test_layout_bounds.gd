extends SceneTree

## Verifies responsive horizontal & vertical UI bounds across all main scenes
## at both 1280x720 (16:9) and modern Android 2400x1080 (20:9 + simulated notch insets),
## including stress-testing TerrariumMain with extra-long text strings.

const MAX_NAV_MIN_WIDTH_PX: float = 950.0
const VIEWPORT_TARGETS := [
	{"label": "1280x720 (16:9)", "size": Vector2i(1280, 720), "notch": false},
	{"label": "2400x1080 (20:9 + notch)", "size": Vector2i(2400, 1080), "notch": true},
]


func _fail(msg: String) -> void:
	push_error("VERIFY_LAYOUT_BOUNDS_FAIL: " + msg)
	quit(1)


func _init() -> void:
	var svc_script := load("res://scripts/services/GameStateService.gd")
	var svc: Node = svc_script.new()
	svc.name = "GameStateService"
	svc.load_static_configs()
	svc.load_or_bootstrap_save("user://layout_bounds_test_save.json")
	svc.reset_save()
	root.add_child(svc)

	var scenes := [
		"res://scenes/screens/TitleScreen.tscn",
		"res://scenes/screens/TerrariumMain.tscn",
		"res://scenes/screens/TerrariumMain3D.tscn",
		"res://scenes/screens/OverworldWorld.tscn",
		"res://scenes/screens/OverworldWorld3D.tscn",
		"res://scenes/screens/CollectionCatalog.tscn",
		"res://scenes/screens/FieldExpedition.tscn",
		"res://scenes/screens/BreedingShop.tscn"
	]

	var safe_service: Node = root.get_node_or_null("MobileSafeAreaService")

	for vp in VIEWPORT_TARGETS:
		var vp_size: Vector2i = vp["size"] as Vector2i
		root.size = vp_size
		if safe_service and safe_service.has_method("set_simulated_notch"):
			if bool(vp["notch"]):
				safe_service.set_simulated_notch(48, 20, 48, 22)
			else:
				safe_service.clear_simulated_notch()

		for path in scenes:
			var packed := load(path) as PackedScene
			var inst := packed.instantiate()
			root.add_child(inst)
			await process_frame
			await process_frame

			for ctrl_name in ["TopRow", "TopNavRow", "BottomMargin", "BottomDock"]:
				var c := inst.find_child(ctrl_name, true, false) as Control
				if c:
					var min_x: float = c.get_minimum_size().x
					if min_x > MAX_NAV_MIN_WIDTH_PX:
						_fail("%s @ %s -> %s min_x=%.1f exceeds %.1f" % [path, str(vp["label"]), ctrl_name, min_x, MAX_NAV_MIN_WIDTH_PX])
						return
					if c.global_position.x < -0.5 or c.global_position.x + c.size.x > float(vp_size.x) + 0.5:
						_fail("%s @ %s -> %s overflowed bounds: x=%.1f w=%.1f" % [path, str(vp["label"]), ctrl_name, c.global_position.x, c.size.x])
						return

			if path.ends_with("TerrariumMain.tscn") or path.ends_with("TerrariumMain3D.tscn"):
				# Stress test long unwrapped text in Terrarium HUD must stay clipped <= 950px
				var title_lbl := inst.find_child("SelectedTitleLabel", true, false) as Label
				var stats_lbl := inst.find_child("SelectedStatsLabel", true, false) as Label
				var bottom_m := inst.find_child("BottomMargin", true, false) as Control
				title_lbl.text = "Spesies Sangat Panjang Nama Ilmiah Ekstra Kompleks Yang Tidak Boleh Merusak Lebar Layar"
				stats_lbl.text = "Hidrasi 100% · Kenyang 100% · Generasi 99 · Purity 100 · Status Panjang Sekali Uji Clip"
				await process_frame
				if bottom_m.get_minimum_size().x > MAX_NAV_MIN_WIDTH_PX or bottom_m.global_position.x < -0.5 or bottom_m.size.x > float(vp_size.x) + 0.5:
					_fail("Terrarium BottomMargin overflowed @ %s! min=%s pos=%s size=%s" % [str(vp["label"]), str(bottom_m.get_minimum_size()), str(bottom_m.global_position), str(bottom_m.size)])
					return

			for margin_name in ["TopMargin", "BottomMargin", "Margin", "FooterContainer"]:
				var mc := inst.find_child(margin_name, true, false) as MarginContainer
				if mc:
					if mc.get_theme_constant("margin_left") < 24 or mc.get_theme_constant("margin_right") < 24:
						_fail("%s @ %s -> %s rounded-corner horizontal margin < 24px (left=%d, right=%d)" % [
							path, str(vp["label"]), margin_name, mc.get_theme_constant("margin_left"), mc.get_theme_constant("margin_right")
						])
						return

			inst.queue_free()
			await process_frame

	if safe_service and safe_service.has_method("clear_simulated_notch"):
		safe_service.clear_simulated_notch()

	var dir := DirAccess.open("user://")
	for f in ["layout_bounds_test_save.json", "layout_bounds_test_save.json.bak", "layout_bounds_test_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("ALL_SCENES_LAYOUT_BOUNDS_OK")
	quit(0)
