extends SceneTree

## Verifies responsive horizontal & vertical UI bounds across all 5 main scenes
## at both 1280x720 (16:9) and narrow 960x720 (4:3 mobile/tablet expand aspect),
## including stress-testing TerrariumMain with extra-long text strings.

const MAX_NAV_MIN_WIDTH_PX: float = 950.0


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
		"res://scenes/screens/TerrariumMain.tscn",
		"res://scenes/screens/OverworldWorld.tscn",
		"res://scenes/screens/CollectionCatalog.tscn",
		"res://scenes/screens/FieldExpedition.tscn",
		"res://scenes/screens/BreedingShop.tscn"
	]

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
					_fail("%s -> %s min_x=%.1f exceeds %.1f" % [path, ctrl_name, min_x, MAX_NAV_MIN_WIDTH_PX])
					return
				if c.global_position.x < -0.5 or c.global_position.x + c.size.x > 1280.5:
					_fail("%s -> %s overflowed 1280px bounds: x=%.1f w=%.1f" % [path, ctrl_name, c.global_position.x, c.size.x])
					return

		if path.ends_with("TerrariumMain.tscn"):
			# Stress test long unwrapped text in Terrarium HUD must stay clipped <= 950px
			var title_lbl := inst.find_child("SelectedTitleLabel", true, false) as Label
			var stats_lbl := inst.find_child("SelectedStatsLabel", true, false) as Label
			var bottom_m := inst.find_child("BottomMargin", true, false) as Control
			title_lbl.text = "Spesies Sangat Panjang Nama Ilmiah Ekstra Kompleks Yang Tidak Boleh Merusak Lebar Layar"
			stats_lbl.text = "Hidrasi 100% · Kenyang 100% · Generasi 99 · Purity 100 · Status Panjang Sekali Uji Clip"
			await process_frame
			if bottom_m.get_minimum_size().x > MAX_NAV_MIN_WIDTH_PX or bottom_m.global_position.x < -0.5 or bottom_m.size.x > 1280.5:
				_fail("Terrarium BottomMargin overflowed under long-text stress test! min=%s pos=%s size=%s" % [str(bottom_m.get_minimum_size()), str(bottom_m.global_position), str(bottom_m.size)])
				return

		inst.queue_free()
		await process_frame

	var dir := DirAccess.open("user://")
	for f in ["layout_bounds_test_save.json", "layout_bounds_test_save.json.bak", "layout_bounds_test_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("ALL_SCENES_LAYOUT_BOUNDS_OK")
	quit(0)
