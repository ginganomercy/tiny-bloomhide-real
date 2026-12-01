class_name InsectCreature2D
extends Node2D

## Godot 4 Creature Controller supporting all biological lifecycle stages
## (EGG, JUVENILE, PUPA, IMAGO, ELDER), Dormancy shader visual feedback,
## Multi-Pose Gait/Wing Textures, SlopeRoot/BodyPivot AnimationPlayer, & Bezier Flight.

signal specimen_selected(instance_id: String)

const RIG_SHADER: Shader = preload("res://shaders/wingspan_creature_rig.gdshader")
const SPECIES_TARGET_PX := {
	"MDW_01": 146.0,
	"MDW_03": 106.0,
	"ORC_01": 142.0,
	"ORC_02": 134.0,
	"MSH_03": 116.0,
	"MSH_02": 122.0,
	"MRS_01": 90.0,
	"MRS_02": 118.0,
	"MSH_01": 84.0,
	"MDW_02": 72.0,
	"AMB_01": 112.0,
	"AMB_02": 136.0
}
const STAGE_SCALE_MULTIPLIER := {
	"EGG": 0.34,
	"JUVENILE": 0.64,
	"PUPA": 0.48,
	"IMAGO": 1.0,
	"ELDER": 1.0
}

@export var instance_id: String = ""
@export var species_id: String = "MDW_01"
@export var behavior: String = "FLYER_GLIDE"
@export var lifecycle_stage: String = "IMAGO"
@export var rarity_tier: int = 0
@export var is_dormant: bool = false

var pose_textures: Dictionary = {}
var current_pose: String = ""
var slope_root: Node2D
var body_pivot: Node2D
var anim_player: AnimationPlayer
var sprite_node: Sprite2D
var shadow_poly: Polygon2D
var selection_ring: Line2D
var firefly_light: PointLight2D
var shader_mat: ShaderMaterial

var spline_points: Array = []
var spline_u: float = 0.5
var spline_dir: float = 1.0
var u_min: float = 0.14
var u_max: float = 0.86
var state: String = "PERCHED"
var state_timer: float = 2.0
var step_clock: float = 0.0
var step_phase_b: bool = false
var tap_spring: float = 0.0

var air_perches: Array = []
var current_perch_idx: int = 0
var flight_tween: Tween
var habitat_bounds := Vector2(1280.0, 720.0)
var foot_anchor_v: float = 0.96
var is_selected: bool = false


func setup_specimen(
	p_species_id: String,
	p_behavior: String,
	p_pose_textures: Dictionary,
	p_default_pose: String,
	p_air_perches: Array,
	p_spline_points: Array,
	p_bounds: Vector2,
	p_foot_anchor_v: float = 0.96,
	p_start_u: float = 0.55,
	p_start_perch_idx: int = 0,
	p_instance_id: String = "",
	p_stage: String = "IMAGO",
	p_rarity_tier: int = 0,
	p_is_dormant: bool = false
) -> void:
	species_id = p_species_id
	instance_id = p_instance_id if not p_instance_id.is_empty() else p_species_id
	lifecycle_stage = p_stage
	rarity_tier = p_rarity_tier
	is_dormant = p_is_dormant
	behavior = _effective_behavior(p_behavior, p_stage)
	pose_textures = p_pose_textures
	air_perches = p_air_perches
	spline_points = p_spline_points
	habitat_bounds = p_bounds
	foot_anchor_v = p_foot_anchor_v
	spline_u = clampf(p_start_u, u_min, u_max)
	current_perch_idx = maxi(0, p_start_perch_idx)

	_build_visual_nodes(p_default_pose)


func _effective_behavior(adult_behavior: String, stage: String) -> String:
	if stage == "EGG" or stage == "PUPA":
		return "STATIONARY_STAGE"
	if stage == "JUVENILE":
		return "AMBUSH_STALKER" if adult_behavior == "AMBUSH_STALKER" else "PATROL_CRAWLER"
	return adult_behavior


func set_selected(selected: bool) -> void:
	is_selected = selected
	if is_instance_valid(selection_ring):
		selection_ring.visible = selected


func update_runtime_visual_state(p_rarity_tier: int, p_is_dormant: bool) -> void:
	rarity_tier = p_rarity_tier
	is_dormant = p_is_dormant
	if shader_mat:
		shader_mat.set_shader_parameter("rarity_mode", rarity_tier)
		shader_mat.set_shader_parameter("dormant_mix", 0.72 if is_dormant else 0.0)
	if is_dormant and flight_tween:
		flight_tween.kill()
		state = "PERCHED" if behavior == "FLYER_GLIDE" else "PAUSE"


