class_name InsectFlightBehaviors
extends RefCounted

## Specialized locomotion strategies for multi-archetype Terrarium insect behaviors:
## - FLYER_POLLINATOR: figure-8 blossom hover loops & nectar-sipping dips
## - FLYER_DART_HOVER: dragonfly-style aerial hover locks & brisk directional darts
## - BIOLUMINESCENT_SWARMER: synchronized spiral firefly patrols with shared glow cadence

const DEFAULT_HOVER_CENTER := Vector2(640.0, 310.0)


## Launches an ornate figure-8 blossom hover loop over the orchid/lantana zone.
static func launch_figure_eight_hover(creature: Node2D) -> void:
	var origin: Vector2 = creature.position
	var rx: float = lerpf(42.0, 74.0, randf())
	var ry: float = lerpf(16.0, 28.0, randf())
	var center: Vector2 = Vector2(
		clampf(origin.x + (randf() - 0.5) * 40.0, 140.0, creature.habitat_bounds.x - 140.0),
		clampf(origin.y - 18.0, 110.0, creature.habitat_bounds.y * 0.62)
	)
	creature.state = "HOVER_LOOP"
	_set_fly_shader_wingbeat(creature, 13.5 if creature.species_id == "MDW_03" else 5.8)

	if creature.flight_tween:
		creature.flight_tween.kill()
	creature.flight_tween = creature.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var loops: float = 1.0 if randf() < 0.65 else 2.0
	var duration: float = (2.4 + randf() * 0.8) * loops
	creature.flight_tween.tween_method(
		func(u: float) -> void:
			var prev: Vector2 = creature.position
			var ang: float = u * TAU * loops
			var env: float = sin(clampf(u, 0.0, 1.0) * PI)
			var target := Vector2(
				center.x + sin(ang) * rx,
				center.y + sin(ang * 2.0) * ry * 0.65 - env * 14.0
			)
			creature.position = origin.lerp(target, clampf(u * 4.5, 0.0, 1.0)) if u < 0.22 else target
			var dx: float = creature.position.x - prev.x
			if absf(dx) > 0.15:
				var facing_right: bool = dx > 0.0
				creature.sprite_node.flip_h = facing_right
				creature.shader_mat.set_shader_parameter("flip_dir", -1.0 if facing_right else 1.0)
			creature.sprite_node.rotation = clampf((creature.position.y - prev.y) * 0.018, -0.22, 0.22),
		0.0,
		1.0,
		duration
	)
	creature.flight_tween.tween_callback(func() -> void:
		creature.state = "NECTAR_SIP"
		creature.state_timer = 1.8 + randf() * 1.4
		creature.sprite_node.rotation = 0.0
		_set_fly_shader_wingbeat(creature, 1.8)
		if creature.anim_player and creature.anim_player.has_animation("nectar_sip"):
			creature.anim_player.play("nectar_sip")
	)


## Launches a dragonfly/damselfly rapid hover-lock followed by a crisp dart to next perch.
static func launch_dart_hover_flight(creature: Node2D, perch_resolver: Callable) -> void:
	if creature.air_perches.is_empty():
		return
	var next_idx: int = (creature.current_perch_idx + 1 + randi() % maxi(1, creature.air_perches.size() - 1)) % creature.air_perches.size()
	var p0: Vector2 = creature.position
	var p1: Vector2 = perch_resolver.call(creature.air_perches[next_idx], creature.habitat_bounds) as Vector2
	var hover_pt := Vector2(
		lerpf(p0.x, p1.x, 0.35),
		maxf(95.0, minf(p0.y, p1.y) - 52.0 - randf() * 36.0)
	)
	creature.current_perch_idx = next_idx
	creature.state = "HOVER_LOCK"
	_set_fly_shader_wingbeat(creature, 16.5)

	var facing_right: bool = p1.x > p0.x
	creature.sprite_node.flip_h = facing_right
	creature.shader_mat.set_shader_parameter("flip_dir", -1.0 if facing_right else 1.0)

	if creature.flight_tween:
		creature.flight_tween.kill()
	creature.flight_tween = creature.create_tween()
	# Quick rise to hover lock -> brief suspended hold -> crisp cubic ease-out dart to perch
	creature.flight_tween.tween_property(creature, "position", hover_pt, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	creature.flight_tween.tween_method(
		func(u: float) -> void:
			creature.position = hover_pt + Vector2(sin(u * TAU) * 3.0, sin(u * TAU * 2.0) * 2.5),
		0.0,
		1.0,
		0.75 + randf() * 0.55
	)
	creature.flight_tween.tween_property(creature, "position", p1, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	creature.flight_tween.tween_callback(func() -> void:
		creature.state = "PERCHED"
		creature.state_timer = 2.4 + randf() * 2.4
		creature.sprite_node.rotation = 0.0
		creature.shadow_poly.visible = false
		_set_fly_shader_wingbeat(creature, 0.0)
	)


## Launches a serene nocturnal spiral glide for synchronized fireflies (MRS_01).
static func launch_firefly_spiral(creature: Node2D, perch_resolver: Callable) -> void:
	if creature.air_perches.is_empty():
		return
	var next_idx: int = (creature.current_perch_idx + 1) % creature.air_perches.size()
	var p0: Vector2 = creature.position
	var p1: Vector2 = perch_resolver.call(creature.air_perches[next_idx], creature.habitat_bounds) as Vector2
	creature.current_perch_idx = next_idx
	creature.state = "FLYING"
	_set_fly_shader_wingbeat(creature, 6.2)

	if creature.flight_tween:
		creature.flight_tween.kill()
	creature.flight_tween = creature.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	creature.flight_tween.tween_method(
		func(u: float) -> void:
			var prev: Vector2 = creature.position
			var base: Vector2 = p0.lerp(p1, u)
			var spiral_r: float = sin(u * PI) * 26.0
			creature.position = base + Vector2(cos(u * TAU * 1.5) * spiral_r, -sin(u * PI) * 44.0 + sin(u * TAU * 1.5) * 12.0)
			var dx: float = creature.position.x - prev.x
			if absf(dx) > 0.12:
				var facing_right: bool = dx > 0.0
				creature.sprite_node.flip_h = facing_right
				creature.shader_mat.set_shader_parameter("flip_dir", -1.0 if facing_right else 1.0),
		0.0,
		1.0,
		3.0 + randf() * 0.9
	)
	creature.flight_tween.tween_callback(func() -> void:
		creature.state = "PERCHED"
		creature.state_timer = 2.6 + randf() * 2.2
		creature.sprite_node.rotation = 0.0
		creature.shadow_poly.visible = false
		_set_fly_shader_wingbeat(creature, 0.0)
	)


static func _set_fly_shader_wingbeat(creature: Node2D, hz: float) -> void:
	if creature.shader_mat:
		creature.shader_mat.set_shader_parameter("wing_beat_hz", hz)
