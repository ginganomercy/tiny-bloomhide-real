class_name OverworldController
extends Node2D

## Pixel Overworld Controller coordinating VALLEY_HUB navigation, circadian lighting,
## ambient biome particles, ecological compass, NPC/portal interactions, and back-stack handling.

const BotanicalTheme = preload("res://scripts/ui/BotanicalTheme.gd")
const WorldBuilder = preload("res://scripts/overworld/OverworldWorldBuilder.gd")
const HudController = preload("res://scripts/overworld/OverworldHudController.gd")

const MAPS_JSON_PATH := "res://data/overworld_maps.json"
const TILESET_TEX: Texture2D = preload("res://assets/pixel/overworld_tileset.png")
const BUBBLES_TEX: Texture2D = preload("res://assets/pixel/wild_critter_bubbles.png")
const TERRARIUM_SCENE_PATH := "res://scenes/screens/TerrariumMain.tscn"
const CATALOG_SCENE_PATH := "res://scenes/screens/CollectionCatalog.tscn"
const BREEDING_SHOP_SCENE_PATH := "res://scenes/screens/BreedingShop.tscn"

const TILE_SIZE_PX: int = 32
const TILESET_COLS: int = 8
const PORTAL_INTERACT_RADIUS_PX: float = 34.0
const ACTOR_INTERACT_RADIUS_PX: float = 54.0
const CRITTER_INTERACT_RADIUS_PX: float = 68.0
const COMPASS_ARRIVED_DIST_TILES: float = 1.2
const CRITTER_DESPAWN_DIST_PX: float = 136.0
const BIOME_DISPLAY_NAMES := {
	"SUNLIT_MEADOW": "Padang Semanggi (Timur)",
	"MOSSY_HOLLOW": "Relung Lumut (Barat)",
	"ORCHID_MIST_RIDGE": "Punggung Anggrek (Utara)",
	"LANTERN_MARSH": "Rawa Lentera (Selatan)",
	"AMBER_CANOPY": "Kanopi Damar Tua (Timur Laut)"
}
## Particle definition: [biome_id, amount, color, direction_angle_deg, spread_deg, speed]
const BIOME_PARTICLE_DEFS: Array = [
	["SUNLIT_MEADOW", 14, Color(0.98, 0.78, 0.82, 0.65), 45.0, 60.0, 22.0],
	["MOSSY_HOLLOW", 12, Color(0.72, 0.85, 0.68, 0.45), 270.0, 40.0, 10.0],
	["ORCHID_MIST_RIDGE", 10, Color(0.88, 0.82, 0.95, 0.35), 180.0, 30.0, 8.0],
	["LANTERN_MARSH", 16, Color(0.42, 0.95, 0.72, 0.75), 90.0, 180.0, 18.0],
	["AMBER_CANOPY", 14, Color(1.00, 0.82, 0.22, 0.55), 90.0, 45.0, 12.0]
]

var map_id: String = "VALLEY_HUB"
var map_data: Dictionary = {}
var map_w: int = 40
var map_h: int = 26
var decor_layer_data: Array = []
var portals: Array = []
var encounter_zones: Array = []
var npc_nodes: Array = []
var signposts: Array = []
var restoration_nodes: Dictionary = {}

var encounter_tracker := EncounterGrassZone.new()
var active_critter: OverworldWildCritter = null
var player: PlayerOverworld2D
var active_portal: Dictionary = {}
var current_biome_id: String = ""
var is_transitioning_scene: bool = false
var ambient_particles: Dictionary = {}

@onready var ground_layer: TileMapLayer = %GroundTileLayer
@onready var decor_layer: TileMapLayer = %DecorTileLayer
@onready var collision_root: Node2D = %WorldCollision
@onready var y_sort_actors: Node2D = %YSortActors
@onready var circadian_lighting: CircadianLighting2D = %CircadianLighting2D
@onready var mute_audio_btn: Button = %MuteAudioBtn
@onready var time_phase_btn: Button = %TimePhaseBtn
@onready var location_label: Label = %LocationLabel
@onready var stats_label: Label = %StatsLabel
@onready var compass_badge: PanelContainer = %CompassBadge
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

