class_name OverworldNpc2D
extends StaticBody2D

## Interactive Overworld NPC node with facing direction turn-to-player,
## Bold-Ink sprite region rendering, and optional floating quest badge `!`.

const NPC_SHEET_TEX: Texture2D = preload("res://assets/pixel/npc_overworld_sheet.png")
const BUBBLES_TEX: Texture2D = preload("res://assets/pixel/wild_critter_bubbles.png")
const SPRITE_W: int = 32
const SPRITE_H: int = 48
const DIR_COL_MAP := {"DOWN": 0, "UP": 1, "LEFT": 2, "RIGHT": 3}

var npc_id: String = ""
var row_idx: int = 0
var facing_name: String = "DOWN"
var sprite_node: Sprite2D
var quest_badge: Sprite2D
var bob_clock: float = 0.0
var idle_clock: float = randf() * TAU
var _quest_state: String = "NONE"


## Configures NPC collision, sprite atlas row, initial facing, and quest indicator node.
func setup(p_npc_id: String, p_row_idx: int, p_facing: String, world_pos: Vector2) -> void:
	npc_id = p_npc_id
	row_idx = p_row_idx
	facing_name = p_facing if DIR_COL_MAP.has(p_facing) else "DOWN"
	position = world_pos

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(20.0, 14.0)
	col.shape = rect
	col.position = Vector2(0.0, 6.0)
	add_child(col)

	sprite_node = Sprite2D.new()
	sprite_node.texture = NPC_SHEET_TEX
	sprite_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_node.region_enabled = true
	sprite_node.offset = Vector2(0.0, -10.0)
	add_child(sprite_node)

	quest_badge = Sprite2D.new()
	quest_badge.texture = BUBBLES_TEX
	quest_badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	quest_badge.region_enabled = true
	quest_badge.region_rect = Rect2(0, 0, 32, 32)
	quest_badge.position = Vector2(0.0, -40.0)
	quest_badge.visible = false
	add_child(quest_badge)

	_apply_facing()


## Rotates NPC sprite facing smoothly toward the target world position (e.g. player).
func face_toward(target_world_pos: Vector2) -> void:
	var diff: Vector2 = target_world_pos - global_position
	if absf(diff.x) > absf(diff.y):
		facing_name = "RIGHT" if diff.x > 0.0 else "LEFT"
	else:
		facing_name = "DOWN" if diff.y >= 0.0 else "UP"
	_apply_facing()


## Toggles visibility of the floating `!` quest marker above this NPC.
func set_has_active_quest(active: bool) -> void:
	set_quest_state("AVAILABLE" if active else "NONE")


## Sets NPC quest marker state ("NONE", "AVAILABLE", "READY", or "HEART_READY").
func set_quest_state(state_kind: String) -> void:
	_quest_state = state_kind
	if is_instance_valid(quest_badge):
		quest_badge.visible = (state_kind != "NONE")
		if state_kind == "READY":
			quest_badge.region_rect = Rect2(0, 0, 32, 32)
			quest_badge.modulate = Color(0.32, 0.96, 0.52, 1.0)
		elif state_kind == "HEART_READY":
			quest_badge.region_rect = Rect2(96, 32, 32, 32)
			quest_badge.modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			quest_badge.region_rect = Rect2(0, 0, 32, 32)
			quest_badge.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _process(delta: float) -> void:
	idle_clock += delta * 2.4
	if is_instance_valid(sprite_node):
		var breath: float = 0.5 + 0.5 * sin(idle_clock)
		sprite_node.scale = Vector2(lerpf(1.01, 0.99, breath), lerpf(0.98, 1.02, breath))
	if is_instance_valid(quest_badge) and quest_badge.visible:
		var spd: float = 6.2 if _quest_state == "READY" else (5.0 if _quest_state == "HEART_READY" else 4.2)
		bob_clock += delta * spd
		quest_badge.position.y = -40.0 + sin(bob_clock) * 2.5


func _apply_facing() -> void:
	if is_instance_valid(sprite_node):
		var col_idx: int = int(DIR_COL_MAP.get(facing_name, 0))
		sprite_node.region_rect = Rect2(col_idx * SPRITE_W, row_idx * SPRITE_H, SPRITE_W, SPRITE_H)
