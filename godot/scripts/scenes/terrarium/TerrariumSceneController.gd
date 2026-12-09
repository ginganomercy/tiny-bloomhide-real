class_name TerrariumSceneController
extends Node2D

## Godot 4 Main Terrarium ("Aquarium") Controller.
## Coordinates camera zoom/pan gestures, delegates habitat loading to TerrariumHabitatLoader,
## and delegates HUD rendering to TerrariumHudPresenter.

const HabitatLoader = preload("res://scripts/scenes/terrarium/TerrariumHabitatLoader.gd")
const HudPresenter = preload("res://scripts/scenes/terrarium/TerrariumHudPresenter.gd")

const HABITAT_JSON_PATH := "res://data/terrarium_habitat.json"
const MANIFEST_JSON_PATH := "res://assets/sprites/manifest.json"
const BG_TEX_PATH := "res://assets/sprites/backgrounds/terrarium_conservatory_bg.webp"
const COLLECTION_SCENE_PATH := "res://scenes/screens/CollectionCatalog.tscn"
const EXPEDITION_SCENE_PATH := "res://scenes/screens/FieldExpedition.tscn"
const BREEDING_SHOP_SCENE_PATH := "res://scenes/screens/BreedingShop.tscn"
const OVERWORLD_SCENE_PATH := "res://scenes/screens/OverworldWorld.tscn"
const RIG_SHADER: Shader = preload("res://shaders/wingspan_creature_rig.gdshader")
const VIEWPORT_SIZE := Vector2(1280.0, 720.0)
const RARITY_INDEX_MAP := {"COMMON": 0, "UNCOMMON": 1, "RARE": 2, "EPIC": 3, "MYTHIC": 4}

const MIN_ZOOM_LEVEL: float = 1.0
const MAX_ZOOM_LEVEL: float = 2.2
const ZOOM_SMOOTH_SPEED: float = 8.0
const PINCH_ZOOM_FACTOR: float = 0.004
const DOUBLE_TAP_MAX_DELAY_MS: int = 350
const TAP_HIT_RADIUS_PX: float = 110.0

var habitat_data: Dictionary = {}
var manifest_data: Dictionary = {}
var selected_instance_id: String = ""
var creature_nodes: Dictionary = {}

var target_zoom: float = 1.0
var target_camera_pos: Vector2 = VIEWPORT_SIZE * 0.5
var active_touch_points: Dictionary = {}
var last_pinch_distance: float = -1.0
var is_mouse_dragging: bool = false
var last_mouse_pos: Vector2 = Vector2.ZERO
var last_tap_time_ms: int = -1000

@onready var main_camera: Camera2D = $MainCamera
@onready var top_margin: MarginContainer = $TopHudLayer/TopMargin
@onready var bottom_margin: MarginContainer = $TopHudLayer/BottomMargin
@onready var sky_backdrop: Sprite2D = $SkyBackdrop
@onready var back_moss_layer: Node2D = get_node_or_null("BackMossLayer") as Node2D
@onready var branch_path: Path2D = $BranchOrchidPath
@onready var moss_path: Path2D = $MossFloorPath
@onready var host_plant_layer: Node2D = $HostPlantLayer
@onready var creatures_root: Node2D = $CreaturesYSort
@onready var foreground_grass_layer: Node2D = get_node_or_null("ForegroundGrassLayer") as Node2D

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


## Loads terrarium habitat assets, binds GameStateService signals, and applies safe-area margins.
func _ready() -> void:
	habitat_data = HabitatLoader.load_json_dict(HABITAT_JSON_PATH)
	manifest_data = HabitatLoader.load_json_dict(MANIFEST_JSON_PATH)
	HabitatLoader.apply_conservatory_backdrop(sky_backdrop, BG_TEX_PATH, VIEWPORT_SIZE)
	HabitatLoader.populate_conservatory_depth(foreground_grass_layer, back_moss_layer, VIEWPORT_SIZE)
	HabitatLoader.populate_path_from_spline(branch_path, habitat_data, "BRANCH_ORCHID_PERCH", VIEWPORT_SIZE)
	HabitatLoader.populate_path_from_spline(moss_path, habitat_data, "MOSS_FLOOR_WIDE", VIEWPORT_SIZE)
	HabitatLoader.spawn_host_props(host_plant_layer, habitat_data, manifest_data, RIG_SHADER, VIEWPORT_SIZE)

	var game_state := _get_game_state()
	if game_state:
		game_state.state_changed.connect(_on_game_state_changed)
		game_state.specimen_evolved.connect(_on_specimen_evolved)

	_rebuild_specimens_from_state()
	_refresh_hud()

	var safe_service: Node = get_node_or_null("/root/MobileSafeAreaService")
	if safe_service and safe_service.has_method("apply_safe_area_to_margin"):
		var corner_h: int = safe_service.SAFE_CORNER_BASE_H_PX
		var corner_v: int = safe_service.SAFE_CORNER_BASE_V_PX
		if is_instance_valid(top_margin):
			safe_service.apply_safe_area_to_margin(top_margin, corner_h, corner_v, corner_h, 0)
		if is_instance_valid(bottom_margin):
			safe_service.apply_safe_area_to_margin(bottom_margin, corner_h, 0, corner_h, corner_v)


