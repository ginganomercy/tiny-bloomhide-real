class_name TerrariumSceneController
extends Node2D

## Godot 4 Main Terrarium ("Aquarium") Controller.
## Syncs owned specimens & lifecycle stages live from GameStateService,
## provides micro-climate & tactile care controls, and displays educational
## metamorphosis journals when specimens evolve through EGG -> JUVENILE -> PUPA -> IMAGO.

const HABITAT_JSON_PATH := "res://data/terrarium_habitat.json"
const MANIFEST_JSON_PATH := "res://assets/sprites/manifest.json"
const BG_TEX_PATH := "res://assets/sprites/backgrounds/terrarium_conservatory_bg.webp"
const COLLECTION_SCENE_PATH := "res://scenes/CollectionCatalog.tscn"
const EXPEDITION_SCENE_PATH := "res://scenes/FieldExpedition.tscn"
const BREEDING_SHOP_SCENE_PATH := "res://scenes/BreedingShop.tscn"
const OVERWORLD_SCENE_PATH := "res://scenes/OverworldWorld.tscn"
const RIG_SHADER: Shader = preload("res://shaders/wingspan_creature_rig.gdshader")
const VIEWPORT_SIZE := Vector2(1280.0, 720.0)
const RARITY_INDEX_MAP := {"COMMON": 0, "UNCOMMON": 1, "RARE": 2, "EPIC": 3, "MYTHIC": 4}

const MIN_ZOOM_LEVEL: float = 1.0
const MAX_ZOOM_LEVEL: float = 2.2
const ZOOM_SMOOTH_SPEED: float = 8.0
const PINCH_ZOOM_FACTOR: float = 0.004
const DOUBLE_TAP_MAX_DELAY_MS: int = 350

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
@onready var branch_path: Path2D = $BranchOrchidPath
@onready var moss_path: Path2D = $MossFloorPath
@onready var host_plant_layer: Node2D = $HostPlantLayer
@onready var creatures_root: Node2D = $CreaturesYSort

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


func _ready() -> void:
	habitat_data = _load_json_dict(HABITAT_JSON_PATH)
	manifest_data = _load_json_dict(MANIFEST_JSON_PATH)
	_apply_conservatory_backdrop()
	_populate_path_from_spline(branch_path, "BRANCH_ORCHID_PERCH")
	_populate_path_from_spline(moss_path, "MOSS_FLOOR_WIDE")
	_spawn_host_props()

	var game_state := _get_game_state()
	if game_state:
		game_state.state_changed.connect(_on_game_state_changed)
		game_state.specimen_evolved.connect(_on_specimen_evolved)

	_rebuild_specimens_from_state()
	_refresh_hud()

	var safe_service: Node = get_node_or_null("/root/MobileSafeAreaService")
	if safe_service and safe_service.has_method("apply_safe_area_to_margin"):
		if is_instance_valid(top_margin):
			safe_service.apply_safe_area_to_margin(top_margin, 12, 12, 12, 0)
		if is_instance_valid(bottom_margin):
			safe_service.apply_safe_area_to_margin(bottom_margin, 12, 0, 12, 12)


func _get_game_state() -> Node:
	return get_node_or_null("/root/GameStateService")


func _get_audio() -> Node:
	return get_node_or_null("/root/AudioFeedbackService")


func _play_sfx(cue_id: String) -> void:
	var audio := _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx(cue_id)


func _load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Run `python scripts/sync_godot_assets.py` first; missing: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed as Dictionary
	push_error("Invalid JSON at: " + path)
	return {}


func _apply_conservatory_backdrop() -> void:
	if is_instance_valid(sky_backdrop) and ResourceLoader.exists(BG_TEX_PATH):
		var bg_tex: Texture2D = load(BG_TEX_PATH) as Texture2D
		sky_backdrop.texture = bg_tex
		sky_backdrop.position = VIEWPORT_SIZE * 0.5
		sky_backdrop.scale = Vector2(
			VIEWPORT_SIZE.x / maxf(1.0, bg_tex.get_width()),
			VIEWPORT_SIZE.y / maxf(1.0, bg_tex.get_height())
		)


