class_name Overworld3DController
extends Node3D

## Primary HD-2D Botanical Diorama controller for VALLEY_HUB (Sprints 71-74).
## Coordinates 3D tiered terrain, 2.5D architecture, MultiMesh flora, Sprite3D actors,
## full CanvasLayer HUD/dialogue/encounter workflows, and seamless 2D save parity.

const BotanicalTheme = preload("res://scripts/ui/BotanicalTheme.gd")
const ElevationMap = preload("res://scripts/diorama/World3DElevationMap.gd")
const TerrainBuilder = preload("res://scripts/diorama/World3DTerrainBuilder.gd")
const ArchBuilder = preload("res://scripts/diorama/World3DArchitectureBuilder.gd")
const FloraBuilder = preload("res://scripts/diorama/World3DFloraBuilder.gd")
const AtmosphereFX = preload("res://scripts/diorama/World3DAtmosphereFX.gd")
const HudBridge3D = preload("res://scripts/diorama/World3DHudBridge.gd")
const VisualRouter = preload("res://scripts/diorama/SceneVisualRouter.gd")
const WorldBuilder = preload("res://scripts/overworld/OverworldWorldBuilder.gd")
const HudController = preload("res://scripts/overworld/OverworldHudController.gd")
const Player3DScript = preload("res://scripts/diorama/PlayerOverworld3D.gd")
const Critter3DScript = preload("res://scripts/diorama/OverworldWildCritter3D.gd")

const MAPS_JSON_PATH := "res://data/overworld_maps.json"
const BREEDING_SHOP_SCENE_PATH := "res://scenes/screens/BreedingShop.tscn"
const CATALOG_SCENE_PATH := "res://scenes/screens/CollectionCatalog.tscn"
const CAMERA_OFFSET := Vector3(0.0, 9.2, 8.6)
const CAMERA_PITCH_DEG: float = -46.0
const CAMERA_LERP_SPEED: float = 6.5
const PORTAL_INTERACT_RADIUS_PX: float = 34.0
const ACTOR_INTERACT_RADIUS_PX: float = 54.0
const CRITTER_INTERACT_RADIUS_M: float = 2.15
const CRITTER_DESPAWN_DIST_M: float = 4.4
const BIOME_DISPLAY_NAMES := {
	"SUNLIT_MEADOW": "Padang Semanggi (Timur)",
	"MOSSY_HOLLOW": "Relung Lumut (Barat)",
	"ORCHID_MIST_RIDGE": "Punggung Anggrek (Utara)",
	"LANTERN_MARSH": "Rawa Lentera (Selatan)",
	"AMBER_CANOPY": "Kanopi Damar Tua (Timur Laut)",
}

var map_id: String = "VALLEY_HUB"
var map_data: Dictionary = {}
var decor_layer_data: Array = []
var portals: Array = []
var encounter_zones: Array = []
var signposts: Array = []
var encounter_tracker := EncounterGrassZone.new()
var player: CharacterBody3D = null
var active_critter: Node3D = null
var active_portal: Dictionary = {}
var current_biome_id: String = ""
var is_transitioning_scene: bool = false
var npc_nodes: Array = []
var portal_nodes: Array = []
var _arch_refs: Dictionary = {}
var _atmosphere_fx: Dictionary = {}
var focus_world_pos: Vector3 = Vector3(19.5, 0.14, 13.5)

@onready var terrain_root: Node3D = %TerrainRoot
@onready var arch_root: Node3D = %ArchitectureRoot
@onready var flora_root: Node3D = %FloraRoot
@onready var actors_root: Node3D = %ActorsRoot
@onready var circadian_3d: Node3D = %CircadianLighting3D
@onready var diorama_camera: Camera3D = %DioramaCamera
@onready var mute_audio_btn: Button = %MuteAudioBtn
@onready var time_phase_btn: Button = %TimePhaseBtn
@onready var location_label: Label = %LocationLabel
@onready var stats_label: Label = %StatsLabel
@onready var compass_label: Label = %CompassLabel
@onready var prompt_panel: PanelContainer = %PromptPanel
@onready var prompt_label: Label = %PromptLabel
@onready var dpad_overlay: Control = %MobileDPadOverlay
@onready var encounter_modal: OverworldEncounterModalController = %OverworldEncounterModal
@onready var dialogue_box: InkDialogueBoxController = %InkDialogueBox
@onready var settings_modal: PanelContainer = %MobileSettingsModal
@onready var quit_confirm_modal: PanelContainer = %QuitConfirmModal
@onready var save_toast: SaveToastBannerController = %SaveToastBanner
@onready var prologue_modal: PrologueModalController = get_node_or_null("%PrologueModal") as PrologueModalController
@onready var journal_modal: StoryJournalModalController = get_node_or_null("%StoryJournalModal") as StoryJournalModalController
@onready var epilogue_modal: PanelContainer = get_node_or_null("%EpilogueModal") as PanelContainer


