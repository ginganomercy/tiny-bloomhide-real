extends Control

## Title Screen Controller for Tiny Bloomhide
## Handles mobile-first main menu routing, responsive layout, mascot breathing tween,
## save-state detection, new-game confirmation, settings drawer, and atomic quit.

signal scene_transition_started(target_scene: String)
signal modal_opened(modal_name: String)
signal modal_closed(modal_name: String)

const OVERWORLD_SCENE_PATH := "res://scenes/screens/OverworldWorld.tscn"
const CATALOG_SCENE_PATH := "res://scenes/screens/CollectionCatalog.tscn"
const VisualRouter = preload("res://scripts/diorama/SceneVisualRouter.gd")
const CinematicStage = preload("res://scripts/scenes/title/TitleCinematicStage.gd")

const BREATHING_SCALE_TARGET := Vector2(1.032, 1.032)
const BREATHING_SCALE_BASE := Vector2(1.0, 1.0)
const BREATHING_FLOAT_OFFSET_PX: float = 6.0
const BREATHING_ROTATION_RAD: float = 0.014
const BREATHING_CYCLE_DURATION_SEC: float = 2.8
const MEDALLION_PULSE_SCALE := Vector2(1.045, 1.045)
const SPARKLE_ALPHA_MIN: float = 0.42
const SPARKLE_ALPHA_MAX: float = 1.0
const SPARKLE_CYCLE_SEC: float = 1.6
const SPARKLE_ROTATE_RAD: float = 0.035
const MENU_STAGGER_DURATION_SEC: float = 0.22
const FADE_DURATION_SEC: float = 0.25

@onready var medallion_bg: TextureRect = %MedallionBg
@onready var mantis_logo: TextureRect = %MantisLogo
@onready var sparkles_layer: TextureRect = %SparklesLayer
@onready var continue_btn: Button = %ContinueBtn
@onready var save_summary_label: Label = get_node_or_null("%SaveSummaryLabel") as Label
@onready var new_game_btn: Button = %NewGameBtn
@onready var catalog_btn: Button = %CatalogBtn
@onready var settings_btn: Button = %SettingsBtn
@onready var quit_btn: Button = %QuitBtn

@onready var settings_modal: PanelContainer = %MobileSettingsModal
@onready var quit_modal: PanelContainer = %QuitConfirmModal
@onready var new_game_confirm_modal: PanelContainer = %NewGameConfirmModal
@onready var new_game_cancel_btn: Button = %NewGameCancelBtn
@onready var new_game_confirm_btn: Button = %NewGameConfirmBtn

@onready var fade_overlay: ColorRect = %FadeOverlay
@onready var version_label: Label = %VersionLabel
@onready var cinematic_backdrop_host: Control = get_node_or_null("%CinematicBackdropHost") as Control
@onready var frosted_menu_card: Control = get_node_or_null("%FrostedMenuCard") as Control
@onready var ambiance_pill_btn: Button = get_node_or_null("%AmbiancePillBtn") as Button
@onready var wordmark_logo: TextureRect = get_node_or_null("%WordmarkLogo") as TextureRect
@onready var logo_stage: Control = get_node_or_null("MainContainer/HBox/BrandSection/LogoStage") as Control

var _is_transitioning: bool = false
var _breathing_tween: Tween = null
var _sparkles_tween: Tween = null
var _medallion_tween: Tween = null
var _cinematic_refs: Dictionary = {}


## Initializes menu bindings, checks save availability, and starts entry animations.
func _ready() -> void:
	_mount_cinematic_stage()
	_wire_buttons()
	_wire_modals()
	_update_save_availability()
	_update_version_label()
	_start_mascot_breathing()
	_start_medallion_and_sparkles()
	_spawn_ambient_firefly_dust()
	CinematicStage.play_intro_choreography(self, logo_stage, wordmark_logo, frosted_menu_card)
	_play_menu_stagger_in()
	_play_enter_fade()


func _mount_cinematic_stage() -> void:
	if is_instance_valid(cinematic_backdrop_host):
		_cinematic_refs = CinematicStage.mount_stage(cinematic_backdrop_host)