## Builds world tile layers, actors, ambient biome particles, and connects HUD/modal signals.
func _ready() -> void:
	_load_map_data("VALLEY_HUB")
	encounter_tracker.configure(encounter_zones)
	WorldBuilder.build_tile_layers(ground_layer, decor_layer, map_data, map_w, map_h, TILESET_TEX, TILESET_COLS, TILE_SIZE_PX)
	WorldBuilder.build_living_atmosphere(ground_layer, map_data, map_w, map_h, TILE_SIZE_PX)
	WorldBuilder.build_collision_grid(collision_root, map_data, map_w, map_h, TILE_SIZE_PX)
	WorldBuilder.setup_circadian_lanterns(circadian_lighting, decor_layer_data, TILE_SIZE_PX)
	restoration_nodes = WorldBuilder.setup_restoration_visuals(y_sort_actors, encounter_zones, BUBBLES_TEX, TILE_SIZE_PX)
	WorldBuilder.spawn_portals(y_sort_actors, portals, TILE_SIZE_PX, _on_portal_entered)
	npc_nodes = WorldBuilder.spawn_npcs(y_sort_actors, npc_nodes, map_data, _get_game_state(), TILE_SIZE_PX)
	_spawn_player()
	HudController.wire_mobile_dpad(
		dpad_overlay, func() -> PlayerOverworld2D: return player, _get_game_state(),
		_on_dpad_direction_changed, _on_dpad_sneak_toggled, _on_dpad_interact_pressed, _on_dpad_mode_changed
	)
	_setup_biome_ambient_particles()

	if is_instance_valid(encounter_modal) and not encounter_modal.encounter_closed.is_connected(_on_encounter_modal_closed):
		encounter_modal.encounter_closed.connect(_on_encounter_modal_closed)
	if is_instance_valid(dialogue_box) and not dialogue_box.dialogue_closed.is_connected(_on_dialogue_box_closed):
		dialogue_box.dialogue_closed.connect(_on_dialogue_box_closed)
	if is_instance_valid(settings_modal) and not settings_modal.settings_closed.is_connected(_on_settings_modal_closed):
		settings_modal.settings_closed.connect(_on_settings_modal_closed)
	if is_instance_valid(quit_confirm_modal) and not quit_confirm_modal.canceled.is_connected(_on_quit_modal_canceled):
		quit_confirm_modal.canceled.connect(_on_quit_modal_canceled)

	var gs := _get_game_state()
	if gs and not gs.state_changed.is_connected(_on_game_state_changed):
		gs.state_changed.connect(_on_game_state_changed)
	_refresh_top_hud()
	WorldBuilder.refresh_npc_quest_badges(npc_nodes, gs)
	WorldBuilder.refresh_restoration_visuals(restoration_nodes, gs)
	HudController.apply_hud_nav_styles(self)
	HudController.wire_story_modals(journal_modal, prologue_modal, epilogue_modal, gs, {
		"journal_closed": _on_journal_closed, "replay_prologue": _on_replay_prologue_requested,
		"prologue_finished": _on_prologue_finished, "epilogue_finished": _on_epilogue_finished,
		"pause": _pause_overworld_input,
	})

func _setup_biome_ambient_particles() -> void:
	for def_raw in BIOME_PARTICLE_DEFS:
		var def: Array = def_raw as Array
		var biome_id: String = str(def[0])
		var particles := CPUParticles2D.new()
		particles.name = "AmbientParticles_" + biome_id
		particles.amount = int(def[1])
		particles.one_shot = false
		particles.preprocess = 2.0
		particles.lifetime = 6.0
		particles.randomness = 0.5
		particles.emitting = false
		particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		particles.emission_rect_extents = Vector2(640.0, 360.0)
		var dir_rad: float = deg_to_rad(float(def[3]))
		particles.direction = Vector2(cos(dir_rad), sin(dir_rad))
		particles.spread = float(def[4])
		particles.initial_velocity_min = float(def[5]) * 0.6
		particles.initial_velocity_max = float(def[5])
		particles.color = def[2] as Color
		particles.scale_amount_min = 1.5
		particles.scale_amount_max = 3.5
		particles.gravity = Vector2.ZERO
		add_child(particles)
		ambient_particles[biome_id] = particles

