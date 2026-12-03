extends SceneTree

## CI/CD Pipeline & GitHub Distribution Verification
## Checks:
##   1. .github/workflows/ci.yml & composite actions exist
##   2. .github/workflows/release.yml splits Android APK/AAB jobs using setup-android@v4
##   3. project.godot enables ETC2/ASTC & export_presets.cfg defines Android APK and Gradle AAB presets
##   4. docs/operations/github-actions-cicd-guide.md exists with installation walkthrough

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	await process_frame

	print("=== pipeline/test_cicd_pipeline.gd ===")

	_check_workflow_files()
	_check_export_presets()
	_check_docs()

	print("")
	print("TOTAL: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _get_workspace_path(rel_path: String) -> String:
	var res_rel := "res://../" + rel_path
	return ProjectSettings.globalize_path(res_rel)


func _check_workflow_files() -> void:
	var ci_path := _get_workspace_path(".github/workflows/ci.yml")
	var release_path := _get_workspace_path(".github/workflows/release.yml")
	var setup_godot := _get_workspace_path(".github/actions/setup-godot/action.yml")
	var setup_python := _get_workspace_path(".github/actions/setup-python-assets/action.yml")
	var setup_android := _get_workspace_path(".github/actions/setup-android-export/action.yml")
	var configure_py := _get_workspace_path("scripts/ci/configure_android_export.py")

	_assert_true(FileAccess.file_exists(ci_path), ".github/workflows/ci.yml exists")
	_assert_true(FileAccess.file_exists(release_path), ".github/workflows/release.yml exists")
	_assert_true(FileAccess.file_exists(setup_godot), "setup-godot composite action exists")
	_assert_true(FileAccess.file_exists(setup_python), "setup-python-assets composite action exists")
	_assert_true(FileAccess.file_exists(setup_android), "setup-android-export composite action exists")
	_assert_true(FileAccess.file_exists(configure_py), "configure_android_export.py exists")

	if FileAccess.file_exists(release_path):
		var content := FileAccess.get_file_as_string(release_path)
		_assert_true(content.contains("build-android-apk"), "release.yml splits build-android-apk job")
		_assert_true(content.contains("build-android-aab"), "release.yml splits build-android-aab job")
		_assert_true(content.contains("setup-android@v4"), "release.yml uses setup-android@v4")
		_assert_true(not content.contains("setup-android@v3"), "release.yml avoids setup-android@v3")
		_assert_true(content.contains("TheAmberTerrarium.apk"), "release.yml exports APK")
		_assert_true(content.contains("TheAmberTerrarium.aab"), "release.yml exports AAB")
		_assert_true(content.contains("TheAmberTerrarium-Windows-x86_64.zip"), "release.yml packages Windows zip")


func _check_export_presets() -> void:
	var project_path := "res://project.godot"
	var presets_path := "res://export_presets.cfg"
	_assert_true(FileAccess.file_exists(project_path), "project.godot exists")
	_assert_true(FileAccess.file_exists(presets_path), "export_presets.cfg exists")

	if FileAccess.file_exists(project_path):
		var project_cfg := FileAccess.get_file_as_string(project_path)
		_assert_true(
			project_cfg.contains("textures/vram_compression/import_etc2_astc=true"),
			"project.godot enables ETC2/ASTC texture compression",
		)

	if FileAccess.file_exists(presets_path):
		var content := FileAccess.get_file_as_string(presets_path)
		_assert_true(content.contains('name="Android APK"'), "export_presets.cfg has 'Android APK' preset")
		_assert_true(content.contains("TheAmberTerrarium.apk"), "export_presets.cfg outputs TheAmberTerrarium.apk")
		_assert_true(content.contains("gradle_build/use_gradle_build=true"), "export_presets.cfg enables Gradle for AAB")


func _check_docs() -> void:
	var guide_path := _get_workspace_path("docs/operations/github-actions-cicd-guide.md")
	_assert_true(FileAccess.file_exists(guide_path), "docs/operations/github-actions-cicd-guide.md exists")

	if FileAccess.file_exists(guide_path):
		var content := FileAccess.get_file_as_string(guide_path)
		_assert_true(content.contains("Install Unknown Apps"), "guide instructs Android APK installation")
		_assert_true(content.contains("TheAmberTerrarium-Windows-x86_64.zip"), "guide instructs Windows execution")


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
