extends SceneTree

## Sprint 20 Verification — Title Screen Scene, Mascot Tween, and Mobile Navigation
## Tests:
##   1. TitleScreen.tscn instantiation and controller binding
##   2. UI node presence and mobile touch target compliance (>= 44px min height)
##   3. Mantis logo texture assignment and breathing animation setup
##   4. GameStateService save-detection integration for Continue button state
##   5. Modal drawers (Settings, Quit, New Game Confirm) open/close flows
##   6. Hardware back (ui_cancel) hierarchy handling

const TITLE_SCENE_PATH := "res://scenes/screens/TitleScreen.tscn"
const TEST_SAVE_PATH := "user://test_sprint20_title_save.json"

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	await process_frame

	print("=== integration/test_title_screen.gd ===")

	_cleanup_test_save()
	_test_scene_instantiation()
	_test_node_structure_and_touch_sizes()
	_test_save_detection_flow()
	_test_modal_flows_and_back_handling()
	_cleanup_test_save()

	print("")
	print("TOTAL: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _cleanup_test_save() -> void:
	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))
	if FileAccess.file_exists(TEST_SAVE_PATH + ".bak"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH + ".bak"))


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("  PASS: " + msg)
	else:
		_fail += 1
		printerr("  FAIL: " + msg)


func _test_scene_instantiation() -> void:
	_assert_true(ResourceLoader.exists(TITLE_SCENE_PATH), "TitleScreen.tscn resource exists")
	var scene_res := load(TITLE_SCENE_PATH) as PackedScene
	_assert_true(scene_res != null, "TitleScreen.tscn loads as PackedScene")
	if not scene_res:
		return

	var instance: Node = scene_res.instantiate()
	_assert_true(instance != null, "TitleScreen instance created")
	_assert_true(instance is Control, "TitleScreen root node is Control")
	_assert_true(instance.get_script() != null, "TitleScreen has script attached")
	instance.free()


func _test_node_structure_and_touch_sizes() -> void:
	var scene_res := load(TITLE_SCENE_PATH) as PackedScene
	if not scene_res:
		return
	var screen: Control = scene_res.instantiate() as Control
	root.add_child(screen)

	var mantis_logo: TextureRect = screen.get_node_or_null("%MantisLogo") as TextureRect
	_assert_true(mantis_logo != null, "MantisLogo TextureRect found via unique name")
	if mantis_logo:
		_assert_true(mantis_logo.texture != null, "MantisLogo has valid Texture2D assigned")
		_assert_true(mantis_logo.custom_minimum_size.x >= 300.0 and mantis_logo.custom_minimum_size.y >= 300.0, "MantisLogo has prominent mobile dimensions")

	var btn_keys := ["%ContinueBtn", "%NewGameBtn", "%CatalogBtn", "%SettingsBtn", "%QuitBtn"]
	for k in btn_keys:
		var btn: Button = screen.get_node_or_null(k) as Button
		_assert_true(btn != null, "Button " + k + " exists")
		if btn:
			_assert_true(btn.custom_minimum_size.y >= 44.0, "Button " + k + " height is >= 44px (touch accessible: " + str(btn.custom_minimum_size.y) + "px)")

	var version_lbl: Label = screen.get_node_or_null("%VersionLabel") as Label
	_assert_true(version_lbl != null, "VersionLabel exists")
	if version_lbl:
		_assert_true(version_lbl.text.contains("Tiny Bloomhide"), "VersionLabel displays Tiny Bloomhide branding")

	var fade_overlay: ColorRect = screen.get_node_or_null("%FadeOverlay") as ColorRect
	_assert_true(fade_overlay != null, "FadeOverlay exists")
	if fade_overlay:
		_assert_true(fade_overlay.mouse_filter == Control.MOUSE_FILTER_IGNORE, "FadeOverlay mouse_filter is IGNORE")

	screen.queue_free()


func _test_save_detection_flow() -> void:
	var gs := root.get_node_or_null("GameStateService")
	_assert_true(gs != null, "GameStateService autoload available")
	if not gs:
		return

	# Case 1: Fresh/no save on disk
	_cleanup_test_save()
	gs.load_or_bootstrap_save(TEST_SAVE_PATH)
	gs._save_file_existed = false # Explicitly simulate fresh state
	_assert_true(not gs.has_saved_game(), "GameStateService reports no existing save for fresh player")

	var scene_res := load(TITLE_SCENE_PATH) as PackedScene
	var screen: Control = scene_res.instantiate() as Control
	root.add_child(screen)

	var cont_btn: Button = screen.get_node_or_null("%ContinueBtn") as Button
	_assert_true(cont_btn != null and cont_btn.disabled, "ContinueBtn is disabled when no saved game exists")

	screen.queue_free()

	# Case 2: Save exists
	gs._save_file_existed = true
	_assert_true(gs.has_saved_game(), "GameStateService reports existing save after progress")

	var screen_with_save: Control = scene_res.instantiate() as Control
	root.add_child(screen_with_save)

	var cont_btn_active: Button = screen_with_save.get_node_or_null("%ContinueBtn") as Button
	_assert_true(cont_btn_active != null and not cont_btn_active.disabled, "ContinueBtn is enabled when saved game exists")

	screen_with_save.queue_free()


func _test_modal_flows_and_back_handling() -> void:
	var scene_res := load(TITLE_SCENE_PATH) as PackedScene
	var screen: Control = scene_res.instantiate() as Control
	root.add_child(screen)

	var settings_modal: PanelContainer = screen.get_node_or_null("%MobileSettingsModal") as PanelContainer
	var quit_modal: PanelContainer = screen.get_node_or_null("%QuitConfirmModal") as PanelContainer
	var new_game_modal: PanelContainer = screen.get_node_or_null("%NewGameConfirmModal") as PanelContainer

	_assert_true(settings_modal != null, "MobileSettingsModal instantiated in TitleScreen")
	_assert_true(quit_modal != null, "QuitConfirmModal instantiated in TitleScreen")
	_assert_true(new_game_modal != null, "NewGameConfirmModal present in TitleScreen")

	_assert_true(not settings_modal.visible, "Settings modal initially hidden")
	_assert_true(not quit_modal.visible, "Quit modal initially hidden")
	_assert_true(not new_game_modal.visible, "NewGame modal initially hidden")

	# Test Settings Open/Close
	screen._on_settings_pressed()
	_assert_true(settings_modal.visible, "Settings modal becomes visible on _on_settings_pressed")

	# Test Back Dismisses Settings
	var ev_cancel := InputEventAction.new()
	ev_cancel.action = "ui_cancel"
	ev_cancel.pressed = true
	screen._unhandled_input(ev_cancel)
	_assert_true(not settings_modal.visible, "Settings modal dismissed via ui_cancel (back action)")

	# Test Quit Open and Cancel
	screen._on_quit_pressed()
	_assert_true(quit_modal.visible, "Quit modal becomes visible on _on_quit_pressed")
	screen._unhandled_input(ev_cancel)
	_assert_true(not quit_modal.visible, "Quit modal dismissed via ui_cancel")

	# Test Mascot Breathing Setup
	_assert_true(screen._breathing_tween != null and screen._breathing_tween.is_valid(), "Mantis logo breathing tween is active and valid")

	screen.queue_free()
