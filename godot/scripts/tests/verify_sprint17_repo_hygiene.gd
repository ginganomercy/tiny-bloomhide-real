extends SceneTree

## Sprint 17 Verification — Repository Hygiene, Folder Organization & Developer CLI
## Checks:
##   1. scripts/pipeline/ directory exists and contains sync_godot_assets.py and build_pixel_overworld_assets.py
##   2. scripts/tools/ directory exists and contains dev-server.mjs and cutouts scripts
##   3. Backward compatibility stubs exist in scripts/ root
##   4. docs/README.md exists and contains Sprint 1 to Sprint 17 history matrix
##   5. scripts/README.md exists and documents pipeline/ and tools/
##   6. package.json exists and defines sync:assets, build:pixel, test:godot, verify:all

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	await process_frame

	print("=== verify_sprint17_repo_hygiene.gd ===")

	_check_pipeline_directory()
	_check_tools_directory()
	_check_root_compatibility_stubs()
	_check_docs_matrix()
	_check_package_json()

	print("")
	print("TOTAL: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _get_workspace_path(rel_path: String) -> String:
	var res_rel := "res://../" + rel_path
	return ProjectSettings.globalize_path(res_rel)


func _check_pipeline_directory() -> void:
	var sync_script := _get_workspace_path("scripts/pipeline/sync_godot_assets.py")
	var pixel_script := _get_workspace_path("scripts/pipeline/build_pixel_overworld_assets.py")

	_assert_true(FileAccess.file_exists(sync_script), "scripts/pipeline/sync_godot_assets.py exists")
	_assert_true(FileAccess.file_exists(pixel_script), "scripts/pipeline/build_pixel_overworld_assets.py exists")


func _check_tools_directory() -> void:
	var dev_server := _get_workspace_path("scripts/tools/dev-server.mjs")
	var cutout_script := _get_workspace_path("scripts/tools/build_sprint11_species_cutouts.py")
	var clean_script := _get_workspace_path("scripts/tools/cutout_clean_species.py")
	var extract_script := _get_workspace_path("scripts/tools/extract_cutouts.py")

	_assert_true(FileAccess.file_exists(dev_server), "scripts/tools/dev-server.mjs exists")
	_assert_true(FileAccess.file_exists(cutout_script), "scripts/tools/build_sprint11_species_cutouts.py exists")
	_assert_true(FileAccess.file_exists(clean_script), "scripts/tools/cutout_clean_species.py exists")
	_assert_true(FileAccess.file_exists(extract_script), "scripts/tools/extract_cutouts.py exists")


func _check_root_compatibility_stubs() -> void:
	var root_sync := _get_workspace_path("scripts/sync_godot_assets.py")
	var root_pixel := _get_workspace_path("scripts/build_pixel_overworld_assets.py")
	var root_runner := _get_workspace_path("scripts/run_godot_tests.py")
	var root_readme := _get_workspace_path("scripts/README.md")

	_assert_true(FileAccess.file_exists(root_sync), "scripts/sync_godot_assets.py backward compatibility stub exists")
	_assert_true(FileAccess.file_exists(root_pixel), "scripts/build_pixel_overworld_assets.py backward compatibility stub exists")
	_assert_true(FileAccess.file_exists(root_runner), "scripts/run_godot_tests.py test runner exists")
	_assert_true(FileAccess.file_exists(root_readme), "scripts/README.md exists")

	if FileAccess.file_exists(root_readme):
		var content := FileAccess.get_file_as_string(root_readme)
		_assert_true(content.contains("pipeline/"), "scripts/README.md mentions pipeline/")
		_assert_true(content.contains("tools/"), "scripts/README.md mentions tools/")


func _check_docs_matrix() -> void:
	var docs_readme := _get_workspace_path("docs/README.md")
	_assert_true(FileAccess.file_exists(docs_readme), "docs/README.md exists")

	if FileAccess.file_exists(docs_readme):
		var content := FileAccess.get_file_as_string(docs_readme)
		var has_all_sprints := true
		for s in range(1, 18):
			if not content.contains("Sprint %d" % s):
				has_all_sprints = false
				_fail_test("docs/README.md missing Sprint %d" % s)
		if has_all_sprints:
			_pass_test("docs/README.md documents all sprints 1 to 17")


func _check_package_json() -> void:
	var pkg_path := _get_workspace_path("package.json")
	_assert_true(FileAccess.file_exists(pkg_path), "package.json exists")

	if FileAccess.file_exists(pkg_path):
		var content := FileAccess.get_file_as_string(pkg_path)
		_assert_true(content.contains("sync:assets"), "package.json defines sync:assets")
		_assert_true(content.contains("build:pixel"), "package.json defines build:pixel")
		_assert_true(content.contains("test:godot"), "package.json defines test:godot")
		_assert_true(content.contains("verify:all"), "package.json defines verify:all")
		_assert_true(content.contains("build:windows"), "package.json defines build:windows")
		_assert_true(content.contains("build:android"), "package.json defines build:android")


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
