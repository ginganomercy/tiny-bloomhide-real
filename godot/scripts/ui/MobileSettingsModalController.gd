extends PanelContainer

## Mobile Settings Drawer Controller
## Manages acoustic volume sliders, touch control toggles (D-Pad vs Floating Stick),
## target FPS power saving (60 vs 30 FPS), explicit manual save, team credits, and back dismissal.

signal settings_closed
signal settings_changed(settings: Dictionary)

const VisualRouter = preload("res://scripts/diorama/SceneVisualRouter.gd")
const DEFAULT_SFX_PCT: int = 85
const DEFAULT_BGM_PCT: int = 60

@onready var close_btn: Button = %CloseBtn
@onready var mute_toggle_btn: Button = %MuteToggleBtn
@onready var sfx_slider: HSlider = %SfxSlider
@onready var sfx_val_label: Label = %SfxValLabel
@onready var bgm_slider: HSlider = %BgmSlider
@onready var bgm_val_label: Label = %BgmValLabel
@onready var control_mode_btn: Button = %ControlModeBtn
@onready var fps_mode_btn: Button = %FpsModeBtn
@onready var credits_btn: Button = %CreditsBtn
@onready var credits_panel: PanelContainer = %CreditsPanel
@onready var credits_close_btn: Button = %CreditsCloseBtn
@onready var save_now_btn: Button = get_node_or_null("%SaveNowBtn") as Button
@onready var save_status_label: Label = get_node_or_null("%SaveStatusLabel") as Label

var cur_muted: bool = false
var cur_sfx_pct: int = DEFAULT_SFX_PCT
var cur_bgm_pct: int = DEFAULT_BGM_PCT
var cur_control_mode: String = "DPAD_FIXED"
var cur_target_fps: int = 60
var cur_visual_mode: String = "2D"
var visual_mode_btn: Button = null


func _ready() -> void:
	_ensure_visual_mode_btn()
	if is_instance_valid(close_btn) and not close_btn.pressed.is_connected(_on_close_pressed):
		close_btn.pressed.connect(_on_close_pressed)
	if is_instance_valid(mute_toggle_btn) and not mute_toggle_btn.pressed.is_connected(_on_mute_toggle_pressed):
		mute_toggle_btn.pressed.connect(_on_mute_toggle_pressed)
	if is_instance_valid(sfx_slider) and not sfx_slider.value_changed.is_connected(_on_sfx_slider_changed):
		sfx_slider.value_changed.connect(_on_sfx_slider_changed)
	if is_instance_valid(bgm_slider) and not bgm_slider.value_changed.is_connected(_on_bgm_slider_changed):
		bgm_slider.value_changed.connect(_on_bgm_slider_changed)
	if is_instance_valid(control_mode_btn) and not control_mode_btn.pressed.is_connected(_on_control_mode_pressed):
		control_mode_btn.pressed.connect(_on_control_mode_pressed)
	if is_instance_valid(fps_mode_btn) and not fps_mode_btn.pressed.is_connected(_on_fps_mode_pressed):
		fps_mode_btn.pressed.connect(_on_fps_mode_pressed)
	if is_instance_valid(credits_btn) and not credits_btn.pressed.is_connected(_on_credits_pressed):
		credits_btn.pressed.connect(_on_credits_pressed)
	if is_instance_valid(credits_close_btn) and not credits_close_btn.pressed.is_connected(_on_credits_close_pressed):
		credits_close_btn.pressed.connect(_on_credits_close_pressed)
	if is_instance_valid(save_now_btn) and not save_now_btn.pressed.is_connected(_on_save_now_pressed):
		save_now_btn.pressed.connect(_on_save_now_pressed)


func _get_game_state() -> Node:
	return get_tree().root.get_node_or_null("GameStateService") if is_inside_tree() else null


func _get_audio() -> Node:
	return get_tree().root.get_node_or_null("AudioFeedbackService") if is_inside_tree() else null


## Synchronizes controls with current service settings, hides credits, and displays the drawer.
func open_modal() -> void:
	sync_from_services()
	if is_instance_valid(credits_panel):
		credits_panel.visible = false
	visible = true


## Hides the settings modal and notifies listeners via settings_closed.
func close_modal() -> void:
	visible = false
	settings_closed.emit()


## Reads audio, control, and FPS preferences from GameStateService and updates sliders/labels.
func sync_from_services() -> void:
	var gs := _get_game_state()
	if gs:
		if gs.has_method("get_audio_settings"):
			var a_cfg: Dictionary = gs.get_audio_settings()
			cur_muted = bool(a_cfg.get("isMuted", false))
			cur_sfx_pct = int(a_cfg.get("sfxVolumePct", DEFAULT_SFX_PCT))
			cur_bgm_pct = int(a_cfg.get("bgmVolumePct", DEFAULT_BGM_PCT))
		if gs.has_method("get_control_settings"):
			var c_cfg: Dictionary = gs.get_control_settings()
			cur_control_mode = str(c_cfg.get("joystickMode", "DPAD_FIXED"))
		if gs.has_method("get_performance_settings"):
			var p_cfg: Dictionary = gs.get_performance_settings()
			cur_target_fps = int(p_cfg.get("targetFps", 60))
		cur_visual_mode = VisualRouter.get_visual_mode(gs)

	_refresh_ui_labels()
	_refresh_save_status()