func _build_visual_nodes(default_pose: String) -> void:
	shader_mat = ShaderMaterial.new()
	shader_mat.shader = RIG_SHADER
	shader_mat.set_shader_parameter("rarity_mode", rarity_tier)
	shader_mat.set_shader_parameter("dormant_mix", 0.72 if is_dormant else 0.0)
	shader_mat.set_shader_parameter("foot_pin_v", foot_anchor_v)

	_apply_shader_motion_profile()

	shadow_poly = Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(18):
		var a: float = (float(i) / 18.0) * TAU
		pts.append(Vector2(cos(a) * 26.0, sin(a) * 6.5))
	shadow_poly.polygon = pts
	shadow_poly.color = Color(0.11, 0.13, 0.08, 0.18)
	add_child(shadow_poly)

	selection_ring = Line2D.new()
	selection_ring.width = 2.4
	selection_ring.default_color = Color(0.98, 0.82, 0.35, 0.85)
	selection_ring.closed = true
	var r_pts := PackedVector2Array()
	for i in range(24):
		var ra: float = (float(i) / 24.0) * TAU
		r_pts.append(Vector2(cos(ra) * 28.0, sin(ra) * 9.0 + 2.0))
	selection_ring.points = r_pts
	selection_ring.visible = is_selected
	add_child(selection_ring)

	slope_root = Node2D.new()
	slope_root.name = "SlopeRoot"
	add_child(slope_root)

	body_pivot = Node2D.new()
	body_pivot.name = "BodyPivot"
	slope_root.add_child(body_pivot)

	sprite_node = Sprite2D.new()
	sprite_node.name = "SpecimenSprite"
	sprite_node.material = shader_mat
	body_pivot.add_child(sprite_node)
	set_pose(default_pose)

	_build_animation_library()

	if species_id == "MRS_01" and lifecycle_stage == "IMAGO":
		firefly_light = PointLight2D.new()
		firefly_light.texture = _create_firefly_glow_texture()
		firefly_light.color = Color(1.0, 0.85, 0.30, 1.0)
		firefly_light.energy = 0.24
		firefly_light.texture_scale = 0.72
		shader_mat.set_shader_parameter("glow_pulse", 0.65)
		body_pivot.add_child(firefly_light)

	if behavior == "FLYER_GLIDE" and air_perches.size() > 0:
		var safe_idx: int = current_perch_idx % air_perches.size()
		current_perch_idx = safe_idx
		position = _perch_vec(air_perches[safe_idx])
		state = "PERCHED"
		shadow_poly.visible = false
		state_timer = 2.6 + randf() * 2.0
	elif spline_points.size() >= 2:
		state = "PAUSE"
		state_timer = 2.8 + randf() * 2.5
		_apply_grounded_spline_pose()


func _apply_shader_motion_profile() -> void:
	shader_mat.set_shader_parameter("phase_offset", randf() * TAU)
	if behavior == "STATIONARY_STAGE":
		shader_mat.set_shader_parameter("motion_profile", 0)
		shader_mat.set_shader_parameter("sway_amp_rad", 0.008 if lifecycle_stage == "PUPA" else 0.004)
		shader_mat.set_shader_parameter("speed_hz", 0.40)
	elif behavior == "FLYER_GLIDE":
		shader_mat.set_shader_parameter("motion_profile", 1)
		shader_mat.set_shader_parameter("sway_amp_rad", 0.022 if species_id == "MRS_01" else 0.036)
		shader_mat.set_shader_parameter("speed_hz", 1.25 if species_id == "MRS_01" else 0.85)
	elif behavior == "AMBUSH_STALKER":
		shader_mat.set_shader_parameter("motion_profile", 2)
		shader_mat.set_shader_parameter("sway_amp_rad", 0.030)
		shader_mat.set_shader_parameter("speed_hz", 0.45)
	else:
		shader_mat.set_shader_parameter("motion_profile", 3)
		shader_mat.set_shader_parameter("sway_amp_rad", 0.020)
		shader_mat.set_shader_parameter("speed_hz", 0.58)


