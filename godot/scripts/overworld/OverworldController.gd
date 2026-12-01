class_name OverworldController
extends Node2D

## Sprint 8, 9 & 10 Pixel Overworld Controller.
## Loads VALLEY_HUB from res://data/overworld_maps.json, builds crisp 32x32 TileMapLayers,
## static tile collision bodies, interactive OverworldNpc2D actors, route signposts,
## Area2D PortalDoors, Tall Grass Encounter zones, & Day/Dusk/Night Circadian Lighting.

const MAPS_JSON_PATH := "res://data/overworld_maps.json"
const TILESET_TEX: Texture2D = preload("res://assets/pixel/overworld_tileset.png")
const UiNavStyleHelper = preload("res://scripts/ui/UiNavStyleHelper.gd")

const TERRARIUM_SCENE_PATH := "res://scenes/TerrariumMain.tscn"
const CATALOG_SCENE_PATH := "res://scenes/CollectionCatalog.tscn"
const BREEDING_SHOP_SCENE_PATH := "res://scenes/BreedingShop.tscn"

const TILE_SIZE_PX: int = 32
const TILESET_COLS: int = 8
const LANTERN_DECOR_TILE: int = 15
const LOTUS_REED_DECOR_TILE: int = 12
const PORTAL_INTERACT_RADIUS_PX: float = 34.0
const ACTOR_INTERACT_RADIUS_PX: float = 54.0
const CRITTER_INTERACT_RADIUS_PX: float = 68.0
const BIOME_DISPLAY_NAMES := {
	"SUNLIT_MEADOW": "Padang Semanggi (Timur)",
	"MOSSY_HOLLOW": "Relung Lumut (Barat)",
	"ORCHID_MIST_RIDGE": "Punggung Anggrek (Utara)",
	"LANTERN_MARSH": "Rawa Lentera (Selatan)",
	"AMBER_CANOPY": "Kanopi Damar Tua (Timur Laut)"
}
const BUBBLES_TEX: Texture2D = preload("res://assets/pixel/wild_critter_bubbles.png")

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

## Ambient particle nodes keyed by biome id. Created programmatically in _ready()
## to avoid bloating the .tscn scene file. Each node is a CPUParticles2D with
## amount <= 16 (mobile budget constraint — no GPU particle overhead on GLES3).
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


func _ready() -> void:
	_load_map_data("VALLEY_HUB")
	encounter_tracker.configure(encounter_zones)
	_build_tile_layers()
	_build_collision_grid()
	_setup_circadian_lanterns()
	_setup_restoration_visuals()
	_spawn_portals()
	_spawn_npcs()
	_spawn_player()
	_wire_mobile_dpad()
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
	_refresh_npc_quest_badges()
	_refresh_restoration_visuals()
	_apply_hud_nav_styles()


func _apply_hud_nav_styles() -> void:
	UiNavStyleHelper.style_global_destination(get_node_or_null("%TerrariumBtn") as Button)
	UiNavStyleHelper.style_global_destination(get_node_or_null("%LabShopBtn") as Button)
	UiNavStyleHelper.style_global_destination(get_node_or_null("%CatalogBtn") as Button)
	UiNavStyleHelper.style_global_destination(get_node_or_null("%SettingsBtn") as Button)


## ----------------------------------------------------------------------------
## AMBIENT BIOME PARTICLES  (Sprint 16)
## Uses CPUParticles2D to stay within gl_compatibility budget.
## Max 16 particles per biome — safe on Intel HD 620 / Mali-G51 class GPUs.
## ----------------------------------------------------------------------------