func _populate_path_from_spline(target_path: Path2D, spline_key: String) -> void:
	if not is_instance_valid(target_path):
		return
	var splines: Dictionary = habitat_data.get("walkableSplines", {})
	var pts: Array = splines.get(spline_key, {}).get("points", [])
	if pts.size() < 2:
		return
	var curve := Curve2D.new()
	for p in pts:
		curve.add_point(Vector2(float(p[0]) * VIEWPORT_SIZE.x, float(p[1]) * VIEWPORT_SIZE.y))
	target_path.curve = curve


func _spawn_host_props() -> void:
	var species_map: Dictionary = manifest_data.get("speciesSprites", {})
	for prop_raw in habitat_data.get("hardscapeProps", []):
		var prop: Dictionary = prop_raw as Dictionary
		if not prop.has("speciesRef"):
			continue
		var sp_id := str(prop["speciesRef"])
		var host_rel := str(species_map.get(sp_id, {}).get("hostPlant", ""))
		if host_rel.is_empty():
			continue
		var res_path := "res://" + host_rel
		if not ResourceLoader.exists(res_path):
			continue
		var sp_node := Sprite2D.new()
		sp_node.texture = load(res_path) as Texture2D
		sp_node.position = Vector2(float(prop.get("x", 0.145)) * VIEWPORT_SIZE.x, float(prop.get("y", 0.455)) * VIEWPORT_SIZE.y)
		var sc: float = float(prop.get("scale", 0.25))
		sp_node.scale = Vector2(sc, sc)
		var mat := ShaderMaterial.new()
		mat.shader = RIG_SHADER
		mat.set_shader_parameter("motion_profile", 0)
		mat.set_shader_parameter("foot_pin_v", 0.94)
		mat.set_shader_parameter("sway_amp_rad", 0.038)
		sp_node.material = mat
		host_plant_layer.add_child(sp_node)


func _rebuild_specimens_from_state() -> void:
	for child in creatures_root.get_children():
		child.queue_free()
	creature_nodes.clear()

	var game_state := _get_game_state()
	var owned: Array = game_state.get_owned_insects() if game_state else []
	if owned.is_empty():
		return

	var env: Dictionary = game_state.state.get("terrarium", {}) if game_state else {}
	var cap: int = int(env.get("capacitySlots", 4))
	var species_map: Dictionary = manifest_data.get("speciesSprites", {})
	var air_perches: Array = habitat_data.get("airPerches", [])
	var splines: Dictionary = habitat_data.get("walkableSplines", {})
	var foot_anchors: Dictionary = habitat_data.get("footAnchorBySpecies", {})

	var count: int = mini(cap, owned.size())
	if selected_instance_id.is_empty() and count > 0:
		selected_instance_id = str((owned[0] as Dictionary).get("instanceId", ""))

	for i in range(count):
		var inst: Dictionary = owned[i] as Dictionary
		var inst_id: String = str(inst.get("instanceId", ""))
		var sp_id: String = str(inst.get("speciesId", ""))
		var stage: String = str(inst.get("lifecycleStage", "IMAGO"))
		var rarity_str: String = str(inst.get("rarity", "COMMON"))
		var dormant: bool = bool(inst.get("isDormant", false))
		if not species_map.has(sp_id):
			continue

		var entry: Dictionary = species_map[sp_id]
		var textures: Dictionary = _resolve_stage_textures(entry, stage)
		if textures.is_empty():
			continue

		var default_pose: String = str(entry.get("defaultPose", textures.keys()[0])) if stage == "IMAGO" or stage == "ELDER" else str(textures.keys()[0])
		var sp_pts: Array = _resolve_spline_for_specimen(sp_id, stage, splines)
		var anchor: float = float(foot_anchors.get(sp_id, {}).get("default", 0.96)) if stage == "IMAGO" else 0.95
		var start_u: float = 0.35 + fmod(float(i) * 0.23, 0.45)
		var perch_idx: int = 0 if sp_id == "MDW_01" else 3

		var actor := InsectCreature2D.new()
		actor.setup_specimen(
			sp_id,
			str(entry.get("behavior", "PATROL_CRAWLER")),
			textures,
			default_pose,
			air_perches,
			sp_pts,
			VIEWPORT_SIZE,
			anchor,
			start_u,
			perch_idx,
			inst_id,
			stage,
			int(RARITY_INDEX_MAP.get(rarity_str, 0)),
			dormant
		)
		actor.set_selected(inst_id == selected_instance_id)
		actor.specimen_selected.connect(_on_creature_selected)
		creatures_root.add_child(actor)
		creature_nodes[inst_id] = actor


