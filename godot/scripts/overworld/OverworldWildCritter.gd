class_name OverworldWildCritter
extends Node2D

## Visual pixel wild insect indicator appearing over swaying tall grass with an `!` alert bubble.

signal expired(critter: OverworldWildCritter)

const MotionHelper = preload("res://scripts/overworld/OverworldCritterMotion.gd")
const BUBBLES_TEX: Texture2D = preload("res://assets/pixel/wild_critter_bubbles.png")
const CRITTER_PATIENCE_SEC: float = 8.0
const BIOME_CRITTER_COL := {
	"SUNLIT_MEADOW": Vector2i(2, 0),
	"MOSSY_HOLLOW": Vector2i(3, 0),
	"ORCHID_MIST_RIDGE": Vector2i(0, 1),
	"LANTERN_MARSH": Vector2i(1, 1),
	"AMBER_CANOPY": Vector2i(0, 1)
}

var biome_id: String = "SUNLIT_MEADOW"
var bait_tag: String = ""
var patience_left: float = CRITTER_PATIENCE_SEC
var bob_clock: float = 0.0
var motion_clock: float = 0.0
var spawn_origin: Vector2 = Vector2.ZERO
var _cached_player: PlayerOverworld2D = null
var critter_sprite: Sprite2D
var alert_sprite: Sprite2D
var rustle_sprite: Sprite2D


## Initializes the wild critter biome indicator and resets its visible patience timer.
func setup(p_biome_id: String, p_bait_tag: String, world_pos: Vector2) -> void:
	biome_id = p_biome_id
	bait_tag = p_bait_tag
	spawn_origin = world_pos
	position = world_pos
	patience_left = CRITTER_PATIENCE_SEC
	motion_clock = randf() * TAU
	_build_sprites()


func _build_sprites() -> void:
	rustle_sprite = Sprite2D.new()
	rustle_sprite.texture = BUBBLES_TEX
	rustle_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rustle_sprite.region_enabled = true
	rustle_sprite.region_rect = Rect2(32, 0, 32, 32)
	add_child(rustle_sprite)

	critter_sprite = Sprite2D.new()
	critter_sprite.texture = BUBBLES_TEX
	critter_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	critter_sprite.region_enabled = true
	var cell: Vector2i = BIOME_CRITTER_COL.get(biome_id, Vector2i(2, 0))
	critter_sprite.region_rect = Rect2(cell.x * 32, cell.y * 32, 32, 32)
	critter_sprite.position = Vector2(0, -4)
	add_child(critter_sprite)

	alert_sprite = Sprite2D.new()
	alert_sprite.texture = BUBBLES_TEX
	alert_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	alert_sprite.region_enabled = true
	alert_sprite.region_rect = Rect2(0, 0, 32, 32)
	alert_sprite.position = Vector2(0, -30)
	add_child(alert_sprite)


func _process(delta: float) -> void:
	if not is_instance_valid(_cached_player):
		_cached_player = MotionHelper.find_player_sibling(self)
	MotionHelper.step_critter(self, _cached_player, delta)
	if patience_left <= 0.0:
		expired.emit(self)
		queue_free()