## Particle definition: [biome_id, amount, color, direction_angle_deg, spread_deg, speed]
const BIOME_PARTICLE_DEFS: Array = [
	# SUNLIT_MEADOW: Wildflower petals — drift right/down
	["SUNLIT_MEADOW",    14, Color(0.98, 0.78, 0.82, 0.65), 45.0,  60.0, 22.0],
	# MOSSY_HOLLOW: Spore mist — slow float upward
	["MOSSY_HOLLOW",     12, Color(0.72, 0.85, 0.68, 0.45), 270.0, 40.0, 10.0],
	# ORCHID_MIST_RIDGE: Mist wisps — horizontal drift
	["ORCHID_MIST_RIDGE",10, Color(0.88, 0.82, 0.95, 0.35), 180.0, 30.0, 8.0],
	# LANTERN_MARSH: Bioluminescent sparkles — random pulse
	["LANTERN_MARSH",    16, Color(0.42, 0.95, 0.72, 0.75), 90.0,  180.0, 18.0],
	# AMBER_CANOPY: Golden resin dust — slow downward drift
	["AMBER_CANOPY",     14, Color(1.00, 0.82, 0.22, 0.55), 90.0,  45.0, 12.0],
]

## Creates all 5 biome CPUParticles2D nodes and stores them in ambient_particles.
## All nodes start with emitting = false until player enters their biome.
func _setup_biome_ambient_particles() -> void:
	for def_raw in BIOME_PARTICLE_DEFS:
		var def: Array = def_raw as Array
		var biome_id: String = str(def[0])
		var amount: int = int(def[1])
		var color: Color = def[2] as Color
		var dir_deg: float = float(def[3])
		var spread_deg: float = float(def[4])
		var speed: float = float(def[5])

		var particles := CPUParticles2D.new()
		particles.name = "AmbientParticles_" + biome_id
		particles.amount = amount
		particles.one_shot = false
		particles.preprocess = 2.0
		particles.lifetime = 6.0
		particles.randomness = 0.5
		particles.emitting = false  # Only activated when player enters this biome

		# Full-screen emission box — covers 1280x720 viewport safely
		particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		particles.emission_rect_extents = Vector2(640.0, 360.0)

		# Particle direction
		var dir_rad: float = deg_to_rad(dir_deg)
		particles.direction = Vector2(cos(dir_rad), sin(dir_rad))
		particles.spread = spread_deg

		# Velocity
		particles.initial_velocity_min = speed * 0.6
		particles.initial_velocity_max = speed

		# Appearance — single color, no gradient needed for ambient subtlety
		particles.color = color

		# Scale — small dust/petal feel
		particles.scale_amount_min = 1.5
		particles.scale_amount_max = 3.5

		# Gravity — zero; particles driven purely by velocity + spread
		particles.gravity = Vector2.ZERO

		add_child(particles)
		ambient_particles[biome_id] = particles


## Shows only the matching biome's particle emitter; hides all others.
## Called whenever current_biome_id changes (player stepped onto a new tile zone).
func _update_biome_particles(biome_id: String) -> void:
	for key in ambient_particles.keys():
		var node: CPUParticles2D = ambient_particles[key] as CPUParticles2D
		if not is_instance_valid(node):
			continue
		var should_emit: bool = (key == biome_id) and not biome_id.is_empty()
		if node.emitting != should_emit:
			node.emitting = should_emit


## ----------------------------------------------------------------------------

func _get_game_state() -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null("GameStateService")
	return null


func _get_audio() -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null("AudioFeedbackService")
	return null


func _play_sfx(cue_id: String) -> void:
	var audio := _get_audio()
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx(cue_id)


func _load_map_data(target_map_id: String) -> void:
	map_id = target_map_id
	if not FileAccess.file_exists(MAPS_JSON_PATH):
		push_warning("Missing " + MAPS_JSON_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAPS_JSON_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	map_data = (parsed as Dictionary).get("maps", {}).get(target_map_id, {})
	map_w = int(map_data.get("widthTiles", 40))
	map_h = int(map_data.get("heightTiles", 26))
	decor_layer_data = map_data.get("decorLayer", [])
	portals = map_data.get("portals", [])
	encounter_zones = map_data.get("encounterZones", [])
	signposts = map_data.get("signposts", [])


func _create_pixel_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE_PX, TILE_SIZE_PX)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = TILESET_TEX
	atlas.texture_region_size = Vector2i(TILE_SIZE_PX, TILE_SIZE_PX)
	for row in range(3):
		for col in range(TILESET_COLS):
			atlas.create_tile(Vector2i(col, row))
	ts.add_source(atlas, 0)
	return ts


