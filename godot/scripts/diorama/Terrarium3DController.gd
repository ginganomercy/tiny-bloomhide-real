class_name Terrarium3DController
extends Node3D

## Controller for the 2.5D Botanical Glass-Box Terrarium (Sprints 75-76).
## Drives Glass-Box 3D diorama loading, ±14° drag orbit + pinch zoom, 3D CPUParticles2D/3D
## mist/honey bursts, specimen care actions, and full parity with TerrariumHudPresenter.

const HabitatLoader = preload("res://scripts/scenes/terrarium/TerrariumHabitatLoader.gd")
const HudPresenter = preload("res://scripts/scenes/terrarium/TerrariumHudPresenter.gd")
const BoxBuilder3D = preload("res://scripts/diorama/Terrarium3DHabitatBuilder.gd")
const Creature3DScript = preload("res://scripts/diorama/InsectCreature3D.gd")
const VisualRouter = preload("res://scripts/diorama/SceneVisualRouter.gd")

const HABITAT_JSON_PATH := "res://data/terrarium_habitat.json"
const MANIFEST_JSON_PATH := "res://assets/sprites/manifest.json"
const BREEDING_SHOP_SCENE_PATH := "res://scenes/screens/BreedingShop.tscn"
const COLLECTION_SCENE_PATH := "res://scenes/screens/CollectionCatalog.tscn"
const RARITY_INDEX_MAP := {"COMMON": 0, "UNCOMMON": 1, "RARE": 2, "EPIC": 3, "MYTHIC": 4}

const MAX_ORBIT_YAW_DEG: float = 14.0
const MIN_FOV: float = 24.0
const MAX_FOV: float = 42.0
const CAMERA_PIVOT := Vector3(0.0, 0.55, -0.25)
const CAMERA_DIST: float = 8.4

var habitat_data: Dictionary = {}
var manifest_data: Dictionary = {}
var selected_instance_id: String = ""
var creature_nodes: Dictionary = {}
var target_yaw_deg: float = 0.0
var target_fov: float = 38.0
var is_dragging_orbit: bool = false
var active_touches: Dictionary = {}
var last_pinch_dist: float = -1.0

@onready var box_root: Node3D = %GlassBoxRoot
@onready var creatures_root: Node3D = %Creatures3DRoot
@onready var main_camera: Camera3D = %TerrariumCamera3D
@onready var top_margin: MarginContainer = $TopHudLayer/TopMargin
@onready var bottom_margin: MarginContainer = $TopHudLayer/BottomMargin
@onready var header_stats_label: Label = %HeaderStatsLabel
@onready var mute_audio_btn: Button = %MuteAudioBtn
@onready var temp_label: Label = %TempLabel
@onready var humidity_label: Label = %HumidityLabel
@onready var specimen_strip: HBoxContainer = %SpecimenStrip
@onready var selected_title_label: Label = %SelectedTitleLabel
@onready var selected_stats_label: Label = %SelectedStatsLabel
@onready var climate_reason_label: Label = %ClimateReasonLabel
@onready var growth_progress: ProgressBar = %GrowthProgress
@onready var evo_modal: CenterContainer = %EvolutionModal
@onready var evo_title_label: Label = %EvoTitleLabel
@onready var evo_body_label: Label = %EvoBodyLabel
@onready var save_toast: SaveToastBannerController = get_node_or_null("%SaveToastBanner") as SaveToastBannerController
@onready var journal_modal: StoryJournalModalController = get_node_or_null("%StoryJournalModal") as StoryJournalModalController


## Builds 3D Glass-Box enclosure, spawns InsectCreature3D actors, and wires GameStateService.
func _ready() -> void:
	habitat_data = HabitatLoader.load_json_dict(HABITAT_JSON_PATH)
	manifest_data = HabitatLoader.load_json_dict(MANIFEST_JSON_PATH)
	BoxBuilder3D.build_glass_box(box_root, habitat_data, manifest_data)

	var gs := _get_game_state()
	if gs:
		gs.state_changed.connect(_on_game_state_changed)
		gs.specimen_evolved.connect(_on_specimen_evolved)

	_rebuild_specimens_from_state()
	_refresh_hud()
	_apply_safe_areas()


func _apply_safe_areas() -> void:
	var safe_service: Node = get_node_or_null("/root/MobileSafeAreaService")
	if safe_service and safe_service.has_method("apply_safe_area_to_margin"):
		var ch: int = safe_service.SAFE_CORNER_BASE_H_PX
		var cv: int = safe_service.SAFE_CORNER_BASE_V_PX
		if is_instance_valid(top_margin): safe_service.apply_safe_area_to_margin(top_margin, ch, cv, ch, 0)
		if is_instance_valid(bottom_margin): safe_service.apply_safe_area_to_margin(bottom_margin, ch, 0, ch, cv)


func _get_game_state() -> Node: return get_node_or_null("/root/GameStateService")
func _get_audio() -> Node: return get_node_or_null("/root/AudioFeedbackService")
func _play_sfx(cue_id: String) -> void:
	var audio := _get_audio()
	if audio and audio.has_method("play_sfx"): audio.play_sfx(cue_id)


