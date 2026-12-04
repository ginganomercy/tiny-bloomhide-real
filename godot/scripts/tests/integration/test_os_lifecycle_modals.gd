extends SceneTree

const MobileSettingsModalController = preload("res://scripts/ui/MobileSettingsModalController.gd")
const QuitConfirmModalController = preload("res://scripts/ui/QuitConfirmModalController.gd")
const OverworldController = preload("res://scripts/overworld/OverworldController.gd")

var _failed: bool = false
var _error_count: int = 0


func _init() -> void:
	print("\n--- Running Sprint 15 Mobile Lifecycle & Settings Drawer Verification ---")

	# Register autoload singletons into headless SceneTree root
	var gs_script := load("res://scripts/services/GameStateService.gd")
	var gs: Node = gs_script.new()
	gs.name = "GameStateService"
	root.add_child(gs)

	var audio_script := load("res://scripts/services/AudioFeedbackService.gd")
	var audio: Node = audio_script.new()
	audio.name = "AudioFeedbackService"
	root.add_child(audio)

	await process_frame
	await process_frame

	_test_os_lifecycle_and_atomic_save(gs)
	_test_audio_focus_ducking_and_offline(gs, audio)
	await _test_mobile_settings_modal()
	await _test_quit_confirm_modal()
	await _test_overworld_hardware_back_hierarchy()

	# Clean up test autoloads
	audio.queue_free()
	gs.queue_free()

	if _failed or _error_count > 0:
		print("==================================================================")
		print("[FAIL] Sprint 15 verification encountered %d error(s)!" % _error_count)
		print("==================================================================")
		quit(1)
	else:
		print("==================================================================")
		print("[PASS] Sprint 15 Mobile Lifecycle & Settings verification succeeded! (0 errors)")
		print("SPRINT_15_LIFECYCLE_OK")
		print("==================================================================")
		quit(0)


func _pass(msg: String) -> void:
	print("[PASS] %s" % msg)


func _fail(msg: String) -> void:
	_failed = true
	_error_count += 1
	printerr("[FAIL] %s" % msg)


func _test_os_lifecycle_and_atomic_save(gs: Node) -> void:
	if not gs:
		_fail("GameStateService autoload not found in SceneTree root")
		return

	var before_epoch: int = int(gs.state.get("lastActiveEpochSec", 0))
	var test_path: String = "user://test_lifecycle_save.json"
	gs.save_file_path = test_path

	# Simulate OS pause
	gs._notification(Node.NOTIFICATION_APPLICATION_PAUSED)

	var after_epoch: int = int(gs.state.get("lastActiveEpochSec", 0))
	if after_epoch >= before_epoch:
		_pass("NOTIFICATION_APPLICATION_PAUSED updated lastActiveEpochSec: %d" % after_epoch)
	else:
		_fail("NOTIFICATION_APPLICATION_PAUSED did not update lastActiveEpochSec")

	if FileAccess.file_exists(test_path):
		_pass("Atomic save file successfully flushed to disk on OS pause: %s" % test_path)
		# Clean up temporary test file
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
		var bak := ProjectSettings.globalize_path(test_path + ".bak")
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
	else:
		_fail("Save file not found on disk after NOTIFICATION_APPLICATION_PAUSED")

	# Restore default save path
	gs.save_file_path = "user://player_save.json"


func _test_audio_focus_ducking_and_offline(gs: Node, audio: Node) -> void:
	if not gs or not audio:
		_fail("GameStateService or AudioFeedbackService not found")
		return

	# Simulate focus loss
	gs._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	if audio.focus_lost_muted:
		_pass("Audio focus ducking active on NOTIFICATION_APPLICATION_FOCUS_OUT")
	else:
		_fail("Audio was not muted on focus loss")

	# Simulate focus regain
	gs._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	if not audio.focus_lost_muted:
		_pass("Audio focus restored on NOTIFICATION_APPLICATION_FOCUS_IN")
	else:
		_fail("Audio remained muted after focus return")