func _build_tile_layers() -> void:
	var ts := _create_pixel_tileset()
	ground_layer.tile_set = ts
	decor_layer.tile_set = ts

	var ground: Array = map_data.get("groundLayer", [])
	for yy in range(mini(map_h, ground.size())):
		var g_row: Array = ground[yy] as Array
		var d_row: Array = decor_layer_data[yy] as Array if yy < decor_layer_data.size() else []
		for xx in range(mini(map_w, g_row.size())):
			var g_idx: int = int(g_row[xx])
			if g_idx >= 0:
				ground_layer.set_cell(Vector2i(xx, yy), 0, Vector2i(g_idx % TILESET_COLS, g_idx / TILESET_COLS))
			if xx < d_row.size():
				var d_idx: int = int(d_row[xx])
				if d_idx >= 0:
					decor_layer.set_cell(Vector2i(xx, yy), 0, Vector2i(d_idx % TILESET_COLS, d_idx / TILESET_COLS))


func _build_collision_grid() -> void:
	var coll: Array = map_data.get("collisionGrid", [])
	var shape := RectangleShape2D.new()
	shape.size = Vector2(TILE_SIZE_PX, TILE_SIZE_PX)

	var body := StaticBody2D.new()
	body.name = "TileColliders"
	for yy in range(mini(map_h, coll.size())):
		var row: Array = coll[yy] as Array
		for xx in range(mini(map_w, row.size())):
			if int(row[xx]) == 1:
				var cshape := CollisionShape2D.new()
				cshape.shape = shape
				cshape.position = Vector2(float(xx * TILE_SIZE_PX) + 16.0, float(yy * TILE_SIZE_PX) + 16.0)
				body.add_child(cshape)
	collision_root.add_child(body)


func _setup_circadian_lanterns() -> void:
	if not is_instance_valid(circadian_lighting):
		return
	for yy in range(decor_layer_data.size()):
		var row: Array = decor_layer_data[yy] as Array
		for xx in range(row.size()):
			var d_idx: int = int(row[xx])
			if d_idx == LANTERN_DECOR_TILE:
				circadian_lighting.add_lantern_light(Vector2(float(xx * TILE_SIZE_PX) + 16.0, float(yy * TILE_SIZE_PX) + 12.0), false)
			elif d_idx == LOTUS_REED_DECOR_TILE and (xx + yy) % 4 == 0:
				circadian_lighting.add_lantern_light(Vector2(float(xx * TILE_SIZE_PX) + 16.0, float(yy * TILE_SIZE_PX) + 16.0), true)


func _spawn_portals() -> void:
	for p_raw in portals:
		var p: Dictionary = p_raw as Dictionary
		var pt: Array = p.get("tile", [19, 10])
		var world_p := Vector2(float(pt[0]) * TILE_SIZE_PX + 16.0, float(pt[1]) * TILE_SIZE_PX + 16.0)
		var door := PortalDoor2D.new()
		door.name = str(p.get("id", "PortalDoor"))
		door.setup(p, world_p)
		door.portal_triggered.connect(_on_portal_entered)
		y_sort_actors.add_child(door)


func _spawn_npcs() -> void:
	for existing in npc_nodes:
		var node: Node = existing as Node
		if is_instance_valid(node):
			node.queue_free()
	npc_nodes.clear()

	var gs := _get_game_state()
	var darmawan_unlocked: bool = false
	if gs:
		darmawan_unlocked = bool(gs.state.get("storyProgress", {}).get("darmawanUnlocked", false))

	for npc_raw in map_data.get("npcSpawns", []):
		var npc: Dictionary = npc_raw as Dictionary
		if bool(npc.get("requiresUnlock", false)) and not darmawan_unlocked:
			continue
		var t_arr: Array = npc.get("tile", [19, 13])
		var pos := Vector2(float(t_arr[0]) * TILE_SIZE_PX + 16.0, float(t_arr[1]) * TILE_SIZE_PX + 16.0)
		var actor := OverworldNpc2D.new()
		actor.name = str(npc.get("npcId", "NPC"))
		actor.setup(
			str(npc.get("npcId", "")),
			int(npc.get("rowIdx", 0)),
			str(npc.get("facing", "DOWN")),
			pos
		)
		y_sort_actors.add_child(actor)
		npc_nodes.append(actor)


