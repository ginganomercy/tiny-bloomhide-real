extends SceneTree

## Headless verification suite for Sprint 7 Pixel Overworld Assets & VALLEY_HUB Map JSON.

func _fail(msg: String) -> void:
	push_error("VERIFY_SPRINT7_FAIL: " + msg)
	quit(1)


func _init() -> void:
	var expected_textures := {
		"res://assets/pixel/overworld_tileset.png": Vector2i(256, 96),
		"res://assets/pixel/player_naturalist_sheet.png": Vector2i(128, 192),
		"res://assets/pixel/npc_overworld_sheet.png": Vector2i(128, 288),
		"res://assets/pixel/wild_critter_bubbles.png": Vector2i(128, 64)
	}
	for res_path in expected_textures.keys():
		if not FileAccess.file_exists(res_path):
			_fail("Missing pixel asset: " + res_path)
			return
		var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
		if img == null or img.is_empty():
			_fail("Failed loading pixel PNG: " + res_path)
			return
		var exp_size: Vector2i = expected_textures[res_path]
		if img.get_width() != exp_size.x or img.get_height() != exp_size.y:
			_fail("Unexpected size for %s: got (%d,%d), expected (%d,%d)" % [res_path, img.get_width(), img.get_height(), exp_size.x, exp_size.y])
			return
		if img.get_width() % 32 != 0 or img.get_height() % 32 != 0:
			_fail("Pixel asset dimensions not multiples of 32: " + res_path)
			return

	var map_path := "res://data/overworld_maps.json"
	if not FileAccess.file_exists(map_path):
		_fail("Missing " + map_path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(map_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		_fail("Invalid JSON in overworld_maps.json")
		return
	var map_root: Dictionary = parsed as Dictionary
	if int(map_root.get("tileSizePx", 0)) != 32:
		_fail("Expected tileSizePx == 32")
		return

	var valley: Dictionary = map_root.get("maps", {}).get("VALLEY_HUB", {})
	var w: int = int(valley.get("widthTiles", 0))
	var h: int = int(valley.get("heightTiles", 0))
	if w != 40 or h != 26:
		_fail("Expected VALLEY_HUB 40x26, got %dx%d" % [w, h])
		return

	var coll: Array = valley.get("collisionGrid", [])
	var ground: Array = valley.get("groundLayer", [])
	var decor: Array = valley.get("decorLayer", [])
	if coll.size() != h or ground.size() != h or decor.size() != h:
		_fail("Layer row count mismatch with heightTiles=%d" % h)
		return
	for yy in range(h):
		if (coll[yy] as Array).size() != w or (ground[yy] as Array).size() != w or (decor[yy] as Array).size() != w:
			_fail("Layer column count mismatch at row %d" % yy)
			return

	var spawn: Array = valley.get("spawnTile", [])
	var sx: int = int(spawn[0])
	var sy: int = int(spawn[1])
	if sx < 0 or sx >= w or sy < 0 or sy >= h or int((coll[sy] as Array)[sx]) != 0:
		_fail("Spawn tile (%d,%d) invalid or blocked" % [sx, sy])
		return

	var portals: Array = valley.get("portals", [])
	if portals.size() < 2:
		_fail("Expected >= 2 portals (Terrarium & Lab/Shop)")
		return
	for p_raw in portals:
		var p: Dictionary = p_raw as Dictionary
		var pt: Array = p.get("tile", [])
		var px: int = int(pt[0])
		var py: int = int(pt[1])
		if px < 0 or px >= w or py < 0 or py >= h or int((coll[py] as Array)[px]) != 0:
			_fail("Portal %s tile (%d,%d) out of bounds or blocked" % [str(p.get("id", "")), px, py])
			return

	var zones: Array = valley.get("encounterZones", [])
	if zones.size() != 5:
		_fail("Expected 5 biome encounterZones in VALLEY_HUB")
		return
	for z_raw in zones:
		var z: Dictionary = z_raw as Dictionary
		var r: Array = z.get("rectTiles", [])
		if int(r[0]) < 0 or int(r[1]) < 0 or int(r[0]) + int(r[2]) > w or int(r[1]) + int(r[3]) > h:
			_fail("EncounterZone %s out of map bounds" % str(z.get("zoneId", "")))
			return

	var npcs: Array = valley.get("npcSpawns", [])
	if npcs.size() < 4:
		_fail("Expected 4 NPC spawns in VALLEY_HUB")
		return

	print("SPRINT_7_PIXEL_ASSETS_AND_MAP_OK")
	quit(0)