func _get_game_state() -> Node:
	return get_node_or_null("/root/GameStateService")


func _get_audio() -> Node:
	return get_node_or_null("/root/AudioFeedbackService")


func _play_sfx(cue_id: String) -> void:
	var audio := _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx(cue_id)


func _rebuild_specimens_from_state() -> void:
	var res: Dictionary = HabitatLoader.rebuild_specimens(
		creatures_root,
		_get_game_state(),
		habitat_data,
		manifest_data,
		selected_instance_id,
		RARITY_INDEX_MAP,
		VIEWPORT_SIZE,
		_on_creature_selected
	)
	creature_nodes = res.get("creature_nodes", {})
	selected_instance_id = str(res.get("selected_instance_id", selected_instance_id))


func _refresh_hud() -> void:
	HudPresenter.refresh_hud(
		{
			"header_stats_label": header_stats_label,
			"mute_audio_btn": mute_audio_btn,
			"temp_label": temp_label,
			"humidity_label": humidity_label,
			"specimen_strip": specimen_strip,
			"selected_title_label": selected_title_label,
			"selected_stats_label": selected_stats_label,
			"climate_reason_label": climate_reason_label,
			"growth_progress": growth_progress
		},
		_get_game_state(),
		_get_audio(),
		selected_instance_id,
		_on_creature_selected
	)


func _on_creature_selected(inst_id: String) -> void:
	selected_instance_id = inst_id
	for k in creature_nodes.keys():
		var node: InsectCreature2D = creature_nodes[k] as InsectCreature2D
		if is_instance_valid(node):
			node.set_selected(str(k) == inst_id)
			if str(k) == inst_id and target_zoom > 1.05:
				target_camera_pos = node.position
				_clamp_camera_target()
	_refresh_hud()


func _on_game_state_changed() -> void:
	var game_state := _get_game_state()
	if not game_state:
		return
	var needs_rebuild: bool = false
	for inst_raw in game_state.get_owned_insects():
		var inst: Dictionary = inst_raw as Dictionary
		var inst_id: String = str(inst.get("instanceId", ""))
		if not creature_nodes.has(inst_id):
			needs_rebuild = true
			break
		var node: InsectCreature2D = creature_nodes[inst_id] as InsectCreature2D
		if not is_instance_valid(node) or node.lifecycle_stage != str(inst.get("lifecycleStage", "IMAGO")):
			needs_rebuild = true
			break
		node.update_runtime_visual_state(
			int(RARITY_INDEX_MAP.get(str(inst.get("rarity", "COMMON")), 0)),
			bool(inst.get("isDormant", false))
		)
	if needs_rebuild:
		_rebuild_specimens_from_state()
	_refresh_hud()


func _on_specimen_evolved(inst_id: String, sp_id: String, new_stage: String) -> void:
	selected_instance_id = inst_id
	HudPresenter.show_evolution_modal(evo_modal, evo_title_label, evo_body_label, _get_game_state(), sp_id, new_stage)


func _on_sim_timer_timeout() -> void:
	var game_state := _get_game_state()
	if game_state:
		game_state.advance_time(2.0)


func _on_temp_minus_pressed() -> void:
	var gs := _get_game_state()
	if gs: gs.adjust_environment(-1, 0)


func _on_temp_plus_pressed() -> void:
	var gs := _get_game_state()
	if gs: gs.adjust_environment(1, 0)


