class_name TitleBackdrop3DController
extends Node3D

## Live 3D Botanical Conservatory Panorama stage for TitleScreen.
## Mounts VALLEY_HUB HD-2D terrain, glowing Conservatory & Bakery landmarks, waterfall,
## multi-layer flora, foreground Orchid Mantis perch, and smooth cinematic dolly camera.

const WorldBuilder = preload("res://scripts/overworld/OverworldWorldBuilder.gd")
const TerrainBuilder = preload("res://scripts/diorama/World3DTerrainBuilder.gd")
const ArchBuilder = preload("res://scripts/diorama/World3DArchitectureBuilder.gd")
const FloraBuilder = preload("res://scripts/diorama/World3DFloraBuilder.gd")
const AtmosphereFX = preload("res://scripts/diorama/World3DAtmosphereFX.gd")
const ElevationMap = preload("res://scripts/diorama/World3DElevationMap.gd")
const TexFactory = preload("res://scripts/diorama/World3DTextureFactory.gd")

const MAPS_JSON_PATH := "res://data/overworld_maps.json"
const ORCHID_MANTIS_TEX_PATH := "res://assets/sprites/creatures/ORC_01/imago_sway_rest.webp"
const BASE_CAM_ORIGIN := Vector3(23.6, 3.65, 17.8)
const BASE_LOOK_TARGET := Vector3(19.6, 1.35, 9.6)
const START_FOV_DEG: float = 42.0
const TARGET_FOV_DEG: float = 36.0
const INTRO_ZOOM_SEC: float = 1.45

var map_data: Dictionary = {}
var current_ambiance: String = "DUSK"
var _arch_refs: Dictionary = {}
var _atmo_fx: Dictionary = {}
var _dolly_clock: float = 0.0
var _parallax_target := Vector2.ZERO
var _parallax_smooth := Vector2.ZERO

@onready var terrain_root: Node3D = %TerrainRoot
@onready var arch_root: Node3D = %ArchitectureRoot
@onready var flora_root: Node3D = %FloraRoot
@onready var hero_perch: Node3D = %HeroOrchidPerch
@onready var circadian_3d: Node3D = %CircadianLighting3D
@onready var cine_cam: Camera3D = %TitleCineCamera3D


## Instantiates VALLEY_HUB 3D panorama, hero foreground orchid perch, lanterns, and intro dolly.
func _ready() -> void:
	map_data = WorldBuilder.load_map_data(MAPS_JSON_PATH, "VALLEY_HUB")
	TerrainBuilder.build_diorama_terrain(terrain_root, map_data)
	_arch_refs = ArchBuilder.build_landmarks_and_water(arch_root, map_data)
	FloraBuilder.build_flora_and_mist(flora_root, map_data)
	_atmo_fx = AtmosphereFX.setup_atmosphere_fx(flora_root, map_data)

	_mount_lanterns()
	_build_hero_foreground_perch()
	set_ambiance("DUSK")
	play_intro_zoom()


## Smoothly eases camera FOV inward for a studio-grade opening film beat.
func play_intro_zoom() -> void:
	if not is_instance_valid(cine_cam):
		return
	cine_cam.fov = START_FOV_DEG
	if is_inside_tree():
		var tw := create_tween()
		tw.tween_property(cine_cam, "fov", TARGET_FOV_DEG, INTRO_ZOOM_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Smoothly nudges camera toward Overworld valley gate during Start/Continue fade-out.
func play_start_push_in() -> void:
	if is_instance_valid(cine_cam) and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(cine_cam, "fov", 30.5, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


## Updates live 3D time-of-day atmosphere ("DAY", "DUSK", or "NIGHT") cleanly.
func set_ambiance(phase: String) -> void:
	current_ambiance = phase
	if is_instance_valid(circadian_3d) and circadian_3d.has_method("set_time_of_day"):
		circadian_3d.set_time_of_day(phase)
	ArchBuilder.apply_lighting_phase(_arch_refs, phase)


## Cycles through golden-morning, amber-dusk, and luminous firefly-night diorama scenes.
func cycle_ambiance() -> String:
	var order := ["DAY", "DUSK", "NIGHT"]
	var idx: int = order.find(current_ambiance)
	var next_phase: String = order[(idx + 1) % order.size()]
	set_ambiance(next_phase)
	return next_phase


## Accepts normalized [-1..1] pointer/touch offset for gentle live 3D camera parallax.
func set_parallax_cursor(norm_offset: Vector2) -> void:
	_parallax_target = Vector2(clampf(norm_offset.x, -1.0, 1.0), clampf(norm_offset.y, -1.0, 1.0))


func _mount_lanterns() -> void:
	if not is_instance_valid(circadian_3d):
		return
	var ground: Array = map_data.get("groundLayer", [])
	var decor: Array = map_data.get("decorLayer", [])
	for tz in range(decor.size()):
		var row: Array = decor[tz] as Array
		for tx in range(row.size()):
			if int(row[tx]) == 15:
				circadian_3d.add_lantern_light(Vector3(float(tx) + 0.5, ElevationMap.get_tile_base_elevation(tx, tz, ground), float(tz) + 0.5), false)
			elif int(row[tx]) == 12 and (tx + tz) % 9 == 0:
				circadian_3d.add_lantern_light(Vector3(float(tx) + 0.5, ElevationMap.get_tile_base_elevation(tx, tz, ground), float(tz) + 0.5), true)


func _build_hero_foreground_perch() -> void:
	if not is_instance_valid(hero_perch):
		return
	for child in hero_perch.get_children():
		child.queue_free()

	hero_perch.position = Vector3(21.6, 2.15, 14.9)
	var wood_mat := TexFactory.make_textured_mat(TexFactory.get_timber_plank_tex(), 0.80)
	var stem := CylinderMesh.new()
	stem.bottom_radius = 0.055
	stem.top_radius = 0.032
	stem.height = 1.45
	var stem_inst := MeshInstance3D.new()
	stem_inst.mesh = stem
	stem_inst.material_override = wood_mat
	stem_inst.rotation_degrees = Vector3(12.0, 0.0, 56.0)
	hero_perch.add_child(stem_inst)

	# Foreground 3D Orchid Mantis hero silhouette
	if ResourceLoader.exists(ORCHID_MANTIS_TEX_PATH):
		var mantis := Sprite3D.new()
		mantis.name = "HeroOrchidMantis3D"
		mantis.texture = load(ORCHID_MANTIS_TEX_PATH) as Texture2D
		mantis.pixel_size = 0.00145
		mantis.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		mantis.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		mantis.shaded = true
		mantis.position = Vector3(-0.22, 0.42, 0.08)
		hero_perch.add_child(mantis)


func _process(delta: float) -> void:
	_dolly_clock += delta
	AtmosphereFX.step_ambient_butterflies(_atmo_fx, delta)
	_parallax_smooth = _parallax_smooth.lerp(_parallax_target, clampf(delta * 4.5, 0.0, 1.0))

	if is_instance_valid(cine_cam):
		var sway_x: float = sin(_dolly_clock * 0.24) * 1.15 + _parallax_smooth.x * 0.55
		var sway_y: float = cos(_dolly_clock * 0.31) * 0.28 - _parallax_smooth.y * 0.25
		var sway_z: float = sin(_dolly_clock * 0.18) * 0.65
		cine_cam.position = BASE_CAM_ORIGIN + Vector3(sway_x, sway_y, sway_z)
		cine_cam.look_at(BASE_LOOK_TARGET + Vector3(_parallax_smooth.x * 0.20, _parallax_smooth.y * -0.10, 0.0), Vector3.UP)