func _refresh_npc_quest_badges() -> void:
	var gs := _get_game_state()
	var active_npc := ""
	var darmawan_ready := false
	if gs:
		var ch: Dictionary = gs.get_active_story_chapter()
		active_npc = str(ch.get("npcId", ""))
		darmawan_ready = not gs.get_active_darmawan_dilemma().is_empty()

	for actor_raw in npc_nodes:
		var actor: OverworldNpc2D = actor_raw as OverworldNpc2D
		if not is_instance_valid(actor):
			continue
		var is_target: bool = (actor.npc_id == active_npc) or (actor.npc_id == "NPC_darmawan" and darmawan_ready)
		actor.set_has_active_quest(is_target)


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


func _wire_mobile_dpad() -> void:
	if not is_instance_valid(dpad_overlay):
		return

	if dpad_overlay.has_signal("direction_changed"):
		if not dpad_overlay.direction_changed.is_connected(_on_dpad_direction_changed):
			dpad_overlay.direction_changed.connect(_on_dpad_direction_changed)
	if dpad_overlay.has_signal("sneak_toggled"):
		if not dpad_overlay.sneak_toggled.is_connected(_on_dpad_sneak_toggled):
			dpad_overlay.sneak_toggled.connect(_on_dpad_sneak_toggled)
	if dpad_overlay.has_signal("interact_pressed"):
		if not dpad_overlay.interact_pressed.is_connected(_on_dpad_interact_pressed):
			dpad_overlay.interact_pressed.connect(_on_dpad_interact_pressed)
	if dpad_overlay.has_signal("mode_changed"):
		if not dpad_overlay.mode_changed.is_connected(_on_dpad_mode_changed):
			dpad_overlay.mode_changed.connect(_on_dpad_mode_changed)

	# Direct button fallback for compatibility
	var dirs := {
		"UpBtn": Vector2i(0, -1),
		"DownBtn": Vector2i(0, 1),
		"LeftBtn": Vector2i(-1, 0),
		"RightBtn": Vector2i(1, 0)
	}
	for btn_name in dirs.keys():
		var btn := dpad_overlay.find_child(btn_name, true, false) as Button
		if btn and not btn.button_down.is_connected(_on_dpad_direction_changed.bind(dirs[btn_name])):
			var vec: Vector2i = dirs[btn_name]
			btn.button_down.connect(func() -> void:
				if is_instance_valid(player):
					player.set_virtual_direction(vec)
			)
			btn.button_up.connect(func() -> void:
				if is_instance_valid(player) and player.virtual_dir == vec:
					player.set_virtual_direction(Vector2i.ZERO)
			)

	var sneak_btn := dpad_overlay.find_child("SneakToggleBtn", true, false) as Button
	if sneak_btn and not sneak_btn.toggled.is_connected(_on_dpad_sneak_toggled):
		sneak_btn.toggled.connect(func(pressed: bool) -> void:
			if is_instance_valid(player):
				player.set_sneak_mode(pressed)
		)

	var interact_btn := dpad_overlay.find_child("InteractBtn", true, false) as Button
	if interact_btn and not interact_btn.pressed.is_connected(_on_dpad_interact_pressed):
		interact_btn.pressed.connect(func() -> void:
			if is_instance_valid(player):
				player.trigger_interact()
		)

	var gs := _get_game_state()
	if gs and dpad_overlay.has_method("set_control_mode_by_name"):
		var ctrl_settings: Dictionary = gs.state.get("controlSettings", {})
		var initial_mode: String = str(ctrl_settings.get("joystickMode", "DPAD_FIXED"))
		dpad_overlay.set_control_mode_by_name(initial_mode)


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
	var dist_m: int = maxi(1, int(round(dist_tiles)))

	if dist_tiles <= 1.2:
		compass_label.text = "🧭 Rumah Kaca: ★ Tiba"
	else:
		var angle: float = diff.angle()
		var octant: int = int(round(8.0 * angle / TAU)) & 7
		var arrows := ["▶", "↘", "▼", "↙", "◀", "↖", "▲", "↗"]
		var arrow_char: String = arrows[octant]
		compass_label.text = "🧭 Rumah Kaca: %s %dm" % [arrow_char, dist_m]

	var biome_colors := {
		"SUNLIT_MEADOW": Color(0.22, 0.48, 0.20, 1.0),
		"MOSSY_HOLLOW": Color(0.18, 0.40, 0.28, 1.0),
		"ORCHID_MIST_RIDGE": Color(0.55, 0.22, 0.50, 1.0),
		"LANTERN_MARSH": Color(0.12, 0.48, 0.56, 1.0),
		"AMBER_CANOPY": Color(0.68, 0.45, 0.12, 1.0)
	}
	if biome_colors.has(current_biome_id):
		compass_label.add_theme_color_override("font_color", biome_colors[current_biome_id])
	else:
		compass_label.add_theme_color_override("font_color", Color(0.45, 0.25, 0.10, 1.0))