func _resolve_stage_textures(entry: Dictionary, stage: String) -> Dictionary:
	var textures: Dictionary = {}
	if stage == "IMAGO" or stage == "ELDER":
		for pose_key in entry.get("imagoPoses", {}).keys():
			var res_path := "res://" + str(entry["imagoPoses"][pose_key])
			if ResourceLoader.exists(res_path):
				textures[pose_key] = load(res_path) as Texture2D
		return textures

	var stages_dict: Dictionary = entry.get("stages", {})
	var stage_rel: String = str(stages_dict.get(stage, stages_dict.get("EGG", "")))
	if not stage_rel.is_empty() and ResourceLoader.exists("res://" + stage_rel):
		textures[stage] = load("res://" + stage_rel) as Texture2D
	return textures


func _resolve_spline_for_specimen(sp_id: String, stage: String, splines: Dictionary) -> Array:
	if sp_id in ["ORC_01", "ORC_02", "AMB_02"]:
		return splines.get("BRANCH_ORCHID_PERCH", {}).get("points", [])
	if sp_id in ["MSH_03", "MSH_02", "AMB_01"]:
		return splines.get("LOG_BARK_MAIN", {}).get("points", [])
	if sp_id == "MDW_02" or (sp_id in ["MDW_01", "MDW_03"] and stage != "IMAGO"):
		return splines.get("FOLIAGE_MEADOW_LEFT", {}).get("points", [])
	return splines.get("MOSS_FLOOR_WIDE", {}).get("points", [])


func _refresh_hud() -> void:
	var game_state := _get_game_state()
	if not game_state:
		return
	var st: Dictionary = game_state.state
	var env: Dictionary = st.get("terrarium", {})
	var story: Dictionary = st.get("storyProgress", {})
	var owned: Array = game_state.get_owned_insects()

	header_stats_label.text = "Hari %d · %d Koin · %d/%d" % [
		int(story.get("currentDay", 1)),
		int(st.get("coins", 0)),
		owned.size(),
		int(env.get("capacitySlots", 4))
	]
	if is_instance_valid(mute_audio_btn):
		var audio := _get_audio()
		mute_audio_btn.text = audio.get_mute_button_label() if (audio and audio.has_method("get_mute_button_label")) else "Suara: ON"
	temp_label.text = "%d°C" % int(env.get("tempC", 25))
	humidity_label.text = "%d%% RH" % int(env.get("humidityPct", 72))

	for child in specimen_strip.get_children():
		child.queue_free()
	var selected_inst: Dictionary = {}
	for inst_raw in owned:
		var inst: Dictionary = inst_raw as Dictionary
		var inst_id: String = str(inst.get("instanceId", ""))
		var sp_id: String = str(inst.get("speciesId", ""))
		var def: Dictionary = game_state.get_species_def(sp_id)
		var btn := Button.new()
		btn.text = "%s · %s" % [str(def.get("commonName", sp_id)).split(" ")[0], str(inst.get("lifecycleStage", ""))]
		btn.custom_minimum_size = Vector2(0, 34)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.disabled = (inst_id == selected_instance_id)
		btn.pressed.connect(func() -> void: _on_creature_selected(inst_id))
		specimen_strip.add_child(btn)
		if inst_id == selected_instance_id:
			selected_inst = inst

	if selected_inst.is_empty():
		selected_title_label.text = "Belum ada spesimen terpilih."
		climate_reason_label.text = ""
		return

	var s_sp_id: String = str(selected_inst.get("speciesId", ""))
	var s_def: Dictionary = game_state.get_species_def(s_sp_id)
	var s_stage: String = str(selected_inst.get("lifecycleStage", "IMAGO"))
	var dormant: bool = bool(selected_inst.get("isDormant", false))
	selected_title_label.text = "%s · %s · %s%s" % [
		str(s_def.get("commonName", s_sp_id)),
		s_stage,
		str(selected_inst.get("rarity", "COMMON")),
		" [DORMAN]" if dormant else ""
	]
	selected_stats_label.text = "Hidrasi %.0f%% · Kenyang %.0f%% · Gen %d · Purity %d" % [
		float(selected_inst.get("hydration", 0.0)),
		float(selected_inst.get("satiety", 0.0)),
		int(selected_inst.get("generation", 1)),
		int(selected_inst.get("purityScore", 72))
	]

	var t_cur: float = float(env.get("tempC", 25))
	var h_cur: float = float(env.get("humidityPct", 72))
	var t_min: float = float(s_def.get("idealTempMinC", 22))
	var t_max: float = float(s_def.get("idealTempMaxC", 28))
	var h_min: float = float(s_def.get("idealHumidityMinPct", 60))
	var h_max: float = float(s_def.get("idealHumidityMaxPct", 80))

	if dormant:
		climate_reason_label.text = "Dorman ⚠ (Perlu Embun & Pakan)"
		climate_reason_label.add_theme_color_override("font_color", Color(0.74, 0.22, 0.14, 1))
	elif t_cur >= t_min and t_cur <= t_max and h_cur >= h_min and h_cur <= h_max:
		climate_reason_label.text = "Iklim Ideal ✓ (%d–%d°C)" % [int(t_min), int(t_max)]
		climate_reason_label.add_theme_color_override("font_color", Color(0.18, 0.46, 0.25, 1))
	else:
		climate_reason_label.text = "Target: %d–%d°C · %d–%d%% RH" % [int(t_min), int(t_max), int(h_min), int(h_max)]
		climate_reason_label.add_theme_color_override("font_color", Color(0.68, 0.36, 0.09, 1))

	if s_stage == "IMAGO" or s_stage == "ELDER":
		growth_progress.value = 100.0
	else:
		var dur: float = _stage_dur(s_stage, s_def)
		var prog: float = float(selected_inst.get("stageProgressSec", 0.0))
		growth_progress.value = clampf((prog / maxf(1.0, dur)) * 100.0, 0.0, 100.0)


