class_name PlayerOverworld3D
extends CharacterBody3D

## HD-2D 4-directional Pixel Chibi naturalist player controller using Sprite3D billboard.
## Climbs 3D terraced terrain slopes seamlessly and preserves 2D D-pad & interaction contracts.

signal stepped_on_tile(tile_coords: Vector2i)
signal interacted_ahead(target_world_2d: Vector2, facing_dir: Vector2i)

const ShadowHelper = preload("res://scripts/diorama/BlobShadow3DHelper.gd")
const SPRITE_SHEET: Texture2D = preload("res://assets/pixel/player_naturalist_sheet.png")

const MOVE_SPEED_MPS: float = 4.1
const SNEAK_SPEED_MPS: float = 2.4
const MOVE_ACCEL: float = 34.0
const MOVE_DECEL: float = 38.0
const GRAVITY_MPS2: float = 24.0
const ANIM_FPS: float = 8.0
const PIXEL_SCALE_M: float = 0.032
const SPRITE_W: int = 32
const SPRITE_H: int = 48
const TILE_SIZE_PX: float = 32.0
const INTERACT_REACH_M: float = 1.15

const DIR_ROW_MAP := {"DOWN": 0, "UP": 1, "LEFT": 2, "RIGHT": 3}

var sprite_node: Sprite3D
var facing_name: String = "DOWN"
var facing_dir: Vector2i = Vector2i(0, 1)
var virtual_dir: Vector2i = Vector2i.ZERO
var is_sneaking: bool = false
var anim_clock: float = 0.0
var last_tile: Vector2i = Vector2i(-1, -1)


## Initializes input bindings, Pixel Chibi Sprite3D, capsule slope collider, and ground shadow.
func _ready() -> void:
	_ensure_input_actions()
	floor_stop_on_slope = true
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.45
	_setup_visual_and_physics()
	last_tile = get_current_tile()


func _ensure_input_actions() -> void:
	var bindings := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E, KEY_SPACE, KEY_ENTER],
		"sneak": [KEY_SHIFT],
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
		sprite_node = Sprite3D.new()
		sprite_node.name = "PlayerSprite3D"
		sprite_node.texture = SPRITE_SHEET
		sprite_node.hframes = 4
		sprite_node.vframes = 4
		sprite_node.pixel_size = PIXEL_SCALE_M
		sprite_node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite_node.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite_node.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite_node.shaded = true
		sprite_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sprite_node.position = Vector3(0.0, float(SPRITE_H) * PIXEL_SCALE_M * 0.46, 0.0)
		add_child(sprite_node)

	if get_node_or_null("FootCapsule") == null:
		var col := CollisionShape3D.new()
		col.name = "FootCapsule"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.28
		cap.height = 0.95
		col.shape = cap
		col.position = Vector3(0.0, 0.48, 0.0)
		add_child(col)

	if get_node_or_null("GroundBlobShadow") == null:
		ShadowHelper.attach_shadow(self, 1.0, 0.04)

	_apply_sprite_frame(0)


## Sets player facing direction from cardinal string ("UP", "DOWN", "LEFT", "RIGHT").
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


## Sets virtual D-Pad/joystick directional vector.
func set_virtual_direction(dir: Vector2i) -> void:
	virtual_dir = dir


## Enables or disables stealth movement speed & critter approach mode.
func set_sneak_mode(enabled: bool) -> void:
	is_sneaking = enabled


## Emits interaction target converted to legacy 2D pixel space ahead of facing vector.
func trigger_interact() -> void:
	var ahead_3d: Vector3 = global_position + Vector3(float(facing_dir.x), 0.0, float(facing_dir.y)) * INTERACT_REACH_M
	interacted_ahead.emit(Vector2(ahead_3d.x * TILE_SIZE_PX, ahead_3d.z * TILE_SIZE_PX), facing_dir)


## Returns integer tile grid coordinate on the 40x26 map.
func get_current_tile() -> Vector2i:
	return Vector2i(int(floor(global_position.x)), int(floor(global_position.z)))


## Returns equivalent 2D pixel position for seamless save parity and distance queries.
func get_pixel_pos_2d() -> Vector2:
	return Vector2(global_position.x * TILE_SIZE_PX, global_position.z * TILE_SIZE_PX)


func _physics_process(delta: float) -> void:
	var move_dir: Vector2i = _read_cardinal_direction()
	var sneak_active: bool = is_sneaking or Input.is_action_pressed("sneak")
	var speed: float = SNEAK_SPEED_MPS if sneak_active else MOVE_SPEED_MPS

	if not is_on_floor():
		velocity.y -= GRAVITY_MPS2 * delta
	else:
		velocity.y = 0.0

	if move_dir != Vector2i.ZERO:
		_update_facing(move_dir)
		velocity.x = move_toward(velocity.x, float(move_dir.x) * speed, MOVE_ACCEL * delta)
		velocity.z = move_toward(velocity.z, float(move_dir.y) * speed, MOVE_ACCEL * delta)
		anim_clock += delta * (ANIM_FPS * (0.65 if sneak_active else 1.0))
		_apply_sprite_frame(int(floor(anim_clock)) % 4)
	else:
		velocity.x = move_toward(velocity.x, 0.0, MOVE_DECEL * delta)
		velocity.z = move_toward(velocity.z, 0.0, MOVE_DECEL * delta)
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
		sprite_node.frame_coords = Vector2i(col_step, row)