## Builds 3D VALLEY_HUB diorama layers, mounts actors & HUD overlays, and binds signals.
func _ready() -> void:
	map_data = WorldBuilder.load_map_data(MAPS_JSON_PATH, map_id)
	decor_layer_data = map_data.get("decorLayer", [])
	portals = map_data.get("portals", [])
	encounter_zones = map_data.get("encounterZones", [])
	signposts = map_data.get("signposts", [])
	encounter_tracker.configure(encounter_zones)

	TerrainBuilder.build_diorama_terrain(terrain_root, map_data)
	_arch_refs = ArchBuilder.build_landmarks_and_water(arch_root, map_data)
	FloraBuilder.build_flora_and_mist(flora_root, map_data)
	_atmosphere_fx = AtmosphereFX.setup_atmosphere_fx(flora_root, map_data)
	var ground: Array = map_data.get("groundLayer", [])
	HudBridge3D.spawn_lanterns_3d(circadian_3d, decor_layer_data, ground)
	if is_instance_valid(circadian_3d) and circadian_3d.has_signal("phase_changed"):
		circadian_3d.phase_changed.connect(func(p: String) -> void: ArchBuilder.apply_lighting_phase(_arch_refs, p))

	var gs := _get_game_state()
	portal_nodes = HudBridge3D.spawn_portals_3d(actors_root, portals, ground, _on_portal_entered)
	npc_nodes = HudBridge3D.spawn_npcs_3d(actors_root, map_data, gs)
	_spawn_player()
	_snap_camera_to_spawn()

	HudBridge3D.wire_dpad_3d(
		dpad_overlay, gs, _on_dpad_direction_changed, _on_dpad_sneak_toggled, _on_dpad_interact_pressed, _on_dpad_mode_changed
	)
	_connect_modal_signals(gs)
	_refresh_top_hud()
	HudBridge3D.refresh_npc_badges_3d(npc_nodes, gs)
	AtmosphereFX.refresh_vitality_fx(_atmosphere_fx, gs)
	HudController.apply_hud_nav_styles(self)
	HudController.wire_story_modals(journal_modal, prologue_modal, epilogue_modal, gs, {
		"journal_closed": _on_journal_closed, "replay_prologue": _on_replay_prologue_requested,
		"prologue_finished": _on_prologue_finished, "epilogue_finished": _on_epilogue_finished,
		"pause": _pause_overworld_input,
	})


func _connect_modal_signals(gs: Node) -> void:
	if is_instance_valid(encounter_modal) and not encounter_modal.encounter_closed.is_connected(_on_encounter_modal_closed):
		encounter_modal.encounter_closed.connect(_on_encounter_modal_closed)
	if is_instance_valid(dialogue_box) and not dialogue_box.dialogue_closed.is_connected(_on_dialogue_box_closed):
		dialogue_box.dialogue_closed.connect(_on_dialogue_box_closed)
	if is_instance_valid(settings_modal) and not settings_modal.settings_closed.is_connected(_on_settings_modal_closed):
		settings_modal.settings_closed.connect(_on_settings_modal_closed)
	if is_instance_valid(quit_confirm_modal) and not quit_confirm_modal.canceled.is_connected(_on_quit_modal_canceled):
		quit_confirm_modal.canceled.connect(_on_quit_modal_canceled)
	if gs and not gs.state_changed.is_connected(_on_game_state_changed):
		gs.state_changed.connect(_on_game_state_changed)