func _on_hum_minus_pressed() -> void:
	var gs := _get_game_state()
	if gs: gs.adjust_environment(0, -5)


func _on_hum_plus_pressed() -> void:
	var gs := _get_game_state()
	if gs: gs.adjust_environment(0, 5)


func _on_fast_forward_pressed() -> void:
	var gs := _get_game_state()
	if gs: gs.advance_time(60.0)


func _on_mist_selected_pressed() -> void:
	var gs := _get_game_state()
	if gs and not selected_instance_id.is_empty():
		_play_sfx("MIST_SPRAY")
		gs.care_mist(selected_instance_id)
		_trigger_selected_reaction("MIST")


func _on_feed_selected_pressed() -> void:
	var gs := _get_game_state()
	if gs and not selected_instance_id.is_empty():
		_play_sfx("FEED_CRUNCH")
		gs.care_feed(selected_instance_id, "")
		_trigger_selected_reaction("FEED")


func _on_morph_feed_selected_pressed() -> void:
	var gs := _get_game_state()
	if gs and not selected_instance_id.is_empty():
		_play_sfx("FEED_CRUNCH")
		gs.care_feed(selected_instance_id, "ORCHID_PINK_MORPH")
		_trigger_selected_reaction("FEED")


func _trigger_selected_reaction(reaction_type: String) -> void:
	var node: Node2D = creature_nodes.get(selected_instance_id) as Node2D
	if is_instance_valid(node) and node.has_method("trigger_care_reaction"):
		node.trigger_care_reaction(reaction_type)
		HabitatLoader.spawn_care_burst(creatures_root, node.position, reaction_type)


func _on_toggle_audio_mute_pressed() -> void:
	var audio := _get_audio()
	if audio and audio.has_method("toggle_mute"):
		audio.toggle_mute()
	_refresh_hud()


func _on_close_evolution_modal_pressed() -> void:
	evo_modal.visible = false


func _process(delta: float) -> void:
	if is_instance_valid(main_camera):
		var cur_z: float = main_camera.zoom.x
		var next_z: float = lerpf(cur_z, target_zoom, clampf(delta * ZOOM_SMOOTH_SPEED, 0.0, 1.0))
		main_camera.zoom = Vector2(next_z, next_z)
		_clamp_camera_target()
		main_camera.position = main_camera.position.lerp(target_camera_pos, clampf(delta * ZOOM_SMOOTH_SPEED, 0.0, 1.0))


func _clamp_camera_target() -> void:
	var z: float = clampf(target_zoom, MIN_ZOOM_LEVEL, MAX_ZOOM_LEVEL)
	if z <= 1.001:
		target_camera_pos = VIEWPORT_SIZE * 0.5
		return
	var half_w: float = (VIEWPORT_SIZE.x / z) * 0.5
	var half_h: float = (VIEWPORT_SIZE.y / z) * 0.5
	target_camera_pos.x = VIEWPORT_SIZE.x * 0.5 if half_w >= (VIEWPORT_SIZE.x - half_w) else clampf(target_camera_pos.x, half_w, VIEWPORT_SIZE.x - half_w)
	target_camera_pos.y = VIEWPORT_SIZE.y * 0.5 if half_h >= (VIEWPORT_SIZE.y - half_h) else clampf(target_camera_pos.y, half_h, VIEWPORT_SIZE.y - half_h)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		handle_back_request()
		return
	if event is InputEventScreenTouch:
		_handle_touch_input(event as InputEventScreenTouch)
		return
	if event is InputEventScreenDrag:
		_handle_drag_input(event as InputEventScreenDrag)
		return
	if event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
		return
	if event is InputEventMouseMotion and is_mouse_dragging and target_zoom > 1.05:
		var zoom_scale: float = maxf(1.0, main_camera.zoom.x if is_instance_valid(main_camera) else 1.0)
		target_camera_pos -= (event as InputEventMouseMotion).relative / zoom_scale
		_clamp_camera_target()


func _handle_touch_input(touch: InputEventScreenTouch) -> void:
	if touch.pressed:
		active_touch_points[touch.index] = touch.position
		var now_ms: int = Time.get_ticks_msec()
		if touch.double_tap or (active_touch_points.size() <= 1 and now_ms - last_tap_time_ms < DOUBLE_TAP_MAX_DELAY_MS):
			target_zoom = 1.0
			target_camera_pos = VIEWPORT_SIZE * 0.5
			last_tap_time_ms = -1000
			return
		last_tap_time_ms = now_ms
		var tap_pos: Vector2 = get_global_mouse_position() if (is_inside_tree() and get_viewport()) else touch.position
		_handle_tap_at_world_pos(tap_pos)
	else:
		active_touch_points.erase(touch.index)
		if active_touch_points.is_empty():
			last_pinch_distance = -1.0


