extends SceneTree

## CI/CD Pipeline & GitHub Distribution Verification
## Checks:
##   1. .github/workflows/ci.yml exists
##   2. .github/workflows/release.yml exists and targets Android APK + Windows Zip
##   3. export_presets.cfg defines "Android APK" preset
##   4. docs/operations/github-actions-cicd-guide.md exists with installation walkthrough

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	await process_frame

	print("=== verify_cicd_pipeline.gd ===")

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

	_assert_true(FileAccess.file_exists(ci_path), ".github/workflows/ci.yml exists")
	_assert_true(FileAccess.file_exists(release_path), ".github/workflows/release.yml exists")

	if FileAccess.file_exists(release_path):
		var content := FileAccess.get_file_as_string(release_path)
		_assert_true(content.contains("TheAmberTerrarium.apk"), "release.yml exports APK")
		_assert_true(content.contains("TheAmberTerrarium.aab"), "release.yml exports AAB")
		_assert_true(content.contains("TheAmberTerrarium-Windows-x86_64.zip"), "release.yml packages Windows zip")


func _check_export_presets() -> void:
	var presets_path := "res://export_presets.cfg"
	_assert_true(FileAccess.file_exists(presets_path), "export_presets.cfg exists")

	if FileAccess.file_exists(presets_path):
		var content := FileAccess.get_file_as_string(presets_path)
		_assert_true(content.contains('name="Android APK"'), "export_presets.cfg has 'Android APK' preset")
		_assert_true(content.contains("TheAmberTerrarium.apk"), "export_presets.cfg outputs TheAmberTerrarium.apk")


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