func _get_game_state() -> Node:
	return get_tree().root.get_node_or_null("GameStateService") if is_inside_tree() else null


func _get_audio() -> Node:
	return get_tree().root.get_node_or_null("AudioFeedbackService") if is_inside_tree() else null


func _play_sfx(cue_id: String) -> void:
	var audio := _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx(cue_id)


func _spawn_player() -> void:
	var ground: Array = map_data.get("groundLayer", [])
	var spawn_arr: Array = map_data.get("spawnTile", [19, 13])
	var def_pos_2d := Vector2(float(spawn_arr[0]) * 32.0 + 16.0, float(spawn_arr[1]) * 32.0 + 16.0)
	var start_facing: String = "DOWN"
	var gs := _get_game_state()
	if gs and gs.has_method("get_overworld_position"):
		var saved: Dictionary = gs.get_overworld_position()
		if str(saved.get("mapId", "VALLEY_HUB")) == map_id:
			def_pos_2d = Vector2(float(saved.get("x", def_pos_2d.x)), float(saved.get("y", def_pos_2d.y)))
			start_facing = str(saved.get("facing", "DOWN"))

	player = Player3DScript.new()
	player.name = "PlayerOverworld3D"
	player.add_to_group("player_overworld_3d")
	player.position = ElevationMap.pixel_2d_to_world3d(def_pos_2d, ground, 0.05)
	player.set_facing_by_name(start_facing)
	player.stepped_on_tile.connect(_on_player_stepped_on_tile)
	player.interacted_ahead.connect(_on_player_interacted_ahead)
	actors_root.add_child(player)
	focus_world_pos = player.position


func _snap_camera_to_spawn() -> void:
	var ground: Array = map_data.get("groundLayer", [])
	var spawn_arr: Array = map_data.get("spawnTile", [19, 13])
	var sx: float = float(spawn_arr[0]) + 0.5
	var sz: float = float(spawn_arr[1]) + 0.5
	focus_world_pos = player.position if is_instance_valid(player) else Vector3(sx, ElevationMap.sample_surface_height(sx, sz, ground), sz)
	if is_instance_valid(diorama_camera):
		var clamped_focus: Vector3 = AtmosphereFX.clamp_camera_target(focus_world_pos)
		diorama_camera.position = clamped_focus + CAMERA_OFFSET
		diorama_camera.rotation_degrees = Vector3(CAMERA_PITCH_DEG, 0.0, 0.0)


func _process(delta: float) -> void:
	AtmosphereFX.step_ambient_butterflies(_atmosphere_fx, delta)
	if is_instance_valid(player):
		focus_world_pos = player.position
		HudBridge3D.update_compass_label(compass_label, player, portals, current_biome_id, BotanicalTheme.BIOME_COMPASS_COLORS, BotanicalTheme.COLOR_BORDER_TERRA)
	if is_instance_valid(diorama_camera):
		var clamped_focus: Vector3 = AtmosphereFX.clamp_camera_target(focus_world_pos)
		diorama_camera.position = diorama_camera.position.lerp(clamped_focus + CAMERA_OFFSET, clampf(delta * CAMERA_LERP_SPEED, 0.0, 1.0))


func _on_dpad_direction_changed(dir: Vector2i) -> void:
	if is_instance_valid(player): player.set_virtual_direction(dir)
func _on_dpad_sneak_toggled(pressed: bool) -> void:
	if is_instance_valid(player): player.set_sneak_mode(pressed)
func _on_dpad_interact_pressed() -> void:
	if is_instance_valid(player): player.trigger_interact()
func _on_dpad_mode_changed(new_mode: String) -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_joystick_mode"): gs.set_joystick_mode(new_mode)


func _decor_at_tile(tile: Vector2i) -> int:
	if tile.y < 0 or tile.y >= decor_layer_data.size():
		return -1
	var row: Array = decor_layer_data[tile.y] as Array
	return int(row[tile.x]) if (tile.x >= 0 and tile.x < row.size()) else -1


