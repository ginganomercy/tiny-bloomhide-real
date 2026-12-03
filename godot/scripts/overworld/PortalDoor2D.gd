class_name PortalDoor2D
extends Area2D

## Physical doorway Area2D connecting Pixel Overworld buildings to TerrariumMain or BreedingShop.

signal portal_triggered(portal_data: Dictionary)

const BUBBLES_TEX: Texture2D = preload("res://assets/pixel/wild_critter_bubbles.png")

var portal_data: Dictionary = {}
var arrow_sprite: Sprite2D
var bob_t: float = 0.0


## Configures doorway trigger bounds, floating portal indicator sprite, and collision signal.
func setup(p_data: Dictionary, world_pos: Vector2) -> void:
	portal_data = p_data
	position = world_pos

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(22.0, 18.0)
	col.shape = rect
	add_child(col)

	arrow_sprite = Sprite2D.new()
	arrow_sprite.texture = BUBBLES_TEX
	arrow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrow_sprite.region_enabled = true
	arrow_sprite.region_rect = Rect2(64, 32, 32, 32)
	arrow_sprite.position = Vector2(0, -18)
	add_child(arrow_sprite)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	bob_t += delta * 3.8
	if is_instance_valid(arrow_sprite):
		arrow_sprite.position.y = -18.0 + sin(bob_t) * 2.5


func _on_body_entered(body: Node2D) -> void:
	if body is PlayerOverworld2D:
		portal_triggered.emit.call_deferred(portal_data)
