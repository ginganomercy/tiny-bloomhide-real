class_name World3DFloraBuilder
extends RefCounted

## Populates 3D botanical trees, flowerbeds, reeds, signposts, streetlamps, and
## drifting atmospheric mist planes across VALLEY_HUB using MultiMeshInstance3D batches.

const ElevationMap = preload("res://scripts/diorama/World3DElevationMap.gd")
const TILESET_TEX: Texture2D = preload("res://assets/pixel/overworld_tileset.png")

const ATLAS_COLS: int = 8
const ATLAS_ROWS: int = 3
const TILE_PROP_IDS: Array = [8, 9, 10, 11, 12, 14, 15, 16, 17, 19]


## Builds Cross-Card 3D MultiMesh foliage batches & atmospheric valley mist layers.
static func build_flora_and_mist(flora_root: Node3D, map_data: Dictionary) -> void:
	if not is_instance_valid(flora_root):
		return
	for child in flora_root.get_children():
		child.queue_free()

	var decor: Array = map_data.get("decorLayer", [])
	var ground: Array = map_data.get("groundLayer", [])
	var buckets: Dictionary = {}
	for tid in TILE_PROP_IDS:
		buckets[tid] = []

	for tz in range(decor.size()):
		var row: Array = decor[tz] as Array
		for tx in range(row.size()):
			var d_idx: int = int(row[tx])
			if buckets.has(d_idx):
				var wx: float = float(tx) + 0.5
				var wz: float = float(tz) + 0.5
				var wy: float = ElevationMap.sample_surface_height(wx, wz, ground)
				(buckets[d_idx] as Array).append({"pos": Vector3(wx, wy, wz), "seed": float(tx * 17 + tz * 31)})

	for tid in TILE_PROP_IDS:
		var spots: Array = buckets[tid] as Array
		if spots.is_empty():
			continue
		_spawn_multimesh_group(flora_root, int(tid), spots)

	_add_atmospheric_mist_planes(flora_root)


static func _spawn_multimesh_group(flora_root: Node3D, tile_idx: int, spots: Array) -> void:
	var scale_m: float = 1.68 if tile_idx == 16 else (1.35 if tile_idx == 15 else (1.12 if tile_idx in [12, 14, 17] else 0.96))
	var mesh := _build_cross_card_mesh(tile_idx, scale_m, tile_idx == 16)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = TILESET_TEX
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.85
	if tile_idx == 15:
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.84, 0.40, 1.0)
		mat.emission_energy_multiplier = 0.35

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()

	for i in range(spots.size()):
		var item: Dictionary = spots[i] as Dictionary
		var pos: Vector3 = item["pos"] as Vector3
		var jitter: float = fmod(float(item["seed"]) * 0.137, 0.18) - 0.09
		var yaw: float = (float(item["seed"]) * 0.25) if tile_idx == 16 else 0.0
		var xform := Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(jitter * 0.35, 0.0, 0.0))
		mm.set_instance_transform(i, xform)

	var inst := MultiMeshInstance3D.new()
	inst.name = "FloraMM_%d" % tile_idx
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tile_idx in [14, 15, 16, 17, 19] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flora_root.add_child(inst)


static func _build_cross_card_mesh(tile_idx: int, size_m: float, crossed: bool) -> ArrayMesh:
	var u0: float = float(tile_idx % ATLAS_COLS) / float(ATLAS_COLS) + 0.002
	var v0: float = float(tile_idx / ATLAS_COLS) / float(ATLAS_ROWS) + 0.002
	var u1: float = float((tile_idx % ATLAS_COLS) + 1) / float(ATLAS_COLS) - 0.002
	var v1: float = float((tile_idx / ATLAS_COLS) + 1) / float(ATLAS_ROWS) - 0.002

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = size_m * 0.52
	_emit_vertical_card(st, Vector3(-hw, size_m, 0.0), Vector3(hw, size_m, 0.0), Vector3(hw, 0.0, 0.0), Vector3(-hw, 0.0, 0.0), u0, v0, u1, v1)
	if crossed:
		_emit_vertical_card(st, Vector3(0.0, size_m, -hw), Vector3(0.0, size_m, hw), Vector3(0.0, 0.0, hw), Vector3(0.0, 0.0, -hw), u0, v0, u1, v1)
	st.generate_normals()
	return st.commit()


static func _emit_vertical_card(
	st: SurfaceTool,
	tl: Vector3,
	tr: Vector3,
	br: Vector3,
	bl: Vector3,
	u0: float,
	v0: float,
	u1: float,
	v1: float
) -> void:
	for tri in [[tl, tr, br, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1)], [tl, br, bl, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1)]]:
		st.set_uv(tri[3])
		st.add_vertex(tri[0])
		st.set_uv(tri[4])
		st.add_vertex(tri[1])
		st.set_uv(tri[5])
		st.add_vertex(tri[2])


static func _add_atmospheric_mist_planes(flora_root: Node3D) -> void:
	var mist_mat := StandardMaterial3D.new()
	mist_mat.albedo_color = Color(0.90, 0.95, 0.92, 0.14)
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for spec in [
		{"name": "OrchidMistVeil", "pos": Vector3(19.5, 1.95, 3.8), "sz": Vector2(12.5, 4.8)},
		{"name": "MarshMistVeil", "pos": Vector3(20.0, -0.45, 22.0), "sz": Vector2(13.5, 4.2)},
	]:
		var pm := PlaneMesh.new()
		pm.size = spec["sz"] as Vector2
		var inst := MeshInstance3D.new()
		inst.name = str(spec["name"])
		inst.mesh = pm
		inst.material_override = mist_mat
		inst.position = spec["pos"] as Vector3
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flora_root.add_child(inst)