func _on_player_stepped_on_tile(tile: Vector2i) -> void:
	var decor_id: int = _decor_at_tile(tile)
	var audio := _get_audio()
	if audio and audio.has_method("play_step"):
		audio.play_step(decor_id >= 0 or not current_biome_id.is_empty())

	current_biome_id = str(encounter_tracker.get_zone_at_tile(tile).get("biomeId", ""))
	active_portal = {}
	for p_raw in portals:
		var p: Dictionary = p_raw as Dictionary
		var pt: Array = p.get("tile", [])
		if pt.size() >= 2 and Vector2i(int(pt[0]), int(pt[1])) == tile:
			active_portal = p
			break

	_refresh_top_hud()
	if not active_portal.is_empty():
		prompt_label.text = "%s — Tekan Aksi / Space untuk Masuk" % str(active_portal.get("label", "Masuk"))
		prompt_panel.visible = true
		return

	if active_critter == null or not is_instance_valid(active_critter):
		var step_res: Dictionary = encounter_tracker.evaluate_step(tile, decor_id, bool(player.get("is_sneaking")))
		if bool(step_res.get("triggered", false)):
			var ground: Array = map_data.get("groundLayer", [])
			var c_pos := Vector3(float(tile.x) + 0.5, ElevationMap.sample_surface_height(float(tile.x) + 0.5, float(tile.y) + 0.5, ground), float(tile.y) + 0.5)
			_spawn_wild_critter(str(step_res["biomeId"]), str(step_res["baitTag"]), c_pos)
			return

	if active_critter != null and is_instance_valid(active_critter) and active_critter.global_position.distance_to(player.global_position) > CRITTER_DESPAWN_DIST_M:
		active_critter.queue_free()
		active_critter = null
		prompt_panel.visible = false
	elif active_critter == null:
		prompt_panel.visible = false


func _spawn_wild_critter(biome_id: String, bait_tag: String, world_pos: Vector3) -> void:
	if active_critter != null and is_instance_valid(active_critter):
		active_critter.queue_free()
	var critter: Node3D = Critter3DScript.new()
	critter.setup(biome_id, bait_tag, world_pos, player)
	critter.expired.connect(func(_c: Node3D) -> void:
		active_critter = null
		prompt_panel.visible = false
	)
	actors_root.add_child(critter)
	active_critter = critter
	_play_sfx("ENCOUNTER_ALERT")
	prompt_label.text = "(!) Serangga liar bergerak di %s — Tekan Aksi / Space untuk mengamati!" % str(BIOME_DISPLAY_NAMES.get(biome_id, biome_id))
	prompt_panel.visible = true


## Opens wild encounter capture modal for a biome zone and current circadian phase.
func trigger_zone_encounter(biome_id: String, bait_tag: String = "", is_sneaking_override: bool = false) -> Dictionary:
	var gs := _get_game_state()
	if not gs or not is_instance_valid(encounter_modal):
		return {"ok": false}
	var sneak_used: bool = is_sneaking_override or (is_instance_valid(player) and bool(player.get("is_sneaking")))
	var phase: String = circadian_3d.current_phase if is_instance_valid(circadian_3d) else "DAY"
	var res: Dictionary = encounter_modal.open_for_biome(gs, biome_id, bait_tag, phase, sneak_used)
	if bool(res.get("ok", false)):
		_pause_overworld_input(true)
	else:
		prompt_label.text = str(res.get("message", "Tidak dapat memulai pengamatan."))
		prompt_panel.visible = true
	return res