func _spawn_ambient_firefly_dust() -> void:
	if get_node_or_null("AmbientPollenDust") != null:
		return
	var pollen := CPUParticles2D.new()
	pollen.name = "AmbientPollenDust"
	pollen.amount = 12
	pollen.lifetime = 5.5
	pollen.preprocess = 1.5
	pollen.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	pollen.emission_rect_extents = Vector2(560.0, 280.0)
	pollen.position = Vector2(640.0, 360.0)
	pollen.gravity = Vector2(4.0, -7.0)
	pollen.initial_velocity_min = 4.0
	pollen.initial_velocity_max = 12.0
	pollen.scale_amount_min = 2.0
	pollen.scale_amount_max = 4.0
	pollen.color = Color(1.0, 0.94, 0.72, 0.45)
	add_child(pollen)
	var host_idx: int = cinematic_backdrop_host.get_index() + 1 if is_instance_valid(cinematic_backdrop_host) else 1
	move_child(pollen, mini(host_idx, get_child_count() - 1))


## Applies non-blocking pointer/drag parallax depth across the 3D SubViewport backdrop & mascot layers.
func _input(event: InputEvent) -> void:
	if _is_transitioning or _cinematic_refs.is_empty():
		return
	CinematicStage.apply_parallax_input(_cinematic_refs, event, logo_stage, get_viewport_rect().size)


## Routes Android/Escape back presses cleanly through stacked title modals.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(new_game_confirm_modal) and new_game_confirm_modal.visible:
			new_game_confirm_modal.visible = false
			get_viewport().set_input_as_handled()
			return

		if is_instance_valid(settings_modal) and settings_modal.visible:
			if settings_modal.has_method("close_modal"):
				settings_modal.close_modal()
			else:
				settings_modal.visible = false
			get_viewport().set_input_as_handled()
			return

		if is_instance_valid(quit_modal) and quit_modal.visible:
			if quit_modal.has_method("close_modal"):
				quit_modal.close_modal()
			else:
				quit_modal.visible = false
			get_viewport().set_input_as_handled()
			return

		# If no modal open, pressing back opens quit confirmation
		_on_quit_pressed()
		get_viewport().set_input_as_handled()


func _wire_buttons() -> void:
	if is_instance_valid(continue_btn) and not continue_btn.pressed.is_connected(_on_continue_pressed):
		continue_btn.pressed.connect(_on_continue_pressed)
	if is_instance_valid(new_game_btn) and not new_game_btn.pressed.is_connected(_on_new_game_pressed):
		new_game_btn.pressed.connect(_on_new_game_pressed)
	if is_instance_valid(catalog_btn) and not catalog_btn.pressed.is_connected(_on_catalog_pressed):
		catalog_btn.pressed.connect(_on_catalog_pressed)
	if is_instance_valid(settings_btn) and not settings_btn.pressed.is_connected(_on_settings_pressed):
		settings_btn.pressed.connect(_on_settings_pressed)
	if is_instance_valid(quit_btn) and not quit_btn.pressed.is_connected(_on_quit_pressed):
		quit_btn.pressed.connect(_on_quit_pressed)

	if is_instance_valid(new_game_cancel_btn) and not new_game_cancel_btn.pressed.is_connected(_on_new_game_cancel_pressed):
		new_game_cancel_btn.pressed.connect(_on_new_game_cancel_pressed)
	if is_instance_valid(new_game_confirm_btn) and not new_game_confirm_btn.pressed.is_connected(_on_new_game_confirmed):
		new_game_confirm_btn.pressed.connect(_on_new_game_confirmed)
	if is_instance_valid(ambiance_pill_btn) and not ambiance_pill_btn.pressed.is_connected(_on_ambiance_pill_pressed):
		ambiance_pill_btn.pressed.connect(_on_ambiance_pill_pressed)


func _on_ambiance_pill_pressed() -> void:
	_play_sfx("UI_TAP")
	CinematicStage.cycle_ambiance(_cinematic_refs, self, ambiance_pill_btn)


func _wire_modals() -> void:
	if is_instance_valid(settings_modal):
		settings_modal.visible = false
		if settings_modal.has_signal("settings_closed") and not settings_modal.settings_closed.is_connected(_on_settings_closed):
			settings_modal.settings_closed.connect(_on_settings_closed)

	if is_instance_valid(quit_modal):
		quit_modal.visible = false
		if quit_modal.has_signal("canceled") and not quit_modal.canceled.is_connected(_on_quit_canceled):
			quit_modal.canceled.connect(_on_quit_canceled)

	if is_instance_valid(new_game_confirm_modal):
		new_game_confirm_modal.visible = false


