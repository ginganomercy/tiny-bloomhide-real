class_name InsectMotionController
extends RefCounted

## Locomotion controller helpers for flying Bezier arcs and grounded branch spline patrol.

const FlightBehaviors = preload("res://scripts/entities/InsectFlightBehaviors.gd")
const SHADOW_FLYING_RGB := Color(0.11, 0.13, 0.08, 0.16)
const FLOOR_PROJECTION_RATIO: float = 0.78
const MIN_FLOOR_ALTITUDE_PX: float = 28.0
const POLLINATOR_SPECIES: Array[String] = ["MDW_01", "MDW_03"]
const DART_HOVER_SPECIES: Array[String] = ["MRS_02"]


## Advances aerial perched, hovering, nectar-sipping, and flying state transitions.
static func step_flyer(creature: Node2D, delta: float) -> void:
	if creature.state == "PERCHED":
		creature.shadow_poly.visible = false
		creature.state_timer -= delta
		if creature.shader_mat:
			creature.shader_mat.set_shader_parameter("wing_beat_hz", 0.0)
			if creature.species_id == "MRS_01":
				creature.shader_mat.set_shader_parameter("sway_amp_rad", 0.015)
		_apply_perched_pose(creature)
		if creature.state_timer <= 0.0:
			var roll: float = randf()
			var to_vec := func(p: Dictionary, b: Vector2) -> Vector2: return perch_vec(p, b)
			if creature.species_id == "MRS_01":
				FlightBehaviors.launch_firefly_spiral(creature, to_vec)
			elif creature.species_id in DART_HOVER_SPECIES:
				FlightBehaviors.launch_dart_hover_flight(creature, to_vec)
			elif creature.species_id in POLLINATOR_SPECIES and roll < 0.42:
				FlightBehaviors.launch_figure_eight_hover(creature)
			elif creature.air_perches.size() > 1:
				launch_bezier_flight(creature)
			else:
				FlightBehaviors.launch_figure_eight_hover(creature)
	elif creature.state == "NECTAR_SIP":
		creature.state_timer -= delta
		_apply_perched_pose(creature)
		_update_flying_shadow(creature)
		if creature.state_timer <= 0.0:
			if creature.anim_player and creature.anim_player.current_animation == "nectar_sip":
				creature.anim_player.play("idle_breath")
			if creature.air_perches.size() > 1:
				launch_bezier_flight(creature)
			else:
				creature.state = "PERCHED"
				creature.state_timer = 2.4 + randf() * 2.0
	else:  # FLYING, HOVER_LOOP, HOVER_LOCK
		_apply_flight_pose(creature)
		if creature.shader_mat:
			if creature.species_id == "MRS_01":
				creature.shader_mat.set_shader_parameter("sway_amp_rad", 0.042)
			elif creature.state == "FLYING":
				var beat_hz: float = 15.5 if creature.species_id in ["MRS_02", "MDW_03"] else 5.2
				creature.shader_mat.set_shader_parameter("wing_beat_hz", beat_hz)
		_update_flying_shadow(creature)


static func _apply_perched_pose(creature: Node2D) -> void:
	if creature.pose_textures.has("WINGS_OPEN") and creature.pose_textures.has("IDLE_PERCHED"):
		creature.set_pose("WINGS_OPEN" if sin(Time.get_ticks_msec() * 0.0014 + creature.position.x) > 0.65 else "IDLE_PERCHED")
	elif creature.pose_textures.has("PERCHED_GLOW"):
		creature.set_pose("PERCHED_GLOW")
	elif creature.pose_textures.has("IDLE_PERCHED"):
		creature.set_pose("IDLE_PERCHED")


static func _apply_flight_pose(creature: Node2D) -> void:
	if creature.pose_textures.has("FLIGHT_GLIDE") and creature.pose_textures.has("WINGS_OPEN"):
		var beat: float = sin(Time.get_ticks_msec() * 0.0085)
		creature.set_pose("FLIGHT_GLIDE" if beat > 0.0 else "WINGS_OPEN")
	elif creature.pose_textures.has("FLIGHT_GLOW"):
		creature.set_pose("FLIGHT_GLOW")
	elif creature.pose_textures.has("FLIGHT_GLIDE"):
		creature.set_pose("FLIGHT_GLIDE")
	elif creature.pose_textures.has("WINGS_OPEN"):
		creature.set_pose("WINGS_OPEN")