func _on_player_interacted_ahead(target_world_2d: Vector2, _facing_dir: Vector2i) -> void:
	if (is_instance_valid(encounter_modal) and encounter_modal.visible) or (is_instance_valid(dialogue_box) and dialogue_box.visible):
		return
	if active_critter != null and is_instance_valid(active_critter) and player.global_position.distance_to(active_critter.global_position) <= CRITTER_INTERACT_RADIUS_M:
		var b_id: String = str(active_critter.get("biome_id"))
		var tag: String = str(active_critter.get("bait_tag"))
		active_critter.queue_free()
		active_critter = null
		trigger_zone_encounter(b_id, tag)
		return
	if not active_portal.is_empty():
		_enter_portal(active_portal)
		return
	var p2d: Vector2 = player.get_pixel_pos_2d() if is_instance_valid(player) else Vector2.ZERO
	for p_raw in portals:
		var p: Dictionary = p_raw as Dictionary
		var pt: Array = p.get("tile", [])
		var p_world := Vector2(float(pt[0]) * 32.0 + 16.0, float(pt[1]) * 32.0 + 16.0)
		if target_world_2d.distance_to(p_world) <= PORTAL_INTERACT_RADIUS_PX or p2d.distance_to(p_world) <= PORTAL_INTERACT_RADIUS_PX:
			_enter_portal(p)
			return
	for s_raw in signposts:
		var s: Dictionary = s_raw as Dictionary
		var st: Array = s.get("tile", [])
		var s_world := Vector2(float(st[0]) * 32.0 + 16.0, float(st[1]) * 32.0 + 16.0)
		if target_world_2d.distance_to(s_world) <= ACTOR_INTERACT_RADIUS_PX:
			dialogue_box.open_signpost("Papan Penunjuk Ekologi", str(s.get("text", "Papan Informasi Lembah")))
			_pause_overworld_input(true)
			return
	for npc_raw in npc_nodes:
		var actor: Node3D = npc_raw as Node3D
		var a2d := Vector2(actor.global_position.x * 32.0, actor.global_position.z * 32.0)
		if is_instance_valid(actor) and target_world_2d.distance_to(a2d) <= ACTOR_INTERACT_RADIUS_PX:
			actor.face_toward_3d(player.global_position)
			dialogue_box.open_npc_dialogue(_get_game_state(), str(actor.get("npc_id")), circadian_3d.current_phase)
			_pause_overworld_input(true)
			return
	if not current_biome_id.is_empty():
		var zone: Dictionary = encounter_tracker.get_zone_at_tile(player.get_current_tile())
		trigger_zone_encounter(current_biome_id, str(zone.get("defaultBaitTag", "")))


func _pause_overworld_input(paused: bool) -> void:
	if is_instance_valid(player):
		player.set_physics_process(not paused)
		if paused: player.set_virtual_direction(Vector2i.ZERO)
	if is_instance_valid(dpad_overlay):
		dpad_overlay.visible = not paused
	if paused:
		prompt_panel.visible = false


func _on_cycle_time_phase_pressed() -> void:
	if is_instance_valid(circadian_3d):
		circadian_3d.cycle_next_phase()
		_play_sfx("NIGHT_CHIRP" if circadian_3d.current_phase == "NIGHT" else "UI_TAP")
		_refresh_top_hud()
		var cue: String = HudController.get_phase_story_prompt(_get_game_state(), circadian_3d.current_phase)
		if not cue.is_empty():
			prompt_label.text = cue
			prompt_panel.visible = true


func _on_toggle_audio_mute_pressed() -> void:
	var audio := _get_audio()
	if audio and audio.has_method("toggle_mute"): audio.toggle_mute()
	_refresh_top_hud()


func _on_manual_save_pressed() -> void:
	_persist_position()
	HudController.perform_manual_save(_get_game_state(), save_toast, _get_audio())


func _on_open_journal_pressed() -> void:
	_play_sfx("UI_TAP")
	if is_instance_valid(journal_modal):
		_pause_overworld_input(true)
		journal_modal.open_modal(_get_game_state())


func _on_journal_closed() -> void: _pause_overworld_input(false)
func _on_replay_prologue_requested() -> void:
	if is_instance_valid(prologue_modal):
		_pause_overworld_input(true)
		prologue_modal.open_modal(_get_game_state(), true)


func _on_game_state_changed() -> void:
	_refresh_top_hud()
	var gs := _get_game_state()
	HudBridge3D.ensure_darmawan_spawned_3d(actors_root, npc_nodes, map_data, gs)
	HudBridge3D.refresh_npc_badges_3d(npc_nodes, gs)
	AtmosphereFX.refresh_vitality_fx(_atmosphere_fx, gs)


func _on_portal_entered(portal_data: Dictionary) -> void:
	if not is_transitioning_scene and is_inside_tree():
		_enter_portal(portal_data)