func _update_biome_particles(biome_id: String) -> void:
	for key in ambient_particles.keys():
		var node: CPUParticles2D = ambient_particles[key] as CPUParticles2D
		if is_instance_valid(node):
			var should_emit: bool = (key == biome_id) and not biome_id.is_empty()
			if node.emitting != should_emit:
				node.emitting = should_emit

func _get_game_state() -> Node:
	return get_tree().root.get_node_or_null("GameStateService") if is_inside_tree() else null

func _get_audio() -> Node:
	return get_tree().root.get_node_or_null("AudioFeedbackService") if is_inside_tree() else null

func _play_sfx(cue_id: String) -> void:
	var audio := _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx(cue_id)

func _load_map_data(target_map_id: String) -> void:
	map_id = target_map_id
	map_data = WorldBuilder.load_map_data(MAPS_JSON_PATH, target_map_id)
	map_w = int(map_data.get("widthTiles", 40))
	map_h = int(map_data.get("heightTiles", 26))
	decor_layer_data = map_data.get("decorLayer", [])
	portals = map_data.get("portals", [])
	encounter_zones = map_data.get("encounterZones", [])
	signposts = map_data.get("signposts", [])

func _spawn_player() -> void:
	player = PlayerOverworld2D.new()
	player.name = "PlayerOverworld2D"
	var spawn_arr: Array = map_data.get("spawnTile", [19, 13])
	var default_pos := Vector2(float(spawn_arr[0]) * TILE_SIZE_PX + 16.0, float(spawn_arr[1]) * TILE_SIZE_PX + 16.0)
	var start_facing := "DOWN"
	var gs := _get_game_state()
	if gs:
		var saved: Dictionary = gs.get_overworld_position()
		if str(saved.get("mapId", "")) == map_id:
			default_pos = Vector2(float(saved.get("x", default_pos.x)), float(saved.get("y", default_pos.y)))
			start_facing = str(saved.get("facing", "DOWN"))
	player.position = default_pos
	y_sort_actors.add_child(player)
	player.configure_camera_limits(map_w, map_h)
	player.set_facing_by_name(start_facing)
	player.stepped_on_tile.connect(_on_player_stepped_on_tile)
	player.interacted_ahead.connect(_on_player_interacted_ahead)

func _process(_delta: float) -> void:
	_update_ecological_compass()

func _on_dpad_direction_changed(dir: Vector2i) -> void:
	if is_instance_valid(player):
		player.set_virtual_direction(dir)

func _on_dpad_sneak_toggled(pressed: bool) -> void:
	if is_instance_valid(player):
		player.set_sneak_mode(pressed)

func _on_dpad_interact_pressed() -> void:
	if is_instance_valid(player):
		player.trigger_interact()

func _on_dpad_mode_changed(new_mode: String) -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_joystick_mode"):
		gs.set_joystick_mode(new_mode)

