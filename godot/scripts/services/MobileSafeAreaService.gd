extends Node

## Autoload service managing display cutouts, notches, dynamic safe-area margins,
## multi-aspect ratio adjustments, and universal mobile touch feedback micro-animations.

signal safe_area_changed(insets: Dictionary)

const SAFE_CORNER_BASE_H_PX: int = 28
const SAFE_CORNER_BASE_V_PX: int = 18
const DEFAULT_BASE_MARGIN_LEFT: int = SAFE_CORNER_BASE_H_PX
const DEFAULT_BASE_MARGIN_TOP: int = SAFE_CORNER_BASE_V_PX
const DEFAULT_BASE_MARGIN_RIGHT: int = SAFE_CORNER_BASE_H_PX
const DEFAULT_BASE_MARGIN_BOTTOM: int = SAFE_CORNER_BASE_V_PX

const BUTTON_PRESS_SCALE: Vector2 = Vector2(0.96, 0.96)
const BUTTON_NORMAL_SCALE: Vector2 = Vector2(1.0, 1.0)
const ANIMATION_DURATION_SEC: float = 0.08

var current_insets: Dictionary = {
	"left": 0,
	"top": 0,
	"right": 0,
	"bottom": 0
}

var registered_margins: Array = []
var simulated_notch_insets: Dictionary = {
	"left": 0,
	"top": 0,
	"right": 0,
	"bottom": 0
}


## Connects viewport resize/node lifecycle hooks and initializes display safe-area insets.
func _ready() -> void:
	_enforce_mobile_landscape_orientation()
	_update_safe_area()
	var vp := get_viewport()
	if vp:
		vp.size_changed.connect(_on_viewport_size_changed)
	get_tree().node_added.connect(_on_node_added)
	register_touch_feedback(get_tree().root)


## Ensures mobile devices lock to Sensor Landscape immediately at startup regardless of initial sensor tilt.
func _enforce_mobile_landscape_orientation() -> void:
	if OS.get_name() in ["Android", "iOS"]:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)


func _on_viewport_size_changed() -> void:
	_update_safe_area()


func _update_safe_area() -> void:
	var window_size: Vector2i = DisplayServer.window_get_size()
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()

	var scale_x: float = 1.0
	var scale_y: float = 1.0
	var vp := get_viewport()
	if vp and window_size.x > 0 and window_size.y > 0:
		var vis_size: Vector2 = vp.get_visible_rect().size
		if vis_size.x > 0.0 and vis_size.y > 0.0:
			scale_x = vis_size.x / float(window_size.x)
			scale_y = vis_size.y / float(window_size.y)

	var left: int = int(round(float(maxi(0, safe_rect.position.x)) * scale_x))
	var top: int = int(round(float(maxi(0, safe_rect.position.y)) * scale_y))
	var right: int = 0
	var bottom: int = 0

	if window_size.x > 0 and window_size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
		var phys_right: int = maxi(0, window_size.x - (safe_rect.position.x + safe_rect.size.x))
		var phys_bottom: int = maxi(0, window_size.y - (safe_rect.position.y + safe_rect.size.y))
		right = int(round(float(phys_right) * scale_x))
		bottom = int(round(float(phys_bottom) * scale_y))

	# Blend simulated insets (useful for mobile preview & unit testing)
	current_insets = {
		"left": maxi(left, int(simulated_notch_insets.get("left", 0))),
		"top": maxi(top, int(simulated_notch_insets.get("top", 0))),
		"right": maxi(right, int(simulated_notch_insets.get("right", 0))),
		"bottom": maxi(bottom, int(simulated_notch_insets.get("bottom", 0)))
	}

	_reapply_all_registered_margins()
	safe_area_changed.emit(current_insets)


## Overrides simulated hardware notch/cutout insets (primarily for preview and testing).
func set_simulated_notch(left: int, top: int, right: int, bottom: int) -> void:
	simulated_notch_insets = {
		"left": maxi(0, left),
		"top": maxi(0, top),
		"right": maxi(0, right),
		"bottom": maxi(0, bottom)
	}
	_update_safe_area()


## Clears simulated notch insets and restores OS display cutout metrics.
func clear_simulated_notch() -> void:
	simulated_notch_insets = {"left": 0, "top": 0, "right": 0, "bottom": 0}
	_update_safe_area()


## Returns a defensive copy of the active safe-area pixel insets dictionary.
func get_safe_area_insets() -> Dictionary:
	return current_insets.duplicate()