func _enter_portal(portal: Dictionary) -> void:
	if is_transitioning_scene:
		return
	is_transitioning_scene = true
	_play_sfx("PORTAL_DOOR")
	var pt: Array = portal.get("tile", [19, 10])
	_persist_position(Vector2(float(pt[0]) * 32.0 + 16.0, float(int(pt[1]) + 1) * 32.0 + 16.0), "DOWN")
	var raw_target: String = str(portal.get("targetScene", VisualRouter.TERRARIUM_2D_PATH))
	var next_scene: String = VisualRouter.resolve_terrarium_scene(_get_game_state()) if raw_target.ends_with("TerrariumMain.tscn") else raw_target
	get_tree().call_deferred("change_scene_to_file", next_scene)


func _persist_position(custom_pos: Vector2 = Vector2.ZERO, custom_facing: String = "") -> void:
	var gs := _get_game_state()
	if not gs or not is_instance_valid(player):
		return
	var save_p: Vector2 = player.get_pixel_pos_2d() if custom_pos == Vector2.ZERO else custom_pos
	var save_f: String = str(player.get("facing_name")) if custom_facing.is_empty() else custom_facing
	gs.save_overworld_position(map_id, save_p, save_f)


func _refresh_top_hud() -> void:
	HudController.refresh_top_hud(
		{"mute_audio_btn": mute_audio_btn, "time_phase_btn": time_phase_btn, "circadian_lighting": null, "location_label": location_label, "stats_label": stats_label},
		_get_game_state(), _get_audio(), current_biome_id, BIOME_DISPLAY_NAMES
	)
	if is_instance_valid(time_phase_btn) and is_instance_valid(circadian_3d):
		time_phase_btn.text = circadian_3d.get_phase_display_label()


func _on_open_terrarium_pressed() -> void: _navigate_to_scene(VisualRouter.resolve_terrarium_scene(_get_game_state()))
func _on_open_lab_shop_pressed() -> void: _navigate_to_scene(BREEDING_SHOP_SCENE_PATH)
func _on_open_catalog_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"):
		gs.set_catalog_return_scene(VisualRouter.resolve_overworld_scene(gs))
	_navigate_to_scene(CATALOG_SCENE_PATH)


func _navigate_to_scene(scene_path: String) -> void:
	_persist_position()
	get_tree().change_scene_to_file(scene_path)


func _on_open_settings_pressed() -> void:
	_play_sfx("UI_TAP")
	if is_instance_valid(settings_modal):
		_pause_overworld_input(true)
		if settings_modal.has_method("open_modal"): settings_modal.open_modal()
		else: settings_modal.visible = true


func _on_settings_modal_closed() -> void:
	_pause_overworld_input(false)
	_refresh_top_hud()


func _on_encounter_modal_closed(go_to_terrarium: bool) -> void:
	_pause_overworld_input(false)
	_refresh_top_hud()
	if go_to_terrarium:
		_navigate_to_scene(VisualRouter.resolve_terrarium_scene(_get_game_state()))


func _on_dialogue_box_closed() -> void:
	_pause_overworld_input(false)
	_refresh_top_hud()
	var gs := _get_game_state()
	HudBridge3D.refresh_npc_badges_3d(npc_nodes, gs)
	HudController.try_open_pending_epilogue(epilogue_modal, gs, _pause_overworld_input)


func _on_quit_modal_canceled() -> void: _pause_overworld_input(false)
func _on_prologue_finished(_choice_id: String) -> void:
	_pause_overworld_input(false)
	_refresh_top_hud()
func _on_epilogue_finished(_entered: bool) -> void:
	_pause_overworld_input(false)
	_refresh_top_hud()


## Dismisses open overlays or opens QuitConfirmModal when Android Back / Esc is pressed.
func handle_back_request() -> bool:
	for modal in [quit_confirm_modal, settings_modal, epilogue_modal, journal_modal, prologue_modal, encounter_modal, dialogue_box]:
		if is_instance_valid(modal) and modal.visible:
			if modal.has_method("close_modal"): modal.close_modal()
			else: modal.visible = false
			_pause_overworld_input(false)
			return true
	if is_instance_valid(quit_confirm_modal):
		_pause_overworld_input(true)
		if quit_confirm_modal.has_method("open_modal"): quit_confirm_modal.open_modal()
		else: quit_confirm_modal.visible = true
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if handle_back_request():
			get_viewport().set_input_as_handled()
