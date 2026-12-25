class_name TitleCinematicStage
extends RefCounted

## Builds and choreographs TitleScreen's live 3D SubViewport conservatory backdrop,
## god-rays/vignette gl_compatibility shader overlay, ambiance phase switcher, and input parallax.

const DIORAMA_SCENE_PATH := "res://scenes/diorama/TitleDiorama3D.tscn"
const ATMO_SHADER: Shader = preload("res://shaders/title_cinematic_atmosphere.gdshader")

const AMBIANCE_LABELS := {
	"DAY": "☀ Pagi Cerah",
	"DUSK": "🌇 Senja Emas",
	"NIGHT": "🌙 Malam Lentera",
}
const AMBIANCE_MOOD_VAL := {"DAY": 0.0, "DUSK": 0.5, "NIGHT": 1.0}


## Mounts SubViewport (own_world_3d) + TitleDiorama3D + Atmosphere shader behind Title UI.
static func mount_stage(backdrop_host: Control) -> Dictionary:
	if not is_instance_valid(backdrop_host):
		return {}
	for child in backdrop_host.get_children():
		child.queue_free()

	backdrop_host.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vp_cont := SubViewportContainer.new()
	vp_cont.name = "CinematicViewportContainer"
	vp_cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	vp_cont.stretch = true
	vp_cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop_host.add_child(vp_cont)

	var svp := SubViewport.new()
	svp.name = "CinematicSubViewport"
	svp.own_world_3d = true
	svp.handle_input_locally = false
	svp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	vp_cont.add_child(svp)

	var diorama_inst: Node3D = null
	if ResourceLoader.exists(DIORAMA_SCENE_PATH):
		var packed := load(DIORAMA_SCENE_PATH) as PackedScene
		if packed:
			diorama_inst = packed.instantiate() as Node3D
			svp.add_child(diorama_inst)

	var shader_mat := ShaderMaterial.new()
	shader_mat.shader = ATMO_SHADER
	shader_mat.set_shader_parameter("time_mood", 0.5)

	var atmo_rect := ColorRect.new()
	atmo_rect.name = "AtmosphereOverlay"
	atmo_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	atmo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atmo_rect.material = shader_mat
	backdrop_host.add_child(atmo_rect)

	return {
		"viewport_container": vp_cont,
		"subviewport": svp,
		"diorama": diorama_inst,
		"atmo_rect": atmo_rect,
		"shader_mat": shader_mat,
	}


## Cycles 3D diorama time-of-day (DAY/DUSK/NIGHT), smoothly shifts atmosphere shader, and updates pill label.
static func cycle_ambiance(stage_refs: Dictionary, host: Node, pill_btn: Button = null) -> String:
	var diorama: Node3D = stage_refs.get("diorama") as Node3D
	if not is_instance_valid(diorama) or not diorama.has_method("cycle_ambiance"):
		return "DUSK"
	var next_phase: String = str(diorama.cycle_ambiance())
	var mat: ShaderMaterial = stage_refs.get("shader_mat") as ShaderMaterial
	var mood_val: float = float(AMBIANCE_MOOD_VAL.get(next_phase, 0.5))
	if mat:
		if is_instance_valid(host) and host.is_inside_tree():
			var tw := host.create_tween()
			tw.tween_property(mat, "shader_parameter/time_mood", mood_val, 0.75).set_trans(Tween.TRANS_CUBIC)
		else:
			mat.set_shader_parameter("time_mood", mood_val)
	if is_instance_valid(pill_btn):
		pill_btn.text = str(AMBIANCE_LABELS.get(next_phase, next_phase))
	return next_phase


## Converts mouse movement or touch drag into subtle live 3D camera parallax & mascot depth shift.
static func apply_parallax_input(stage_refs: Dictionary, event: InputEvent, logo_stage: Control, vp_size: Vector2) -> void:
	if not (event is InputEventMouseMotion or event is InputEventScreenDrag):
		return
	var pos: Vector2 = event.position
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return
	var norm := Vector2((pos.x / vp_size.x) * 2.0 - 1.0, (pos.y / vp_size.y) * 2.0 - 1.0)
	var diorama: Node3D = stage_refs.get("diorama") as Node3D
	if is_instance_valid(diorama) and diorama.has_method("set_parallax_cursor"):
		diorama.set_parallax_cursor(norm)
	if is_instance_valid(logo_stage):
		var med := logo_stage.get_node_or_null("MedallionBg") as Control
		var mantis := logo_stage.get_node_or_null("MantisLogo") as Control
		var sparkles := logo_stage.get_node_or_null("SparklesLayer") as Control
		if is_instance_valid(med):
			med.position = Vector2(-norm.x * 3.0, -norm.y * 2.0)
		if is_instance_valid(mantis):
			mantis.position = Vector2(-norm.x * 6.0, -norm.y * 4.0)
		if is_instance_valid(sparkles):
			sparkles.position = Vector2(-norm.x * 9.0, -norm.y * 6.0)


## Plays cohesive entrance reveal for LogoStage, Wordmark, and FrostedMenuCard without locking input.
static func play_intro_choreography(host: Node, logo_stage: Control, wordmark: Control, menu_card: Control) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	if is_instance_valid(logo_stage):
		logo_stage.pivot_offset = logo_stage.size * 0.5
		logo_stage.modulate.a = 0.0
		logo_stage.scale = Vector2(0.94, 0.94)
		var tw_logo := host.create_tween().set_parallel(true)
		tw_logo.tween_property(logo_stage, "modulate:a", 1.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw_logo.tween_property(logo_stage, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(wordmark):
		wordmark.modulate.a = 0.0
		var tw_wm := host.create_tween()
		tw_wm.tween_interval(0.08)
		tw_wm.tween_property(wordmark, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if is_instance_valid(menu_card):
		menu_card.modulate.a = 0.0
		var tw_card := host.create_tween()
		tw_card.tween_interval(0.10)
		tw_card.tween_property(menu_card, "modulate:a", 1.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Triggers subtle dolly zoom forward when player enters the game from the Title Screen.
static func play_exit_push_in(stage_refs: Dictionary) -> void:
	var diorama: Node3D = stage_refs.get("diorama") as Node3D
	if is_instance_valid(diorama) and diorama.has_method("play_start_push_in"):
		diorama.play_start_push_in()