func _rebuild_specimens_from_state() -> void:
	for child in creatures_root.get_children():
		child.queue_free()
	creature_nodes.clear()
	var gs := _get_game_state()
	if not gs:
		return
	var owned: Array = gs.get_owned_insects()
	var cap: int = int(gs.state.get("terrarium", {}).get("capacitySlots", 4))
	var sp_map: Dictionary = manifest_data.get("speciesSprites", {})
	var count: int = mini(cap, owned.size())
	if selected_instance_id.is_empty() and count > 0:
		selected_instance_id = str((owned[0] as Dictionary).get("instanceId", ""))

	for i in range(count):
		var inst: Dictionary = owned[i] as Dictionary
		var inst_id: String = str(inst.get("instanceId", ""))
		var sp_id: String = str(inst.get("speciesId", ""))
		var stage: String = str(inst.get("lifecycleStage", "IMAGO"))
		if not sp_map.has(sp_id):
			continue
		var entry: Dictionary = sp_map[sp_id]
		var textures: Dictionary = HabitatLoader.resolve_stage_textures(entry, stage)
		if textures.is_empty():
			continue
		var def_pose: String = str(entry.get("defaultPose", textures.keys()[0])) if stage in ["IMAGO", "ELDER"] else str(textures.keys()[0])
		var actor: Node3D = Creature3DScript.new()
		actor.setup_specimen(sp_id, str(entry.get("behavior", "PATROL_CRAWLER")), textures, def_pose, inst_id, stage, int(RARITY_INDEX_MAP.get(str(inst.get("rarity", "COMMON")), 0)), bool(inst.get("isDormant", false)), i)
		actor.set_selected(inst_id == selected_instance_id)
		actor.specimen_selected.connect(_on_specimen_selected)
		creatures_root.add_child(actor)
		creature_nodes[inst_id] = actor


func _on_specimen_selected(instance_id: String) -> void:
	selected_instance_id = instance_id
	for k in creature_nodes.keys():
		var c: Node3D = creature_nodes[k] as Node3D
		if is_instance_valid(c): c.set_selected(k == selected_instance_id)
	_refresh_hud()


func _refresh_hud() -> void:
	var hud_nodes := {
		"header_stats_label": header_stats_label, "mute_audio_btn": mute_audio_btn,
		"temp_label": temp_label, "humidity_label": humidity_label,
		"specimen_strip": specimen_strip, "selected_title_label": selected_title_label,
		"selected_stats_label": selected_stats_label, "climate_reason_label": climate_reason_label,
		"growth_progress": growth_progress,
	}
	HudPresenter.refresh_hud(hud_nodes, _get_game_state(), _get_audio(), selected_instance_id, _on_specimen_selected)


func _on_game_state_changed() -> void:
	var gs := _get_game_state()
	if not gs: return
	var owned: Array = gs.get_owned_insects()
	var needs_rebuild: bool = owned.size() != creature_nodes.size()
	if not needs_rebuild:
		for inst_raw in owned:
			var inst: Dictionary = inst_raw as Dictionary
			var iid: String = str(inst.get("instanceId", ""))
			if not creature_nodes.has(iid): needs_rebuild = true; break
			var node: Node3D = creature_nodes[iid] as Node3D
			if not is_instance_valid(node) or str(node.get("lifecycle_stage")) != str(inst.get("lifecycleStage", "IMAGO")):
				needs_rebuild = true; break
			node.update_runtime_visual_state(int(RARITY_INDEX_MAP.get(str(inst.get("rarity", "COMMON")), 0)), bool(inst.get("isDormant", false)))
	if needs_rebuild:
		_rebuild_specimens_from_state()
	_refresh_hud()


func _on_specimen_evolved(inst_id: String, sp_id: String, new_stage: String) -> void:
	selected_instance_id = inst_id
	HudPresenter.show_evolution_modal(evo_modal, evo_title_label, evo_body_label, _get_game_state(), sp_id, new_stage)


func _on_sim_timer_timeout() -> void:
	var gs := _get_game_state()
	if gs: gs.advance_time(2.0)


func _on_temp_minus_pressed() -> void: var gs := _get_game_state(); if gs: gs.adjust_environment(-1, 0)
func _on_temp_plus_pressed() -> void: var gs := _get_game_state(); if gs: gs.adjust_environment(1, 0)
func _on_hum_minus_pressed() -> void: var gs := _get_game_state(); if gs: gs.adjust_environment(0, -5)
func _on_hum_plus_pressed() -> void: var gs := _get_game_state(); if gs: gs.adjust_environment(0, 5)
func _on_fast_forward_pressed() -> void: var gs := _get_game_state(); if gs: gs.advance_time(60.0)


func _on_mist_selected_pressed() -> void:
	var gs := _get_game_state()
	if gs and not selected_instance_id.is_empty():
		_play_sfx("MIST_SPRAY")
		gs.care_mist(selected_instance_id)
		_trigger_care_fx("MIST")