func set_pose(pose_key: String) -> void:
	if not pose_textures.has(pose_key):
		return
	if current_pose == pose_key:
		return
	current_pose = pose_key
	var tex: Texture2D = pose_textures[pose_key]
	sprite_node.texture = tex
	var max_dim: float = maxf(1.0, maxf(tex.get_width(), tex.get_height()))
	var base_px: float = float(SPECIES_TARGET_PX.get(species_id, 112.0))
	var stage_mult: float = float(STAGE_SCALE_MULTIPLIER.get(lifecycle_stage, 1.0))
	var target_px: float = maxf(42.0, base_px * stage_mult)
	var scale_fit: float = target_px / max_dim
	sprite_node.scale = Vector2(scale_fit, scale_fit)
	if behavior != "FLYER_GLIDE" or state == "PERCHED":
		sprite_node.position = Vector2(0.0, -tex.get_height() * scale_fit * (foot_anchor_v - 0.5))
	else:
		sprite_node.position = Vector2.ZERO


func trigger_tap_reaction() -> void:
	specimen_selected.emit(instance_id)
	tap_spring = 1.25
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(body_pivot, "scale", Vector2(1.15, 0.87), 0.10)
	tween.tween_property(body_pivot, "scale", Vector2(0.95, 1.06), 0.12)
	tween.tween_property(body_pivot, "scale", Vector2.ONE, 0.18)

	if is_dormant:
		return
	if behavior == "AMBUSH_STALKER" and pose_textures.has("STRIKE_DISPLAY"):
		set_pose("STRIKE_DISPLAY")
		state = "PAUSE"
		state_timer = 1.8
	elif behavior == "FLYER_GLIDE" and state == "PERCHED":
		state_timer = 0.05


func _process(delta: float) -> void:
	if is_instance_valid(selection_ring) and selection_ring.visible:
		var halo_pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
		selection_ring.scale = Vector2.ONE * lerpf(0.96, 1.08, halo_pulse)
		selection_ring.modulate.a = lerpf(0.65, 0.95, halo_pulse)

	if tap_spring > 0.0:
		tap_spring = maxf(0.0, tap_spring - delta * 1.4)
		shader_mat.set_shader_parameter("tap_spring", tap_spring)

	if species_id == "MRS_01" and firefly_light:
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0038)
		var dim: float = 0.15 if is_dormant else 1.0
		firefly_light.energy = lerpf(0.10, 0.30, pulse) * dim
		shader_mat.set_shader_parameter("glow_pulse", lerpf(0.35, 0.90, pulse) * dim)

	if is_dormant or behavior == "STATIONARY_STAGE":
		if anim_player and anim_player.current_animation != "idle_breath":
			anim_player.play("idle_breath")
		return

	if behavior == "FLYER_GLIDE":
		_process_flyer(delta)
	else:
		_process_grounded(delta)


func _process_flyer(delta: float) -> void:
	if state == "PERCHED":
		shadow_poly.visible = false
		state_timer -= delta
		if species_id == "MDW_01" and pose_textures.has("WINGS_OPEN") and pose_textures.has("IDLE_PERCHED"):
			set_pose("WINGS_OPEN" if sin(Time.get_ticks_msec() * 0.0012) > 0.68 else "IDLE_PERCHED")
		elif species_id == "MRS_01" and pose_textures.has("PERCHED_GLOW"):
			set_pose("PERCHED_GLOW")
			shader_mat.set_shader_parameter("sway_amp_rad", 0.015)
		if state_timer <= 0.0 and air_perches.size() > 1:
			_launch_bezier_flight()
	elif state == "FLYING":
		if species_id == "MDW_01" and pose_textures.has("FLIGHT_GLIDE") and pose_textures.has("WINGS_OPEN"):
			var beat: float = sin(Time.get_ticks_msec() * 0.008)
			set_pose("FLIGHT_GLIDE" if beat > 0.0 else "WINGS_OPEN")
		elif species_id == "MRS_01" and pose_textures.has("FLIGHT_GLOW"):
			set_pose("FLIGHT_GLOW")
			shader_mat.set_shader_parameter("sway_amp_rad", 0.040)

		var floor_y: float = habitat_bounds.y * 0.78
		var altitude: float = maxf(28.0, floor_y - position.y)
		shadow_poly.visible = true
		shadow_poly.position = Vector2(0.0, altitude)
		var sh_scale: float = clampf(0.85 - altitude / 650.0, 0.35, 0.75)
		shadow_poly.scale = Vector2(sh_scale, sh_scale)
		shadow_poly.color = Color(0.11, 0.13, 0.08, clampf(0.20 - altitude / 2800.0, 0.06, 0.16))


