class_name OverworldCritterMotion
extends RefCounted

## Biome-calibrated pixel critter motion patterns and stealth-startle responsiveness
## for OverworldWildCritter instances in VALLEY_HUB tall grass.

const ALERT_RADIUS_PX: float = 82.0
const CALM_DRAIN_MULT: float = 0.75
const STARTLE_DRAIN_MULT: float = 1.80
const FLYER_WANDER_RX: float = 15.0
const FLYER_WANDER_RY: float = 7.5
const MARSH_ORBIT_RX: float = 12.0
const MARSH_ORBIT_RY: float = 9.0
const SCUTTLE_RADIUS_PX: float = 11.0


## Resolves the PlayerOverworld2D actor from the parent YSortActors container.
static func find_player_sibling(critter: Node2D) -> PlayerOverworld2D:
	var parent := critter.get_parent()
	if parent == null:
		return null
	for child in parent.get_children():
		if child is PlayerOverworld2D:
			return child as PlayerOverworld2D
	return null


## Advances critter patrol/flutter offset, sprite facing, glow pulse, and stealth-startle patience drain.
static func step_critter(critter: Node2D, player: PlayerOverworld2D, delta: float) -> Dictionary:
	critter.bob_clock += delta * 5.0
	critter.motion_clock += delta

	var is_startled: bool = false
	var drain_mult: float = 1.0
	var radial_escape := Vector2.ZERO

	if is_instance_valid(player):
		var dist: float = critter.spawn_origin.distance_to(player.global_position)
		if dist <= ALERT_RADIUS_PX:
			if player.is_sneaking:
				drain_mult = CALM_DRAIN_MULT
			else:
				is_startled = true
				drain_mult = STARTLE_DRAIN_MULT
				var dir: Vector2 = (critter.spawn_origin - player.global_position).normalized()
				if dir.length_squared() < 0.01:
					dir = Vector2.UP
				radial_escape = dir * (6.0 + 4.0 * absf(sin(critter.motion_clock * 11.0)))

	var wander_offset := Vector2.ZERO
	var wing_squash_x: float = 1.0
	var glow_tint := Color(1.0, 1.0, 1.0, 1.0)
	var b_id: String = str(critter.biome_id)

	if b_id == "MOSSY_HOLLOW":
		# Beetles & isopods scuttle quickly in short bursts then freeze
		var cycle: float = fmod(critter.motion_clock, 2.8)
		var burst: float = sin(clampf(cycle / 1.15, 0.0, 1.0) * PI) if cycle < 1.15 else 0.0
		var phase_step: float = floor(critter.motion_clock / 2.8) * 1.9
		wander_offset = Vector2(cos(phase_step) * SCUTTLE_RADIUS_PX * burst, sin(phase_step) * 5.0 * burst)
		if is_instance_valid(critter.critter_sprite):
			critter.critter_sprite.rotation = sin(critter.motion_clock * 14.0) * 0.14 * burst
	elif b_id == "LANTERN_MARSH":
		# Synchronized nocturnal firefly gentle elliptical drift + amber-lime glow flash
		var ang: float = critter.motion_clock * 1.9
		wander_offset = Vector2(cos(ang) * MARSH_ORBIT_RX, sin(ang * 1.5) * MARSH_ORBIT_RY)
		var pulse: float = 0.5 + 0.5 * sin(critter.motion_clock * 4.4)
		glow_tint = Color(lerpf(0.88, 1.20, pulse), lerpf(0.95, 1.18, pulse), lerpf(0.65, 0.90, pulse), 1.0)
		wing_squash_x = lerpf(0.84, 1.04, pulse)
	else:
		# Pollinators / canopy gliders: figure-8 meander + crisp wing-flutter squash
		var freq: float = 3.2 if is_startled else 1.85
		var ang_f: float = critter.motion_clock * freq
		wander_offset = Vector2(sin(ang_f) * FLYER_WANDER_RX, sin(ang_f * 2.0) * FLYER_WANDER_RY * 0.65)
		wing_squash_x = lerpf(0.74, 1.04, 0.5 + 0.5 * sin(critter.motion_clock * (18.0 if is_startled else 10.5)))

	var prev_x: float = critter.position.x
	critter.position = critter.spawn_origin + wander_offset + radial_escape
	var dx: float = critter.position.x - prev_x

	if is_instance_valid(critter.critter_sprite):
		critter.critter_sprite.position.y = -4.0 + sin(critter.bob_clock) * 2.6
		critter.critter_sprite.scale = Vector2(wing_squash_x, 1.0 + (1.0 - wing_squash_x) * 0.25)
		critter.critter_sprite.modulate = glow_tint
		if absf(dx) > 0.05:
			critter.critter_sprite.flip_h = dx < 0.0

	if is_instance_valid(critter.alert_sprite):
		critter.alert_sprite.position.y = -30.0 + sin(critter.bob_clock * (2.2 if is_startled else 1.4)) * (3.0 if is_startled else 2.0)
		critter.alert_sprite.modulate = Color(1.0, 0.55, 0.35, 1.0) if is_startled else Color.WHITE

	critter.patience_left -= delta * drain_mult
	return {"isStartled": is_startled, "drainMult": drain_mult}
