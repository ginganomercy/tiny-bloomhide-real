extends SceneTree

## Integration verification suite for Living Cinematic Title Screen (Sprints 85-90).

const TITLE_DIORAMA_PATH := "res://scenes/diorama/TitleDiorama3D.tscn"
const CinematicStage = preload("res://scripts/scenes/title/TitleCinematicStage.gd")

var _pass: int = 0
var _fail: int = 0


func _init() -> void:
	await process_frame
	print("=== integration/test_title_cinematic.gd ===")

	var diorama_packed := load(TITLE_DIORAMA_PATH) as PackedScene
	_assert_true(diorama_packed != null, "TitleDiorama3D.tscn loads cleanly")
	if diorama_packed != null:
		var d3d := diorama_packed.instantiate()
		root.add_child(d3d)
		await process_frame
		_assert_true(is_instance_valid(d3d.arch_root.get_node_or_null("ConservatoryGlasshouse3D")), "TitleDiorama3D mounts ConservatoryGlasshouse3D")
		_assert_true(is_instance_valid(d3d.hero_perch) and d3d.hero_perch.get_child_count() >= 1, "TitleDiorama3D mounts foreground HeroOrchidPerch")
		_assert_true(is_instance_valid(d3d.cine_cam), "TitleDiorama3D mounts TitleCineCamera3D")
		var next_p: String = d3d.cycle_ambiance()
		_assert_true(next_p == "NIGHT" and d3d.current_ambiance == "NIGHT", "TitleDiorama3D cycles ambiance cleanly (DUSK -> NIGHT)")
		d3d.queue_free()
		await process_frame

	# Sprint 86: Shader gl_compatibility contract & SubViewport mount
	var sh_src := FileAccess.get_file_as_string("res://shaders/title_cinematic_atmosphere.gdshader")
	_assert_true(sh_src.contains("TARGET RENDERER: gl_compatibility") and not sh_src.contains("for ("), "title_cinematic_atmosphere.gdshader obeys gl_compatibility budget")
	var host := Control.new()
	root.add_child(host)
	var refs := CinematicStage.mount_stage(host)
	await process_frame
	_assert_true(is_instance_valid(refs.get("subviewport")) and is_instance_valid(refs.get("atmo_rect")), "TitleCinematicStage mounts SubViewport & AtmosphereOverlay")
	_assert_true((refs["viewport_container"] as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, "CinematicViewportContainer ignores pointer clicks")
	host.queue_free()
	await process_frame

	# Sprint 87-88: Full TitleScreen integration (FrostedMenuCard, BackdropHost, Ambiance toggle, Parallax)
	var title_packed := load("res://scenes/screens/TitleScreen.tscn") as PackedScene
	_assert_true(title_packed != null, "TitleScreen.tscn loads cleanly for cinematic verification")
	if title_packed != null:
		var screen := title_packed.instantiate() as Control
		root.add_child(screen)
		await process_frame
		var backdrop := screen.get_node_or_null("%CinematicBackdropHost") as Control
		_assert_true(is_instance_valid(backdrop), "TitleScreen exposes %CinematicBackdropHost")
		var svp := backdrop.get_node_or_null("CinematicViewportContainer/CinematicSubViewport") as SubViewport if is_instance_valid(backdrop) else null
		_assert_true(is_instance_valid(svp) and svp.own_world_3d, "TitleScreen mounts isolated 3D SubViewport")
		_assert_true(is_instance_valid(backdrop.get_node_or_null("AtmosphereOverlay")) if is_instance_valid(backdrop) else false, "TitleScreen mounts AtmosphereOverlay shader layer")
		_assert_true(is_instance_valid(screen.get_node_or_null("%FrostedMenuCard")), "TitleScreen mounts %FrostedMenuCard container")
		var pill := screen.get_node_or_null("%AmbiancePillBtn") as Button
		_assert_true(is_instance_valid(pill) and pill.custom_minimum_size.y >= 44.0, "TitleScreen exposes accessible %AmbiancePillBtn (>= 44px)")
		if is_instance_valid(pill) and screen.has_method("_on_ambiance_pill_pressed"):
			screen._on_ambiance_pill_pressed()
			_assert_true(pill.text == "🌙 Malam Lentera", "Ambiance pill cycles DUSK -> NIGHT")
			screen._on_ambiance_pill_pressed()
			_assert_true(pill.text == "☀ Pagi Cerah", "Ambiance pill cycles NIGHT -> DAY")
			screen._on_ambiance_pill_pressed()
			_assert_true(pill.text == "🌇 Senja Emas", "Ambiance pill cycles DAY -> DUSK")
		var motion := InputEventMouseMotion.new()
		motion.position = Vector2(960.0, 180.0)
		var logo_stage := screen.get_node_or_null("MainContainer/HBox/BrandSection/LogoStage") as Control
		CinematicStage.apply_parallax_input(screen._cinematic_refs, motion, logo_stage, Vector2(1280.0, 720.0))
		var mantis_ctrl := logo_stage.get_node_or_null("MantisLogo") as Control if is_instance_valid(logo_stage) else null
		_assert_true(is_instance_valid(mantis_ctrl) and mantis_ctrl.position.length() > 0.1, "Pointer parallax shifts foreground MantisLogo plane")
		screen.queue_free()
		await process_frame

	print("TITLE_CINEMATIC_OK: passed=%d, failed=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS: " + label)
	else:
		_fail += 1
		print("  FAIL: " + label)
