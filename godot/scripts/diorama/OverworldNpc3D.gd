class_name OverworldNpc3D
extends StaticBody3D

## Interactive 3D billboard NPC sprite rendering crisp 32x48 villagers with shadowed
## grounding, breathing motion, player-facing rotation, and floating quest/heart badges.

const ShadowHelper = preload("res://scripts/diorama/BlobShadow3DHelper.gd")
const NPC_SHEET_TEX: Texture2D = preload("res://assets/pixel/npc_overworld_sheet.png")
const BUBBLES_TEX: Texture2D = preload("res://assets/pixel/wild_critter_bubbles.png")

const PIXEL_SCALE_M: float = 0.032
const SPRITE_H_PX: int = 48
const DIR_COL_MAP := {"DOWN": 0, "UP": 1, "LEFT": 2, "RIGHT": 3}

var npc_id: String = ""
var row_idx: int = 0
var facing_name: String = "DOWN"
var sprite_node: Sprite3D
var quest_badge: Sprite3D
var lantern_halo: Sprite3D = null
var bob_clock: float = 0.0
var idle_clock: float = randf() * TAU
var _gaze_clock: float = randf() * 4.0
var _quest_state: String = "NONE"


## Configures 3D collider, 32x48 villager Sprite3D billboard, ground shadow, and quest marker.
func setup(p_npc_id: String, p_row_idx: int, p_facing: String, world_pos: Vector3) -> void:
	npc_id = p_npc_id
	row_idx = p_row_idx
	facing_name = p_facing if DIR_COL_MAP.has(p_facing) else "DOWN"
	position = world_pos

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.30
	cap.height = 1.0
	col.shape = cap
	col.position = Vector3(0.0, 0.50, 0.0)
	add_child(col)

	sprite_node = Sprite3D.new()
	sprite_node.name = "NpcSprite3D"
	sprite_node.texture = NPC_SHEET_TEX
	sprite_node.hframes = 4
	sprite_node.vframes = 6
	sprite_node.pixel_size = PIXEL_SCALE_M
	sprite_node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite_node.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite_node.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite_node.shaded = true
	sprite_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sprite_node.position = Vector3(0.0, float(SPRITE_H_PX) * PIXEL_SCALE_M * 0.46, 0.0)
	add_child(sprite_node)

	ShadowHelper.attach_shadow(self, 1.0, 0.04)

	quest_badge = Sprite3D.new()
	quest_badge.name = "QuestBadge3D"
	quest_badge.texture = BUBBLES_TEX
	quest_badge.hframes = 4
	quest_badge.vframes = 2
	quest_badge.pixel_size = 0.025
	quest_badge.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	quest_badge.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	quest_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	quest_badge.shaded = false
	quest_badge.position = Vector3(0.0, 1.72, 0.0)
	quest_badge.visible = false
	add_child(quest_badge)

	if npc_id == "NPC_laksmi":
		lantern_halo = ShadowHelper.attach_shadow(self, 1.35, 0.52)
		lantern_halo.name = "LaksmiLanternAura"
		lantern_halo.axis = Vector3.AXIS_Z
		lantern_halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lantern_halo.modulate = Color(0.45, 0.98, 0.68, 0.42)

	_apply_facing()


## Turns villager Sprite3D facing toward target 3D position on XZ plane.
func face_toward_3d(target_pos: Vector3) -> void:
	var diff: Vector3 = target_pos - global_position
	if absf(diff.x) > absf(diff.z):
		facing_name = "RIGHT" if diff.x > 0.0 else "LEFT"
	else:
		facing_name = "DOWN" if diff.z >= 0.0 else "UP"
	_apply_facing()


## Sets floating exclamation or heart indicator state above NPC head.
func set_quest_state(state_kind: String) -> void:
	_quest_state = state_kind
	if is_instance_valid(quest_badge):
		quest_badge.visible = (state_kind != "NONE")
		if state_kind == "READY":
			quest_badge.frame_coords = Vector2i(0, 0)
			quest_badge.modulate = Color(0.32, 0.96, 0.52, 1.0)
		elif state_kind == "HEART_READY":
			quest_badge.frame_coords = Vector2i(3, 1)
			quest_badge.modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			quest_badge.frame_coords = Vector2i(0, 0)
			quest_badge.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _process(delta: float) -> void:
	idle_clock += delta * 2.4
	if is_instance_valid(sprite_node):
		var breath: float = 0.5 + 0.5 * sin(idle_clock)
		sprite_node.scale = Vector3(lerpf(1.01, 0.99, breath), lerpf(0.98, 1.02, breath), 1.0)
	if is_instance_valid(lantern_halo):
		lantern_halo.modulate.a = 0.32 + 0.16 * (0.5 + 0.5 * sin(idle_clock * 1.4))
	_gaze_clock += delta
	if _gaze_clock >= 6.5:
		_gaze_clock = 0.0
		facing_name = "LEFT" if facing_name == "DOWN" else ("RIGHT" if facing_name == "LEFT" else "DOWN")
		_apply_facing()
	if is_instance_valid(quest_badge) and quest_badge.visible:
		var spd: float = 6.2 if _quest_state == "READY" else (5.0 if _quest_state == "HEART_READY" else 4.2)
		bob_clock += delta * spd
		quest_badge.position.y = 1.72 + sin(bob_clock) * 0.08


func _apply_facing() -> void:
	if is_instance_valid(sprite_node):
		var col_idx: int = int(DIR_COL_MAP.get(facing_name, 0))
		sprite_node.frame_coords = Vector2i(col_idx, clampi(row_idx, 0, 5))
