class_name PlayerOverworld2D
extends CharacterBody2D

## Pokémon-style 4-directional pixel naturalist player controller.
## Supports keyboard (WASD/Arrows + Space/E + Shift) and mobile Virtual D-Pad
## with strict cardinal prioritization, walk cycle animation, and Y-sorted foot collider.

signal stepped_on_tile(tile_coords: Vector2i)
signal interacted_ahead(target_world_pos: Vector2, facing_dir: Vector2i)

const SPRITE_SHEET: Texture2D = preload("res://assets/pixel/player_naturalist_sheet.png")
const MOVE_SPEED_PX: float = 128.0
const SNEAK_SPEED_PX: float = 76.0
const MOVE_ACCEL_PX_PER_SEC2: float = 2400.0
const MOVE_DECEL_PX_PER_SEC2: float = 2600.0
const CAMERA_SMOOTHING_SPEED: float = 8.5
const TILE_SIZE_PX: float = 32.0
const SPRITE_W: int = 32
const SPRITE_H: int = 48
const ANIM_FPS: float = 8.0
const INTERACT_REACH_PX: float = 34.0

const DIR_ROW_MAP := {
	"DOWN": 0,
	"UP": 1,
	"LEFT": 2,
	"RIGHT": 3
}

var sprite_node: Sprite2D
var cam_node: Camera2D
var facing_name: String = "DOWN"
var facing_dir: Vector2i = Vector2i(0, 1)
var virtual_dir: Vector2i = Vector2i.ZERO
var is_sneaking: bool = false
var anim_clock: float = 0.0
var last_tile: Vector2i = Vector2i(-1, -1)


## Binds default overworld input actions, creates the sprite/camera nodes, and records the starting tile.
func _ready() -> void:
	_ensure_input_actions()
	_setup_visual_and_physics()
	last_tile = get_current_tile()


func _ensure_input_actions() -> void:
	var bindings := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E, KEY_SPACE, KEY_ENTER],
		"sneak": [KEY_SHIFT]
	}
	for action_name in bindings.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
			for kc in bindings[action_name]:
				var ev := InputEventKey.new()
				ev.keycode = kc
				InputMap.action_add_event(action_name, ev)


func _setup_visual_and_physics() -> void:
	if not is_instance_valid(sprite_node):
		sprite_node = Sprite2D.new()
		sprite_node.name = "PlayerSprite"
		sprite_node.texture = SPRITE_SHEET
		sprite_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite_node.region_enabled = true
		sprite_node.region_rect = Rect2(0, 0, SPRITE_W, SPRITE_H)
		sprite_node.offset = Vector2(0, -10)
		add_child(sprite_node)

	if get_node_or_null("FootCollider") == null:
		var col := CollisionShape2D.new()
		col.name = "FootCollider"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(18.0, 14.0)
		col.shape = rect
		col.position = Vector2(0.0, 6.0)
		add_child(col)

	if not is_instance_valid(cam_node):
		cam_node = Camera2D.new()
		cam_node.name = "OverworldCamera"
		cam_node.zoom = Vector2(2.0, 2.0)
		cam_node.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
		cam_node.position_smoothing_enabled = true
		cam_node.position_smoothing_speed = CAMERA_SMOOTHING_SPEED
		cam_node.enabled = true
		add_child(cam_node)

	_apply_sprite_frame(0)


## Clamps Camera2D boundaries to the active pixel map dimensions in pixels.
func configure_camera_limits(map_w_tiles: int, map_h_tiles: int) -> void:
	if is_instance_valid(cam_node):
		cam_node.limit_left = 0
		cam_node.limit_top = 0
		cam_node.limit_right = int(map_w_tiles * TILE_SIZE_PX)
		cam_node.limit_bottom = int(map_h_tiles * TILE_SIZE_PX)