func _stage_dur(stage: String, def: Dictionary) -> float:
	var g: Dictionary = def.get("growthSeconds", {})
	if stage == "EGG": return float(g.get("egg", 90))
	if stage == "JUVENILE": return float(g.get("juvenile", 200))
	if stage == "PUPA": return float(g.get("pupa", 0))
	return 1.0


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
	var owned: Array = game_state.get_owned_insects()
	for inst_raw in owned:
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
	var game_state := _get_game_state()
	if not game_state:
		return
	var def: Dictionary = game_state.get_species_def(sp_id)
	var edu_text: String = str(def.get("education", {}).get("lifecycleExplanation", "Serangga telah berevolusi ke tahap baru."))
	evo_title_label.text = "Catatan Metamorfosis: %s → %s!" % [str(def.get("commonName", sp_id)), new_stage]
	evo_body_label.text = edu_text
	evo_modal.visible = true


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


func _on_feed_selected_pressed() -> void:
	var gs := _get_game_state()
	if gs and not selected_instance_id.is_empty():
		_play_sfx("FEED_CRUNCH")
		gs.care_feed(selected_instance_id, "")


func _on_morph_feed_selected_pressed() -> void:
	var gs := _get_game_state()
	if gs and not selected_instance_id.is_empty():
		_play_sfx("FEED_CRUNCH")
		gs.care_feed(selected_instance_id, "ORCHID_PINK_MORPH")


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
	var min_x: float = half_w
	var max_x: float = VIEWPORT_SIZE.x - half_w
	var min_y: float = half_h
	var max_y: float = VIEWPORT_SIZE.y - half_h

	if min_x >= max_x:
		target_camera_pos.x = VIEWPORT_SIZE.x * 0.5
	else:
		target_camera_pos.x = clampf(target_camera_pos.x, min_x, max_x)

	if min_y >= max_y:
		target_camera_pos.y = VIEWPORT_SIZE.y * 0.5
	else:
		target_camera_pos.y = clampf(target_camera_pos.y, min_y, max_y)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		handle_back_request()
		return

	# 1. Screen Touch (Mobile multi-touch gestures)
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			active_touch_points[touch.index] = touch.position
			var now_ms: int = Time.get_ticks_msec()
			if touch.double_tap or (active_touch_points.size() <= 1 and now_ms - last_tap_time_ms < DOUBLE_TAP_MAX_DELAY_MS):
				target_zoom = 1.0
				target_camera_pos = VIEWPORT_SIZE * 0.5
				last_tap_time_ms = -1000
				return
			last_tap_time_ms = now_ms
			var tap_pos: Vector2 = touch.position
			if is_inside_tree() and get_viewport():
				tap_pos = get_global_mouse_position()
			_handle_tap_at_world_pos(tap_pos)
		else:
			active_touch_points.erase(touch.index)
			if active_touch_points.is_empty():
				last_pinch_distance = -1.0
		return

	# 2. Screen Drag (Pinch-to-zoom & single-finger pan)
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		active_touch_points[drag.index] = drag.position
		if active_touch_points.size() >= 2:
			var pts: Array = active_touch_points.values()
			var p0: Vector2 = pts[0] as Vector2
			var p1: Vector2 = pts[1] as Vector2
			var cur_dist: float = p0.distance_to(p1)
			if last_pinch_distance > 0.0:
				var dist_delta: float = cur_dist - last_pinch_distance
				target_zoom = clampf(target_zoom + dist_delta * PINCH_ZOOM_FACTOR, MIN_ZOOM_LEVEL, MAX_ZOOM_LEVEL)
				if target_zoom <= 1.01:
					target_camera_pos = VIEWPORT_SIZE * 0.5
			last_pinch_distance = cur_dist
		elif active_touch_points.size() == 1 and target_zoom > 1.05:
			var zoom_scale: float = maxf(1.0, main_camera.zoom.x if is_instance_valid(main_camera) else 1.0)
			target_camera_pos -= drag.relative / zoom_scale
			_clamp_camera_target()
		return

	# 3. Mouse Wheel (Desktop simulator & testing zoom)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			target_zoom = clampf(target_zoom + 0.15, MIN_ZOOM_LEVEL, MAX_ZOOM_LEVEL)
			_clamp_camera_target()
			return
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			target_zoom = clampf(target_zoom - 0.15, MIN_ZOOM_LEVEL, MAX_ZOOM_LEVEL)
			if target_zoom <= 1.01:
				target_camera_pos = VIEWPORT_SIZE * 0.5
			_clamp_camera_target()
			return
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			is_mouse_dragging = mb.pressed
			last_mouse_pos = mb.position
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var now_ms: int = Time.get_ticks_msec()
			if now_ms - last_tap_time_ms < DOUBLE_TAP_MAX_DELAY_MS:
				target_zoom = 1.0
				target_camera_pos = VIEWPORT_SIZE * 0.5
				last_tap_time_ms = -1000
				return
			last_tap_time_ms = now_ms
			_handle_tap_at_world_pos(get_global_mouse_position())
			return

	# 4. Mouse Drag (Desktop right-drag / middle-drag pan)
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if is_mouse_dragging and target_zoom > 1.05:
			var zoom_scale: float = maxf(1.0, main_camera.zoom.x if is_instance_valid(main_camera) else 1.0)
			target_camera_pos -= mm.relative / zoom_scale
			_clamp_camera_target()


