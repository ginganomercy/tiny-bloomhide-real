class_name MobileDPadOverlayController
extends Control

## Dedicated controller for mobile on-screen movement supporting dual modes:
## Mode A: DPAD_FIXED (classical 4-directional cross buttons).
## Mode B: JOYSTICK_FLOATING (dynamic floating joystick circle following touch).

signal direction_changed(dir: Vector2i)
signal sneak_toggled(pressed: bool)
signal interact_pressed()
signal mode_changed(new_mode: String)

enum ControlMode {
	DPAD_FIXED,
	JOYSTICK_FLOATING
}

const JOYSTICK_MAX_RADIUS: float = 44.0
const JOYSTICK_DEAD_ZONE: float = 10.0
const TOP_HUD_CLEARANCE_PX: float = 80.0
const LEFT_JOYSTICK_ZONE_RATIO: float = 0.55
const CORNER_OFFSET_H_PX: float = 36.0
const CORNER_OFFSET_V_PX: float = 28.0
const DPAD_BOX_SIZE_PX: float = 166.0
const MODE_BTN_WIDTH_PX: float = 92.0
const MODE_BTN_HEIGHT_PX: float = 36.0
const MODE_BTN_GAP_PX: float = 10.0
const ACTION_CLUSTER_WIDTH_PX: float = 190.0
const ACTION_CLUSTER_HEIGHT_PX: float = 72.0

var current_mode: ControlMode = ControlMode.DPAD_FIXED
var active_touch_index: int = -1
var joystick_center: Vector2 = Vector2.ZERO
var current_virtual_dir: Vector2i = Vector2i.ZERO

@onready var dpad_container: GridContainer = %DPadContainer
@onready var mode_toggle_btn: Button = %ModeToggleBtn
@onready var sneak_btn: Button = %SneakToggleBtn
@onready var interact_btn: Button = %InteractBtn
@onready var action_cluster: HBoxContainer = get_node_or_null("ActionCluster") as HBoxContainer
@onready var floating_root: Control = %FloatingJoystickRoot
@onready var joystick_base: Panel = %JoystickBase
@onready var joystick_knob: Panel = %JoystickKnob


## Binds fixed D-Pad buttons, action controls, safe-area corner offsets, and active touch mode visuals.
func _ready() -> void:
	_wire_dpad_buttons()
	_wire_action_buttons()
	_connect_safe_area_insets()
	_sync_mode_visuals()


func _connect_safe_area_insets() -> void:
	var safe_svc := get_node_or_null("/root/MobileSafeAreaService")
	if safe_svc:
		if safe_svc.has_signal("safe_area_changed") and not safe_svc.safe_area_changed.is_connected(_on_safe_area_changed):
			safe_svc.safe_area_changed.connect(_on_safe_area_changed)
		if safe_svc.has_method("get_safe_area_insets"):
			_apply_corner_safe_insets(safe_svc.get_safe_area_insets())
			return
	_apply_corner_safe_insets({})


func _on_safe_area_changed(insets: Dictionary) -> void:
	_apply_corner_safe_insets(insets)