func _decor_at_tile(tile: Vector2i) -> int:
	if tile.y < 0 or tile.y >= decor_layer_data.size():
		return -1
	var row: Array = decor_layer_data[tile.y] as Array
	if tile.x < 0 or tile.x >= row.size():
		return -1
	return int(row[tile.x])


func _on_player_stepped_on_tile(tile: Vector2i) -> void:
	var decor_id: int = _decor_at_tile(tile)
	var audio := _get_audio()
	if audio and audio.has_method("play_step"):
		audio.play_step(decor_id >= 0 or not current_biome_id.is_empty())

	var zone: Dictionary = encounter_tracker.get_zone_at_tile(tile)
	current_biome_id = str(zone.get("biomeId", ""))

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
		var step_res: Dictionary = encounter_tracker.evaluate_step(tile, _decor_at_tile(tile), player.is_sneaking)
		if bool(step_res.get("triggered", false)):
			var c_pos := Vector2(float(tile.x * TILE_SIZE_PX) + 16.0, float(tile.y * TILE_SIZE_PX) + 16.0)
			_spawn_wild_critter(str(step_res["biomeId"]), str(step_res["baitTag"]), c_pos)
			return

	if active_critter != null and is_instance_valid(active_critter) and active_critter.position.distance_to(player.global_position) > 136.0:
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
	_refresh_npc_quest_badges()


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
		if not is_instance_valid(actor):
			continue
		if target_world_pos.distance_to(actor.global_position) <= ACTOR_INTERACT_RADIUS_PX:
			interact_with_npc(actor)
			return

	if not current_biome_id.is_empty():
		var zone: Dictionary = encounter_tracker.get_zone_at_tile(player.get_current_tile())
		trigger_zone_encounter(current_biome_id, str(zone.get("defaultBaitTag", "")))
	else:
		prompt_panel.visible = false


func interact_with_npc(actor: OverworldNpc2D) -> void:
	if not is_instance_valid(actor) or not is_instance_valid(dialogue_box):
		return
	if is_instance_valid(player):
		actor.face_toward(player.global_position)
	var gs := _get_game_state()
	var phase: String = circadian_lighting.current_phase if is_instance_valid(circadian_lighting) else "DAY"
	dialogue_box.open_npc_dialogue(gs, actor.npc_id, phase)
	_pause_overworld_input(true)


func _on_cycle_time_phase_pressed() -> void:
	if is_instance_valid(circadian_lighting):
		circadian_lighting.cycle_next_phase()
		_play_sfx("NIGHT_CHIRP" if circadian_lighting.current_phase == "NIGHT" else "UI_TAP")
		_refresh_top_hud()


