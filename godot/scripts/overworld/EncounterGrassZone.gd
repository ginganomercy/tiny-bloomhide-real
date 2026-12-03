class_name EncounterGrassZone
extends RefCounted

## Tracks biome tall-grass/flower encounter zones and cooldown steps in the Pixel Overworld.

const MIN_STEPS_BETWEEN_ENCOUNTERS: int = 4
const ENCOUNTER_STEP_CHANCE: float = 0.24
const SNEAK_ENCOUNTER_BONUS: float = 0.08
const ENCOUNTER_DECOR_TILES := [8, 9, 10, 11, 12]

var zones: Array = []
var steps_since_encounter: int = MIN_STEPS_BETWEEN_ENCOUNTERS


## Registers walkable encounter zones and resets the step cooldown counter.
func configure(p_zones: Array) -> void:
	zones = p_zones
	steps_since_encounter = MIN_STEPS_BETWEEN_ENCOUNTERS


## Returns the encounter zone dictionary containing the given tile, or an empty dictionary.
func get_zone_at_tile(tile: Vector2i) -> Dictionary:
	for z_raw in zones:
		var z: Dictionary = z_raw as Dictionary
		var r: Array = z.get("rectTiles", [0, 0, 0, 0])
		if r.size() >= 4:
			var x0: int = int(r[0])
			var y0: int = int(r[1])
			var w: int = int(r[2])
			var h: int = int(r[3])
			if tile.x >= x0 and tile.x < x0 + w and tile.y >= y0 and tile.y < y0 + h:
				return z
	return {}


## Evaluates a player tile step against cooldown and stealth odds, returning trigger metadata.
func evaluate_step(tile: Vector2i, decor_tile_id: int, is_sneaking: bool, forced_roll: float = -1.0) -> Dictionary:
	steps_since_encounter += 1
	if not ENCOUNTER_DECOR_TILES.has(decor_tile_id):
		return {"triggered": false}

	var zone: Dictionary = get_zone_at_tile(tile)
	if zone.is_empty():
		return {"triggered": false}

	if steps_since_encounter < MIN_STEPS_BETWEEN_ENCOUNTERS:
		return {"triggered": false}

	var roll: float = randf() if forced_roll < 0.0 else forced_roll
	var threshold: float = ENCOUNTER_STEP_CHANCE + (SNEAK_ENCOUNTER_BONUS if is_sneaking else 0.0)
	if roll < threshold:
		steps_since_encounter = 0
		return {
			"triggered": true,
			"biomeId": str(zone.get("biomeId", "SUNLIT_MEADOW")),
			"baitTag": str(zone.get("defaultBaitTag", ""))
		}
	return {"triggered": false}
