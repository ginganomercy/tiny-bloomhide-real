class_name World3DElevationMap
extends RefCounted

## Deterministic 3-tier HD-2D diorama heightfield & 2D-to-3D coordinate bridge for VALLEY_HUB.
## Converts 40x26 tile coordinates (32 px/tile) into 1.0 m/tile continuous terrain elevations
## with carved stream basins, timber decks, and smooth walkable ramps between biome plateaus.

const TILE_SIZE_PX: float = 32.0
const METERS_PER_TILE: float = 1.0

const ELEV_PATH_STONE_M: float = 0.0
const ELEV_DECK_PORCH_M: float = 0.14
const ELEV_MEADOW_M: float = 0.24
const ELEV_HOLLOW_M: float = -0.36
const ELEV_MARSH_M: float = -0.78
const ELEV_BRIDGE_M: float = -0.58
const ELEV_WATER_BED_M: float = -1.36
const ELEV_ORCHID_RIDGE_M: float = 1.35
const ELEV_AMBER_CANOPY_M: float = 1.85

const GROUND_WATER_TILE: int = 2
const GROUND_BRIDGE_TILE: int = 3
const GROUND_MOSS_TILE: int = 4
const GROUND_ORCHID_TILE: int = 5
const GROUND_MARSH_TILE: int = 6
const GROUND_DECK_TILE: int = 7


## Maps a 2D pixel coordinate (VALLEY_HUB) to its 3D world position on the terrain surface.
static func pixel_2d_to_world3d(pos_2d: Vector2, ground_layer: Array, extra_y: float = 0.0) -> Vector3:
	var wx: float = pos_2d.x / TILE_SIZE_PX * METERS_PER_TILE
	var wz: float = pos_2d.y / TILE_SIZE_PX * METERS_PER_TILE
	var wy: float = sample_surface_height(wx, wz, ground_layer) + extra_y
	return Vector3(wx, wy, wz)


## Maps a 3D world position back to legacy 2D pixel coordinates for seamless save parity.
static func world3d_to_pixel_2d(pos_3d: Vector3) -> Vector2:
	return Vector2(pos_3d.x / METERS_PER_TILE * TILE_SIZE_PX, pos_3d.z / METERS_PER_TILE * TILE_SIZE_PX)


## Returns base plateau elevation in meters for tile grid indices (tx, tz).
static func get_tile_base_elevation(tx: int, tz: int, ground_layer: Array) -> float:
	if tz < 0 or tz >= ground_layer.size():
		return ELEV_MEADOW_M
	var row: Array = ground_layer[tz] as Array
	if tx < 0 or tx >= row.size():
		return ELEV_MEADOW_M

	var g_idx: int = int(row[tx])
	if g_idx == GROUND_WATER_TILE:
		return ELEV_WATER_BED_M
	if g_idx == GROUND_BRIDGE_TILE:
		return ELEV_BRIDGE_M
	if g_idx == GROUND_MARSH_TILE:
		return ELEV_MARSH_M
	if g_idx == GROUND_MOSS_TILE:
		return ELEV_HOLLOW_M
	if g_idx == GROUND_ORCHID_TILE:
		# South spine mouth eases gently down toward Conservatory terrace
		if tz == 6 and tx >= 18 and tx <= 20:
			return 0.65
		return ELEV_ORCHID_RIDGE_M
	if g_idx == GROUND_DECK_TILE:
		# North-East Amber Canopy boardwalk vs central Conservatory courtyard porch
		if tx >= 27 and tz <= 6:
			return ELEV_AMBER_CANOPY_M
		return ELEV_DECK_PORCH_M
	if g_idx == 1:
		# Connector ramp rising from Orchid Mist Ridge (x=26..28, z=4..5) to Amber Canopy
		if tx >= 26 and tz <= 6:
			return lerpf(ELEV_ORCHID_RIDGE_M, ELEV_AMBER_CANOPY_M, clampf(float(tx - 25) / 3.0, 0.0, 1.0))
		if tz == 19:
			return lerpf(ELEV_PATH_STONE_M, ELEV_MARSH_M, 0.55)
		return ELEV_PATH_STONE_M
	return ELEV_MEADOW_M


## Samples continuous bilinearly smoothed surface elevation at fractional world (wx, wz) coordinates.
static func sample_surface_height(wx: float, wz: float, ground_layer: Array) -> float:
	var gx: float = wx / METERS_PER_TILE - 0.5
	var gz: float = wz / METERS_PER_TILE - 0.5
	var x0: int = clampi(int(floor(gx)), 0, 39)
	var z0: int = clampi(int(floor(gz)), 0, maxi(0, ground_layer.size() - 1))
	var x1: int = mini(x0 + 1, 39)
	var z1: int = mini(z0 + 1, maxi(0, ground_layer.size() - 1))
	var fx: float = clampf(gx - float(x0), 0.0, 1.0)
	var fz: float = clampf(gz - float(z0), 0.0, 1.0)

	var h00: float = _safe_walkable_height(x0, z0, ground_layer)
	var h10: float = _safe_walkable_height(x1, z0, ground_layer)
	var h01: float = _safe_walkable_height(x0, z1, ground_layer)
	var h11: float = _safe_walkable_height(x1, z1, ground_layer)

	var top_h: float = lerpf(h00, h10, fx)
	var bot_h: float = lerpf(h01, h11, fx)
	return lerpf(top_h, bot_h, fz)


## Computes smooth corner vertex elevation while keeping sunken river beds cleanly recessed.
static func get_vertex_height(vx: int, vz: int, ground_layer: Array) -> float:
	var sum: float = 0.0
	var count: float = 0.0
	var water_hits: int = 0
	for dz in [-1, 0]:
		for dx in [-1, 0]:
			var tx: int = vx + dx
			var tz: int = vz + dz
			if tz >= 0 and tz < ground_layer.size():
				var row: Array = ground_layer[tz] as Array
				if tx >= 0 and tx < row.size():
					var g_idx: int = int(row[tx])
					if g_idx == GROUND_WATER_TILE:
						water_hits += 1
					sum += get_tile_base_elevation(tx, tz, ground_layer)
					count += 1.0
	if count <= 0.0:
		return 0.0
	if water_hits >= 2 and water_hits == int(count):
		return ELEV_WATER_BED_M
	return sum / count


static func _safe_walkable_height(tx: int, tz: int, ground_layer: Array) -> float:
	var h: float = get_tile_base_elevation(tx, tz, ground_layer)
	if h <= ELEV_WATER_BED_M + 0.05:
		return ELEV_BRIDGE_M
	return h
