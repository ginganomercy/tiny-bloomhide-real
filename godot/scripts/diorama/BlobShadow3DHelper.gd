class_name BlobShadow3DHelper
extends RefCounted

## Generates and caches a soft dark elliptical ground-shadow Sprite3D beneath 3D actors.
## Complements real-time DirectionalLight3D shadows with consistent ambient grounding on ramps.

static var _cached_shadow_tex: ImageTexture = null


## Creates a flat ground-aligned shadow Sprite3D attached to host at local_y offset.
static func attach_shadow(host: Node3D, radius_scale: float = 1.0, local_y: float = 0.03) -> Sprite3D:
	if _cached_shadow_tex == null:
		_cached_shadow_tex = _build_radial_disc()
	var sh := Sprite3D.new()
	sh.name = "GroundBlobShadow"
	sh.texture = _cached_shadow_tex
	sh.pixel_size = 0.016 * radius_scale
	sh.axis = Vector3.AXIS_Y
	sh.shaded = false
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh.modulate = Color(1.0, 1.0, 1.0, 0.58)
	sh.position = Vector3(0.0, local_y, 0.0)
	host.add_child(sh)
	return sh


static func _build_radial_disc() -> ImageTexture:
	var sz: int = 48
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(sz * 0.5, sz * 0.5)
	for yy in range(sz):
		for xx in range(sz):
			var d: float = Vector2(float(xx) - center.x, (float(yy) - center.y) * 1.25).length() / (sz * 0.44)
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.8) * 0.72
			img.set_pixel(xx, yy, Color(0.11, 0.09, 0.07, a))
	return ImageTexture.create_from_image(img)