func _on_toggle_audio_mute_pressed() -> void:
	var audio := _get_audio()
	if audio and audio.has_method("toggle_mute"):
		audio.toggle_mute()
	_refresh_top_hud()


func _on_game_state_changed() -> void:
	_refresh_top_hud()
	_refresh_npc_quest_badges()
	_refresh_restoration_visuals()


func _setup_restoration_visuals() -> void:
	for z_raw in encounter_zones:
		var z: Dictionary = z_raw as Dictionary
		var biome_id: String = str(z.get("biomeId", ""))
		var r: Array = z.get("rectTiles", [0, 0, 4, 4])
		var center_world := Vector2((float(r[0]) + float(r[2]) * 0.5) * TILE_SIZE_PX, (float(r[1]) + float(r[3]) * 0.5) * TILE_SIZE_PX)
		var size_px := Vector2(float(r[2]) * TILE_SIZE_PX, float(r[3]) * TILE_SIZE_PX)

		var zone_root := Node2D.new()
		zone_root.name = "RestoreFX_" + biome_id
		y_sort_actors.add_child(zone_root)

		var depleted_tint := ColorRect.new()
		depleted_tint.position = Vector2(float(r[0]) * TILE_SIZE_PX, float(r[1]) * TILE_SIZE_PX)
		depleted_tint.size = size_px
		depleted_tint.color = Color(0.55, 0.45, 0.30, 0.24)
		depleted_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		depleted_tint.visible = false
		zone_root.add_child(depleted_tint)

		var particles := CPUParticles2D.new()
		particles.position = center_world
		particles.amount = 14
		particles.lifetime = 2.6
		particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		particles.emission_rect_extents = size_px * 0.42
		particles.direction = Vector2(0.2, -1.0)
		particles.gravity = Vector2(0.0, -6.0)
		particles.initial_velocity_min = 6.0
		particles.initial_velocity_max = 16.0
		particles.scale_amount_min = 2.0
		particles.scale_amount_max = 4.0
		particles.color = Color(0.98, 0.88, 0.42, 0.85)
		particles.visible = false
		zone_root.add_child(particles)

		var indicator_sprite := Sprite2D.new()
		indicator_sprite.texture = BUBBLES_TEX
		indicator_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		indicator_sprite.region_enabled = true
		indicator_sprite.region_rect = Rect2(64, 0, 32, 32)
		indicator_sprite.position = center_world + Vector2(18.0, -14.0)
		indicator_sprite.visible = false
		zone_root.add_child(indicator_sprite)

		restoration_nodes[biome_id] = {
			"depletedTint": depleted_tint,
			"particles": particles,
			"indicator": indicator_sprite
		}


func _refresh_restoration_visuals() -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var vit_map: Dictionary = gs.state.get("biomeVitality", {})
	var restored_thresh: int = int(gs.get_balance("VITALITY_THRESHOLD_RESTORED", 80.0))
	for biome_id in restoration_nodes.keys():
		var vit: int = int(vit_map.get(biome_id, 50))
		var nodes: Dictionary = restoration_nodes[biome_id] as Dictionary
		var is_restored: bool = (vit >= restored_thresh)
		var is_depleted: bool = (vit <= 29)
		(nodes["depletedTint"] as ColorRect).visible = is_depleted
		(nodes["particles"] as CPUParticles2D).visible = is_restored
		(nodes["particles"] as CPUParticles2D).emitting = is_restored
		(nodes["indicator"] as Sprite2D).visible = is_restored


func _on_portal_entered(portal_data: Dictionary) -> void:
	if not is_transitioning_scene and is_inside_tree():
		_enter_portal(portal_data)


func compute_portal_return_pos(portal: Dictionary) -> Vector2:
	var pt: Array = portal.get("tile", [19, 10])
	return Vector2(float(pt[0]) * TILE_SIZE_PX + 16.0, float(int(pt[1]) + 1) * TILE_SIZE_PX + 16.0)