## Updates player orientation from a cardinal direction name ("UP", "DOWN", "LEFT", "RIGHT").
func set_facing_by_name(p_name: String) -> void:
	facing_name = p_name if DIR_ROW_MAP.has(p_name) else "DOWN"
	match facing_name:
		"UP":
			facing_dir = Vector2i(0, -1)
		"LEFT":
			facing_dir = Vector2i(-1, 0)
		"RIGHT":
			facing_dir = Vector2i(1, 0)
		_:
			facing_dir = Vector2i(0, 1)
	_apply_sprite_frame(0)


## Sets virtual on-screen D-Pad/joystick directional input (Vector2i.ZERO stops movement).
func set_virtual_direction(dir: Vector2i) -> void:
	virtual_dir = dir


## Enables or disables stealth sneaking speed and encounter bonus.
func set_sneak_mode(enabled: bool) -> void:
	is_sneaking = enabled


## Emits interacted_ahead one tile in front of the player's current facing vector.
func trigger_interact() -> void:
	var target: Vector2 = global_position + Vector2(facing_dir) * INTERACT_REACH_PX
	interacted_ahead.emit(target, facing_dir)


## Converts current global position into 32x32 grid tile coordinates.
func get_current_tile() -> Vector2i:
	return Vector2i(int(floor(global_position.x / TILE_SIZE_PX)), int(floor(global_position.y / TILE_SIZE_PX)))


func _physics_process(delta: float) -> void:
	var move_dir: Vector2i = _read_cardinal_direction()
	var sneak_active: bool = is_sneaking or Input.is_action_pressed("sneak")
	var speed: float = SNEAK_SPEED_PX if sneak_active else MOVE_SPEED_PX

	if move_dir != Vector2i.ZERO:
		_update_facing(move_dir)
		velocity = velocity.move_toward(Vector2(move_dir) * speed, MOVE_ACCEL_PX_PER_SEC2 * delta)
		anim_clock += delta * (ANIM_FPS * (0.65 if sneak_active else 1.0))
		var step_col: int = int(floor(anim_clock)) % 4
		_apply_sprite_frame(step_col)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, MOVE_DECEL_PX_PER_SEC2 * delta)
		if velocity.length_squared() < 4.0:
			velocity = Vector2.ZERO
		anim_clock = 0.0
		_apply_sprite_frame(0)

	move_and_slide()

	var cur_tile: Vector2i = get_current_tile()
	if cur_tile != last_tile:
		last_tile = cur_tile
		stepped_on_tile.emit(cur_tile)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		trigger_interact()


func _read_cardinal_direction() -> Vector2i:
	if virtual_dir != Vector2i.ZERO:
		if virtual_dir.y != 0:
			return Vector2i(0, signi(virtual_dir.y))
		return Vector2i(signi(virtual_dir.x), 0)

	var kx: int = 0
	var ky: int = 0
	if Input.is_action_pressed("move_left"):
		kx -= 1
	if Input.is_action_pressed("move_right"):
		kx += 1
	if Input.is_action_pressed("move_up"):
		ky -= 1
	if Input.is_action_pressed("move_down"):
		ky += 1

	# Cardinal priority prevents diagonal corner-sliding
	if ky != 0:
		return Vector2i(0, ky)
	if kx != 0:
		return Vector2i(kx, 0)
	return Vector2i.ZERO


func _update_facing(dir: Vector2i) -> void:
	facing_dir = dir
	if dir.y < 0:
		facing_name = "UP"
	elif dir.y > 0:
		facing_name = "DOWN"
	elif dir.x < 0:
		facing_name = "LEFT"
	elif dir.x > 0:
		facing_name = "RIGHT"


func _apply_sprite_frame(col_step: int) -> void:
	if is_instance_valid(sprite_node):
		var row: int = int(DIR_ROW_MAP.get(facing_name, 0))
		sprite_node.region_rect = Rect2(col_step * SPRITE_W, row * SPRITE_H, SPRITE_W, SPRITE_H)
