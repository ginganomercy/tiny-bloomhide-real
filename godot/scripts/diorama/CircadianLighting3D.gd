class_name CircadianLighting3D
extends Node3D

## Visual-first HD-2D 3-phase circadian lighting rig for OverworldWorld3D.
## Controls shadowed DirectionalLight3D sun angles, ProceduralSkyMaterial horizon palette,
## atmospheric mist Fog, ACES tonemapping + soft glow bloom, and lantern OmniLight3D breathing.

signal phase_changed(new_phase: String)

const TIME_PHASES := ["DAY", "DUSK", "NIGHT"]
const PHASE_LABELS := {"DAY": "Siang", "DUSK": "Senja", "NIGHT": "Malam"}
const PHASE_TWEEN_SEC: float = 0.95
const MAX_ACTIVE_OMNI_LIGHTS: int = 5
const LIGHT_PULSE_SPEED: float = 2.4

const PHASE_SPECS := {
	"DAY": {
		"sun_color": Color(1.0, 0.95, 0.84, 1.0),
		"sun_energy": 1.32,
		"sun_rot_deg": Vector3(-48.0, -34.0, 0.0),
		"sky_top": Color(0.42, 0.72, 0.94, 1.0),
		"sky_horizon": Color(0.84, 0.92, 0.88, 1.0),
		"ambient_color": Color(0.76, 0.82, 0.76, 1.0),
		"ambient_energy": 0.62,
		"fog_color": Color(0.84, 0.91, 0.84, 1.0),
		"fog_density": 0.008,
	},
	"DUSK": {
		"sun_color": Color(1.0, 0.66, 0.36, 1.0),
		"sun_energy": 1.15,
		"sun_rot_deg": Vector3(-22.0, -56.0, 0.0),
		"sky_top": Color(0.32, 0.28, 0.52, 1.0),
		"sky_horizon": Color(0.96, 0.58, 0.36, 1.0),
		"ambient_color": Color(0.78, 0.54, 0.44, 1.0),
		"ambient_energy": 0.48,
		"fog_color": Color(0.86, 0.62, 0.48, 1.0),
		"fog_density": 0.015,
	},
	"NIGHT": {
		"sun_color": Color(0.56, 0.68, 0.98, 1.0),
		"sun_energy": 0.48,
		"sun_rot_deg": Vector3(-40.0, 42.0, 0.0),
		"sky_top": Color(0.06, 0.09, 0.22, 1.0),
		"sky_horizon": Color(0.18, 0.24, 0.42, 1.0),
		"ambient_color": Color(0.36, 0.44, 0.66, 1.0),
		"ambient_energy": 0.44,
		"fog_color": Color(0.16, 0.22, 0.38, 1.0),
		"fog_density": 0.020,
	},
}

var current_phase: String = "DAY"
var sun_light: DirectionalLight3D
var world_env: WorldEnvironment
var sky_mat: ProceduralSkyMaterial
var lantern_lights: Array = []
var _phase_tween: Tween = null
var _pulse_clock: float = 0.0


## Initializes high-visual 3D sunlight, shadowed mood, sky, fog, and tonemap bloom.
func _ready() -> void:
	_setup_sun_and_environment()
	set_time_of_day("DAY")


func _setup_sun_and_environment() -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.name = "ValleySunLight"
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_max_distance = 52.0
	sun_light.directional_shadow_blend_splits = true
	sun_light.shadow_bias = 0.03
	add_child(sun_light)

	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.ground_bottom_color = Color(0.24, 0.30, 0.22, 1.0)
	sky_mat.ground_horizon_color = Color(0.58, 0.66, 0.56, 1.0)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.16
	env.fog_enabled = true
	env.fog_light_energy = 0.72

	world_env = WorldEnvironment.new()
	world_env.name = "ValleyEnvironment"
	world_env.environment = env
	add_child(world_env)


## Registers a warm village lantern or emerald marsh firefly OmniLight3D within mobile budget caps.
func add_lantern_light(world_pos: Vector3, is_firefly: bool = false) -> void:
	if lantern_lights.size() >= MAX_ACTIVE_OMNI_LIGHTS:
		return
	var omni := OmniLight3D.new()
	omni.position = world_pos + Vector3(0.0, 0.85, 0.0)
	omni.light_color = Color(0.56, 0.96, 0.62, 1.0) if is_firefly else Color(1.0, 0.78, 0.36, 1.0)
	omni.omni_range = 4.2 if is_firefly else 5.8
	omni.omni_attenuation = 1.35
	omni.light_energy = 0.0
	add_child(omni)
	lantern_lights.append({"node": omni, "isFirefly": is_firefly, "offset": float(lantern_lights.size()) * 1.1})
	_refresh_lanterns()