func _enter_portal(portal: Dictionary) -> void:
	if is_transitioning_scene:
		return
	is_transitioning_scene = true
	_play_sfx("PORTAL_DOOR")
	var target_scene: String = str(portal.get("targetScene", TERRARIUM_SCENE_PATH))
	var return_pos: Vector2 = compute_portal_return_pos(portal)
	_persist_position(return_pos, "DOWN")
	get_tree().call_deferred("change_scene_to_file", target_scene)


func _persist_position(custom_pos: Vector2 = Vector2.ZERO, custom_facing: String = "") -> void:
	var gs := _get_game_state()
	if not gs or not is_instance_valid(player):
		return
	var save_p: Vector2 = player.global_position if custom_pos == Vector2.ZERO else custom_pos
	var save_f: String = player.facing_name if custom_facing.is_empty() else custom_facing
	gs.save_overworld_position(map_id, save_p, save_f)


func _refresh_top_hud() -> void:
	if is_instance_valid(mute_audio_btn):
		var audio := _get_audio()
		mute_audio_btn.text = audio.get_mute_button_label() if (audio and audio.has_method("get_mute_button_label")) else "Suara: ON"
	if is_instance_valid(time_phase_btn) and is_instance_valid(circadian_lighting):
		time_phase_btn.text = circadian_lighting.get_phase_display_label()

	if current_biome_id.is_empty():
		location_label.text = "Lembah Kabut"
	else:
		var gs := _get_game_state()
		var vit: int = int(gs.state.get("biomeVitality", {}).get(current_biome_id, 50)) if gs else 50
		location_label.text = "%s · %d%%" % [str(BIOME_DISPLAY_NAMES.get(current_biome_id, current_biome_id)), vit]

	var gs2 := _get_game_state()
	if gs2:
		var st: Dictionary = gs2.state
		var cap: int = int(st.get("terrarium", {}).get("capacitySlots", 4))
		stats_label.text = "H%d · %dk · %d/%d" % [
			int(st.get("storyProgress", {}).get("currentDay", 1)),
			int(st.get("coins", 0)),
			(st.get("insects", []) as Array).size(),
			cap
		]


func _on_open_terrarium_pressed() -> void:
	_persist_position()
	get_tree().change_scene_to_file(TERRARIUM_SCENE_PATH)


func _on_open_lab_shop_pressed() -> void:
	_persist_position()
	get_tree().change_scene_to_file(BREEDING_SHOP_SCENE_PATH)


func _on_open_catalog_pressed() -> void:
	_persist_position()
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"):
		gs.set_catalog_return_scene("res://scenes/OverworldWorld.tscn")
	get_tree().change_scene_to_file(CATALOG_SCENE_PATH)


func _on_open_settings_pressed() -> void:
	_play_sfx("UI_TAP")
	if is_instance_valid(settings_modal):
		_pause_overworld_input(true)
		if settings_modal.has_method("open_modal"):
			settings_modal.open_modal()
		else:
			settings_modal.visible = true


func _on_settings_modal_closed() -> void:
	_pause_overworld_input(false)
	_refresh_top_hud()


func _on_quit_modal_canceled() -> void:
	_pause_overworld_input(false)


func handle_back_request() -> bool:
	if is_instance_valid(quit_confirm_modal) and quit_confirm_modal.visible:
		if quit_confirm_modal.has_method("close_modal"):
			quit_confirm_modal.close_modal()
		else:
			quit_confirm_modal.visible = false
		_pause_overworld_input(false)
		return true

	if is_instance_valid(settings_modal) and settings_modal.visible:
		if settings_modal.has_method("close_modal"):
			settings_modal.close_modal()
		else:
			settings_modal.visible = false
		_pause_overworld_input(false)
		return true

	if is_instance_valid(encounter_modal) and encounter_modal.visible:
		encounter_modal.visible = false
		_pause_overworld_input(false)
		return true

	if is_instance_valid(dialogue_box) and dialogue_box.visible:
		dialogue_box.visible = false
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
