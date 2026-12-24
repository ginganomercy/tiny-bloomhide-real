class_name World3DAtmosphereFX
extends RefCounted

## Manages HD-2D camera valley boundary clamping, 5 biome CPUParticles3D atmosphere emitters,
## Biome Vitality 3D lush/withered overlays, and ambient fluttering garden butterflies.

const ElevationMap = preload("res://scripts/diorama/World3DElevationMap.gd")
const BUBBLES_TEX: Texture2D = preload("res://assets/pixel/wild_critter_bubbles.png")

const CAM_MIN_X: float = 7.5
const CAM_MAX_X: float = 32.5
const CAM_MIN_Z: float = 6.0
const CAM_MAX_Z: float = 20.8
const DEPLETED_VITALITY_MAX: int = 29

const BIOME_PARTICLE_SPECS := {
	"SUNLIT_MEADOW": {"col": Color(0.98, 0.78, 0.84, 0.82), "grav": Vector3(0.4, -0.25, 0.2)},
	"MOSSY_HOLLOW": {"col": Color(0.72, 0.92, 0.54, 0.70), "grav": Vector3(0.0, 0.25, 0.0)},
	"ORCHID_MIST_RIDGE": {"col": Color(0.90, 0.84, 0.98, 0.65), "grav": Vector3(-0.3, 0.12, 0.0)},
	"LANTERN_MARSH": {"col": Color(0.44, 0.98, 0.64, 0.92), "grav": Vector3(0.0, 0.35, 0.0)},
	"AMBER_CANOPY": {"col": Color(1.0, 0.84, 0.28, 0.78), "grav": Vector3(0.2, -0.18, 0.1)},
}


## Clamps camera follow target safely within valley edges so sky void never leaks into frame.
static func clamp_camera_target(target_pos: Vector3) -> Vector3:
	return Vector3(
		clampf(target_pos.x, CAM_MIN_X, CAM_MAX_X),
		target_pos.y,
		clampf(target_pos.z, CAM_MIN_Z, CAM_MAX_Z)
	)


## Spawns 5 biome particle emitters, vitality planes, and ambient garden butterflies under parent_root.
static func setup_atmosphere_fx(parent_root: Node3D, map_data: Dictionary) -> Dictionary:
	if not is_instance_valid(parent_root):
		return {}
	var prev := parent_root.get_node_or_null("AtmosphereFX3D")
	if is_instance_valid(prev):
		prev.queue_free()

	var root := Node3D.new()
	root.name = "AtmosphereFX3D"
	parent_root.add_child(root)

	var ground: Array = map_data.get("groundLayer", [])
	var zone_fx: Dictionary = {}
	for z_raw in map_data.get("encounterZones", []):
		var z: Dictionary = z_raw as Dictionary
		var b_id: String = str(z.get("biomeId", ""))
		var r: Array = z.get("rectTiles", [10, 10, 6, 6])
		var cx: float = float(r[0]) + float(r[2]) * 0.5
		var cz: float = float(r[1]) + float(r[3]) * 0.5
		var cy: float = ElevationMap.sample_surface_height(cx, cz, ground) + 0.9

		var spec: Dictionary = BIOME_PARTICLE_SPECS.get(b_id, BIOME_PARTICLE_SPECS["SUNLIT_MEADOW"])
		var pt := CPUParticles3D.new()
		pt.name = "BiomeParticles3D_" + b_id
		pt.position = Vector3(cx, cy, cz)
		pt.amount = 14
		pt.lifetime = 4.5
		pt.preprocess = 1.5
		pt.emitting = true
		pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		pt.emission_box_extents = Vector3(float(r[2]) * 0.42, 0.7, float(r[3]) * 0.42)
		pt.gravity = spec["grav"] as Vector3
		pt.initial_velocity_min = 0.25
		pt.initial_velocity_max = 0.70

		var sm := SphereMesh.new()
		sm.radius = 0.045
		sm.height = 0.09
		var pm := StandardMaterial3D.new()
		var base_col: Color = spec["col"] as Color
		pm.albedo_color = base_col
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.emission_enabled = true
		pm.emission = base_col
		pm.emission_energy_multiplier = 1.15 if b_id == "LANTERN_MARSH" else 0.55
		sm.material = pm
		pt.mesh = sm
		root.add_child(pt)

		# Subtle depleted haze plane if vitality drops low
		var haze_m := PlaneMesh.new()
		haze_m.size = Vector2(float(r[2]) * 0.85, float(r[3]) * 0.85)
		var haze_mat := StandardMaterial3D.new()
		haze_mat.albedo_color = Color(0.45, 0.36, 0.24, 0.26)
		haze_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		haze_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var haze := MeshInstance3D.new()
		haze.mesh = haze_m
		haze.material_override = haze_mat
		haze.position = Vector3(cx, cy - 0.82, cz)
		haze.visible = false
		root.add_child(haze)

		zone_fx[b_id] = {"particles": pt, "depletedHaze": haze}

	var butterflies := _spawn_garden_butterflies(root, ground)
	return {"zones": zone_fx, "butterflies": butterflies, "clock": 0.0}


## Animates subtle fluttering ornamental butterflies over Sekar's eastern Lantana beds.
static func step_ambient_butterflies(fx_state: Dictionary, delta: float) -> void:
	if fx_state.is_empty():
		return
	fx_state["clock"] = float(fx_state.get("clock", 0.0)) + delta
	var t: float = float(fx_state["clock"])
	var list: Array = fx_state.get("butterflies", [])
	for i in range(list.size()):
		var entry: Dictionary = list[i] as Dictionary
		var sp: Sprite3D = entry["node"] as Sprite3D
		if not is_instance_valid(sp):
			continue
		var origin: Vector3 = entry["origin"] as Vector3
		var ang: float = t * 1.45 + float(i) * 2.2
		sp.position = origin + Vector3(cos(ang) * 1.35, 0.48 + sin(t * 4.2 + float(i)) * 0.16, sin(ang * 0.8) * 1.15)
		sp.scale.x = 0.72 + 0.35 * absf(sin(t * 10.5 + float(i)))


## Refreshes Biome Vitality depleted haze & flourishing particle boost across 5 zones.
static func refresh_vitality_fx(fx_state: Dictionary, gs: Node) -> void:
	if not gs or fx_state.is_empty():
		return
	var vit_map: Dictionary = gs.state.get("biomeVitality", {})
	var restored_min: int = int(gs.get_balance("VITALITY_THRESHOLD_RESTORED", 80.0))
	var zones: Dictionary = fx_state.get("zones", {})
	for b_id in zones.keys():
		var vit: int = int(vit_map.get(b_id, 50))
		var entry: Dictionary = zones[b_id] as Dictionary
		var pt: CPUParticles3D = entry["particles"] as CPUParticles3D
		var haze: MeshInstance3D = entry["depletedHaze"] as MeshInstance3D
		if is_instance_valid(haze):
			haze.visible = (vit <= DEPLETED_VITALITY_MAX)
		if is_instance_valid(pt):
			pt.amount = 16 if vit >= restored_min else 10


static func _spawn_garden_butterflies(root: Node3D, ground: Array) -> Array:
	var list: Array = []
	for idx in range(2):
		var ox: float = 31.2 + float(idx) * 2.8
		var oz: float = 13.8 + float(idx) * 1.1
		var origin := Vector3(ox, ElevationMap.sample_surface_height(ox, oz, ground), oz)
		var sp := Sprite3D.new()
		sp.name = "AmbientButterfly3D_%d" % idx
		sp.texture = BUBBLES_TEX
		sp.hframes = 4
		sp.vframes = 2
		sp.frame_coords = Vector2i(2, 0) if idx == 0 else Vector2i(1, 1)
		sp.pixel_size = 0.022
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.position = origin + Vector3(0.0, 0.5, 0.0)
		root.add_child(sp)
		list.append({"node": sp, "origin": origin})
	return list
