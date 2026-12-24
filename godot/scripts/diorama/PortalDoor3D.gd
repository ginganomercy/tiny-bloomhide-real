class_name PortalDoor3D
extends Area3D

## Physical 3D doorway Area3D connecting VALLEY_HUB buildings to Terrarium or Lab scenes.

signal portal_triggered(portal_data: Dictionary)

const BUBBLES_TEX: Texture2D = preload("res://assets/pixel/wild_critter_bubbles.png")

var portal_data: Dictionary = {}
var arrow_sprite: Sprite3D
var bob_t: float = 0.0


## Configures 3D trigger collider and floating portal guide arrow above doorway threshold.
func setup(p_data: Dictionary, world_pos: Vector3) -> void:
	portal_data = p_data
	position = world_pos

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.75, 1.4, 0.70)
	col.shape = box
	col.position = Vector3(0.0, 0.7, 0.0)
	add_child(col)

	arrow_sprite = Sprite3D.new()
	arrow_sprite.texture = BUBBLES_TEX
	arrow_sprite.hframes = 4
	arrow_sprite.vframes = 2
	arrow_sprite.frame_coords = Vector2i(2, 1)
	arrow_sprite.pixel_size = 0.024
	arrow_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	arrow_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	arrow_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	arrow_sprite.shaded = false
	arrow_sprite.position = Vector3(0.0, 0.95, 0.0)
	add_child(arrow_sprite)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	bob_t += delta * 3.8
	if is_instance_valid(arrow_sprite):
		arrow_sprite.position.y = 0.95 + sin(bob_t) * 0.10


func _on_body_entered(body: Node3D) -> void:
	if body != null and body.is_in_group("player_overworld_3d"):
		portal_triggered.emit.call_deferred(portal_data)