func _on_feed_selected_pressed() -> void:
	var gs := _get_game_state()
	if gs and not selected_instance_id.is_empty():
		_play_sfx("FEED_CRUNCH")
		gs.care_feed(selected_instance_id, "")
		_trigger_care_fx("FEED")


func _on_morph_feed_selected_pressed() -> void:
	var gs := _get_game_state()
	if gs and not selected_instance_id.is_empty():
		_play_sfx("FEED_CRUNCH")
		gs.care_feed(selected_instance_id, "ORCHID_PINK_MORPH")
		_trigger_care_fx("FEED")


func _trigger_care_fx(kind: String) -> void:
	var node: Node3D = creature_nodes.get(selected_instance_id) as Node3D
	if not is_instance_valid(node):
		return
	if node.has_method("trigger_care_reaction"):
		node.trigger_care_reaction(kind)
	# Lightweight budgeted 3D CPUParticles3D burst (amount <= 12 <= 16)
	var burst := CPUParticles3D.new()
	burst.position = node.position + Vector3(0.0, 0.45, 0.0)
	burst.amount = 10
	burst.one_shot = true
	burst.explosiveness = 0.85
	burst.lifetime = 0.65
	burst.spread = 140.0
	burst.initial_velocity_min = 0.9
	burst.initial_velocity_max = 2.0
	burst.gravity = Vector3(0.0, -2.5 if kind == "MIST" else 0.8, 0.0)
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.045
	pmesh.height = 0.09
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.55, 0.88, 1.0) if kind == "MIST" else Color(1.0, 0.86, 0.34)
	pmat.emission_enabled = true
	pmat.emission = pmat.albedo_color
	pmat.emission_energy_multiplier = 1.2
	pmesh.material = pmat
	burst.mesh = pmesh
	creatures_root.add_child(burst)
	burst.emitting = true
	if burst.has_signal("finished"):
		burst.finished.connect(burst.queue_free)


func _on_toggle_audio_mute_pressed() -> void:
	var audio := _get_audio()
	if audio and audio.has_method("toggle_mute"): audio.toggle_mute()
	_refresh_hud()


func _on_close_evolution_modal_pressed() -> void: evo_modal.visible = false


func _process(delta: float) -> void:
	if is_instance_valid(main_camera):
		main_camera.fov = lerpf(main_camera.fov, target_fov, clampf(delta * 8.0, 0.0, 1.0))
		var rad := deg_to_rad(clampf(target_yaw_deg, -MAX_ORBIT_YAW_DEG, MAX_ORBIT_YAW_DEG))
		var desired := CAMERA_PIVOT + Vector3(sin(rad) * CAMERA_DIST, 0.95, cos(rad) * CAMERA_DIST)
		main_camera.position = main_camera.position.lerp(desired, clampf(delta * 7.5, 0.0, 1.0))
		main_camera.look_at(CAMERA_PIVOT, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		handle_back_request()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			target_fov = clampf(target_fov - 2.5, MIN_FOV, MAX_FOV)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			target_fov = clampf(target_fov + 2.5, MIN_FOV, MAX_FOV)
		elif mb.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			is_dragging_orbit = mb.pressed
	elif event is InputEventMouseMotion and is_dragging_orbit:
		target_yaw_deg = clampf(target_yaw_deg - (event as InputEventMouseMotion).relative.x * 0.12, -MAX_ORBIT_YAW_DEG, MAX_ORBIT_YAW_DEG)
	elif event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed: active_touches[t.index] = t.position
		else:
			active_touches.erase(t.index)
			last_pinch_dist = -1.0
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		active_touches[d.index] = d.position
		if active_touches.size() >= 2:
			var pts: Array = active_touches.values()
			var dist: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if last_pinch_dist > 0.0:
				target_fov = clampf(target_fov - (dist - last_pinch_dist) * 0.05, MIN_FOV, MAX_FOV)
			last_pinch_dist = dist
		else:
			target_yaw_deg = clampf(target_yaw_deg - d.relative.x * 0.10, -MAX_ORBIT_YAW_DEG, MAX_ORBIT_YAW_DEG)


func _on_open_overworld_pressed() -> void: get_tree().change_scene_to_file(VisualRouter.resolve_overworld_scene(_get_game_state()))
func _on_manual_save_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("manual_save_game"):
		var res: Dictionary = gs.manual_save_game()
		if is_instance_valid(save_toast): save_toast.show_saved(res)
func _on_open_journal_pressed() -> void:
	if is_instance_valid(journal_modal): journal_modal.open_modal(_get_game_state())
func _on_open_lab_shop_pressed() -> void: get_tree().change_scene_to_file(BREEDING_SHOP_SCENE_PATH)
func _on_open_catalog_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"): gs.set_catalog_return_scene(VisualRouter.resolve_terrarium_scene(gs))
	get_tree().change_scene_to_file(COLLECTION_SCENE_PATH)
func _on_open_selected_in_atlas_pressed() -> void: _on_open_catalog_pressed()


## Handles Android Back navigation smoothly from journal or back to overworld.
func handle_back_request() -> bool:
	if is_instance_valid(journal_modal) and journal_modal.visible:
		journal_modal.close_modal()
		return true
	_on_open_overworld_pressed()
	return true
