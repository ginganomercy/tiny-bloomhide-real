class_name InsectCreature3D
extends Node3D

## Interactive 3D aquarium specimen inside TerrariumMain3D Glass Box.
## Animates butterflies, dragonflies, mantis perches, and beetles across true Z depth
## with wingspan_creature_3d shader glow, halo rings, care reactions, and Area3D selection.

signal specimen_selected(instance_id: String)

const ShadowHelper = preload("res://scripts/diorama/BlobShadow3DHelper.gd")
const CREATURE_3D_SHADER: Shader = preload("res://shaders/wingspan_creature_3d.gdshader")
const RARITY_TINTS := [
	Color(1.0, 1.0, 1.0),
	Color(0.28, 0.85, 0.52),
	Color(0.95, 0.35, 0.52),
	Color(0.68, 0.44, 0.96),
	Color(1.0, 0.78, 0.22),
]

var instance_id: String = ""
var species_id: String = ""
var lifecycle_stage: String = "IMAGO"
var behavior_type: String = "PATROL_CRAWLER"
var is_selected_specimen: bool = false
var is_dormant: bool = false
var rarity_idx: int = 0
var home_anchor: Vector3 = Vector3.ZERO
var motion_clock: float = randf() * TAU
var mesh_card: MeshInstance3D
var shader_mat: ShaderMaterial
var halo_ring: Sprite3D
var _textures: Dictionary = {}
var _active_pose_key: String = ""
var _care_anim_active: bool = false


## Configures specimen 3D sprite quad, rarity shader, 3D habitat perch, and selection ring.
func setup_specimen(
	p_sp_id: String,
	p_behavior: String,
	p_textures: Dictionary,
	p_default_pose: String,
	p_inst_id: String,
	p_stage: String,
	p_rarity_idx: int,
	p_dormant: bool,
	p_slot_idx: int
) -> void:
	species_id = p_sp_id
	behavior_type = p_behavior
	_textures = p_textures
	instance_id = p_inst_id
	lifecycle_stage = p_stage
	rarity_idx = p_rarity_idx
	is_dormant = p_dormant

	home_anchor = _compute_habitat_anchor(p_sp_id, p_stage, p_slot_idx)
	position = home_anchor

	var qm := QuadMesh.new()
	qm.size = Vector2(1.05, 1.05) if (p_stage == "IMAGO" or p_stage == "ELDER") else Vector2(0.72, 0.72)

	var tex: Texture2D = _textures.get(p_default_pose, null) as Texture2D
	if tex == null and not _textures.is_empty():
		tex = _textures.values()[0] as Texture2D
	_active_pose_key = p_default_pose

	shader_mat = ShaderMaterial.new()
	shader_mat.shader = CREATURE_3D_SHADER
	shader_mat.set_shader_parameter("albedo_tex", tex)
	shader_mat.set_shader_parameter("wing_beat_hz", 7.5 if p_behavior == "FLYER_GLIDE" else 2.2)
	shader_mat.set_shader_parameter("wing_beat_amp", 0.05 if p_behavior == "FLYER_GLIDE" else 0.015)

	mesh_card = MeshInstance3D.new()
	mesh_card.name = "CreatureQuad3D"
	mesh_card.mesh = qm
	mesh_card.material_override = shader_mat
	mesh_card.position = Vector3(0.0, 0.42, 0.0)
	mesh_card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mesh_card)

	ShadowHelper.attach_shadow(self, 0.9, 0.02)

	halo_ring = ShadowHelper.attach_shadow(self, 1.25, 0.025)
	halo_ring.name = "SelectionHalo3D"
	halo_ring.modulate = Color(1.0, 0.85, 0.25, 0.85)
	halo_ring.visible = false

	# Area3D click collider for responsive tap-select inside 3D Glass Box
	var area := Area3D.new()
	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.65
	col.shape = sp
	col.position = Vector3(0.0, 0.42, 0.0)
	area.add_child(col)
	area.input_event.connect(func(_cam: Node, event: InputEvent, _pos: Vector3, _n: Vector3, _idx: int) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			specimen_selected.emit(instance_id)
			trigger_tap_reaction()
	)
	add_child(area)

	update_runtime_visual_state(rarity_idx, is_dormant)


## Highlights selection halo beneath active specimen.
func set_selected(selected: bool) -> void:
	is_selected_specimen = selected
	if is_instance_valid(halo_ring):
		halo_ring.visible = selected