func _launch_bezier_flight() -> void:
	var pool_start: int = 0 if species_id == "MDW_01" else 3
	var pool_len: int = mini(3, air_perches.size() - pool_start)
	var next_idx: int = (current_perch_idx + 1) % maxi(1, air_perches.size())
	if pool_len > 1:
		var rel: int = ((current_perch_idx - pool_start) + 1 + randi() % (pool_len - 1)) % pool_len
		next_idx = pool_start + rel
	var p0: Vector2 = position
	var p3: Vector2 = _perch_vec(air_perches[next_idx])
	var mid: Vector2 = (p0 + p3) * 0.5
	var lift: float = minf(p0.y, p3.y) - 95.0 - randf() * 45.0
	var c1 := Vector2(lerpf(p0.x, mid.x, 0.45), maxf(90.0, lift))
	var c2 := Vector2(lerpf(p3.x, mid.x, 0.45), maxf(90.0, lift))

	current_perch_idx = next_idx
	state = "FLYING"
	var facing_right: bool = p3.x > p0.x
	sprite_node.flip_h = facing_right
	shader_mat.set_shader_parameter("flip_dir", -1.0 if facing_right else 1.0)

	if flight_tween:
		flight_tween.kill()
	flight_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	flight_tween.tween_method(
		func(u: float) -> void:
			var prev: Vector2 = position
			var inv: float = 1.0 - u
			position = (
				inv * inv * inv * p0
				+ 3.0 * inv * inv * u * c1
				+ 3.0 * inv * u * u * c2
				+ u * u * u * p3
			)
			position.y += sin(u * PI * 2.0) * 4.0
			var vel: Vector2 = position - prev
			sprite_node.rotation = atan2(vel.y, maxf(1.0, absf(vel.x))) * 0.18,
		0.0,
		1.0,
		2.0 + randf() * 0.7
	)
	flight_tween.tween_callback(func() -> void:
		state = "PERCHED"
		state_timer = 3.2 + randf() * 2.8
		sprite_node.rotation = 0.0
		shadow_poly.visible = false
	)


func _process_grounded(delta: float) -> void:
	if spline_points.size() < 2:
		return
	state_timer -= delta
	if state == "PATROL":
		var speed_u: float = 0.032 if behavior == "AMBUSH_STALKER" else (0.022 if species_id == "MSH_03" else 0.028)
		spline_u += spline_dir * speed_u * delta
		if spline_u >= u_max:
			spline_u = u_max
			spline_dir = -1.0
			state = "PAUSE"
			state_timer = 3.5 + randf() * 2.5
		elif spline_u <= u_min:
			spline_u = u_min
			spline_dir = 1.0
			state = "PAUSE"
			state_timer = 3.5 + randf() * 2.5
		elif state_timer <= 0.0:
			state = "PAUSE"
			state_timer = 3.4 + randf() * 2.8

		_apply_grounded_spline_pose()
		if anim_player and anim_player.current_animation != "patrol_step":
			anim_player.play("patrol_step")

		if behavior == "AMBUSH_STALKER" and pose_textures.has("ALERT_GLANCE"):
			set_pose("ALERT_GLANCE")
		elif pose_textures.has("STEP_A") and pose_textures.has("STEP_B"):
			step_clock += delta
			if step_clock >= 0.42:
				step_clock = 0.0
				step_phase_b = not step_phase_b
				set_pose("STEP_B" if step_phase_b else "STEP_A")
	else:
		if anim_player and anim_player.current_animation != "idle_breath":
			anim_player.play("idle_breath")
		if behavior == "AMBUSH_STALKER":
			var cycle: float = fmod(Time.get_ticks_msec() * 0.001, 7.5)
			if cycle > 5.0 and pose_textures.has("ALERT_GLANCE"):
				set_pose("ALERT_GLANCE")
			elif pose_textures.has("SWAY_REST"):
				set_pose("SWAY_REST")
		elif pose_textures.has("STEP_A"):
			set_pose("STEP_A")

		if state_timer <= 0.0:
			if behavior == "AMBUSH_STALKER" and randf() < 0.45:
				state_timer = 3.6 + randf() * 2.4
				return
			state = "PATROL"
			state_timer = 1.8 + randf() * 1.4
			if randf() < 0.45:
				spline_dir = -spline_dir