static func _update_flying_shadow(creature: Node2D) -> void:
	var floor_y: float = creature.habitat_bounds.y * FLOOR_PROJECTION_RATIO
	var altitude: float = maxf(MIN_FLOOR_ALTITUDE_PX, floor_y - creature.position.y)
	creature.shadow_poly.visible = true
	creature.shadow_poly.position = Vector2(0.0, altitude)
	var sh_scale: float = clampf(0.85 - altitude / 650.0, 0.35, 0.75)
	creature.shadow_poly.scale = Vector2(sh_scale, sh_scale)
	var sh_alpha: float = clampf(0.20 - altitude / 2800.0, 0.06, 0.16)
	creature.shadow_poly.color = Color(SHADOW_FLYING_RGB.r, SHADOW_FLYING_RGB.g, SHADOW_FLYING_RGB.b, sh_alpha)


## Tweens a cubic Bezier glide path between air perch coordinates.
static func launch_bezier_flight(creature: Node2D) -> void:
	var pool_start: int = 0 if creature.species_id == "MDW_01" else 3
	var pool_len: int = mini(3, creature.air_perches.size() - pool_start)
	var next_idx: int = (creature.current_perch_idx + 1) % maxi(1, creature.air_perches.size())
	if pool_len > 1:
		var rel: int = ((creature.current_perch_idx - pool_start) + 1 + randi() % (pool_len - 1)) % pool_len
		next_idx = pool_start + rel
	var p0: Vector2 = creature.position
	var p3: Vector2 = perch_vec(creature.air_perches[next_idx], creature.habitat_bounds)
	var mid: Vector2 = (p0 + p3) * 0.5
	var lift: float = minf(p0.y, p3.y) - 95.0 - randf() * 45.0
	var c1 := Vector2(lerpf(p0.x, mid.x, 0.45), maxf(90.0, lift))
	var c2 := Vector2(lerpf(p3.x, mid.x, 0.45), maxf(90.0, lift))

	creature.current_perch_idx = next_idx
	creature.state = "FLYING"
	var facing_right: bool = p3.x > p0.x
	creature.sprite_node.flip_h = facing_right
	creature.shader_mat.set_shader_parameter("flip_dir", -1.0 if facing_right else 1.0)

	if creature.flight_tween:
		creature.flight_tween.kill()
	creature.flight_tween = creature.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	creature.flight_tween.tween_method(
		func(u: float) -> void:
			var prev: Vector2 = creature.position
			var inv: float = 1.0 - u
			creature.position = (
				inv * inv * inv * p0
				+ 3.0 * inv * inv * u * c1
				+ 3.0 * inv * u * u * c2
				+ u * u * u * p3
			)
			creature.position.y += sin(u * PI * 2.0) * 4.0
			var vel: Vector2 = creature.position - prev
			creature.sprite_node.rotation = atan2(vel.y, maxf(1.0, absf(vel.x))) * 0.18,
		0.0,
		1.0,
		2.0 + randf() * 0.7
	)
	creature.flight_tween.tween_callback(func() -> void:
		creature.state = "PERCHED"
		creature.state_timer = 3.2 + randf() * 2.8
		creature.sprite_node.rotation = 0.0
		creature.shadow_poly.visible = false
	)