## Transitions sunlight, sky colors, fog, and lantern bloom smoothly between DAY, DUSK, and NIGHT.
func set_time_of_day(phase: String) -> void:
	if not PHASE_SPECS.has(phase):
		return
	current_phase = phase
	var spec: Dictionary = PHASE_SPECS[phase]
	var env: Environment = world_env.environment if is_instance_valid(world_env) else null

	if is_inside_tree():
		if _phase_tween and _phase_tween.is_valid():
			_phase_tween.kill()
		_phase_tween = create_tween().set_parallel(true)
		_phase_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if is_instance_valid(sun_light):
			_phase_tween.tween_property(sun_light, "light_color", spec["sun_color"], PHASE_TWEEN_SEC)
			_phase_tween.tween_property(sun_light, "light_energy", float(spec["sun_energy"]), PHASE_TWEEN_SEC)
			_phase_tween.tween_property(sun_light, "rotation_degrees", spec["sun_rot_deg"], PHASE_TWEEN_SEC)
		if env:
			_phase_tween.tween_property(env, "ambient_light_color", spec["ambient_color"], PHASE_TWEEN_SEC)
			_phase_tween.tween_property(env, "ambient_light_energy", float(spec["ambient_energy"]), PHASE_TWEEN_SEC)
			_phase_tween.tween_property(env, "fog_light_color", spec["fog_color"], PHASE_TWEEN_SEC)
			_phase_tween.tween_property(env, "fog_density", float(spec["fog_density"]), PHASE_TWEEN_SEC)
		if sky_mat:
			_phase_tween.tween_property(sky_mat, "sky_top_color", spec["sky_top"], PHASE_TWEEN_SEC)
			_phase_tween.tween_property(sky_mat, "sky_horizon_color", spec["sky_horizon"], PHASE_TWEEN_SEC)
	else:
		if is_instance_valid(sun_light):
			sun_light.light_color = spec["sun_color"]
			sun_light.light_energy = float(spec["sun_energy"])
			sun_light.rotation_degrees = spec["sun_rot_deg"]
		if env:
			env.ambient_light_color = spec["ambient_color"]
			env.ambient_light_energy = float(spec["ambient_energy"])
			env.fog_light_color = spec["fog_color"]
			env.fog_density = float(spec["fog_density"])
		if sky_mat:
			sky_mat.sky_top_color = spec["sky_top"]
			sky_mat.sky_horizon_color = spec["sky_horizon"]

	_refresh_lanterns()
	phase_changed.emit(current_phase)


## Advances to the next circadian phase and returns its ID.
func cycle_next_phase() -> String:
	var idx: int = TIME_PHASES.find(current_phase)
	var next_phase: String = TIME_PHASES[(idx + 1) % TIME_PHASES.size()]
	set_time_of_day(next_phase)
	return next_phase


## Returns localized Indonesian label for the current phase.
func get_phase_display_label() -> String:
	return str(PHASE_LABELS.get(current_phase, current_phase))


func _process(delta: float) -> void:
	_pulse_clock += delta
	if current_phase != "DAY":
		var is_night: bool = (current_phase == "NIGHT")
		for item_raw in lantern_lights:
			var item: Dictionary = item_raw as Dictionary
			var l: OmniLight3D = item["node"] as OmniLight3D
			if not is_instance_valid(l):
				continue
			var base_e: float = (1.65 if is_night else 0.0) if bool(item["isFirefly"]) else (1.95 if is_night else 0.90)
			if base_e > 0.01:
				l.light_energy = maxf(0.0, base_e + sin(_pulse_clock * LIGHT_PULSE_SPEED + float(item["offset"])) * 0.22)


func _refresh_lanterns() -> void:
	var is_night: bool = (current_phase == "NIGHT")
	var is_dusk: bool = (current_phase == "DUSK")
	for item_raw in lantern_lights:
		var item: Dictionary = item_raw as Dictionary
		var l: OmniLight3D = item["node"] as OmniLight3D
		if not is_instance_valid(l):
			continue
		if bool(item["isFirefly"]):
			l.light_energy = 1.65 if is_night else 0.0
		else:
			l.light_energy = 1.95 if is_night else (0.90 if is_dusk else 0.0)