func _apply_grounded_spline_pose() -> void:
	var max_seg: int = spline_points.size() - 1
	var scaled: float = clampf(spline_u, 0.0, 1.0) * float(max_seg)
	var idx: int = mini(max_seg - 1, int(floor(scaled)))
	var frac: float = scaled - float(idx)
	var a: Array = spline_points[idx]
	var b: Array = spline_points[idx + 1]
	var dx: float = float(b[0]) - float(a[0])
	var dy: float = float(b[1]) - float(a[1])

	position = Vector2(
		(float(a[0]) + dx * frac) * habitat_bounds.x,
		(float(a[1]) + dy * frac) * habitat_bounds.y
	)
	var slope: float = atan2(dy * habitat_bounds.y, (dx if absf(dx) > 0.001 else 0.001) * habitat_bounds.x)
	var tilt_weight: float = 0.14 if behavior == "AMBUSH_STALKER" else 0.78
	slope_root.rotation = slope * tilt_weight
	sprite_node.flip_h = spline_dir > 0.0
	shader_mat.set_shader_parameter("flip_dir", -1.0 if sprite_node.flip_h else 1.0)
	shadow_poly.visible = lifecycle_stage != "EGG" and lifecycle_stage != "PUPA"
	shadow_poly.position = Vector2(0.0, 2.0)
	shadow_poly.scale = Vector2(0.42 if behavior == "AMBUSH_STALKER" else (0.85 if species_id == "MSH_03" else 0.65), 0.70)
	shadow_poly.rotation = slope * tilt_weight


func _build_animation_library() -> void:
	anim_player = AnimationPlayer.new()
	anim_player.name = "CreatureAnimPlayer"
	add_child(anim_player)

	var lib := AnimationLibrary.new()

	var idle := Animation.new()
	idle.length = 3.2
	idle.loop_mode = Animation.LOOP_LINEAR
	var tr_scale: int = idle.add_track(Animation.TYPE_VALUE)
	idle.track_set_path(tr_scale, NodePath("SlopeRoot/BodyPivot:scale"))
	idle.track_set_interpolation_type(tr_scale, Animation.INTERPOLATION_CUBIC)
	idle.track_insert_key(tr_scale, 0.0, Vector2(1.0, 1.0))
	idle.track_insert_key(tr_scale, 1.6, Vector2(1.015, 0.985))
	idle.track_insert_key(tr_scale, 3.2, Vector2(1.0, 1.0))

	var tr_rot: int = idle.add_track(Animation.TYPE_VALUE)
	idle.track_set_path(tr_rot, NodePath("SlopeRoot/BodyPivot:rotation"))
	idle.track_set_interpolation_type(tr_rot, Animation.INTERPOLATION_CUBIC)
	var sway_angle: float = 0.032 if behavior == "AMBUSH_STALKER" else 0.010
	idle.track_insert_key(tr_rot, 0.0, -sway_angle)
	idle.track_insert_key(tr_rot, 1.6, sway_angle)
	idle.track_insert_key(tr_rot, 3.2, -sway_angle)
	lib.add_animation("idle_breath", idle)

	var patrol := Animation.new()
	patrol.length = 0.84
	patrol.loop_mode = Animation.LOOP_LINEAR
	var tr_pos: int = patrol.add_track(Animation.TYPE_VALUE)
	patrol.track_set_path(tr_pos, NodePath("SlopeRoot/BodyPivot:position"))
	patrol.track_set_interpolation_type(tr_pos, Animation.INTERPOLATION_CUBIC)
	patrol.track_insert_key(tr_pos, 0.0, Vector2.ZERO)
	patrol.track_insert_key(tr_pos, 0.21, Vector2(0.0, -1.0))
	patrol.track_insert_key(tr_pos, 0.42, Vector2.ZERO)
	patrol.track_insert_key(tr_pos, 0.63, Vector2(0.0, -0.9))
	patrol.track_insert_key(tr_pos, 0.84, Vector2.ZERO)

	var tr_p_rot: int = patrol.add_track(Animation.TYPE_VALUE)
	patrol.track_set_path(tr_p_rot, NodePath("SlopeRoot/BodyPivot:rotation"))
	patrol.track_set_interpolation_type(tr_p_rot, Animation.INTERPOLATION_CUBIC)
	patrol.track_insert_key(tr_p_rot, 0.0, -0.012)
	patrol.track_insert_key(tr_p_rot, 0.42, 0.012)
	patrol.track_insert_key(tr_p_rot, 0.84, -0.012)
	lib.add_animation("patrol_step", patrol)

	anim_player.add_animation_library("", lib)
	anim_player.play("idle_breath")
	anim_player.seek(randf() * 2.2, true)


func _perch_vec(p: Dictionary) -> Vector2:
	return Vector2(float(p.get("x", 0.5)) * habitat_bounds.x, float(p.get("y", 0.45)) * habitat_bounds.y)


func _create_firefly_glow_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.92, 0.55, 1.0), Color(1.0, 0.80, 0.25, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex
