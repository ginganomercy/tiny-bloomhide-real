class_name TerrariumHabitatLoader
extends RefCounted

## Static habitat and specimen instantiation helpers for TerrariumSceneController.

const InsectActor = preload("res://scripts/entities/InsectCreature2D.gd")


## Parses a JSON dictionary file from res://, returning an empty dictionary on failure.
static func load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Run `python scripts/sync_godot_assets.py` first; missing: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed as Dictionary
	push_error("Invalid JSON at: " + path)
	return {}


## Stretches the conservatory background artwork cleanly to match the reference viewport.
static func apply_conservatory_backdrop(sky_backdrop: Sprite2D, bg_tex_path: String, viewport_size: Vector2) -> void:
	if is_instance_valid(sky_backdrop) and ResourceLoader.exists(bg_tex_path):
		var bg_tex: Texture2D = load(bg_tex_path) as Texture2D
		sky_backdrop.texture = bg_tex
		sky_backdrop.position = viewport_size * 0.5
		sky_backdrop.scale = Vector2(
			viewport_size.x / maxf(1.0, bg_tex.get_width()),
			viewport_size.y / maxf(1.0, bg_tex.get_height())
		)


## Populates a Godot Path2D Curve2D from normalized spline coordinates in habitat data.
static func populate_path_from_spline(target_path: Path2D, habitat_data: Dictionary, spline_key: String, viewport_size: Vector2) -> void:
	if not is_instance_valid(target_path):
		return
	var splines: Dictionary = habitat_data.get("walkableSplines", {})
	var pts: Array = splines.get(spline_key, {}).get("points", [])
	if pts.size() < 2:
		return
	var curve := Curve2D.new()
	for p in pts:
		curve.add_point(Vector2(float(p[0]) * viewport_size.x, float(p[1]) * viewport_size.y))
	target_path.curve = curve


## Spawns botanical host-plant Sprite2D props with wind-sway shader motion.
static func spawn_host_props(
	host_plant_layer: Node2D,
	habitat_data: Dictionary,
	manifest_data: Dictionary,
	rig_shader: Shader,
	viewport_size: Vector2
) -> void:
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
		sp_node.position = Vector2(float(prop.get("x", 0.145)) * viewport_size.x, float(prop.get("y", 0.455)) * viewport_size.y)
		var sc: float = float(prop.get("scale", 0.25))
		sp_node.scale = Vector2(sc, sc)
		var mat := ShaderMaterial.new()
		mat.shader = rig_shader
		mat.set_shader_parameter("motion_profile", 0)
		mat.set_shader_parameter("foot_pin_v", 0.94)
		mat.set_shader_parameter("sway_amp_rad", 0.038)
		sp_node.material = mat
		host_plant_layer.add_child(sp_node)


## Clears and rebuilds InsectCreature2D actors for all active terrarium specimens.
static func rebuild_specimens(
	creatures_root: Node2D,
	game_state: Node,
	habitat_data: Dictionary,
	manifest_data: Dictionary,
	selected_instance_id: String,
	rarity_index_map: Dictionary,
	viewport_size: Vector2,
	on_selected: Callable
) -> Dictionary:
	for child in creatures_root.get_children():
		child.queue_free()

	var creature_nodes: Dictionary = {}
	var next_selected_id: String = selected_instance_id
	var owned: Array = game_state.get_owned_insects() if game_state else []
	if owned.is_empty():
		return {"creature_nodes": creature_nodes, "selected_instance_id": next_selected_id}

	var env: Dictionary = game_state.state.get("terrarium", {}) if game_state else {}
	var cap: int = int(env.get("capacitySlots", 4))
	var species_map: Dictionary = manifest_data.get("speciesSprites", {})
	var air_perches: Array = habitat_data.get("airPerches", [])
	var splines: Dictionary = habitat_data.get("walkableSplines", {})
	var foot_anchors: Dictionary = habitat_data.get("footAnchorBySpecies", {})

	var count: int = mini(cap, owned.size())
	if next_selected_id.is_empty() and count > 0:
		next_selected_id = str((owned[0] as Dictionary).get("instanceId", ""))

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
		var textures: Dictionary = resolve_stage_textures(entry, stage)
		if textures.is_empty():
			continue

		var default_pose: String = str(entry.get("defaultPose", textures.keys()[0])) if stage == "IMAGO" or stage == "ELDER" else str(textures.keys()[0])
		var sp_pts: Array = resolve_spline_for_specimen(sp_id, stage, splines)
		var anchor: float = float(foot_anchors.get(sp_id, {}).get("default", 0.96)) if stage == "IMAGO" else 0.95
		var start_u: float = 0.35 + fmod(float(i) * 0.23, 0.45)
		var perch_idx: int = 0 if sp_id == "MDW_01" else 3

		var actor := InsectActor.new()
		actor.setup_specimen(
			sp_id,
			str(entry.get("behavior", "PATROL_CRAWLER")),
			textures,
			default_pose,
			air_perches,
			sp_pts,
			viewport_size,
			anchor,
			start_u,
			perch_idx,
			inst_id,
			stage,
			int(rarity_index_map.get(rarity_str, 0)),
			dormant
		)
		actor.set_selected(inst_id == next_selected_id)
		actor.specimen_selected.connect(on_selected)
		creatures_root.add_child(actor)
		creature_nodes[inst_id] = actor

	return {"creature_nodes": creature_nodes, "selected_instance_id": next_selected_id}


## Resolves loaded Texture2D poses or biological lifecycle stage textures for a species.
static func resolve_stage_textures(entry: Dictionary, stage: String) -> Dictionary:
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


## Selects the preferred walkable spline key based on species guild and stage.
static func resolve_spline_for_specimen(sp_id: String, stage: String, splines: Dictionary) -> Array:
	if sp_id in ["ORC_01", "ORC_02", "AMB_02"]:
		return splines.get("BRANCH_ORCHID_PERCH", {}).get("points", [])
	if sp_id in ["MSH_03", "MSH_02", "AMB_01"]:
		return splines.get("LOG_BARK_MAIN", {}).get("points", [])
	if sp_id == "MDW_02" or (sp_id in ["MDW_01", "MDW_03"] and stage != "IMAGO"):
		return splines.get("FOLIAGE_MEADOW_LEFT", {}).get("points", [])
	return splines.get("MOSS_FLOOR_WIDE", {}).get("points", [])