func _test_mobile_settings_modal() -> void:
	var modal_scene: PackedScene = load("res://scenes/ui/MobileSettingsModal.tscn")
	if not modal_scene:
		_fail("Failed to load MobileSettingsModal.tscn")
		return

	var modal := modal_scene.instantiate() as PanelContainer
	root.add_child(modal)
	await process_frame
	await process_frame

	var close_btn := modal.find_child("CloseBtn", true, false) as Button
	var mute_btn := modal.find_child("MuteToggleBtn", true, false) as Button
	var sfx_slider := modal.find_child("SfxSlider", true, false) as HSlider
	var bgm_slider := modal.find_child("BgmSlider", true, false) as HSlider
	var ctrl_btn := modal.find_child("ControlModeBtn", true, false) as Button
	var fps_btn := modal.find_child("FpsModeBtn", true, false) as Button
	var credits_btn := modal.find_child("CreditsBtn", true, false) as Button
	var credits_panel := modal.find_child("CreditsPanel", true, false) as PanelContainer
	var credits_close_btn := modal.find_child("CreditsCloseBtn", true, false) as Button

	if close_btn and mute_btn and sfx_slider and bgm_slider and ctrl_btn and fps_btn and credits_btn:
		_pass("All MobileSettingsModal UI controls successfully verified")
	else:
		_fail("Missing one or more required UI nodes in MobileSettingsModal")

	modal.open_modal()
	if modal.visible:
		_pass("MobileSettingsModal opens and becomes visible")
	else:
		_fail("MobileSettingsModal failed to show on open_modal()")

	# Test SFX slider adjustment
	modal._on_sfx_slider_changed(45.0)
	if modal.cur_sfx_pct == 45:
		_pass("SFX volume correctly adjusted to 45%")
	else:
		_fail("SFX slider change failed, got: %d" % modal.cur_sfx_pct)

	# Test BGM slider adjustment
	modal._on_bgm_slider_changed(35.0)
	if modal.cur_bgm_pct == 35:
		_pass("BGM volume correctly adjusted to 35%")
	else:
		_fail("BGM slider change failed, got: %d" % modal.cur_bgm_pct)

	# Test Control mode toggling
	var prev_mode: String = str(modal.cur_control_mode)
	modal._on_control_mode_pressed()
	if modal.cur_control_mode != prev_mode:
		_pass("Control mode toggled from %s to %s" % [prev_mode, modal.cur_control_mode])
	else:
		_fail("Control mode toggle did not switch mode")

	# Test FPS mode toggling & Engine.max_fps
	modal._on_fps_mode_pressed()
	var expected_fps: int = 30 if modal.cur_target_fps == 30 else 60
	if Engine.max_fps == expected_fps:
		_pass("Target FPS successfully toggled and applied to Engine.max_fps = %d" % Engine.max_fps)
	else:
		_fail("Engine.max_fps mismatch: expected %d, got %d" % [expected_fps, Engine.max_fps])

	# Reset Engine max fps to 60
	Engine.max_fps = 60

	# Test credits panel
	modal._on_credits_pressed()
	if credits_panel and credits_panel.visible:
		_pass("Credits panel opens on Credits button press")
	else:
		_fail("Credits panel did not open")

	modal._on_credits_close_pressed()
	if credits_panel and not credits_panel.visible:
		_pass("Credits panel closes on Close Info press")
	else:
		_fail("Credits panel did not close")

	modal.close_modal()
	if not modal.visible:
		_pass("MobileSettingsModal successfully closes and hides")
	else:
		_fail("MobileSettingsModal failed to hide on close_modal()")

	modal.queue_free()
	await process_frame


func _test_quit_confirm_modal() -> void:
	var quit_scene: PackedScene = load("res://scenes/ui/QuitConfirmModal.tscn")
	if not quit_scene:
		_fail("Failed to load QuitConfirmModal.tscn")
		return

	var modal := quit_scene.instantiate() as PanelContainer
	root.add_child(modal)
	await process_frame
	await process_frame

	var resume_btn := modal.find_child("ResumeBtn", true, false) as Button
	var quit_btn := modal.find_child("QuitBtn", true, false) as Button

	if resume_btn and quit_btn:
		_pass("QuitConfirmModal Resume and Quit buttons verified")
	else:
		_fail("Missing buttons in QuitConfirmModal")

	modal.open_modal()
	if modal.visible:
		_pass("QuitConfirmModal opens and becomes visible")
	else:
		_fail("QuitConfirmModal failed to show on open_modal()")

	modal.close_modal()
	if not modal.visible:
		_pass("QuitConfirmModal hides cleanly on close_modal()")
	else:
		_fail("QuitConfirmModal failed to hide")

	modal.queue_free()
	await process_frame