## Updates rarity shimmer and dormancy tint live.
func update_runtime_visual_state(p_rarity_idx: int, p_dormant: bool) -> void:
	rarity_idx = p_rarity_idx
	is_dormant = p_dormant
	if shader_mat:
		shader_mat.set_shader_parameter("dormant_mix", 0.82 if is_dormant else 0.0)
		shader_mat.set_shader_parameter("rare_glow", clampf(float(rarity_idx) * 0.25, 0.0, 1.0))
		var r_col: Color = RARITY_TINTS[clampi(rarity_idx, 0, RARITY_TINTS.size() - 1)]
		shader_mat.set_shader_parameter("rarity_tint", Vector3(r_col.r, r_col.g, r_col.b))


## Plays distinct species care animation (MIST refreshing shake vs FEED nectar sip).
func trigger_care_reaction(kind: String) -> void:
	if not is_inside_tree() or not is_instance_valid(mesh_card):
		return
	_care_anim_active = true
	var tw := create_tween()
	if kind == "MIST":
		tw.tween_property(mesh_card, "rotation_degrees:z", -10.0, 0.08)
		tw.tween_property(mesh_card, "rotation_degrees:z", 10.0, 0.10)
		tw.tween_property(mesh_card, "rotation_degrees:z", -6.0, 0.08)
		tw.tween_property(mesh_card, "rotation_degrees:z", 0.0, 0.10)
	elif kind == "FEED":
		tw.tween_property(mesh_card, "rotation_degrees:x", 16.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(mesh_card, "position:y", 0.34, 0.16)
		tw.tween_property(mesh_card, "rotation_degrees:x", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(mesh_card, "position:y", 0.42, 0.22)
	else:
		trigger_tap_reaction()
	tw.finished.connect(func() -> void: _care_anim_active = false)


## Bounces specimen briefly upward when interacted with.
func trigger_tap_reaction() -> void:
	if not is_inside_tree() or not is_instance_valid(mesh_card):
		return
	var tw := create_tween()
	tw.tween_property(mesh_card, "position:y", 0.72, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mesh_card, "position:y", 0.42, 0.18).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Aligns mesh_card smoothly around Y-axis to always face active Camera3D during Glass-Box orbit.
func align_to_camera(cam: Camera3D) -> void:
	if not is_instance_valid(cam) or not is_instance_valid(mesh_card):
		return
	var to_cam: Vector3 = cam.global_position - mesh_card.global_position
	mesh_card.rotation.y = atan2(to_cam.x, to_cam.z)


func _process(delta: float) -> void:
	if is_inside_tree() and get_viewport() != null:
		align_to_camera(get_viewport().get_camera_3d())
	if is_dormant or _care_anim_active:
		return
	motion_clock += delta
	if behavior_type == "FLYER_GLIDE" and (lifecycle_stage == "IMAGO" or lifecycle_stage == "ELDER"):
		var sin_lift: float = sin(motion_clock * 2.3)
		position = home_anchor + Vector3(cos(motion_clock * 1.1) * 0.95, 0.45 + sin_lift * 0.30, sin(motion_clock * 0.9) * 0.45)
		var flight_pose: String = "FLIGHT_GLIDE" if (sin_lift > 0.1 and _textures.has("FLIGHT_GLIDE")) else ("WINGS_OPEN" if _textures.has("WINGS_OPEN") else "")
		if not flight_pose.is_empty() and flight_pose != _active_pose_key and shader_mat:
			_active_pose_key = flight_pose
			shader_mat.set_shader_parameter("albedo_tex", _textures[flight_pose] as Texture2D)
	elif behavior_type == "PERCH_AMBUSH":
		position = home_anchor + Vector3(sin(motion_clock * 0.8) * 0.12, sin(motion_clock * 1.6) * 0.04, 0.0)
	else:
		position = home_anchor + Vector3(sin(motion_clock * 0.75) * 0.85, 0.0, cos(motion_clock * 0.55) * 0.35)


static func _compute_habitat_anchor(sp_id: String, stage: String, slot_idx: int) -> Vector3:
	var spread_x: float = lerpf(-2.6, 2.6, fmod(float(slot_idx) * 0.31 + 0.15, 1.0))
	if sp_id in ["ORC_01", "ORC_02", "AMB_02"]:
		return Vector3(1.1 + float(slot_idx % 2) * 0.55, 0.75, -0.15)
	if sp_id in ["MSH_02", "MSH_03", "AMB_01"]:
		return Vector3(-0.35 + spread_x * 0.35, -0.12, -0.25)
	if (sp_id in ["MDW_01", "MDW_03", "MRS_01", "MRS_02"]) and (stage == "IMAGO" or stage == "ELDER"):
		return Vector3(spread_x, 0.75, -0.45 + fmod(float(slot_idx) * 0.37, 0.9))
	return Vector3(spread_x, -0.56, -0.5 + fmod(float(slot_idx) * 0.29, 1.0))
