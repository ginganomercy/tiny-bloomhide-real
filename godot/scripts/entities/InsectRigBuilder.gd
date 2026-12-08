class_name InsectRigBuilder
extends RefCounted

## Static builder helpers for constructing InsectCreature2D visual nodes,
## ShaderMaterial motion profiles, AnimationPlayer libraries, and bioluminescent lights.

const RIG_SHADER: Shader = preload("res://shaders/wingspan_creature_rig.gdshader")
const SHADOW_BASE_COLOR := Color(0.11, 0.13, 0.08, 0.18)
const SELECTION_RING_COLOR := Color(0.98, 0.82, 0.35, 0.85)
const FIREFLY_LIGHT_COLOR := Color(1.0, 0.85, 0.30, 1.0)


## Creates and configures the creature's ShaderMaterial for rarity, dormancy, and motion.
static func create_shader_material(
	rarity_tier: int,
	is_dormant: bool,
	foot_anchor_v: float,
	behavior: String,
	species_id: String,
	lifecycle_stage: String,
	dormant_mix_active: float
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = RIG_SHADER
	mat.set_shader_parameter("rarity_mode", rarity_tier)
	mat.set_shader_parameter("dormant_mix", dormant_mix_active if is_dormant else 0.0)
	mat.set_shader_parameter("foot_pin_v", foot_anchor_v)
	apply_shader_motion_profile(mat, behavior, species_id, lifecycle_stage)
	return mat


## Applies motion sway amplitude and frequency parameters to the creature shader.
static func apply_shader_motion_profile(
	shader_mat: ShaderMaterial,
	behavior: String,
	species_id: String,
	lifecycle_stage: String
) -> void:
	shader_mat.set_shader_parameter("phase_offset", randf() * TAU)
	shader_mat.set_shader_parameter("wing_beat_hz", 0.0)
	shader_mat.set_shader_parameter("peristalsis_mix", 0.0)
	shader_mat.set_shader_parameter("reaction_shake", 0.0)
	if behavior == "STATIONARY_STAGE":
		shader_mat.set_shader_parameter("motion_profile", 0)
		shader_mat.set_shader_parameter("sway_amp_rad", 0.008 if lifecycle_stage == "PUPA" else 0.004)
		shader_mat.set_shader_parameter("speed_hz", 0.40)
	elif behavior == "FLYER_GLIDE":
		shader_mat.set_shader_parameter("motion_profile", 1)
		shader_mat.set_shader_parameter("sway_amp_rad", 0.024 if species_id == "MRS_01" else 0.036)
		var base_hz: float = 1.65 if species_id in ["MRS_02", "MDW_03"] else (1.25 if species_id == "MRS_01" else 0.85)
		shader_mat.set_shader_parameter("speed_hz", base_hz)
	elif behavior == "AMBUSH_STALKER":
		shader_mat.set_shader_parameter("motion_profile", 2)
		shader_mat.set_shader_parameter("sway_amp_rad", 0.032)
		shader_mat.set_shader_parameter("speed_hz", 0.48)
	else:
		shader_mat.set_shader_parameter("motion_profile", 3)
		shader_mat.set_shader_parameter("sway_amp_rad", 0.022 if lifecycle_stage == "JUVENILE" else 0.020)
		shader_mat.set_shader_parameter("speed_hz", 0.72 if lifecycle_stage == "JUVENILE" else 0.58)
		shader_mat.set_shader_parameter("peristalsis_mix", 0.85 if lifecycle_stage == "JUVENILE" else 0.0)


## Builds the soft elliptical drop shadow polygon underneath the specimen.
static func build_shadow_polygon() -> Polygon2D:
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(18):
		var a: float = (float(i) / 18.0) * TAU
		pts.append(Vector2(cos(a) * 26.0, sin(a) * 6.5))
	poly.polygon = pts
	poly.color = SHADOW_BASE_COLOR
	return poly


## Builds the golden selection halo ring displayed around the active specimen.
static func build_selection_ring(is_selected: bool) -> Line2D:
	var ring := Line2D.new()
	ring.width = 2.4
	ring.default_color = SELECTION_RING_COLOR
	ring.closed = true
	var r_pts := PackedVector2Array()
	for i in range(24):
		var ra: float = (float(i) / 24.0) * TAU
		r_pts.append(Vector2(cos(ra) * 28.0, sin(ra) * 9.0 + 2.0))
	ring.points = r_pts
	ring.visible = is_selected
	return ring


## Builds a warm radial PointLight2D halo for bioluminescent firefly imagos.
static func build_firefly_light() -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = create_firefly_glow_texture()
	light.color = FIREFLY_LIGHT_COLOR
	light.energy = 0.24
	light.texture_scale = 0.72
	return light


## Builds procedural idle breathing and patrol stepping animations attached to host.
static func build_animation_library(host: Node2D, behavior: String) -> AnimationPlayer:
	var anim_player := AnimationPlayer.new()
	anim_player.name = "CreatureAnimPlayer"
	host.add_child(anim_player)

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

	var sip := Animation.new()
	sip.length = 1.10
	sip.loop_mode = Animation.LOOP_LINEAR
	var tr_sip_rot: int = sip.add_track(Animation.TYPE_VALUE)
	sip.track_set_path(tr_sip_rot, NodePath("SlopeRoot/BodyPivot:rotation"))
	sip.track_set_interpolation_type(tr_sip_rot, Animation.INTERPOLATION_CUBIC)
	sip.track_insert_key(tr_sip_rot, 0.0, 0.0)
	sip.track_insert_key(tr_sip_rot, 0.35, 0.085)
	sip.track_insert_key(tr_sip_rot, 0.70, 0.035)
	sip.track_insert_key(tr_sip_rot, 1.10, 0.0)
	var tr_sip_pos: int = sip.add_track(Animation.TYPE_VALUE)
	sip.track_set_path(tr_sip_pos, NodePath("SlopeRoot/BodyPivot:position"))
	sip.track_insert_key(tr_sip_pos, 0.0, Vector2.ZERO)
	sip.track_insert_key(tr_sip_pos, 0.35, Vector2(0.0, 3.0))
	sip.track_insert_key(tr_sip_pos, 1.10, Vector2.ZERO)
	lib.add_animation("nectar_sip", sip)

	var tilt := Animation.new()
	tilt.length = 0.65
	tilt.loop_mode = Animation.LOOP_NONE
	var tr_tilt_rot: int = tilt.add_track(Animation.TYPE_VALUE)
	tilt.track_set_path(tr_tilt_rot, NodePath("SlopeRoot/BodyPivot:rotation"))
	tilt.track_insert_key(tr_tilt_rot, 0.0, 0.0)
	tilt.track_insert_key(tr_tilt_rot, 0.20, -0.105)
	tilt.track_insert_key(tr_tilt_rot, 0.45, 0.075)
	tilt.track_insert_key(tr_tilt_rot, 0.65, 0.0)
	lib.add_animation("curious_tilt", tilt)

	var mist := Animation.new()
	mist.length = 0.50
	mist.loop_mode = Animation.LOOP_NONE
	var tr_mist_sc: int = mist.add_track(Animation.TYPE_VALUE)
	mist.track_set_path(tr_mist_sc, NodePath("SlopeRoot/BodyPivot:scale"))
	mist.track_insert_key(tr_mist_sc, 0.0, Vector2.ONE)
	mist.track_insert_key(tr_mist_sc, 0.14, Vector2(0.92, 1.10))
	mist.track_insert_key(tr_mist_sc, 0.30, Vector2(1.08, 0.94))
	mist.track_insert_key(tr_mist_sc, 0.50, Vector2.ONE)
	lib.add_animation("mist_shake", mist)

	anim_player.add_animation_library("", lib)
	anim_player.play("idle_breath")
	anim_player.seek(randf() * 2.2, true)
	return anim_player


## Generates a radial GradientTexture2D used by bioluminescent PointLight2D halos.
static func create_firefly_glow_texture() -> GradientTexture2D:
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