func _update_save_availability() -> void:
	var gs := _get_game_state()
	var has_save: bool = gs.has_saved_game() if (gs and gs.has_method("has_saved_game")) else false

	if is_instance_valid(continue_btn):
		continue_btn.disabled = not has_save
		if not has_save:
			continue_btn.tooltip_text = "Belum ada catatan ekspedisi tersimpan."
			if is_instance_valid(save_summary_label):
				save_summary_label.text = "Mulai Ekspedisi Baru untuk membuka Rumah Kaca."
			if is_instance_valid(new_game_btn):
				new_game_btn.grab_focus()
		else:
			if is_instance_valid(save_summary_label) and gs and gs.has_method("get_save_summary"):
				var summary: Dictionary = gs.get_save_summary()
				save_summary_label.text = "Hari %d · %s · %d Spesimen (Save %s)" % [
					int(summary.get("day", 1)),
					str(summary.get("actTitle", "Babak I")),
					int(summary.get("insectsCount", 0)),
					str(summary.get("formattedTime", "--:--"))
				]
			continue_btn.grab_focus()


func _update_version_label() -> void:
	if is_instance_valid(version_label):
		version_label.text = "Tiny Bloomhide v2.2.0 · Lembah Kabut Studio · Godot 4.7 (GL Compatibility)"


func _bind_centered_pivot(target: Control) -> void:
	target.pivot_offset = target.size / 2.0
	target.item_rect_changed.connect(func() -> void:
		if is_instance_valid(target):
			target.pivot_offset = target.size / 2.0
	)


