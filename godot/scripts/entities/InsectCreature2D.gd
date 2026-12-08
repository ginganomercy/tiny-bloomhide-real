class_name InsectCreature2D
extends Node2D

## Godot 4 Creature Controller supporting all biological lifecycle stages
## (EGG, JUVENILE, PUPA, IMAGO, ELDER), Dormancy shader visual feedback,
## Multi-Pose Gait/Wing Textures, SlopeRoot/BodyPivot AnimationPlayer, & Bezier Flight.

signal specimen_selected(instance_id: String)

const RigBuilder = preload("res://scripts/entities/InsectRigBuilder.gd")
const MotionController = preload("res://scripts/entities/InsectMotionController.gd")

const DORMANT_MIX_ACTIVE: float = 0.72
const MIN_STAGE_PX: float = 42.0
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
var reaction_shake: float = 0.0

var air_perches: Array = []
var current_perch_idx: int = 0
var flight_tween: Tween
var habitat_bounds := Vector2(1280.0, 720.0)
var foot_anchor_v: float = 0.96
var is_selected: bool = false


## Initializes specimen identity, locomotion parameters, and constructs child visual nodes.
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


## Toggles visibility of the golden floor selection halo ring.
func set_selected(selected: bool) -> void:
	is_selected = selected
	if is_instance_valid(selection_ring):
		selection_ring.visible = selected


## Updates runtime shader parameters when rarity tier or dormancy state changes.
func update_runtime_visual_state(p_rarity_tier: int, p_is_dormant: bool) -> void:
	rarity_tier = p_rarity_tier
	is_dormant = p_is_dormant
	if shader_mat:
		shader_mat.set_shader_parameter("rarity_mode", rarity_tier)
		shader_mat.set_shader_parameter("dormant_mix", DORMANT_MIX_ACTIVE if is_dormant else 0.0)
	if is_dormant and flight_tween:
		flight_tween.kill()
		state = "PERCHED" if behavior == "FLYER_GLIDE" else "PAUSE"


func _build_visual_nodes(default_pose: String) -> void:
	shader_mat = RigBuilder.create_shader_material(
		rarity_tier, is_dormant, foot_anchor_v, behavior, species_id, lifecycle_stage, DORMANT_MIX_ACTIVE
	)
	shadow_poly = RigBuilder.build_shadow_polygon()
	add_child(shadow_poly)

	selection_ring = RigBuilder.build_selection_ring(is_selected)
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

	anim_player = RigBuilder.build_animation_library(self, behavior)

	if species_id == "MRS_01" and lifecycle_stage == "IMAGO":
		firefly_light = RigBuilder.build_firefly_light()
		shader_mat.set_shader_parameter("glow_pulse", 0.65)
		body_pivot.add_child(firefly_light)

	if behavior == "FLYER_GLIDE" and air_perches.size() > 0:
		var safe_idx: int = current_perch_idx % air_perches.size()
		current_perch_idx = safe_idx
		position = MotionController.perch_vec(air_perches[safe_idx], habitat_bounds)
		state = "PERCHED"
		shadow_poly.visible = false
		state_timer = 2.6 + randf() * 2.0
	elif spline_points.size() >= 2:
		state = "PAUSE"
		state_timer = 2.8 + randf() * 2.5
		MotionController.apply_grounded_spline_pose(self)


## Switches the active sprite pose texture and recomputes stage-calibrated scale and anchor.
func set_pose(pose_key: String) -> void:
	if not pose_textures.has(pose_key) or current_pose == pose_key:
		return
	current_pose = pose_key
	var tex: Texture2D = pose_textures[pose_key]
	sprite_node.texture = tex
	var max_dim: float = maxf(1.0, maxf(tex.get_width(), tex.get_height()))
	var base_px: float = float(SPECIES_TARGET_PX.get(species_id, 112.0))
	var stage_mult: float = float(STAGE_SCALE_MULTIPLIER.get(lifecycle_stage, 1.0))
	var target_px: float = maxf(MIN_STAGE_PX, base_px * stage_mult)
	var scale_fit: float = target_px / max_dim
	sprite_node.scale = Vector2(scale_fit, scale_fit)
	if behavior != "FLYER_GLIDE" or state == "PERCHED":
		sprite_node.position = Vector2(0.0, -tex.get_height() * scale_fit * (foot_anchor_v - 0.5))
	else:
		sprite_node.position = Vector2.ZERO


## Emits specimen_selected and triggers tactile squash-and-stretch plus behavior response.
func trigger_tap_reaction() -> void:
	specimen_selected.emit(instance_id)
	trigger_care_reaction("PLAY_TAP")


## Triggers species-calibrated physical/pose reactions to Mist, Feed, or Play taps.
func trigger_care_reaction(reaction_type: String) -> void:
	tap_spring = 1.25
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(body_pivot, "scale", Vector2(1.15, 0.87), 0.10)
	tween.tween_property(body_pivot, "scale", Vector2(0.95, 1.06), 0.12)
	tween.tween_property(body_pivot, "scale", Vector2.ONE, 0.18)

	if is_dormant:
		return

	var norm_type: String = reaction_type.strip_edges().to_upper()
	if norm_type == "MIST":
		reaction_shake = 1.15
		if anim_player and anim_player.has_animation("mist_shake"):
			anim_player.play("mist_shake")
		if behavior == "FLYER_GLIDE" and state == "PERCHED":
			state_timer = 0.12
	elif norm_type == "FEED":
		if anim_player and anim_player.has_animation("nectar_sip"):
			anim_player.play("nectar_sip")
		if behavior == "FLYER_GLIDE" and state == "PERCHED":
			state = "NECTAR_SIP"
			state_timer = 2.0
		elif behavior != "FLYER_GLIDE" and behavior != "STATIONARY_STAGE":
			state = "FORAGE_NIBBLE"
			state_timer = 2.2
	else:  # PLAY_TAP
		if behavior == "AMBUSH_STALKER":
			if pose_textures.has("STRIKE_DISPLAY"):
				set_pose("STRIKE_DISPLAY")
			elif anim_player and anim_player.has_animation("curious_tilt"):
				anim_player.play("curious_tilt")
			state = "PAUSE"
			state_timer = 1.8
		elif behavior == "FLYER_GLIDE" and (state == "PERCHED" or state == "NECTAR_SIP"):
			state_timer = 0.05
		elif anim_player and anim_player.has_animation("curious_tilt"):
			anim_player.play("curious_tilt")


func _process(delta: float) -> void:
	if is_instance_valid(selection_ring) and selection_ring.visible:
		var halo_pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
		selection_ring.scale = Vector2.ONE * lerpf(0.96, 1.08, halo_pulse)
		selection_ring.modulate.a = lerpf(0.65, 0.95, halo_pulse)

	if tap_spring > 0.0:
		tap_spring = maxf(0.0, tap_spring - delta * 1.4)
		shader_mat.set_shader_parameter("tap_spring", tap_spring)

	if reaction_shake > 0.0:
		reaction_shake = maxf(0.0, reaction_shake - delta * 2.2)
		shader_mat.set_shader_parameter("reaction_shake", reaction_shake)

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
		MotionController.step_flyer(self, delta)
	else:
		MotionController.step_grounded(self, delta)
