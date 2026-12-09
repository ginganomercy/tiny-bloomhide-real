class_name CircadianLighting2D
extends Node2D

## Manages Day / Dusk / Night circadian lighting transitions in the Overworld,
## activating PointLight2D garden lanterns and glowing nocturnal firefly marsh spots.

signal phase_changed(new_phase: String)

const TIME_PHASES := ["DAY", "DUSK", "NIGHT"]
const PHASE_LABELS := {
	"DAY": "Siang",
	"DUSK": "Senja",
	"NIGHT": "Malam"
}
const PHASE_TINTS := {
	"DAY": Color(1.0, 1.0, 1.0, 1.0),
	"DUSK": Color(0.95, 0.74, 0.56, 1.0),
	"NIGHT": Color(0.48, 0.56, 0.80, 1.0)
}
const CIRCADIAN_PHASE_DURATION_SEC: float = 120.0
const PHASE_TWEEN_SEC: float = 0.95
const LIGHT_PULSE_SPEED: float = 2.6
const LIGHT_PULSE_AMP: float = 0.07

var current_phase: String = "DAY"
var auto_cycle_enabled: bool = false
var cycle_clock: float = 0.0
var pulse_clock: float = 0.0
var canvas_mod: CanvasModulate
var lantern_lights: Array = []
var _phase_tween: Tween = null
var _cached_radial_tex: ImageTexture = null


## Initializes the CanvasModulate tint node for day-night lighting.
func _ready() -> void:
	canvas_mod = CanvasModulate.new()
	canvas_mod.name = "CircadianModulate"
	canvas_mod.color = PHASE_TINTS["DAY"]
	add_child(canvas_mod)


## Spawns a PointLight2D lantern or firefly glow node at the given world coordinates.
func add_lantern_light(world_pos: Vector2, is_firefly: bool = false) -> void:
	if _cached_radial_tex == null:
		_cached_radial_tex = _create_radial_glow_texture()
	var light := PointLight2D.new()
	light.position = world_pos
	light.texture = _cached_radial_tex
	light.color = Color(0.96, 0.90, 0.35, 1.0) if is_firefly else Color(1.0, 0.82, 0.44, 1.0)
	light.texture_scale = 0.95 if is_firefly else 1.65
	light.energy = 0.0
	add_child(light)
	lantern_lights.append({"node": light, "isFirefly": is_firefly, "phaseOffset": float(lantern_lights.size()) * 0.9})
	_refresh_lights()


## Applies ambient tint and light energies smoothly for ("DAY", "DUSK", or "NIGHT").
func set_time_of_day(phase: String) -> void:
	if not PHASE_TINTS.has(phase):
		return
	current_phase = phase
	var target_color: Color = PHASE_TINTS[phase]
	if is_instance_valid(canvas_mod):
		if _phase_tween and _phase_tween.is_valid():
			_phase_tween.kill()
		if is_inside_tree():
			# Initial 45% response step keeps UI clicks feeling instantaneous while smoothly easing the tail
			canvas_mod.color = canvas_mod.color.lerp(target_color, 0.45)
			_phase_tween = create_tween()
			_phase_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_phase_tween.tween_property(canvas_mod, "color", target_color, PHASE_TWEEN_SEC)
		else:
			canvas_mod.color = target_color
	_refresh_lights()
	phase_changed.emit(current_phase)


## Advances to the next circadian phase in TIME_PHASES order and returns its ID.
func cycle_next_phase() -> String:
	var idx: int = TIME_PHASES.find(current_phase)
	var next_phase: String = TIME_PHASES[(idx + 1) % TIME_PHASES.size()]
	set_time_of_day(next_phase)
	return next_phase


## Returns the localized display label for the current circadian phase.
func get_phase_display_label() -> String:
	return str(PHASE_LABELS.get(current_phase, current_phase))


func _process(delta: float) -> void:
	pulse_clock += delta
	if current_phase != "DAY":
		_pulse_active_lights()
	if auto_cycle_enabled:
		cycle_clock += delta
		if cycle_clock >= CIRCADIAN_PHASE_DURATION_SEC:
			cycle_clock = 0.0
			cycle_next_phase()


func _pulse_active_lights() -> void:
	var is_night: bool = (current_phase == "NIGHT")
	for item_raw in lantern_lights:
		var item: Dictionary = item_raw as Dictionary
		var l: PointLight2D = item["node"] as PointLight2D
		if not is_instance_valid(l):
			continue
		var is_ff: bool = bool(item["isFirefly"])
		var base_e: float = (0.85 if is_night else 0.0) if is_ff else (0.95 if is_night else 0.40)
		if base_e > 0.01:
			var offset: float = float(item.get("phaseOffset", 0.0))
			l.energy = maxf(0.0, base_e + sin(pulse_clock * LIGHT_PULSE_SPEED + offset) * LIGHT_PULSE_AMP)


func _refresh_lights() -> void:
	var is_night: bool = (current_phase == "NIGHT")
	var is_dusk: bool = (current_phase == "DUSK")
	for item_raw in lantern_lights:
		var item: Dictionary = item_raw as Dictionary
		var l: PointLight2D = item["node"] as PointLight2D
		if not is_instance_valid(l):
			continue
		if bool(item["isFirefly"]):
			l.energy = 0.85 if is_night else 0.0
		else:
			l.energy = 0.95 if is_night else (0.40 if is_dusk else 0.0)


func _create_radial_glow_texture() -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := Vector2(sz * 0.5, sz * 0.5)
	for yy in range(sz):
		for xx in range(sz):
			var d: float = clampf(Vector2(xx, yy).distance_to(c) / (sz * 0.5), 0.0, 1.0)
			var a: float = pow(1.0 - d, 2.0)
			img.set_pixel(xx, yy, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)
