class_name OverworldWildCritter3D
extends Node3D

## 3D visual wild insect encounter indicator above tall grass with alert bubble and sneak response.

signal expired(critter: Node3D)

const ShadowHelper = preload("res://scripts/diorama/BlobShadow3DHelper.gd")
const BUBBLES_TEX: Texture2D = preload("res://assets/pixel/wild_critter_bubbles.png")

const CRITTER_PATIENCE_SEC: float = 8.0
const ALERT_RADIUS_M: float = 2.6
const BIOME_CRITTER_COL := {
	"SUNLIT_MEADOW": Vector2i(2, 0),
	"MOSSY_HOLLOW": Vector2i(3, 0),
	"ORCHID_MIST_RIDGE": Vector2i(0, 1),
	"LANTERN_MARSH": Vector2i(1, 1),
	"AMBER_CANOPY": Vector2i(0, 1),
}

var biome_id: String = "SUNLIT_MEADOW"
var bait_tag: String = ""
var patience_left: float = CRITTER_PATIENCE_SEC
var motion_clock: float = 0.0
var spawn_origin: Vector3 = Vector3.ZERO
var _player_ref: Node3D = null
var critter_sprite: Sprite3D
var alert_sprite: Sprite3D


## Mounts wild critter 3D sprite billboard, alert bubble, and optional reference to player node.
func setup(p_biome_id: String, p_bait_tag: String, world_pos: Vector3, player_node: Node3D = null) -> void:
	biome_id = p_biome_id
	bait_tag = p_bait_tag
	spawn_origin = world_pos
	position = world_pos
	_player_ref = player_node
	patience_left = CRITTER_PATIENCE_SEC
	motion_clock = randf() * TAU

	critter_sprite = Sprite3D.new()
	critter_sprite.texture = BUBBLES_TEX
	critter_sprite.hframes = 4
	critter_sprite.vframes = 2
	critter_sprite.frame_coords = BIOME_CRITTER_COL.get(biome_id, Vector2i(2, 0))
	critter_sprite.pixel_size = 0.028
	critter_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	critter_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	critter_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	critter_sprite.position = Vector3(0.0, 0.55, 0.0)
	add_child(critter_sprite)

	alert_sprite = Sprite3D.new()
	alert_sprite.texture = BUBBLES_TEX
	alert_sprite.hframes = 4
	alert_sprite.vframes = 2
	alert_sprite.frame_coords = Vector2i(0, 0)
	alert_sprite.pixel_size = 0.022
	alert_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alert_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	alert_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	alert_sprite.shaded = false
	alert_sprite.position = Vector3(0.0, 1.25, 0.0)
	add_child(alert_sprite)

	ShadowHelper.attach_shadow(self, 0.65, 0.04)


func _process(delta: float) -> void:
	motion_clock += delta
	var drain_mult: float = 1.0
	var escape_offset := Vector3.ZERO
	if is_instance_valid(_player_ref):
		var dist: float = spawn_origin.distance_to(_player_ref.global_position)
		if dist <= ALERT_RADIUS_M:
			var sneaking: bool = bool(_player_ref.get("is_sneaking"))
			if sneaking:
				drain_mult = 0.72
			else:
				drain_mult = 1.75
				var dir: Vector3 = (spawn_origin - _player_ref.global_position)
				dir.y = 0.0
				if dir.length_squared() > 0.01:
					escape_offset = dir.normalized() * (0.22 + 0.10 * absf(sin(motion_clock * 11.0)))

	patience_left -= delta * drain_mult
	var orbit := Vector3(cos(motion_clock * 2.4) * 0.35, sin(motion_clock * 4.5) * 0.12, sin(motion_clock * 1.8) * 0.25)
	position = spawn_origin + orbit + escape_offset
	if is_instance_valid(alert_sprite):
		alert_sprite.position.y = 1.22 + sin(motion_clock * 6.0) * 0.07
	if patience_left <= 0.0:
		expired.emit(self)
		queue_free()