func _update_ecological_compass() -> void:
	if not is_instance_valid(compass_label) or not is_instance_valid(player):
		return
	var target_door_pos := Vector2(20.0 * 32.0 + 16.0, 10.0 * 32.0 + 16.0)
	for p_raw in portals:
		var p: Dictionary = p_raw as Dictionary
		if str(p.get("id", "")) == "DOOR_TERRARIUM":
			var t: Array = p.get("tile", [20, 10])
			target_door_pos = Vector2(float(t[0]) * 32.0 + 16.0, float(t[1]) * 32.0 + 16.0)
			break
	var diff: Vector2 = target_door_pos - player.global_position
	var dist_tiles: float = diff.length() / 32.0
	if dist_tiles <= COMPASS_ARRIVED_DIST_TILES:
		compass_label.text = "🧭 Rumah Kaca: ★ Tiba"
	else:
		var octant: int = int(round(8.0 * diff.angle() / TAU)) & 7
		var arrows := ["▶", "↘", "▼", "↙", "◀", "↖", "▲", "↗"]
		compass_label.text = "🧭 Rumah Kaca: %s %dm" % [arrows[octant], maxi(1, int(round(dist_tiles)))]
	var compass_color: Color = BotanicalTheme.BIOME_COMPASS_COLORS.get(current_biome_id, BotanicalTheme.COLOR_BORDER_TERRA)
	compass_label.add_theme_color_override("font_color", compass_color)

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
	_update_biome_particles(current_biome_id)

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
		var step_res: Dictionary = encounter_tracker.evaluate_step(tile, decor_id, player.is_sneaking)
		if bool(step_res.get("triggered", false)):
			var c_pos := Vector2(float(tile.x * TILE_SIZE_PX) + 16.0, float(tile.y * TILE_SIZE_PX) + 16.0)
			_spawn_wild_critter(str(step_res["biomeId"]), str(step_res["baitTag"]), c_pos)
			return

	if active_critter != null and is_instance_valid(active_critter) and active_critter.position.distance_to(player.global_position) > CRITTER_DESPAWN_DIST_PX:
		active_critter.queue_free()
		active_critter = null
		prompt_panel.visible = false
	elif active_critter == null:
		prompt_panel.visible = false

func _spawn_wild_critter(biome_id: String, bait_tag: String, world_pos: Vector2) -> void:
	if active_critter != null and is_instance_valid(active_critter):
		active_critter.queue_free()
	var critter := OverworldWildCritter.new()
	critter.setup(biome_id, bait_tag, world_pos)
	critter.expired.connect(func(_c: OverworldWildCritter) -> void:
		active_critter = null
		prompt_panel.visible = false
	)
	y_sort_actors.add_child(critter)
	active_critter = critter
	_play_sfx("ENCOUNTER_ALERT")
	prompt_label.text = "(!) Serangga liar bergerak di %s — Tekan Aksi / Space untuk mengamati!" % str(BIOME_DISPLAY_NAMES.get(biome_id, biome_id))
	prompt_panel.visible = true

## Opens the wild encounter capture modal for a biome zone and circadian phase.
func trigger_zone_encounter(biome_id: String, bait_tag: String = "", is_sneaking_override: bool = false) -> Dictionary:
	var gs := _get_game_state()
	if not gs or not is_instance_valid(encounter_modal):
		return {"ok": false}
	var sneak_used: bool = is_sneaking_override or (is_instance_valid(player) and player.is_sneaking)
	var phase: String = circadian_lighting.current_phase if is_instance_valid(circadian_lighting) else "DAY"
	var res: Dictionary = encounter_modal.open_for_biome(gs, biome_id, bait_tag, phase, sneak_used)
	if bool(res.get("ok", false)):
		_pause_overworld_input(true)
	else:
		prompt_label.text = str(res.get("message", "Tidak dapat memulai pengamatan."))
		prompt_panel.visible = true
	return res

func _pause_overworld_input(paused: bool) -> void:
	if is_instance_valid(player):
		player.set_physics_process(not paused)
		if paused:
			player.set_virtual_direction(Vector2i.ZERO)
	if is_instance_valid(dpad_overlay):
		dpad_overlay.visible = not paused
	if paused:
		prompt_panel.visible = false

func _on_encounter_modal_closed(go_to_terrarium: bool) -> void:
	_pause_overworld_input(false)
	_refresh_top_hud()
	if go_to_terrarium:
		_persist_position()
		get_tree().change_scene_to_file(TERRARIUM_SCENE_PATH)

func _on_dialogue_box_closed() -> void:
	_pause_overworld_input(false)
	_refresh_top_hud()
	var gs := _get_game_state()
	WorldBuilder.refresh_npc_quest_badges(npc_nodes, gs)
	HudController.try_open_pending_epilogue(epilogue_modal, gs, _pause_overworld_input)