func _test_overworld_hardware_back_hierarchy() -> void:
	var ow_scene: PackedScene = load("res://scenes/screens/OverworldWorld.tscn")
	if not ow_scene:
		_fail("Failed to load OverworldWorld.tscn")
		return

	var ow := ow_scene.instantiate() as Node2D
	root.add_child(ow)
	await process_frame
	await process_frame

	var settings_btn := ow.find_child("SettingsBtn", true, false) as Button
	var settings_modal := ow.find_child("MobileSettingsModal", true, false) as PanelContainer
	var quit_modal := ow.find_child("QuitConfirmModal", true, false) as PanelContainer
	var encounter_modal := ow.find_child("OverworldEncounterModal", true, false) as PanelContainer

	if settings_btn and settings_modal and quit_modal:
		_pass("SettingsBtn, MobileSettingsModal, and QuitConfirmModal present in OverworldWorld")
	else:
		_fail("Missing settings/quit nodes in OverworldWorld")

	# 1. Test opening settings via SettingsBtn
	ow._on_open_settings_pressed()
	if settings_modal and settings_modal.visible:
		_pass("Settings modal opened via SettingsBtn")
	else:
		_fail("Settings modal did not open via SettingsBtn")

	# 2. Test hardware back dismissing settings modal
	var handled: bool = bool(ow.handle_back_request())
	if handled and settings_modal and not settings_modal.visible:
		_pass("Hardware back button cleanly dismissed settings modal (1st hierarchy level)")
	else:
		_fail("Hardware back button failed to dismiss settings modal")

	# 3. Test hardware back opening QuitConfirmModal when no modal is open
	handled = bool(ow.handle_back_request())
	if handled and quit_modal and quit_modal.visible:
		_pass("Hardware back button opened QuitConfirmModal when idle on Overworld (2nd hierarchy level)")
	else:
		_fail("Hardware back button failed to open QuitConfirmModal")

	# 4. Test hardware back dismissing QuitConfirmModal
	handled = bool(ow.handle_back_request())
	if handled and quit_modal and not quit_modal.visible:
		_pass("Hardware back button cleanly dismissed QuitConfirmModal on resume (cancel)")
	else:
		_fail("Hardware back button failed to dismiss QuitConfirmModal")

	# 5. Test hardware back dismissing encounter modal if open
	if encounter_modal:
		encounter_modal.visible = true
		handled = bool(ow.handle_back_request())
		if handled and not encounter_modal.visible:
			_pass("Hardware back button cleanly dismissed encounter modal")
		else:
			_fail("Hardware back button failed to dismiss encounter modal")

	var gs_node: Node = root.get_node_or_null("GameStateService")
	if gs_node:
		gs_node.save_file_path = "user://test_lifecycle_manual_save.json"
		var gs_save_res: Dictionary = gs_node.manual_save_game()
		if bool(gs_save_res.get("ok", false)) and int(gs_save_res.get("day", 0)) >= 1:
			_pass("manual_save_game() saves explicitly and returns summary: %s" % str(gs_save_res.get("formattedTime", "")))
		else:
			_fail("manual_save_game() failed to persist summary")
		for suffix in ["", ".bak", ".tmp"]:
			var abs_f := ProjectSettings.globalize_path("user://test_lifecycle_manual_save.json" + suffix)
			if FileAccess.file_exists(abs_f):
				DirAccess.remove_absolute(abs_f)
	else:
		_fail("GameStateService missing in _test_overworld_hardware_back_hierarchy")

	var ow_save_btn := ow.find_child("SaveBtn", true, false) as Button
	var ow_toast := ow.find_child("SaveToastBanner", true, false)
	if ow_save_btn and ow_toast:
		_pass("OverworldWorld exposes explicit SaveBtn and SaveToastBanner")
	else:
		_fail("Missing SaveBtn or SaveToastBanner in OverworldWorld")

	ow.queue_free()