func _apply_corner_safe_insets(insets: Dictionary) -> void:
	var inset_l: float = float(insets.get("left", 0))
	var inset_r: float = float(insets.get("right", 0))
	var inset_b: float = float(insets.get("bottom", 0))
	var left_pad: float = CORNER_OFFSET_H_PX + inset_l
	var right_pad: float = CORNER_OFFSET_H_PX + inset_r
	var bottom_pad: float = CORNER_OFFSET_V_PX + inset_b

	var d_cont := get_dpad_container()
	if is_instance_valid(d_cont):
		d_cont.offset_left = left_pad
		d_cont.offset_right = left_pad + DPAD_BOX_SIZE_PX
		d_cont.offset_bottom = -bottom_pad
		d_cont.offset_top = -(bottom_pad + DPAD_BOX_SIZE_PX)

	var m_btn := get_mode_toggle_btn()
	if is_instance_valid(m_btn):
		m_btn.offset_left = left_pad
		m_btn.offset_right = left_pad + MODE_BTN_WIDTH_PX
		var m_bottom: float = -(bottom_pad + DPAD_BOX_SIZE_PX + MODE_BTN_GAP_PX)
		m_btn.offset_bottom = m_bottom
		m_btn.offset_top = m_bottom - MODE_BTN_HEIGHT_PX

	var a_cluster := action_cluster if is_instance_valid(action_cluster) else (find_child("ActionCluster", true, false) as HBoxContainer)
	if is_instance_valid(a_cluster):
		a_cluster.offset_right = -right_pad
		a_cluster.offset_left = -(right_pad + ACTION_CLUSTER_WIDTH_PX)
		a_cluster.offset_bottom = -bottom_pad
		a_cluster.offset_top = -(bottom_pad + ACTION_CLUSTER_HEIGHT_PX)


func get_dpad_container() -> Control:
	if is_instance_valid(dpad_container):
		return dpad_container
	return find_child("DPadContainer", true, false) as Control


func get_floating_root() -> Control:
	if is_instance_valid(floating_root):
		return floating_root
	return find_child("FloatingJoystickRoot", true, false) as Control


func get_joystick_knob() -> Control:
	if is_instance_valid(joystick_knob):
		return joystick_knob
	return find_child("JoystickKnob", true, false) as Control


func get_mode_toggle_btn() -> Button:
	if is_instance_valid(mode_toggle_btn):
		return mode_toggle_btn
	return find_child("ModeToggleBtn", true, false) as Button


func _wire_dpad_buttons() -> void:
	var dirs := {
		"UpBtn": Vector2i(0, -1),
		"DownBtn": Vector2i(0, 1),
		"LeftBtn": Vector2i(-1, 0),
		"RightBtn": Vector2i(1, 0)
	}
	for btn_name in dirs.keys():
		var btn := find_child(btn_name, true, false) as Button
		if btn:
			var vec: Vector2i = dirs[btn_name]
			btn.button_down.connect(func() -> void:
				current_virtual_dir = vec
				direction_changed.emit(vec)
			)
			btn.button_up.connect(func() -> void:
				if current_virtual_dir == vec:
					current_virtual_dir = Vector2i.ZERO
					direction_changed.emit(Vector2i.ZERO)
			)


func _wire_action_buttons() -> void:
	var m_btn := get_mode_toggle_btn()
	if is_instance_valid(m_btn):
		m_btn.pressed.connect(toggle_control_mode)
	var s_btn := find_child("SneakToggleBtn", true, false) as Button
	if is_instance_valid(s_btn):
		s_btn.toggled.connect(func(pressed: bool) -> void:
			sneak_toggled.emit(pressed)
		)
	var i_btn := find_child("InteractBtn", true, false) as Button
	if is_instance_valid(i_btn):
		i_btn.pressed.connect(func() -> void:
			interact_pressed.emit()
		)


## Switches touch input between DPAD_FIXED and JOYSTICK_FLOATING and resets active touches.
func set_control_mode(mode: ControlMode) -> void:
	current_mode = mode
	_reset_joystick_input()
	_sync_mode_visuals()
	mode_changed.emit(get_control_mode_name())


## Sets control mode by string identifier ("JOYSTICK_FLOATING" or "DPAD_FIXED").
func set_control_mode_by_name(mode_name: String) -> void:
	if mode_name == "JOYSTICK_FLOATING":
		set_control_mode(ControlMode.JOYSTICK_FLOATING)
	else:
		set_control_mode(ControlMode.DPAD_FIXED)


## Cycles between fixed D-Pad and floating joystick input modes.
func toggle_control_mode() -> void:
	if current_mode == ControlMode.DPAD_FIXED:
		set_control_mode(ControlMode.JOYSTICK_FLOATING)
	else:
		set_control_mode(ControlMode.DPAD_FIXED)