func _handle_drag_input(drag: InputEventScreenDrag) -> void:
	active_touch_points[drag.index] = drag.position
	if active_touch_points.size() >= 2:
		var pts: Array = active_touch_points.values()
		var cur_dist: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		if last_pinch_distance > 0.0:
			target_zoom = clampf(target_zoom + (cur_dist - last_pinch_distance) * PINCH_ZOOM_FACTOR, MIN_ZOOM_LEVEL, MAX_ZOOM_LEVEL)
			if target_zoom <= 1.01:
				target_camera_pos = VIEWPORT_SIZE * 0.5
		last_pinch_distance = cur_dist
	elif active_touch_points.size() == 1 and target_zoom > 1.05:
		var zoom_scale: float = maxf(1.0, main_camera.zoom.x if is_instance_valid(main_camera) else 1.0)
		target_camera_pos -= drag.relative / zoom_scale
		_clamp_camera_target()


func _handle_mouse_button(mb: InputEventMouseButton) -> void:
	if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		target_zoom = clampf(target_zoom + 0.15, MIN_ZOOM_LEVEL, MAX_ZOOM_LEVEL)
		_clamp_camera_target()
	elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		target_zoom = clampf(target_zoom - 0.15, MIN_ZOOM_LEVEL, MAX_ZOOM_LEVEL)
		if target_zoom <= 1.01:
			target_camera_pos = VIEWPORT_SIZE * 0.5
		_clamp_camera_target()
	elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
		is_mouse_dragging = mb.pressed
		last_mouse_pos = mb.position
	elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - last_tap_time_ms < DOUBLE_TAP_MAX_DELAY_MS:
			target_zoom = 1.0
			target_camera_pos = VIEWPORT_SIZE * 0.5
			last_tap_time_ms = -1000
			return
		last_tap_time_ms = now_ms
		_handle_tap_at_world_pos(get_global_mouse_position())


func _handle_tap_at_world_pos(world_pos: Vector2) -> void:
	var best: Node2D = HudPresenter.find_tapped_creature(creatures_root, world_pos, TAP_HIT_RADIUS_PX)
	if best:
		best.trigger_tap_reaction()
		if target_zoom > 1.1:
			target_camera_pos = best.position
			_clamp_camera_target()


func _on_open_overworld_pressed() -> void:
	get_tree().change_scene_to_file(OVERWORLD_SCENE_PATH)


func _on_manual_save_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("manual_save_game"):
		var res: Dictionary = gs.manual_save_game()
		if is_instance_valid(save_toast):
			save_toast.show_saved(res)


func _on_open_journal_pressed() -> void:
	if is_instance_valid(journal_modal):
		journal_modal.open_modal(_get_game_state())


func _on_open_expedition_pressed() -> void:
	get_tree().change_scene_to_file(EXPEDITION_SCENE_PATH)


func _on_open_lab_shop_pressed() -> void:
	get_tree().change_scene_to_file(BREEDING_SHOP_SCENE_PATH)


func _on_open_catalog_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"):
		gs.set_catalog_return_scene("res://scenes/screens/TerrariumMain.tscn")
	get_tree().change_scene_to_file(COLLECTION_SCENE_PATH)


## Handles Android/Escape back navigation back to the overworld hub.
func handle_back_request() -> bool:
	if is_instance_valid(journal_modal) and journal_modal.visible:
		journal_modal.close_modal()
		return true
	_on_open_overworld_pressed()
	return true


func _on_open_selected_in_atlas_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"):
		gs.set_catalog_return_scene("res://scenes/screens/TerrariumMain.tscn")
	if gs and not selected_instance_id.is_empty():
		for inst_raw in gs.get_owned_insects():
			var inst: Dictionary = inst_raw as Dictionary
			if str(inst.get("instanceId", "")) == selected_instance_id:
				gs.request_atlas_species(str(inst.get("speciesId", "")))
				break
	get_tree().change_scene_to_file(COLLECTION_SCENE_PATH)
