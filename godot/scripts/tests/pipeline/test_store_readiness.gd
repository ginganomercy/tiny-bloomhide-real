extends SceneTree

## Sprint 18 Verification — App Store Release Packaging (Android AAB & Windows Desktop)
## Checks:
##   1. High-res app icons exist (1024x1024, 512x512, 192x192) in res://assets/icons/
##   2. ProjectSettings configuration: config/icon, boot splash image, gl_compatibility renderer
##   3. export_presets.cfg: Windows Desktop (embed_pck=true) & Android AAB (Min SDK 26, Target SDK 34)
##   4. Operations documentation: android-keystore-guide.md & release-checklist.md

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	await process_frame

	print("=== pipeline/test_store_readiness.gd ===")

	_check_icon_assets()
	_check_project_settings()
	_check_export_presets()
	_check_store_operations_docs()

	print("")
	print("TOTAL: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _get_workspace_path(rel_path: String) -> String:
	var res_rel := "res://../" + rel_path
	return ProjectSettings.globalize_path(res_rel)


func _check_icon_assets() -> void:
	var icon_1024 := "res://assets/icons/app_icon_1024.png"
	var icon_512 := "res://assets/icons/app_icon_512.png"
	var icon_192 := "res://assets/icons/app_icon_192.png"

	_assert_true(FileAccess.file_exists(icon_1024), "app_icon_1024.png exists in res://assets/icons/")
	_assert_true(FileAccess.file_exists(icon_512), "app_icon_512.png exists in res://assets/icons/")
	_assert_true(FileAccess.file_exists(icon_192), "app_icon_192.png exists in res://assets/icons/")

	# Validate image dimensions
	var img_1024 := Image.load_from_file(ProjectSettings.globalize_path(icon_1024))
	if img_1024:
		_assert_true(img_1024.get_width() == 1024 and img_1024.get_height() == 1024, "app_icon_1024.png is exactly 1024x1024")
	else:
		_fail_test("Could not load app_icon_1024.png as Image")

	var img_512 := Image.load_from_file(ProjectSettings.globalize_path(icon_512))
	if img_512:
		_assert_true(img_512.get_width() == 512 and img_512.get_height() == 512, "app_icon_512.png is exactly 512x512")
	else:
		_fail_test("Could not load app_icon_512.png as Image")


func _check_project_settings() -> void:
	var icon_setting: String = ProjectSettings.get_setting("application/config/icon", "")
	_assert_true(icon_setting.contains("app_icon_1024.png"), "application/config/icon configured to app_icon_1024.png")

	var splash_setting: String = ProjectSettings.get_setting("application/boot_splash/image", "")
	_assert_true(splash_setting.contains("app_icon_512.png"), "application/boot_splash/image configured to app_icon_512.png")

	var renderer: String = ProjectSettings.get_setting("rendering/renderer/rendering_method", "")
	_assert_true(renderer == "gl_compatibility", "rendering_method is locked to gl_compatibility")

	var mobile_renderer: String = ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile", "")
	_assert_true(mobile_renderer == "gl_compatibility", "rendering_method.mobile is locked to gl_compatibility")


func _check_export_presets() -> void:
	var presets_path := "res://export_presets.cfg"
	_assert_true(FileAccess.file_exists(presets_path), "res://export_presets.cfg exists")

	if FileAccess.file_exists(presets_path):
		var content := FileAccess.get_file_as_string(presets_path)
		_assert_true(content.contains('name="Windows Desktop"'), "export_presets.cfg has Windows Desktop preset")
		_assert_true(content.contains("binary_format/embed_pck=true"), "Windows preset embeds PCK (standalone binary)")
		_assert_true(content.contains('name="Android"'), "export_presets.cfg has Android preset")
		_assert_true(content.contains('gradle_build/min_sdk="26"'), "Android preset min SDK is 26")
		_assert_true(content.contains('gradle_build/target_sdk="36"'), "Android preset target SDK is 36")
		_assert_true(content.contains("architectures/arm64-v8a=true"), "Android preset targets arm64-v8a")
		_assert_true(content.contains("architectures/armeabi-v7a=true"), "Android preset targets armeabi-v7a")
		_assert_true(content.contains("package/app_bundle=true"), "Android preset configured for App Bundle (AAB)")


func _check_store_operations_docs() -> void:
	var keystore_guide := _get_workspace_path("docs/operations/android-keystore-guide.md")
	_assert_true(FileAccess.file_exists(keystore_guide), "android-keystore-guide.md exists in docs/operations/")

	if FileAccess.file_exists(keystore_guide):
		var content := FileAccess.get_file_as_string(keystore_guide)
		_assert_true(content.contains("keytool"), "keystore guide instructs keytool usage")
		_assert_true(content.contains("amber_release_key"), "keystore guide specifies release key alias")

	var checklist := _get_workspace_path("docs/operations/release-checklist.md")
	_assert_true(FileAccess.file_exists(checklist), "release-checklist.md exists in docs/operations/")

	if FileAccess.file_exists(checklist):
		var content := FileAccess.get_file_as_string(checklist)
		_assert_true(content.contains("pipeline/test_store_readiness.gd"), "release checklist references verify_sprint18")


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
