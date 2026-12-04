extends SceneTree

## Sprint 21 Verification — End-to-End Rebranding & Final Release Wiring
## Checks:
##   1. project.godot: app name is "Tiny Bloomhide", main scene is TitleScreen.tscn
##   2. export_presets.cfg: Windows & Android product names are "Tiny Bloomhide",
##                          Android package IDs updated to org.tinybloomhide.game
##   3. species_registry.xml: ORC_01 carries gameMascot="true" and GAME_MASCOT tag
##   4. entomology_atlas.json: ORC_01 has gameMascotBadge field
##   5. TitleScreen.tscn is loadable as the canonical entry point
##   6. All previous critical paths still resolve (Overworld, Catalog, Branding assets)

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	await process_frame

	print("=== integration/test_rebrand_e2e.gd ===")

	_test_project_godot()
	_test_export_presets()
	_test_orc01_mascot()
	_test_title_screen_is_entry()
	_test_critical_assets_still_resolve()

	print("")
	print("TOTAL: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("  PASS: " + msg)
	else:
		_fail += 1
		printerr("  FAIL: " + msg)


func _get_workspace_text(rel_to_res: String) -> String:
	var abs_path := ProjectSettings.globalize_path("res://../" + rel_to_res)
	if not FileAccess.file_exists(abs_path):
		return ""
	return FileAccess.get_file_as_string(abs_path)


func _test_project_godot() -> void:
	var content := FileAccess.get_file_as_string("res://project.godot")
	_assert_true(content.contains("config/name=\"Tiny Bloomhide\""), "project.godot app name is 'Tiny Bloomhide'")
	_assert_true(content.contains("run/main_scene=\"res://scenes/screens/TitleScreen.tscn\""), "project.godot main scene is TitleScreen.tscn")
	_assert_true(content.contains("window/handheld/orientation=4"), "project.godot enforces SENSOR_LANDSCAPE orientation (4)")
	_assert_true(content.contains("Kecil") or content.contains("naturalis"), "project.godot description updated to Tiny Bloomhide theme")


func _test_export_presets() -> void:
	var content := _get_workspace_text("godot/export_presets.cfg")
	if content.is_empty():
		_assert_true(false, "export_presets.cfg readable")
		return

	_assert_true(content.contains("Tiny Bloomhide"), "export_presets.cfg contains 'Tiny Bloomhide' product name")
	_assert_true(content.contains("org.tinybloomhide.game"), "export_presets.cfg Android package is org.tinybloomhide.game")
	_assert_true(content.contains("TinyBloomhide.apk"), "export_presets.cfg outputs TinyBloomhide.apk")
	_assert_true(content.contains("TinyBloomhide.aab"), "export_presets.cfg outputs TinyBloomhide.aab")
	_assert_true(content.contains("screen/orientation=4"), "export_presets.cfg Android locks SENSOR_LANDSCAPE (4)")


func _test_orc01_mascot() -> void:
	var xml := _get_workspace_text("data/species_registry.xml")
	if xml.is_empty():
		_assert_true(false, "species_registry.xml readable")
		return

	_assert_true(xml.contains("gameMascot=\"true\""), "ORC_01 has gameMascot=\"true\" attribute in species_registry.xml")
	_assert_true(xml.contains("<Tag>GAME_MASCOT</Tag>"), "ORC_01 has GAME_MASCOT EcologyTag in species_registry.xml")

	var atlas := _get_workspace_text("data/entomology_atlas.json")
	_assert_true(atlas.contains("gameMascotBadge"), "ORC_01 has gameMascotBadge field in entomology_atlas.json")
	_assert_true(atlas.contains("Ikon Lembah") or atlas.contains("Mascot"), "gameMascotBadge contains recognizable mascot text")


func _test_title_screen_is_entry() -> void:
	_assert_true(ResourceLoader.exists("res://scenes/screens/TitleScreen.tscn"), "TitleScreen.tscn loadable as entry scene")
	var scene_res := load("res://scenes/screens/TitleScreen.tscn") as PackedScene
	_assert_true(scene_res != null, "TitleScreen.tscn instantiable as PackedScene")


func _test_critical_assets_still_resolve() -> void:
	_assert_true(ResourceLoader.exists("res://scenes/screens/OverworldWorld.tscn"), "OverworldWorld.tscn still exists")
	_assert_true(ResourceLoader.exists("res://scenes/screens/CollectionCatalog.tscn"), "CollectionCatalog.tscn still exists")
	_assert_true(ResourceLoader.exists("res://assets/branding/tiny_bloomhide_full_vertical.png"), "Branding full_vertical.png still exists")
	_assert_true(ResourceLoader.exists("res://assets/icons/app_icon_1024.png"), "App icon 1024px still exists")
	_assert_true(ResourceLoader.exists("res://assets/branding/tiny_bloomhide_mark.svg"), "Branding mark SVG still exists")
