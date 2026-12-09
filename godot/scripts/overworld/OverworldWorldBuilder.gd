class_name OverworldWorldBuilder
extends RefCounted

## Static world-building helpers for TileMapLayers, colliders, lanterns, portals, NPCs, and restoration FX.

const LANTERN_DECOR_TILE: int = 15
const LOTUS_REED_DECOR_TILE: int = 12
const WATER_GROUND_TILE: int = 2
const PATH_GROUND_TILE: int = 1
const DECK_GROUND_TILE: int = 7
const TILESET_ROWS: int = 3
const DEPLETED_VITALITY_MAX: int = 29
const DEPLETED_TINT_COLOR := Color(0.55, 0.45, 0.30, 0.24)
const RESTORED_PARTICLE_COLOR := Color(0.98, 0.88, 0.42, 0.85)
const WATER_SHIMMER_SHADER: Shader = preload("res://shaders/overworld_water_sunbeam.gdshader")
const SHORE_FOAM_COLOR := Color(0.84, 0.94, 0.90, 0.38)
const CURB_SHADOW_COLOR := Color(0.24, 0.18, 0.12, 0.18)
const CANOPY_DAPPLE_COLOR := Color(0.98, 0.94, 0.72, 0.08)


## Loads a specific overworld map definition dictionary from overworld_maps.json.
static func load_map_data(maps_json_path: String, target_map_id: String) -> Dictionary:
	if not FileAccess.file_exists(maps_json_path):
		push_warning("Missing " + maps_json_path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(maps_json_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return (parsed as Dictionary).get("maps", {}).get(target_map_id, {})


## Populates ground and decor TileMapLayers using an 8-column pixel tileset atlas.
static func build_tile_layers(
	ground_layer: TileMapLayer,
	decor_layer: TileMapLayer,
	map_data: Dictionary,
	map_w: int,
	map_h: int,
	tileset_tex: Texture2D,
	tileset_cols: int,
	tile_size_px: int
) -> void:
	var ts := _create_pixel_tileset(tileset_tex, tileset_cols, tile_size_px)
	ground_layer.tile_set = ts
	decor_layer.tile_set = ts

	var ground: Array = map_data.get("groundLayer", [])
	var decor_layer_data: Array = map_data.get("decorLayer", [])
	for yy in range(mini(map_h, ground.size())):
		var g_row: Array = ground[yy] as Array
		var d_row: Array = decor_layer_data[yy] as Array if yy < decor_layer_data.size() else []
		for xx in range(mini(map_w, g_row.size())):
			var g_idx: int = int(g_row[xx])
			if g_idx >= 0:
				ground_layer.set_cell(Vector2i(xx, yy), 0, Vector2i(g_idx % tileset_cols, g_idx / tileset_cols))
			if xx < d_row.size():
				var d_idx: int = int(d_row[xx])
				if d_idx >= 0:
					decor_layer.set_cell(Vector2i(xx, yy), 0, Vector2i(d_idx % tileset_cols, d_idx / tileset_cols))


static func _create_pixel_tileset(tileset_tex: Texture2D, tileset_cols: int, tile_size_px: int) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(tile_size_px, tile_size_px)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = tileset_tex
	atlas.texture_region_size = Vector2i(tile_size_px, tile_size_px)
	for row in range(TILESET_ROWS):
		for col in range(tileset_cols):
			atlas.create_tile(Vector2i(col, row))
	ts.add_source(atlas, 0)
	return ts


## Generates StaticBody2D CollisionShape2D blocks for blocked overworld map tiles.
static func build_collision_grid(
	collision_root: Node2D,
	map_data: Dictionary,
	map_w: int,
	map_h: int,
	tile_size_px: int
) -> void:
	var coll: Array = map_data.get("collisionGrid", [])
	var shape := RectangleShape2D.new()
	shape.size = Vector2(tile_size_px, tile_size_px)

	var body := StaticBody2D.new()
	body.name = "TileColliders"
	for yy in range(mini(map_h, coll.size())):
		var row: Array = coll[yy] as Array
		for xx in range(mini(map_w, row.size())):
			if int(row[xx]) == 1:
				var cshape := CollisionShape2D.new()
				cshape.shape = shape
				cshape.position = Vector2(float(xx * tile_size_px) + 16.0, float(yy * tile_size_px) + 16.0)
				body.add_child(cshape)
	collision_root.add_child(body)


## Registers circadian lantern and marsh lotus lights from the overworld decor tile grid.
static func setup_circadian_lanterns(
	circadian_lighting: CircadianLighting2D,
	decor_layer_data: Array,
	tile_size_px: int
) -> void:
	if not is_instance_valid(circadian_lighting):
		return
	for yy in range(decor_layer_data.size()):
		var row: Array = decor_layer_data[yy] as Array
		for xx in range(row.size()):
			var d_idx: int = int(row[xx])
			if d_idx == LANTERN_DECOR_TILE:
				circadian_lighting.add_lantern_light(Vector2(float(xx * tile_size_px) + 16.0, float(yy * tile_size_px) + 12.0), false)
			elif d_idx == LOTUS_REED_DECOR_TILE and (xx + yy) % 4 == 0:
				circadian_lighting.add_lantern_light(Vector2(float(xx * tile_size_px) + 16.0, float(yy * tile_size_px) + 16.0), true)


## Instantiates PortalDoor2D actors for scene transitions across the overworld hub.
static func spawn_portals(y_sort_actors: Node2D, portals: Array, tile_size_px: int, on_entered: Callable) -> void:
	for p_raw in portals:
		var p: Dictionary = p_raw as Dictionary
		var pt: Array = p.get("tile", [19, 10])
		var world_p := Vector2(float(pt[0]) * tile_size_px + 16.0, float(pt[1]) * tile_size_px + 16.0)
		var door := PortalDoor2D.new()
		door.name = str(p.get("id", "PortalDoor"))
		door.setup(p, world_p)
		door.portal_triggered.connect(on_entered)
		y_sort_actors.add_child(door)


## Clears and spawns unlocked OverworldNpc2D actors for the current map.
static func spawn_npcs(
	y_sort_actors: Node2D,
	existing_npcs: Array,
	map_data: Dictionary,
	gs: Node,
	tile_size_px: int
) -> Array:
	for existing in existing_npcs:
		var node: Node = existing as Node
		if is_instance_valid(node):
			node.queue_free()

	var spawned: Array = []
	var darmawan_unlocked: bool = bool(gs.state.get("storyProgress", {}).get("darmawanUnlocked", false)) if gs else false
	for npc_raw in map_data.get("npcSpawns", []):
		var npc: Dictionary = npc_raw as Dictionary
		if bool(npc.get("requiresUnlock", false)) and not darmawan_unlocked:
			continue
		spawned.append(_spawn_single_npc(y_sort_actors, npc, tile_size_px))
	return spawned


## Dynamically spawns NPC_darmawan mid-session when darmawanUnlocked flips true without reloading.
static func ensure_darmawan_spawned(
	y_sort_actors: Node2D,
	npc_nodes: Array,
	map_data: Dictionary,
	gs: Node,
	tile_size_px: int
) -> void:
	if not gs or not bool(gs.state.get("storyProgress", {}).get("darmawanUnlocked", false)):
		return
	for actor_raw in npc_nodes:
		var actor: OverworldNpc2D = actor_raw as OverworldNpc2D
		if is_instance_valid(actor) and actor.npc_id == "NPC_darmawan":
			return
	for npc_raw in map_data.get("npcSpawns", []):
		var npc: Dictionary = npc_raw as Dictionary
		if str(npc.get("npcId", "")) == "NPC_darmawan":
			npc_nodes.append(_spawn_single_npc(y_sort_actors, npc, tile_size_px))
			return


static func _spawn_single_npc(y_sort_actors: Node2D, npc: Dictionary, tile_size_px: int) -> OverworldNpc2D:
	var t_arr: Array = npc.get("tile", [19, 13])
	var pos := Vector2(float(t_arr[0]) * tile_size_px + 16.0, float(t_arr[1]) * tile_size_px + 16.0)
	var actor := OverworldNpc2D.new()
	var npc_id: String = str(npc.get("npcId", "NPC"))
	actor.name = npc_id
	actor.setup(npc_id, int(npc.get("rowIdx", 0)), str(npc.get("facing", "DOWN")), pos)
	y_sort_actors.add_child(actor)
	return actor


## Highlights active story quest or unseen Heart Event indicators above matching overworld NPC actors.
static func refresh_npc_quest_badges(npc_nodes: Array, gs: Node) -> void:
	var active_npc := ""
	var active_order: Dictionary = {}
	var darmawan_ready := false
	var npc_dialogues: Dictionary = {}
	if gs:
		var ch: Dictionary = gs.get_active_story_chapter()
		active_npc = str(ch.get("npcId", ""))
		active_order = ch.get("order", {})
		darmawan_ready = not gs.get_active_darmawan_dilemma().is_empty()
		if FileAccess.file_exists("res://data/overworld_dialogues.json"):
			var parsed_dlg: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/overworld_dialogues.json"))
			if typeof(parsed_dlg) == TYPE_DICTIONARY:
				npc_dialogues = (parsed_dlg as Dictionary).get("npcs", {})

	var has_ready_for_active: bool = _has_eligible_specimen(gs, active_order) if (gs and not active_order.is_empty()) else false
	var has_ready_darmawan: bool = _has_eligible_specimen(gs, {"minRarity": "RARE", "requiredTags": [], "exactSpeciesId": null}) if (gs and darmawan_ready) else false

	for actor_raw in npc_nodes:
		var actor: OverworldNpc2D = actor_raw as OverworldNpc2D
		if not is_instance_valid(actor):
			continue
		if actor.npc_id == active_npc and not active_npc.is_empty():
			actor.set_quest_state("READY" if has_ready_for_active else "AVAILABLE")
		elif actor.npc_id == "NPC_darmawan" and darmawan_ready:
			actor.set_quest_state("READY" if has_ready_darmawan else "AVAILABLE")
		elif gs and gs.has_method("get_next_unseen_heart_event") and not (gs.get_next_unseen_heart_event(actor.npc_id, npc_dialogues.get(actor.npc_id, {}) as Dictionary) as Dictionary).is_empty():
			actor.set_quest_state("HEART_READY")
		else:
			actor.set_quest_state("NONE")


static func _has_eligible_specimen(gs: Node, order: Dictionary) -> bool:
	for inst_raw in gs.get_owned_insects():
		var inst: Dictionary = inst_raw as Dictionary
		var def: Dictionary = gs.get_species_def(str(inst.get("speciesId", "")))
		var ev: Dictionary = gs.evaluate_order_sale(order, inst, def)
		if bool(ev.get("isEligible", false)):
			return true
	return false


## Creates restoration visual overlays and thriving pollen particles per biome zone.
static func setup_restoration_visuals(
	y_sort_actors: Node2D,
	encounter_zones: Array,
	bubbles_tex: Texture2D,
	tile_size_px: int
) -> Dictionary:
	var restoration_nodes: Dictionary = {}
	for z_raw in encounter_zones:
		var z: Dictionary = z_raw as Dictionary
		var biome_id: String = str(z.get("biomeId", ""))
		var r: Array = z.get("rectTiles", [0, 0, 4, 4])
		var center_world := Vector2((float(r[0]) + float(r[2]) * 0.5) * tile_size_px, (float(r[1]) + float(r[3]) * 0.5) * tile_size_px)
		var size_px := Vector2(float(r[2]) * tile_size_px, float(r[3]) * tile_size_px)

		var zone_root := Node2D.new()
		zone_root.name = "RestoreFX_" + biome_id
		y_sort_actors.add_child(zone_root)

		var depleted_tint := ColorRect.new()
		depleted_tint.position = Vector2(float(r[0]) * tile_size_px, float(r[1]) * tile_size_px)
		depleted_tint.size = size_px
		depleted_tint.color = DEPLETED_TINT_COLOR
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
		particles.color = RESTORED_PARTICLE_COLOR
		particles.visible = false
		zone_root.add_child(particles)

		var indicator_sprite := Sprite2D.new()
		indicator_sprite.texture = bubbles_tex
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
	return restoration_nodes


## Toggles depleted overlay and restored particle indicators based on current biome vitality.
static func refresh_restoration_visuals(restoration_nodes: Dictionary, gs: Node) -> void:
	if not gs:
		return
	var vit_map: Dictionary = gs.state.get("biomeVitality", {})
	var restored_thresh: int = int(gs.get_balance("VITALITY_THRESHOLD_RESTORED", 80.0))
	for biome_id in restoration_nodes.keys():
		var vit: int = int(vit_map.get(biome_id, 50))
		var nodes: Dictionary = restoration_nodes[biome_id] as Dictionary
		var is_restored: bool = (vit >= restored_thresh)
		var is_depleted: bool = (vit <= DEPLETED_VITALITY_MAX)
		(nodes["depletedTint"] as ColorRect).visible = is_depleted
		(nodes["particles"] as CPUParticles2D).visible = is_restored
		(nodes["particles"] as CPUParticles2D).emitting = is_restored
		(nodes["indicator"] as Sprite2D).visible = is_restored


## Adds Citampi-style curb/shoreline edge trims, animated river sparkle strips, and subtle cloud drift.
static func build_living_atmosphere(
	ground_layer: TileMapLayer,
	map_data: Dictionary,
	map_w: int,
	map_h: int,
	tile_size_px: int
) -> void:
	if not is_instance_valid(ground_layer):
		return
	var prev := ground_layer.get_node_or_null("LivingAtmosphereFX")
	if is_instance_valid(prev):
		prev.queue_free()

	var fx_root := Node2D.new()
	fx_root.name = "LivingAtmosphereFX"
	fx_root.z_index = 1
	ground_layer.add_child(fx_root)

	var ground: Array = map_data.get("groundLayer", [])
	var water_mat := ShaderMaterial.new()
	water_mat.shader = WATER_SHIMMER_SHADER

	for yy in range(mini(map_h, ground.size())):
		var row: Array = ground[yy] as Array
		for xx in range(mini(map_w, row.size())):
			var g_idx: int = int(row[xx])
			var cell_pos := Vector2(float(xx * tile_size_px), float(yy * tile_size_px))
			if g_idx == WATER_GROUND_TILE:
				_add_water_cell_fx(fx_root, cell_pos, tile_size_px, water_mat, ground, xx, yy, map_w, map_h)
			elif g_idx == PATH_GROUND_TILE or g_idx == DECK_GROUND_TILE:
				_add_curb_trim_fx(fx_root, cell_pos, tile_size_px, ground, xx, yy, map_w, map_h)

	for center_tile in [Vector2(6.5, 13.0), Vector2(33.0, 3.5), Vector2(33.0, 12.0)]:
		var glade := Polygon2D.new()
		glade.position = center_tile * float(tile_size_px)
		glade.polygon = PackedVector2Array([Vector2(-48, -22), Vector2(44, -26), Vector2(56, 20), Vector2(-42, 24)])
		glade.color = CANOPY_DAPPLE_COLOR
		fx_root.add_child(glade)


static func _get_ground_tile(ground: Array, xx: int, yy: int, map_w: int, map_h: int) -> int:
	if xx < 0 or yy < 0 or xx >= map_w or yy >= map_h or yy >= ground.size():
		return -1
	var row: Array = ground[yy] as Array
	if xx >= row.size():
		return -1
	return int(row[xx])


static func _add_water_cell_fx(
	fx_root: Node2D,
	cell_pos: Vector2,
	tile_size_px: int,
	water_mat: ShaderMaterial,
	ground: Array,
	xx: int,
	yy: int,
	map_w: int,
	map_h: int
) -> void:
	var shimmer := ColorRect.new()
	shimmer.position = cell_pos
	shimmer.size = Vector2(tile_size_px, tile_size_px)
	shimmer.material = water_mat
	shimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_root.add_child(shimmer)

	var top_tile := _get_ground_tile(ground, xx, yy - 1, map_w, map_h)
	if top_tile != WATER_GROUND_TILE and top_tile != 3:
		var foam := ColorRect.new()
		foam.position = cell_pos
		foam.size = Vector2(tile_size_px, 2.0)
		foam.color = SHORE_FOAM_COLOR
		foam.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx_root.add_child(foam)


static func _add_curb_trim_fx(
	fx_root: Node2D,
	cell_pos: Vector2,
	tile_size_px: int,
	ground: Array,
	xx: int,
	yy: int,
	map_w: int,
	map_h: int
) -> void:
	var bottom_tile := _get_ground_tile(ground, xx, yy + 1, map_w, map_h)
	if bottom_tile in [0, 4, 5, 6]:
		var lip := ColorRect.new()
		lip.position = cell_pos + Vector2(0.0, float(tile_size_px) - 2.0)
		lip.size = Vector2(tile_size_px, 2.0)
		lip.color = CURB_SHADOW_COLOR
		lip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx_root.add_child(lip)
	var right_tile := _get_ground_tile(ground, xx + 1, yy, map_w, map_h)
	if right_tile in [0, 4, 5, 6]:
		var edge := ColorRect.new()
		edge.position = cell_pos + Vector2(float(tile_size_px) - 2.0, 0.0)
		edge.size = Vector2(2.0, tile_size_px)
		edge.color = CURB_SHADOW_COLOR
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx_root.add_child(edge)