func _on_player_interacted_ahead(target_world_pos: Vector2, _facing_dir: Vector2i) -> void:
	if (is_instance_valid(encounter_modal) and encounter_modal.visible) or (is_instance_valid(dialogue_box) and dialogue_box.visible):
		return
	if active_critter != null and is_instance_valid(active_critter):
		if player.global_position.distance_to(active_critter.position) <= CRITTER_INTERACT_RADIUS_PX or target_world_pos.distance_to(active_critter.position) <= CRITTER_INTERACT_RADIUS_PX:
			var b_id: String = active_critter.biome_id
			var tag: String = active_critter.bait_tag
			active_critter.queue_free()
			active_critter = null
			trigger_zone_encounter(b_id, tag)
			return
	if not active_portal.is_empty():
		_enter_portal(active_portal)
		return
	for p_raw in portals:
		var p: Dictionary = p_raw as Dictionary
		var pt: Array = p.get("tile", [])
		var p_world := Vector2(float(pt[0]) * TILE_SIZE_PX + 16.0, float(pt[1]) * TILE_SIZE_PX + 16.0)
		if target_world_pos.distance_to(p_world) <= PORTAL_INTERACT_RADIUS_PX or player.global_position.distance_to(p_world) <= PORTAL_INTERACT_RADIUS_PX:
			_enter_portal(p)
			return
	for s_raw in signposts:
		var s: Dictionary = s_raw as Dictionary
		var st: Array = s.get("tile", [])
		var s_world := Vector2(float(st[0]) * TILE_SIZE_PX + 16.0, float(st[1]) * TILE_SIZE_PX + 16.0)
		if target_world_pos.distance_to(s_world) <= ACTOR_INTERACT_RADIUS_PX:
			dialogue_box.open_signpost("Papan Penunjuk Ekologi", str(s.get("text", "Papan Informasi Lembah")))
			_pause_overworld_input(true)
			return
	for npc_raw in npc_nodes:
		var actor: OverworldNpc2D = npc_raw as OverworldNpc2D
		if is_instance_valid(actor) and target_world_pos.distance_to(actor.global_position) <= ACTOR_INTERACT_RADIUS_PX:
			interact_with_npc(actor)
			return
	if not current_biome_id.is_empty():
		var zone: Dictionary = encounter_tracker.get_zone_at_tile(player.get_current_tile())
		trigger_zone_encounter(current_biome_id, str(zone.get("defaultBaitTag", "")))
	else:
		prompt_panel.visible = false

## Faces the NPC toward the player and opens contextual story or dilemma dialogue.
func interact_with_npc(actor: OverworldNpc2D) -> void:
	if not is_instance_valid(actor) or not is_instance_valid(dialogue_box):
		return
	if is_instance_valid(player):
		actor.face_toward(player.global_position)
	var phase: String = circadian_lighting.current_phase if is_instance_valid(circadian_lighting) else "DAY"
	dialogue_box.open_npc_dialogue(_get_game_state(), actor.npc_id, phase)
	_pause_overworld_input(true)

func _on_cycle_time_phase_pressed() -> void:
	if is_instance_valid(circadian_lighting):
		circadian_lighting.cycle_next_phase()
		_play_sfx("NIGHT_CHIRP" if circadian_lighting.current_phase == "NIGHT" else "UI_TAP")
		_refresh_top_hud()
		var cue: String = HudController.get_phase_story_prompt(_get_game_state(), circadian_lighting.current_phase)
		if not cue.is_empty() and is_instance_valid(prompt_panel) and is_instance_valid(prompt_label):
			prompt_label.text = cue
			prompt_panel.visible = true

func _on_toggle_audio_mute_pressed() -> void:
	var audio := _get_audio()
	if audio and audio.has_method("toggle_mute"):
		audio.toggle_mute()
	_refresh_top_hud()

func _on_manual_save_pressed() -> void:
	_persist_position()
	HudController.perform_manual_save(_get_game_state(), save_toast, _get_audio())

func _on_open_journal_pressed() -> void:
	_play_sfx("UI_TAP")
	if is_instance_valid(journal_modal):
		_pause_overworld_input(true)
		journal_modal.open_modal(_get_game_state())

func _on_journal_closed() -> void:
	_pause_overworld_input(false)

