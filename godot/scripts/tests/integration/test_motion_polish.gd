extends SceneTree

## Sprint 22 Verification — Motion Smoothness, Sub-Pixel UI, Emblem Separation & Physics Interpolation

var _pass: int = 0
var _fail: int = 0


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("  PASS: " + msg)
	else:
		_fail += 1
		printerr("  FAIL: " + msg)


func _initialize() -> void:
	await process_frame

	print("=== integration/test_motion_polish.gd ===")

	# 1. Verify project.godot rendering & physics interpolation settings
	var cfg := ConfigFile.new()
	var err := cfg.load("res://project.godot")
	_assert_true(err == OK, "project.godot loads cleanly")
	if err == OK:
		_assert_true(not bool(cfg.get_value("rendering", "2d/snap/snap_2d_transforms_to_pixel", true)), "snap_2d_transforms_to_pixel is disabled for smooth UI/camera")
		_assert_true(not bool(cfg.get_value("rendering", "2d/snap/snap_2d_vertices_to_pixel", true)), "snap_2d_vertices_to_pixel is disabled for smooth shader/vector curves")
		_assert_true(bool(cfg.get_value("physics", "common/physics_interpolation", false)), "2D physics_interpolation is enabled")

	# 2. Verify branding mipmaps enabled
	for imp_path in [
		"res://assets/branding/tiny_bloomhide_full_vertical.png.import",
		"res://assets/branding/tiny_bloomhide_emblem_clean.png.import",
		"res://assets/branding/tiny_bloomhide_wordmark.png.import"
	]:
		var imp := ConfigFile.new()
		if imp.load(imp_path) == OK:
			_assert_true(bool(imp.get_value("params", "mipmaps/generate", false)), "Mipmaps enabled on " + imp_path)
		else:
			_assert_true(false, "Import file present: " + imp_path)

	# 3. Verify TitleScreen separated emblem & static wordmark + choreography tween
	var ts_res := load("res://scenes/screens/TitleScreen.tscn") as PackedScene
	var ts := ts_res.instantiate() as Control
	root.add_child(ts)
	await process_frame

	var mantis_logo := ts.get_node_or_null("%MantisLogo") as TextureRect
	var wordmark_logo := ts.get_node_or_null("%WordmarkLogo") as TextureRect
	_assert_true(mantis_logo != null and mantis_logo.texture != null, "TitleScreen MantisLogo emblem assigned")
	_assert_true(wordmark_logo != null and wordmark_logo.texture != null, "TitleScreen static WordmarkLogo assigned")
	_assert_true(ts._breathing_tween != null and ts._breathing_tween.is_valid(), "TitleScreen choreographed breathing tween active")
	ts.queue_free()
	await process_frame

	# 4. Verify PlayerOverworld2D smooth acceleration constants & physics camera callback
	var player := PlayerOverworld2D.new()
	root.add_child(player)
	await process_frame
	_assert_true(player.MOVE_ACCEL_PX_PER_SEC2 > 0.0 and player.MOVE_DECEL_PX_PER_SEC2 > 0.0, "PlayerOverworld2D uses named acceleration & deceleration constants")
	_assert_true(is_instance_valid(player.cam_node) and player.cam_node.process_callback == Camera2D.CAMERA2D_PROCESS_PHYSICS, "OverworldCamera uses CAMERA2D_PROCESS_PHYSICS for interpolation sync")
	player.queue_free()
	await process_frame

	# 5. Verify MobileSafeAreaService kills competing scale tweens on rapid tap
	var safe := root.get_node_or_null("MobileSafeAreaService")
	if safe:
		var test_btn := Button.new()
		test_btn.size = Vector2(120, 48)
		root.add_child(test_btn)
		safe._on_btn_down(test_btn)
		var tw1: Variant = test_btn.get_meta("_scale_tween", null)
		safe._on_btn_up(test_btn)
		var tw2: Variant = test_btn.get_meta("_scale_tween", null)
		_assert_true(tw1 != tw2 and tw2 is Tween, "MobileSafeAreaService replaces previous button tween cleanly")
		test_btn.queue_free()
	else:
		_assert_true(false, "MobileSafeAreaService autoload present")

	print("TOTAL: %d passed, %d failed" % [_pass, _fail])
	print("SPRINT_22_MOTION_POLISH_OK" if _fail == 0 else "SPRINT_22_MOTION_POLISH_FAIL")
	quit(1 if _fail > 0 else 0)
