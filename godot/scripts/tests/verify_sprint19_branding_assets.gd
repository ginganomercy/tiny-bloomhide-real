extends SceneTree

## Sprint 19 Verification — Logo Vector Decomposition & App Icon Pipeline
## Checks:
##   1. Modular SVG assets exist in res://assets/branding/ (mark, vertical, banner)
##   2. Multi-resolution raster icons exist in res://assets/icons/ (1024, 512, 192, 64)
##   3. Image dimensions and valid formats
##   4. ProjectSettings boot splash & app icon configuration
##   5. build_logo_assets.py pipeline script existence

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	await process_frame

	print("=== verify_sprint19_branding_assets.gd ===")

	_check_svg_variants()
	_check_raster_icons()
	_check_project_settings()
	_check_pipeline_script()

	print("")
	print("TOTAL: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _get_workspace_path(rel_path: String) -> String:
	var res_rel := "res://../" + rel_path
	return ProjectSettings.globalize_path(res_rel)


func _check_svg_variants() -> void:
	var mark_svg := "res://assets/branding/tiny_bloomhide_mark.svg"
	var vertical_svg := "res://assets/branding/tiny_bloomhide_full_vertical.svg"
	var banner_svg := "res://assets/branding/tiny_bloomhide_banner_horizontal.svg"

	_assert_true(FileAccess.file_exists(mark_svg), "res://assets/branding/tiny_bloomhide_mark.svg exists")
	_assert_true(FileAccess.file_exists(vertical_svg), "res://assets/branding/tiny_bloomhide_full_vertical.svg exists")
	_assert_true(FileAccess.file_exists(banner_svg), "res://assets/branding/tiny_bloomhide_banner_horizontal.svg exists")

	# Check content of mark
	if FileAccess.file_exists(mark_svg):
		var content := FileAccess.get_file_as_string(mark_svg)
		_assert_true(content.contains("mark_petal"), "Mark SVG defines petal gradient and geometry")
		_assert_true(not content.contains("KECIL · MEKAR"), "Mark SVG omits small unreadable tagline")


func _check_raster_icons() -> void:
	var icon_1024 := "res://assets/icons/app_icon_1024.png"
	var icon_512 := "res://assets/icons/app_icon_512.png"
	var icon_192 := "res://assets/icons/app_icon_192.png"
	var icon_64 := "res://assets/icons/app_icon_64.png"
	var banner_png := "res://assets/branding/tiny_bloomhide_banner.png"

	_assert_true(FileAccess.file_exists(icon_1024), "app_icon_1024.png exists")
	_assert_true(FileAccess.file_exists(icon_512), "app_icon_512.png exists")
	_assert_true(FileAccess.file_exists(icon_192), "app_icon_192.png exists")
	_assert_true(FileAccess.file_exists(icon_64), "app_icon_64.png exists")
	_assert_true(FileAccess.file_exists(banner_png), "tiny_bloomhide_banner.png exists")

	# Validate dimensions
	var img_1024 := Image.load_from_file(ProjectSettings.globalize_path(icon_1024))
	if img_1024:
		_assert_true(img_1024.get_width() == 1024 and img_1024.get_height() == 1024, "app_icon_1024 is 1024x1024 px")
	else:
		_fail_test("Could not load app_icon_1024.png")

	var img_512 := Image.load_from_file(ProjectSettings.globalize_path(icon_512))
	if img_512:
		_assert_true(img_512.get_width() == 512 and img_512.get_height() == 512, "app_icon_512 is 512x512 px")
	else:
		_fail_test("Could not load app_icon_512.png")

	var img_192 := Image.load_from_file(ProjectSettings.globalize_path(icon_192))
	if img_192:
		_assert_true(img_192.get_width() == 192 and img_192.get_height() == 192, "app_icon_192 is 192x192 px")
	else:
		_fail_test("Could not load app_icon_192.png")

	var img_64 := Image.load_from_file(ProjectSettings.globalize_path(icon_64))
	if img_64:
		_assert_true(img_64.get_width() == 64 and img_64.get_height() == 64, "app_icon_64 is 64x64 px")
	else:
		_fail_test("Could not load app_icon_64.png")


func _check_project_settings() -> void:
	var icon_setting: String = ProjectSettings.get_setting("application/config/icon", "")
	_assert_true(icon_setting.contains("app_icon_1024.png"), "application/config/icon set to app_icon_1024.png")

	var splash_setting: String = ProjectSettings.get_setting("application/boot_splash/image", "")
	_assert_true(splash_setting.contains("app_icon_512.png"), "application/boot_splash/image set to app_icon_512.png")


func _check_pipeline_script() -> void:
	var script_path := _get_workspace_path("scripts/pipeline/build_logo_assets.py")
	_assert_true(FileAccess.file_exists(script_path), "scripts/pipeline/build_logo_assets.py exists")


func _assert_true(condition: bool, label: String) -> void:
	if condition:
		_pass_test(label)
	else:
		_fail_test(label)


func _pass_test(label: String) -> void:
	_pass += 1
	print("[PASS] " + label)


func _fail_test(label: String) -> void:
	_fail += 1
	print("[FAIL] " + label)