func _refresh_save_status(saved_now: bool = false) -> void:
	if not is_instance_valid(save_status_label):
		return
	var gs := _get_game_state()
	if gs and gs.has_method("get_save_summary"):
		var s: Dictionary = gs.get_save_summary()
		var prefix: String = "✓ Tersimpan sekarang!" if saved_now else "Catatan:"
		save_status_label.text = "%s Hari %d · %s (%s)" % [prefix, int(s.get("day", 1)), str(s.get("actTitle", "Babak I")), str(s.get("formattedTime", "--:--"))]


func _on_save_now_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("manual_save_game"):
		gs.manual_save_game()
	_refresh_save_status(true)
	var audio := _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("UI_TAP")


func _refresh_ui_labels() -> void:
	if is_instance_valid(mute_toggle_btn):
		mute_toggle_btn.text = "🔇 Suara: Diam (Mute)" if cur_muted else "🔊 Suara: Aktif"
	if is_instance_valid(sfx_slider):
		sfx_slider.set_value_no_signal(cur_sfx_pct)
	if is_instance_valid(sfx_val_label):
		sfx_val_label.text = "%d%%" % cur_sfx_pct
	if is_instance_valid(bgm_slider):
		bgm_slider.set_value_no_signal(cur_bgm_pct)
	if is_instance_valid(bgm_val_label):
		bgm_val_label.text = "%d%%" % cur_bgm_pct
	if is_instance_valid(control_mode_btn):
		control_mode_btn.text = "🎮 Mode: D-Pad Tetap" if cur_control_mode == "DPAD_FIXED" else "🕹 Mode: Joystick Geser"
	if is_instance_valid(fps_mode_btn):
		fps_mode_btn.text = "⚡ Target: 60 FPS (Mulus)" if cur_target_fps >= 60 else "🔋 Target: 30 FPS (Hemat Daya)"
	if is_instance_valid(visual_mode_btn):
		visual_mode_btn.text = "🌿 Grafis: Semi-3D (HD-2D)" if cur_visual_mode == VisualRouter.MODE_3D else "🗺 Grafis: Klasik 2D"


func _on_mute_toggle_pressed() -> void:
	cur_muted = not cur_muted
	_save_audio()
	_refresh_ui_labels()


func _on_sfx_slider_changed(new_val: float) -> void:
	cur_sfx_pct = clampi(int(round(new_val)), 0, 100)
	_save_audio()
	_refresh_ui_labels()
	var audio := _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("UI_TAP")


func _on_bgm_slider_changed(new_val: float) -> void:
	cur_bgm_pct = clampi(int(round(new_val)), 0, 100)
	_save_audio()
	_refresh_ui_labels()


func _save_audio() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_audio_settings"):
		gs.set_audio_settings(cur_muted, cur_sfx_pct, cur_bgm_pct)
	var audio := _get_audio()
	if audio and audio.has_method("sync_from_game_state"):
		audio.sync_from_game_state()


func _on_control_mode_pressed() -> void:
	cur_control_mode = "JOYSTICK_FLOATING" if cur_control_mode == "DPAD_FIXED" else "DPAD_FIXED"
	var gs := _get_game_state()
	if gs and gs.has_method("set_joystick_mode"):
		gs.set_joystick_mode(cur_control_mode)
	_refresh_ui_labels()
	var audio := _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("UI_TAP")


func _on_fps_mode_pressed() -> void:
	cur_target_fps = 30 if cur_target_fps >= 60 else 60
	var gs := _get_game_state()
	if gs and gs.has_method("set_performance_settings"):
		gs.set_performance_settings(cur_target_fps, cur_target_fps == 30)
	_refresh_ui_labels()
	var audio := _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("UI_TAP")


func _on_credits_pressed() -> void:
	if is_instance_valid(credits_panel):
		credits_panel.visible = true


func _on_credits_close_pressed() -> void:
	if is_instance_valid(credits_panel):
		credits_panel.visible = false


func _on_close_pressed() -> void:
	var audio := _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("UI_TAP")
	close_modal()


func _ensure_visual_mode_btn() -> void:
	if not is_instance_valid(fps_mode_btn):
		return
	var parent := fps_mode_btn.get_parent()
	if parent == null or is_instance_valid(visual_mode_btn):
		return
	visual_mode_btn = Button.new()
	visual_mode_btn.name = "VisualModeBtn"
	visual_mode_btn.custom_minimum_size = Vector2(0, 44)
	visual_mode_btn.focus_mode = Control.FOCUS_NONE
	visual_mode_btn.pressed.connect(_on_visual_mode_pressed)
	parent.add_child(visual_mode_btn)
	parent.move_child(visual_mode_btn, fps_mode_btn.get_index() + 1)


func _on_visual_mode_pressed() -> void:
	cur_visual_mode = VisualRouter.MODE_3D if cur_visual_mode != VisualRouter.MODE_3D else VisualRouter.MODE_2D
	var gs := _get_game_state()
	VisualRouter.set_visual_mode(gs, cur_visual_mode)
	_refresh_ui_labels()
	var audio := _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("UI_TAP")
	if is_inside_tree():
		var cur := get_tree().current_scene
		if cur and (cur.name == "OverworldWorld" or cur.name == "OverworldWorld3D"):
			get_tree().call_deferred("change_scene_to_file", VisualRouter.resolve_overworld_scene(gs))
		elif cur and (cur.name == "TerrariumMain" or cur.name == "TerrariumMain3D"):
			get_tree().call_deferred("change_scene_to_file", VisualRouter.resolve_terrarium_scene(gs))