func _on_replay_prologue_requested() -> void:
	if is_instance_valid(prologue_modal):
		_pause_overworld_input(true)
		prologue_modal.open_modal(_get_game_state(), true)

func _on_game_state_changed() -> void:
	_refresh_top_hud()
	var gs := _get_game_state()
	WorldBuilder.ensure_darmawan_spawned(y_sort_actors, npc_nodes, map_data, gs, TILE_SIZE_PX)
	WorldBuilder.refresh_npc_quest_badges(npc_nodes, gs)
	WorldBuilder.refresh_restoration_visuals(restoration_nodes, gs)

func _on_portal_entered(portal_data: Dictionary) -> void:
	if not is_transitioning_scene and is_inside_tree():
		_enter_portal(portal_data)

## Computes the tile center directly in front of a portal door for clean return spawns.
func compute_portal_return_pos(portal: Dictionary) -> Vector2:
	var pt: Array = portal.get("tile", [19, 10])
	return Vector2(float(pt[0]) * TILE_SIZE_PX + 16.0, float(int(pt[1]) + 1) * TILE_SIZE_PX + 16.0)

func _enter_portal(portal: Dictionary) -> void:
	if is_transitioning_scene:
		return
	is_transitioning_scene = true
	_play_sfx("PORTAL_DOOR")
	_persist_position(compute_portal_return_pos(portal), "DOWN")
	get_tree().call_deferred("change_scene_to_file", str(portal.get("targetScene", TERRARIUM_SCENE_PATH)))

func _persist_position(custom_pos: Vector2 = Vector2.ZERO, custom_facing: String = "") -> void:
	var gs := _get_game_state()
	if not gs or not is_instance_valid(player):
		return
	var save_p: Vector2 = player.global_position if custom_pos == Vector2.ZERO else custom_pos
	var save_f: String = player.facing_name if custom_facing.is_empty() else custom_facing
	gs.save_overworld_position(map_id, save_p, save_f)

func _refresh_top_hud() -> void:
	HudController.refresh_top_hud(
		{"mute_audio_btn": mute_audio_btn, "time_phase_btn": time_phase_btn, "circadian_lighting": circadian_lighting, "location_label": location_label, "stats_label": stats_label},
		_get_game_state(), _get_audio(), current_biome_id, BIOME_DISPLAY_NAMES
	)

func _on_open_terrarium_pressed() -> void: _navigate_to_scene(TERRARIUM_SCENE_PATH)
func _on_open_lab_shop_pressed() -> void: _navigate_to_scene(BREEDING_SHOP_SCENE_PATH)
func _on_open_catalog_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"):
		gs.set_catalog_return_scene("res://scenes/screens/OverworldWorld.tscn")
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

func _on_quit_modal_canceled() -> void: _pause_overworld_input(false)
func _on_prologue_finished(_choice_id: String) -> void: _resume_with_prompt("Hari 1 dimulai! Temui Bu Sekar (!) atau jelajahi lembah.")
func _on_epilogue_finished(_entered_sanctuary: bool) -> void: _resume_with_prompt("Mode Sanctuary Bebas aktif! Lengkapi 100% Atlas & Koleksi Morf langka.")

func _resume_with_prompt(msg: String) -> void:
	_pause_overworld_input(false)
	_refresh_top_hud()
	if is_instance_valid(prompt_panel) and is_instance_valid(prompt_label):
		prompt_label.text = msg
		prompt_panel.visible = true

## Dismisses stacked overworld modals or opens the exit confirmation prompt.
func handle_back_request() -> bool:
	for modal in [quit_confirm_modal, settings_modal, epilogue_modal, journal_modal, prologue_modal, encounter_modal, dialogue_box]:
		if is_instance_valid(modal) and modal.visible:
			if modal.has_method("close_modal"):
				modal.close_modal()
			else:
				modal.visible = false
			_pause_overworld_input(false)
			return true
	if is_instance_valid(quit_confirm_modal):
		_pause_overworld_input(true)
		if quit_confirm_modal.has_method("open_modal"):
			quit_confirm_modal.open_modal()
		else:
			quit_confirm_modal.visible = true
		return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		handle_back_request()