## Advances grounded branch-crawling patrol and pause/ambush states.
static func step_grounded(creature: Node2D, delta: float) -> void:
	if creature.spline_points.size() < 2:
		return
	creature.state_timer -= delta
	if creature.state == "PATROL":
		var base_speed: float = 0.034 if creature.behavior == "AMBUSH_STALKER" else (0.022 if creature.species_id == "MSH_03" else 0.030)
		if creature.lifecycle_stage == "JUVENILE":
			# Peristaltic inchworm surge cadence instead of uniform sliding
			var inch_wave: float = maxf(0.25, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0055))
			base_speed *= (0.65 + inch_wave * 0.85)
		creature.spline_u += creature.spline_dir * base_speed * delta
		if creature.spline_u >= creature.u_max:
			creature.spline_u = creature.u_max
			creature.spline_dir = -1.0
			creature.state = "FORAGE_NIBBLE" if randf() < 0.45 else "PAUSE"
			creature.state_timer = 2.6 + randf() * 2.2
		elif creature.spline_u <= creature.u_min:
			creature.spline_u = creature.u_min
			creature.spline_dir = 1.0
			creature.state = "FORAGE_NIBBLE" if randf() < 0.45 else "PAUSE"
			creature.state_timer = 2.6 + randf() * 2.2
		elif creature.state_timer <= 0.0:
			creature.state = "FORAGE_NIBBLE" if (creature.behavior == "PATROL_CRAWLER" and randf() < 0.50) else "PAUSE"
			creature.state_timer = 2.8 + randf() * 2.4

		apply_grounded_spline_pose(creature)
		if creature.anim_player and creature.anim_player.current_animation != "patrol_step":
			creature.anim_player.play("patrol_step")

		if creature.behavior == "AMBUSH_STALKER" and creature.pose_textures.has("ALERT_GLANCE"):
			creature.set_pose("ALERT_GLANCE")
		elif creature.pose_textures.has("STEP_A") and creature.pose_textures.has("STEP_B"):
			creature.step_clock += delta
			if creature.step_clock >= 0.42:
				creature.step_clock = 0.0
				creature.step_phase_b = not creature.step_phase_b
				creature.set_pose("STEP_B" if creature.step_phase_b else "STEP_A")
	elif creature.state == "FORAGE_NIBBLE":
		if creature.anim_player and creature.anim_player.has_animation("nectar_sip") and creature.anim_player.current_animation != "nectar_sip":
			creature.anim_player.play("nectar_sip")
		if creature.pose_textures.has("STEP_A"):
			creature.set_pose("STEP_A")
		if creature.state_timer <= 0.0:
			creature.state = "PATROL"
			creature.state_timer = 1.8 + randf() * 1.4
	else:
		if creature.anim_player and creature.anim_player.current_animation != "idle_breath":
			creature.anim_player.play("idle_breath")
		if creature.behavior == "AMBUSH_STALKER":
			var cycle: float = fmod(Time.get_ticks_msec() * 0.001, 7.5)
			if cycle > 5.0 and creature.pose_textures.has("ALERT_GLANCE"):
				creature.set_pose("ALERT_GLANCE")
			elif creature.pose_textures.has("SWAY_REST"):
				creature.set_pose("SWAY_REST")
		elif creature.pose_textures.has("STEP_A"):
			creature.set_pose("STEP_A")

		if creature.state_timer <= 0.0:
			if creature.behavior == "AMBUSH_STALKER" and randf() < 0.38:
				creature.state_timer = 3.2 + randf() * 2.0
				if creature.anim_player and creature.anim_player.has_animation("curious_tilt"):
					creature.anim_player.play("curious_tilt")
				return
			creature.state = "PATROL"
			creature.state_timer = 1.8 + randf() * 1.4
			if randf() < 0.45:
				creature.spline_dir = -creature.spline_dir


## Places the grounded creature on its normalized branch spline and aligns slope rotation.
static func apply_grounded_spline_pose(creature: Node2D) -> void:
	var max_seg: int = creature.spline_points.size() - 1
	var scaled: float = clampf(creature.spline_u, 0.0, 1.0) * float(max_seg)
	var idx: int = mini(max_seg - 1, int(floor(scaled)))
	var frac: float = scaled - float(idx)
	var a: Array = creature.spline_points[idx]
	var b: Array = creature.spline_points[idx + 1]
	var dx: float = float(b[0]) - float(a[0])
	var dy: float = float(b[1]) - float(a[1])

	creature.position = Vector2(
		(float(a[0]) + dx * frac) * creature.habitat_bounds.x,
		(float(a[1]) + dy * frac) * creature.habitat_bounds.y
	)
	var slope: float = atan2(dy * creature.habitat_bounds.y, (dx if absf(dx) > 0.001 else 0.001) * creature.habitat_bounds.x)
	var tilt_weight: float = 0.14 if creature.behavior == "AMBUSH_STALKER" else 0.78
	creature.slope_root.rotation = slope * tilt_weight
	creature.sprite_node.flip_h = creature.spline_dir > 0.0
	creature.shader_mat.set_shader_parameter("flip_dir", -1.0 if creature.sprite_node.flip_h else 1.0)
	creature.shadow_poly.visible = creature.lifecycle_stage != "EGG" and creature.lifecycle_stage != "PUPA"
	creature.shadow_poly.position = Vector2(0.0, 2.0)
	creature.shadow_poly.scale = Vector2(0.42 if creature.behavior == "AMBUSH_STALKER" else (0.85 if creature.species_id == "MSH_03" else 0.65), 0.70)
	creature.shadow_poly.rotation = slope * tilt_weight


## Converts a normalized air-perch dictionary into pixel coordinates within bounds.
static func perch_vec(p: Dictionary, bounds: Vector2) -> Vector2:
	return Vector2(float(p.get("x", 0.5)) * bounds.x, float(p.get("y", 0.45)) * bounds.y)