## Registers a MarginContainer and applies base padding plus hardware safe-area insets.
func apply_safe_area_to_margin(
	margin_node: MarginContainer,
	base_left: int = DEFAULT_BASE_MARGIN_LEFT,
	base_top: int = DEFAULT_BASE_MARGIN_TOP,
	base_right: int = DEFAULT_BASE_MARGIN_RIGHT,
	base_bottom: int = DEFAULT_BASE_MARGIN_BOTTOM
) -> void:
	if not is_instance_valid(margin_node):
		return

	var final_left: int = base_left + int(current_insets.get("left", 0))
	var final_top: int = base_top + int(current_insets.get("top", 0))
	var final_right: int = base_right + int(current_insets.get("right", 0))
	var final_bottom: int = base_bottom + int(current_insets.get("bottom", 0))

	margin_node.add_theme_constant_override("margin_left", final_left)
	margin_node.add_theme_constant_override("margin_top", final_top)
	margin_node.add_theme_constant_override("margin_right", final_right)
	margin_node.add_theme_constant_override("margin_bottom", final_bottom)

	for entry in registered_margins:
		if entry["ref"].get_ref() == margin_node:
			entry["base_left"] = base_left
			entry["base_top"] = base_top
			entry["base_right"] = base_right
			entry["base_bottom"] = base_bottom
			return

	registered_margins.append({
		"ref": weakref(margin_node),
		"base_left": base_left,
		"base_top": base_top,
		"base_right": base_right,
		"base_bottom": base_bottom
	})


func _reapply_all_registered_margins() -> void:
	var alive: Array = []
	for entry in registered_margins:
		var node: MarginContainer = entry["ref"].get_ref() as MarginContainer
		if is_instance_valid(node):
			var final_left: int = int(entry["base_left"]) + int(current_insets.get("left", 0))
			var final_top: int = int(entry["base_top"]) + int(current_insets.get("top", 0))
			var final_right: int = int(entry["base_right"]) + int(current_insets.get("right", 0))
			var final_bottom: int = int(entry["base_bottom"]) + int(current_insets.get("bottom", 0))

			node.add_theme_constant_override("margin_left", final_left)
			node.add_theme_constant_override("margin_top", final_top)
			node.add_theme_constant_override("margin_right", final_right)
			node.add_theme_constant_override("margin_bottom", final_bottom)
			alive.append(entry)
	registered_margins = alive


## Recursively attaches press micro-animation feedback to Buttons and safe-area margins under root.
func register_touch_feedback(root: Node) -> void:
	if not is_instance_valid(root):
		return
	if root is Button:
		_setup_button_feedback(root as Button)
	elif root is MarginContainer:
		_check_and_register_margin(root as MarginContainer)
	for child in root.get_children():
		register_touch_feedback(child)


func _on_node_added(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node is Button:
		_setup_button_feedback(node as Button)
	elif node is MarginContainer:
		_check_and_register_margin(node as MarginContainer)


func _check_and_register_margin(mc: MarginContainer) -> void:
	if mc.is_in_group("safe_area_margins") or mc.name in ["Margin", "TopMargin", "BottomMargin", "FooterContainer"]:
		var b_l: int = maxi(mc.get_theme_constant("margin_left"), SAFE_CORNER_BASE_H_PX)
		var b_t: int = mc.get_theme_constant("margin_top")
		var b_r: int = maxi(mc.get_theme_constant("margin_right"), SAFE_CORNER_BASE_H_PX)
		var b_b: int = mc.get_theme_constant("margin_bottom")
		if mc.name not in ["BottomMargin", "FooterContainer"]:
			b_t = maxi(b_t, SAFE_CORNER_BASE_V_PX)
		if mc.name != "TopMargin":
			b_b = maxi(b_b, SAFE_CORNER_BASE_V_PX)
		apply_safe_area_to_margin(mc, b_l, b_t, b_r, b_b)


func _setup_button_feedback(btn: Button) -> void:
	if not is_instance_valid(btn):
		return
	if not btn.resized.is_connected(_update_button_pivot):
		btn.resized.connect(_update_button_pivot.bind(btn))
	_update_button_pivot(btn)

	if not btn.button_down.is_connected(_on_btn_down):
		btn.button_down.connect(_on_btn_down.bind(btn))
	if not btn.button_up.is_connected(_on_btn_up):
		btn.button_up.connect(_on_btn_up.bind(btn))
	if not btn.pressed.is_connected(_on_btn_pressed):
		btn.pressed.connect(_on_btn_pressed.bind(btn))


func _update_button_pivot(btn: Button) -> void:
	if is_instance_valid(btn):
		btn.pivot_offset = btn.size * 0.5


func _tween_button_scale(btn: Button, target_scale: Vector2, trans_type: Tween.TransitionType) -> void:
	if not is_instance_valid(btn):
		return
	if btn.has_meta("_scale_tween"):
		var prev_tw: Variant = btn.get_meta("_scale_tween")
		if prev_tw is Tween and (prev_tw as Tween).is_valid():
			(prev_tw as Tween).kill()
	_update_button_pivot(btn)
	var tw := btn.create_tween()
	btn.set_meta("_scale_tween", tw)
	tw.tween_property(btn, "scale", target_scale, ANIMATION_DURATION_SEC).set_trans(trans_type).set_ease(Tween.EASE_OUT)


func _on_btn_down(btn: Button) -> void:
	_tween_button_scale(btn, BUTTON_PRESS_SCALE, Tween.TRANS_QUAD)


func _on_btn_up(btn: Button) -> void:
	_tween_button_scale(btn, BUTTON_NORMAL_SCALE, Tween.TRANS_BACK)


func _on_btn_pressed(_btn: Button) -> void:
	var audio := get_node_or_null("/root/AudioFeedbackService")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("UI_TAP")