func _handle_tap_at_world_pos(world_pos: Vector2) -> void:
	if not is_instance_valid(creatures_root):
		return
	var best: InsectCreature2D = null
	var best_dist: float = 110.0
	for child in creatures_root.get_children():
		if child is InsectCreature2D:
			var creature: InsectCreature2D = child as InsectCreature2D
			var d: float = creature.position.distance_to(world_pos)
			if d < best_dist:
				best_dist = d
				best = creature
	if best:
		best.trigger_tap_reaction()
		if target_zoom > 1.1:
			target_camera_pos = best.position
			_clamp_camera_target()


func _on_open_overworld_pressed() -> void:
	get_tree().change_scene_to_file(OVERWORLD_SCENE_PATH)


func _on_open_expedition_pressed() -> void:
	get_tree().change_scene_to_file(EXPEDITION_SCENE_PATH)


func _on_open_lab_shop_pressed() -> void:
	get_tree().change_scene_to_file(BREEDING_SHOP_SCENE_PATH)


func _on_open_catalog_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"):
		gs.set_catalog_return_scene("res://scenes/TerrariumMain.tscn")
	get_tree().change_scene_to_file(COLLECTION_SCENE_PATH)


func handle_back_request() -> bool:
	_on_open_overworld_pressed()
	return true


func _on_open_selected_in_atlas_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"):
		gs.set_catalog_return_scene("res://scenes/TerrariumMain.tscn")
	if gs and not selected_instance_id.is_empty():
		for inst_raw in gs.get_owned_insects():
			var inst: Dictionary = inst_raw as Dictionary
			if str(inst.get("instanceId", "")) == selected_instance_id:
				gs.request_atlas_species(str(inst.get("speciesId", "")))
				break
	get_tree().change_scene_to_file(COLLECTION_SCENE_PATH)