## Returns the active control mode string identifier.
func get_control_mode_name() -> String:
	return "JOYSTICK_FLOATING" if current_mode == ControlMode.JOYSTICK_FLOATING else "DPAD_FIXED"


func _sync_mode_visuals() -> void:
	# Only intercept background touches in JOYSTICK_FLOATING mode; in DPAD_FIXED
	# mode keep root MOUSE_FILTER_IGNORE so sibling HUD controls remain unobstructed.
	mouse_filter = Control.MOUSE_FILTER_PASS if current_mode == ControlMode.JOYSTICK_FLOATING else Control.MOUSE_FILTER_IGNORE
	var d_cont := get_dpad_container()
	if is_instance_valid(d_cont):
		d_cont.visible = (current_mode == ControlMode.DPAD_FIXED)
	var f_root := get_floating_root()
	if is_instance_valid(f_root):
		f_root.visible = false
	var m_btn := get_mode_toggle_btn()
	if is_instance_valid(m_btn):
		m_btn.text = "🎮 D-Pad" if current_mode == ControlMode.DPAD_FIXED else "🕹 Joystick"


func _is_in_joystick_spawn_zone(pos: Vector2) -> bool:
	var vp_size: Vector2 = get_viewport_rect().size if is_inside_tree() else Vector2(1280.0, 720.0)
	return pos.x < vp_size.x * LEFT_JOYSTICK_ZONE_RATIO and pos.y >= TOP_HUD_CLEARANCE_PX


func _gui_input(event: InputEvent) -> void:
	if current_mode != ControlMode.JOYSTICK_FLOATING:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if active_touch_index == -1 and _is_in_joystick_spawn_zone(touch.position):
				active_touch_index = touch.index
				joystick_center = touch.position
				_show_floating_joystick_at(joystick_center)
		elif touch.index == active_touch_index:
			_reset_joystick_input()

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == active_touch_index:
			_update_joystick_knob(drag.position)

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if active_touch_index == -1 and _is_in_joystick_spawn_zone(mb.position):
					active_touch_index = 999
					joystick_center = mb.position
					_show_floating_joystick_at(joystick_center)
			elif active_touch_index == 999:
				_reset_joystick_input()

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if active_touch_index == 999:
			_update_joystick_knob(mm.position)


func _show_floating_joystick_at(pos: Vector2) -> void:
	var f_root := get_floating_root()
	if not is_instance_valid(f_root):
		return
	f_root.position = pos - Vector2(48.0, 48.0)
	f_root.visible = true
	var knob := get_joystick_knob()
	if is_instance_valid(knob):
		knob.position = Vector2(24.0, 24.0)


func _update_joystick_knob(touch_pos: Vector2) -> void:
	var knob := get_joystick_knob()
	if not is_instance_valid(knob):
		return
	var offset: Vector2 = touch_pos - joystick_center
	var dist: float = offset.length()
	if dist > JOYSTICK_MAX_RADIUS:
		offset = offset.normalized() * JOYSTICK_MAX_RADIUS
	knob.position = Vector2(24.0, 24.0) + offset

	var new_dir := Vector2i.ZERO
	if dist > JOYSTICK_DEAD_ZONE:
		if absf(offset.x) > absf(offset.y):
			new_dir = Vector2i(signi(offset.x), 0)
		else:
			new_dir = Vector2i(0, signi(offset.y))

	if new_dir != current_virtual_dir:
		current_virtual_dir = new_dir
		direction_changed.emit(current_virtual_dir)


func _reset_joystick_input() -> void:
	active_touch_index = -1
	var f_root := get_floating_root()
	if is_instance_valid(f_root):
		f_root.visible = false
	if current_virtual_dir != Vector2i.ZERO:
		current_virtual_dir = Vector2i.ZERO
		direction_changed.emit(Vector2i.ZERO)