func _start_mascot_breathing() -> void:
	if not is_instance_valid(mantis_logo):
		return

	# Ensure pivot is centered for natural organic floating & breathing without typography jitter
	_bind_centered_pivot(mantis_logo)

	if _breathing_tween and _breathing_tween.is_valid():
		_breathing_tween.kill()

	var base_y: float = mantis_logo.position.y
	_breathing_tween = create_tween().set_loops()
	_breathing_tween.set_parallel(true)
	_breathing_tween.tween_property(mantis_logo, "scale", BREATHING_SCALE_TARGET, BREATHING_CYCLE_DURATION_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_breathing_tween.tween_property(mantis_logo, "position:y", base_y - BREATHING_FLOAT_OFFSET_PX, BREATHING_CYCLE_DURATION_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_breathing_tween.tween_property(mantis_logo, "rotation", BREATHING_ROTATION_RAD, BREATHING_CYCLE_DURATION_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_breathing_tween.chain().set_parallel(true)
	_breathing_tween.tween_property(mantis_logo, "scale", BREATHING_SCALE_BASE, BREATHING_CYCLE_DURATION_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_breathing_tween.tween_property(mantis_logo, "position:y", base_y + BREATHING_FLOAT_OFFSET_PX * 0.5, BREATHING_CYCLE_DURATION_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_breathing_tween.tween_property(mantis_logo, "rotation", -BREATHING_ROTATION_RAD, BREATHING_CYCLE_DURATION_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Animates the radial medallion aura and golden four-point sparkles independently from the wordmark.
func _start_medallion_and_sparkles() -> void:
	if is_instance_valid(medallion_bg):
		_bind_centered_pivot(medallion_bg)
		if _medallion_tween and _medallion_tween.is_valid():
			_medallion_tween.kill()
		_medallion_tween = create_tween().set_loops()
		_medallion_tween.tween_property(medallion_bg, "scale", MEDALLION_PULSE_SCALE, BREATHING_CYCLE_DURATION_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_medallion_tween.tween_property(medallion_bg, "scale", BREATHING_SCALE_BASE, BREATHING_CYCLE_DURATION_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if is_instance_valid(sparkles_layer):
		_bind_centered_pivot(sparkles_layer)
		if _sparkles_tween and _sparkles_tween.is_valid():
			_sparkles_tween.kill()
		sparkles_layer.modulate.a = SPARKLE_ALPHA_MIN
		_sparkles_tween = create_tween().set_loops()
		_sparkles_tween.set_parallel(true)
		_sparkles_tween.tween_property(sparkles_layer, "modulate:a", SPARKLE_ALPHA_MAX, SPARKLE_CYCLE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_sparkles_tween.tween_property(sparkles_layer, "rotation", SPARKLE_ROTATE_RAD, SPARKLE_CYCLE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_sparkles_tween.chain().set_parallel(true)
		_sparkles_tween.tween_property(sparkles_layer, "modulate:a", SPARKLE_ALPHA_MIN, SPARKLE_CYCLE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_sparkles_tween.tween_property(sparkles_layer, "rotation", -SPARKLE_ROTATE_RAD, SPARKLE_CYCLE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _play_menu_stagger_in() -> void:
	var btns: Array[Button] = [continue_btn, new_game_btn, catalog_btn, settings_btn, quit_btn]
	for idx in range(btns.size()):
		var btn: Button = btns[idx]
		if not is_instance_valid(btn):
			continue
		btn.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(float(idx) * 0.04)
		tw.tween_property(btn, "modulate:a", 1.0, MENU_STAGGER_DURATION_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _play_enter_fade() -> void:
	if is_instance_valid(fade_overlay):
		fade_overlay.visible = true
		fade_overlay.modulate.a = 1.0
		var tw := create_tween()
		tw.tween_property(fade_overlay, "modulate:a", 0.0, FADE_DURATION_SEC)
		tw.finished.connect(func():
			if is_instance_valid(fade_overlay):
				fade_overlay.visible = false
		)


## Fades out the title screen and changes cleanly to target_scene once.
func _transition_to(target_scene: String) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	scene_transition_started.emit(target_scene)

	# Disable buttons to prevent touch bounce / double transitions
	_set_menu_buttons_disabled(true)
	_play_sfx("UI_TAP")
	CinematicStage.play_exit_push_in(_cinematic_refs)

	if is_instance_valid(fade_overlay):
		fade_overlay.visible = true
		fade_overlay.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(fade_overlay, "modulate:a", 1.0, FADE_DURATION_SEC)
		tw.finished.connect(func():
			get_tree().change_scene_to_file(target_scene)
		)
	else:
		get_tree().change_scene_to_file(target_scene)


func _set_menu_buttons_disabled(disabled: bool) -> void:
	for btn in [continue_btn, new_game_btn, catalog_btn, settings_btn, quit_btn]:
		if is_instance_valid(btn):
			btn.disabled = disabled


func _on_continue_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"):
		gs.set_catalog_return_scene("")
	if gs and gs.has_method("is_prologue_completed") and not gs.is_prologue_completed():
		if gs.has_method("request_prologue_autoplay"):
			gs.request_prologue_autoplay()
	_transition_to(VisualRouter.resolve_overworld_scene(gs))


func _on_new_game_pressed() -> void:
	_play_sfx("UI_TAP")
	var gs := _get_game_state()
	var has_save: bool = gs.has_saved_game() if (gs and gs.has_method("has_saved_game")) else false

	if has_save and is_instance_valid(new_game_confirm_modal):
		new_game_confirm_modal.visible = true
		modal_opened.emit("NewGameConfirm")
	else:
		_start_new_game()


func _start_new_game() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"):
		gs.set_catalog_return_scene("")
	if gs and gs.has_method("reset_save"):
		gs.reset_save()
	if gs and gs.has_method("request_prologue_autoplay"):
		gs.request_prologue_autoplay()
	_transition_to(VisualRouter.resolve_overworld_scene(gs))


func _on_new_game_cancel_pressed() -> void:
	_play_sfx("UI_TAP")
	if is_instance_valid(new_game_confirm_modal):
		new_game_confirm_modal.visible = false
		modal_closed.emit("NewGameConfirm")


func _on_new_game_confirmed() -> void:
	if is_instance_valid(new_game_confirm_modal):
		new_game_confirm_modal.visible = false
		modal_closed.emit("NewGameConfirm")
	_start_new_game()


func _on_catalog_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"):
		gs.set_catalog_return_scene("res://scenes/screens/TitleScreen.tscn")
	_transition_to(CATALOG_SCENE_PATH)


func _on_settings_pressed() -> void:
	_play_sfx("UI_TAP")
	if is_instance_valid(settings_modal):
		if settings_modal.has_method("open_modal"):
			settings_modal.open_modal()
		else:
			settings_modal.visible = true
		modal_opened.emit("Settings")


func _on_settings_closed() -> void:
	modal_closed.emit("Settings")


func _on_quit_pressed() -> void:
	_play_sfx("UI_TAP")
	if is_instance_valid(quit_modal):
		if quit_modal.has_method("open_modal"):
			quit_modal.open_modal()
		else:
			quit_modal.visible = true
		modal_opened.emit("Quit")


func _on_quit_canceled() -> void:
	modal_closed.emit("Quit")


func _play_sfx(cue_id: String) -> void:
	var audio := _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx(cue_id)


func _get_game_state() -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null("GameStateService")
	return null


func _get_audio() -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null("AudioFeedbackService")
	return null
