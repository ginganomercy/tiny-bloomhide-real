extends SceneTree

## Unit suite for Sprints 65-70: Citampi Graphics, Living Atmosphere & Tactile UI Overhaul.

const SHADER_WATER_PATH := "res://shaders/overworld_water_sunbeam.gdshader"
const TILESET_PATH := "res://assets/pixel/overworld_tileset.png"
const TERRARIUM_SCENE_PATH := "res://scenes/screens/TerrariumMain.tscn"
const BotanicalTheme = preload("res://scripts/ui/BotanicalTheme.gd")
const UiNavStyleHelper = preload("res://scripts/ui/UiNavStyleHelper.gd")
const PortraitChoreographer = preload("res://scripts/ui/PortraitChoreographer.gd")

var _pass: int = 0
var _fail: int = 0


func _init() -> void:
	await process_frame
	print("=== unit/test_citampi_graphics_polish.gd ===")

	# 1. Overworld water shader meets mobile gl_compatibility + zero dynamic for() budget
	var has_shader: bool = FileAccess.file_exists(SHADER_WATER_PATH)
	_assert_true(has_shader, "overworld_water_sunbeam.gdshader exists")
	if has_shader:
		var src: String = FileAccess.get_file_as_string(SHADER_WATER_PATH)
		_assert_true(src.contains("TARGET RENDERER") and src.contains("gl_compatibility"), "Water shader specifies gl_compatibility")
		_assert_true(not src.contains("for ("), "Water shader contains zero dynamic for() loops")

	# 2. Native 32x32 tileset keeps 256x96 size and renders non-doubled 1:1 pixel detail
	var tileset_img := Image.load_from_file(ProjectSettings.globalize_path(TILESET_PATH))
	_assert_true(tileset_img != null and tileset_img.get_width() == 256 and tileset_img.get_height() == 96, "overworld_tileset.png maintains 256x96 dimensions")
	if tileset_img != null:
		var has_sub_2x_detail := false
		# Inspect Shop Wall tile (col 7, row 2 => x:224..255, y:64..95) for genuine 1x1 pixels
		for yy in range(64, 96, 2):
			for xx in range(224, 256, 2):
				if tileset_img.get_pixel(xx, yy) != tileset_img.get_pixel(xx + 1, yy + 1):
					has_sub_2x_detail = true
					break
			if has_sub_2x_detail:
				break
		_assert_true(has_sub_2x_detail, "Tileset tile uses native 32x32 pixel detail (not 16x16 2x blocky upscale)")

	# 3. BotanicalTheme & UiNavStyleHelper use cozy shadows & tactile bottom lip
	var card_sb := BotanicalTheme.make_card_style(false)
	_assert_true(card_sb.shadow_size >= 4 and card_sb.border_width_bottom >= 3, "BotanicalTheme cards include Citampi shadow and bevel lip")
	var btn := Button.new()
	UiNavStyleHelper.style_global_destination(btn)
	var btn_norm := btn.get_theme_stylebox("normal") as StyleBoxFlat
	var btn_press := btn.get_theme_stylebox("pressed") as StyleBoxFlat
	_assert_true(btn_norm != null and btn_press != null and btn_norm.border_width_bottom > btn_press.border_width_bottom, "UiNavStyleHelper tactile 3D bottom lip depresses on press")
	btn.free()

	# 4. TerrariumMain switches heavy GPUParticles2D to budgeted CPUParticles2D <= 16 & wires depth layers
	if FileAccess.file_exists(TERRARIUM_SCENE_PATH):
		var tscn_src: String = FileAccess.get_file_as_string(TERRARIUM_SCENE_PATH)
		_assert_true(not tscn_src.contains("GPUParticles2D"), "TerrariumMain eliminates heavy GPUParticles2D")
		_assert_true(tscn_src.contains("CPUParticles2D"), "TerrariumMain uses lightweight CPUParticles2D")

	# 5. CircadianLighting2D smooth Tween phase transition + PortraitChoreographer typewriter reveal
	var circ := CircadianLighting2D.new()
	root.add_child(circ)
	await process_frame
	circ.set_time_of_day("DUSK")
	_assert_true(circ.current_phase == "DUSK" and circ.get_phase_display_label() == "Senja", "CircadianLighting2D transitions cleanly to DUSK")
	circ.queue_free()

	var lbl := Label.new()
	root.add_child(lbl)
	PortraitChoreographer.start_typewriter_reveal(lbl, lbl, "Selamat datang di Lembah Kabut!")
	var snapped: bool = PortraitChoreographer.finish_typewriter_if_active(lbl)
	_assert_true(snapped and is_equal_approx(lbl.visible_ratio, 1.0), "PortraitChoreographer typewriter snaps visible_ratio to 1.0 cleanly")
	lbl.queue_free()
	await process_frame

	print("")
	print("TOTAL: %d passed, %d failed" % [_pass, _fail])
	if _fail > 0:
		quit(1)
	else:
		print("CITAMPI_GRAPHICS_POLISH_OK")
		quit(0)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS: " + label)
	else:
		_fail += 1
		print("  FAIL: " + label)
