class_name World3DTextureFactory
extends RefCounted

## Generates and caches crisp 64x64 procedural Citampi-inspired architectural & botanical
## textures so 3D diorama roofs, awnings, stucco walls, glass mullions, and wood planks
## harmonize tightly with overworld_tileset.png and Pixel Chibi sprites.

const TEX_SIZE: int = 64
const INK_COL := Color(0.169, 0.129, 0.094, 1.0)
static var _cache: Dictionary = {}


## Returns cached ImageTexture for wavy terracotta roof shingles.
static func get_terracotta_roof_tex() -> ImageTexture:
	if _cache.has("terracotta"):
		return _cache["terracotta"] as ImageTexture
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var base := Color(0.72, 0.34, 0.22, 1.0)
	var hi := Color(0.84, 0.44, 0.30, 1.0)
	var shade := Color(0.48, 0.20, 0.13, 1.0)
	for yy in range(TEX_SIZE):
		var row_mod: int = yy % 16
		for xx in range(TEX_SIZE):
			var col_offset: int = 8 if (yy / 16) % 2 == 1 else 0
			var seam_x: int = (xx + col_offset) % 16
			var c: Color = base
			if row_mod >= 14 or seam_x == 0:
				c = shade
			elif row_mod <= 2:
				c = hi
			elif (xx + yy) % 7 == 0:
				c = base.darkened(0.08)
			img.set_pixel(xx, yy, c)
	return _store("terracotta", img)


## Returns cached ImageTexture for striped terracotta-and-cream Citampi shop awning.
static func get_striped_awning_tex() -> ImageTexture:
	if _cache.has("awning"):
		return _cache["awning"] as ImageTexture
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var terra := Color(0.68, 0.31, 0.20, 1.0)
	var cream := Color(0.95, 0.89, 0.76, 1.0)
	for yy in range(TEX_SIZE):
		for xx in range(TEX_SIZE):
			var is_terra: bool = (xx / 8) % 2 == 0
			var c: Color = terra if is_terra else cream
			if yy >= TEX_SIZE - 6:
				var arch: float = sin(float(xx % 8) / 8.0 * PI)
				if arch < 0.28:
					c = Color(0, 0, 0, 0)
				else:
					c = c.darkened(0.18)
			elif yy % 16 == 15:
				c = c.darkened(0.08)
			img.set_pixel(xx, yy, c)
	return _store("awning", img)


## Returns cached ImageTexture for warm cream timber-framed village cottage walls.
static func get_stucco_wall_tex() -> ImageTexture:
	if _cache.has("stucco"):
		return _cache["stucco"] as ImageTexture
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var plaster := Color(0.95, 0.90, 0.80, 1.0)
	var beam := Color(0.45, 0.29, 0.17, 1.0)
	var plinth := Color(0.62, 0.57, 0.50, 1.0)
	for yy in range(TEX_SIZE):
		for xx in range(TEX_SIZE):
			var c: Color = plaster
			if yy >= 50:
				c = plinth if ((xx + yy) % 11 != 0) else plinth.darkened(0.14)
			elif yy < 4 or yy in [48, 49] or xx < 4 or xx >= TEX_SIZE - 4:
				c = beam
			elif (xx * 3 + yy * 5) % 29 == 0:
				c = plaster.darkened(0.06)
			img.set_pixel(xx, yy, c)
	return _store("stucco", img)


## Returns cached ImageTexture for translucent Victorian Conservatory stained-mullion glass.
static func get_conservatory_glass_tex() -> ImageTexture:
	if _cache.has("glass"):
		return _cache["glass"] as ImageTexture
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var pane := Color(0.64, 0.88, 0.84, 0.66)
	var frame := Color(0.28, 0.19, 0.13, 0.98)
	var glint := Color(0.90, 0.98, 0.96, 0.85)
	for yy in range(TEX_SIZE):
		for xx in range(TEX_SIZE):
			var is_frame: bool = xx < 3 or xx >= TEX_SIZE - 3 or yy < 3 or yy >= TEX_SIZE - 3 or (xx % 32 <= 1) or (yy % 32 <= 1)
			if is_frame:
				img.set_pixel(xx, yy, frame)
			elif (xx - yy) in [6, 7] and xx > 10 and xx < 52:
				img.set_pixel(xx, yy, glint)
			else:
				img.set_pixel(xx, yy, pane)
	return _store("glass", img)


## Returns cached ImageTexture for mossy limestone masonry foundations and steps.
static func get_stone_masonry_tex() -> ImageTexture:
	if _cache.has("masonry"):
		return _cache["masonry"] as ImageTexture
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var stone := Color(0.58, 0.56, 0.51, 1.0)
	var mortar := Color(0.34, 0.32, 0.29, 1.0)
	var moss := Color(0.38, 0.60, 0.32, 1.0)
	for yy in range(TEX_SIZE):
		var row_offset: int = 16 if (yy / 16) % 2 == 1 else 0
		for xx in range(TEX_SIZE):
			var seam: bool = (yy % 16 <= 1) or ((xx + row_offset) % 32 <= 1)
			if seam:
				img.set_pixel(xx, yy, moss if (xx + yy) % 9 < 3 else mortar)
			elif yy < 5 and (xx % 7 < 3):
				img.set_pixel(xx, yy, moss)
			else:
				img.set_pixel(xx, yy, stone.lightened(0.06) if (xx + yy) % 5 == 0 else stone)
	return _store("masonry", img)


## Returns cached ImageTexture for carved cedar/merbau timber planks & bark grain.
static func get_timber_plank_tex() -> ImageTexture:
	if _cache.has("timber"):
		return _cache["timber"] as ImageTexture
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var wood := Color(0.54, 0.35, 0.20, 1.0)
	var grain := Color(0.42, 0.26, 0.14, 1.0)
	for yy in range(TEX_SIZE):
		for xx in range(TEX_SIZE):
			if yy % 16 == 0:
				img.set_pixel(xx, yy, INK_COL)
			elif (xx * 2 + yy * 7) % 19 == 0:
				img.set_pixel(xx, yy, grain)
			else:
				img.set_pixel(xx, yy, wood)
	return _store("timber", img)


## Helper constructing a crisp Pixel-Filtered StandardMaterial3D from cached procedural texture.
static func make_textured_mat(tex: Texture2D, rough: float = 0.85, alpha_mode: int = BaseMaterial3D.TRANSPARENCY_DISABLED) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = rough
	m.transparency = alpha_mode
	if alpha_mode == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		m.alpha_scissor_threshold = 0.45
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _store(key: String, img: Image) -> ImageTexture:
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
