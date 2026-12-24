class_name World3DTerrainBuilder
extends RefCounted

## Procedural 3D diorama ArrayMesh terrain, terraced cliff skirts, wooden pilings,
## and trimesh/collision generator for VALLEY_HUB (40x26 tiles mapped 1 tile = 1.0 m).

const ElevationMap = preload("res://scripts/diorama/World3DElevationMap.gd")
const TexFactory = preload("res://scripts/diorama/World3DTextureFactory.gd")
const WATER_SHADER: Shader = preload("res://shaders/water_plane_3d.gdshader")
const TILESET_TEX: Texture2D = preload("res://assets/pixel/overworld_tileset.png")

const ATLAS_COLS: int = 8
const ATLAS_ROWS: int = 3
const CLIFF_TILE_IDX: int = 18
const UV_INSET: float = 0.002
const WALL_DROP_M: float = 2.6


## Builds textured multi-tier terrain mesh, cliff skirts, wooden deck pilings, and physics colliders.
static func build_diorama_terrain(terrain_root: Node3D, map_data: Dictionary) -> Dictionary:
	if not is_instance_valid(terrain_root):
		return {}
	for child in terrain_root.get_children():
		child.queue_free()

	var map_w: int = int(map_data.get("widthTiles", 40))
	var map_h: int = int(map_data.get("heightTiles", 26))
	var ground: Array = map_data.get("groundLayer", [])
	var coll: Array = map_data.get("collisionGrid", [])

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Build per-tile top quads using continuous 4-corner elevations for smooth HD-2D ramps
	for tz in range(mini(map_h, ground.size())):
		var row: Array = ground[tz] as Array
		for tx in range(mini(map_w, row.size())):
			var g_idx: int = clampi(int(row[tx]), 0, ATLAS_COLS * ATLAS_ROWS - 1)
			var h00: float = ElevationMap.get_vertex_height(tx, tz, ground)
			var h10: float = ElevationMap.get_vertex_height(tx + 1, tz, ground)
			var h01: float = ElevationMap.get_vertex_height(tx, tz + 1, ground)
			var h11: float = ElevationMap.get_vertex_height(tx + 1, tz + 1, ground)
			var tint: Color = _get_biome_vertex_tint(tx, tz, g_idx)
			_emit_tile_quad(st, tx, tz, h00, h10, h01, h11, g_idx, tint)

			# Emit vertical earth/limestone cliff apron around water troughs, bridge sides & outer rim
			var base_h: float = ElevationMap.get_tile_base_elevation(tx, tz, ground)
			if g_idx == ElevationMap.GROUND_WATER_TILE:
				_emit_cliff_wall(st, float(tx), float(tz), float(tx + 1), float(tz), ElevationMap.ELEV_MARSH_M, ElevationMap.ELEV_WATER_BED_M)
				_emit_cliff_wall(st, float(tx + 1), float(tz + 1), float(tx), float(tz + 1), ElevationMap.ELEV_MARSH_M, ElevationMap.ELEV_WATER_BED_M)
				if tx == 17 or tx == 21:
					var wall_x: float = float(tx + 1) if tx == 17 else float(tx)
					_emit_cliff_wall(st, wall_x, float(tz), wall_x, float(tz + 1), ElevationMap.ELEV_BRIDGE_M, ElevationMap.ELEV_WATER_BED_M)
			elif tx == 0 or tx == map_w - 1 or tz == 0 or tz == map_h - 1:
				var rim_bot: float = base_h - WALL_DROP_M
				if tz == map_h - 1:
					_emit_cliff_wall(st, float(tx), float(tz + 1), float(tx + 1), float(tz + 1), minf(h01, h11), rim_bot)
				if tx == 0:
					_emit_cliff_wall(st, float(tx), float(tz), float(tx), float(tz + 1), minf(h00, h01), rim_bot)
				if tx == map_w - 1:
					_emit_cliff_wall(st, float(tx + 1), float(tz + 1), float(tx + 1), float(tz), minf(h10, h11), rim_bot)

	st.generate_normals()
	var terrain_mesh := st.commit()

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "ValleyTerrainMesh"
	mesh_inst.mesh = terrain_mesh
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = TILESET_TEX
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.88
	mat.metallic = 0.0
	mesh_inst.material_override = mat
	terrain_root.add_child(mesh_inst)

	# Walkable trimesh floor collider so CharacterBody3D smoothly climbs slopes & bridges
	var floor_body := StaticBody3D.new()
	floor_body.name = "TerrainFloorBody"
	var floor_col := CollisionShape3D.new()
	floor_col.shape = terrain_mesh.create_trimesh_shape()
	floor_body.add_child(floor_col)
	terrain_root.add_child(floor_body)

	# Blocking boundary colliders mirroring 2D VALLEY_HUB collisionGrid
	var block_body := StaticBody3D.new()
	block_body.name = "BlockingGrid3D"
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(0.96, 6.0, 0.96)
	for cz in range(mini(map_h, coll.size())):
		var c_row: Array = coll[cz] as Array
		for cx in range(mini(map_w, c_row.size())):
			if int(c_row[cx]) == 1:
				var col_node := CollisionShape3D.new()
				col_node.shape = box_shape
				col_node.position = Vector3(float(cx) + 0.5, 1.5, float(cz) + 0.5)
				block_body.add_child(col_node)
	terrain_root.add_child(block_body)

	_add_canopy_timber_pilings(terrain_root, ground)
	_add_stairs_and_canopy_rails(terrain_root, ground)
	_add_ridge_waterfall_and_rim(terrain_root, ground)
	return {"mesh_instance": mesh_inst, "map_w": map_w, "map_h": map_h}


static func _emit_tile_quad(
	st: SurfaceTool,
	tx: int,
	tz: int,
	h00: float,
	h10: float,
	h01: float,
	h11: float,
	tile_idx: int,
	tint: Color
) -> void:
	var u0: float = float(tile_idx % ATLAS_COLS) / float(ATLAS_COLS) + UV_INSET
	var v0: float = float(tile_idx / ATLAS_COLS) / float(ATLAS_ROWS) + UV_INSET
	var u1: float = float((tile_idx % ATLAS_COLS) + 1) / float(ATLAS_COLS) - UV_INSET
	var v1: float = float((tile_idx / ATLAS_COLS) + 1) / float(ATLAS_ROWS) - UV_INSET

	var p00 := Vector3(float(tx), h00, float(tz))
	var p10 := Vector3(float(tx + 1), h10, float(tz))
	var p01 := Vector3(float(tx), h01, float(tz + 1))
	var p11 := Vector3(float(tx + 1), h11, float(tz + 1))

	_push_tri(st, p00, p10, p11, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), tint)
	_push_tri(st, p00, p11, p01, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), tint)


static func _emit_cliff_wall(
	st: SurfaceTool,
	x0: float,
	z0: float,
	x1: float,
	z1: float,
	y_top: float,
	y_bot: float
) -> void:
	var u0: float = float(CLIFF_TILE_IDX % ATLAS_COLS) / float(ATLAS_COLS) + UV_INSET
	var v0: float = float(CLIFF_TILE_IDX / ATLAS_COLS) / float(ATLAS_ROWS) + UV_INSET
	var u1: float = float((CLIFF_TILE_IDX % ATLAS_COLS) + 1) / float(ATLAS_COLS) - UV_INSET
	var v1: float = float((CLIFF_TILE_IDX / ATLAS_COLS) + 1) / float(ATLAS_ROWS) - UV_INSET
	var top_col := Color(0.86, 0.84, 0.80, 1.0)
	var bot_col := Color(0.56, 0.54, 0.50, 1.0)

	var a := Vector3(x0, y_top, z0)
	var b := Vector3(x1, y_top, z1)
	var c := Vector3(x1, y_bot, z1)
	var d := Vector3(x0, y_bot, z0)

	_push_tri_shaded(st, a, b, c, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), top_col, top_col, bot_col)
	_push_tri_shaded(st, a, c, d, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), top_col, bot_col, bot_col)


static func _push_tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	uva: Vector2,
	uvb: Vector2,
	uvc: Vector2,
	col: Color
) -> void:
	_push_tri_shaded(st, a, b, c, uva, uvb, uvc, col, col, col)


static func _push_tri_shaded(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	uva: Vector2,
	uvb: Vector2,
	uvc: Vector2,
	ca: Color,
	cb: Color,
	cc: Color
) -> void:
	st.set_color(ca)
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_color(cb)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_color(cc)
	st.set_uv(uvc)
	st.add_vertex(c)


static func _get_biome_vertex_tint(tx: int, tz: int, g_idx: int) -> Color:
	if g_idx == ElevationMap.GROUND_WATER_TILE:
		return Color(0.84, 0.94, 0.98, 1.0)
	if g_idx == ElevationMap.GROUND_MOSS_TILE:
		return Color(0.88, 0.93, 0.88, 1.0)
	if tx >= 27 and tz <= 6:
		return Color(1.04, 0.98, 0.88, 1.0)
	return Color(1.0, 1.0, 1.0, 1.0)


static func _add_canopy_timber_pilings(terrain_root: Node3D, ground: Array) -> void:
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.42, 0.28, 0.16, 1.0)
	wood_mat.roughness = 0.85

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.14
	post_mesh.bottom_radius = 0.18
	post_mesh.height = 2.1

	for px in [28.5, 32.5, 36.5]:
		for pz in [2.0, 6.2]:
			var post := MeshInstance3D.new()
			post.mesh = post_mesh
			post.material_override = wood_mat
			var top_y: float = ElevationMap.sample_surface_height(px, pz, ground)
			post.position = Vector3(px, top_y - 1.05, pz)
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			terrain_root.add_child(post)


static func _add_stairs_and_canopy_rails(terrain_root: Node3D, ground: Array) -> void:
	var stone_mat := TexFactory.make_textured_mat(TexFactory.get_stone_masonry_tex(), 0.90)
	var wood_mat := TexFactory.make_textured_mat(TexFactory.get_timber_plank_tex(), 0.84)

	# North Orchid Ridge stone staircase steps (x=18..20, z=6.1..7.1)
	var stair_root := Node3D.new()
	stair_root.name = "RidgeStaircase3D"
	terrain_root.add_child(stair_root)
	var step_box := BoxMesh.new()
	step_box.size = Vector3(2.8, 0.14, 0.34)
	for i in range(5):
		var t: float = float(i) / 4.0
		var sz: float = lerpf(7.05, 5.95, t)
		var sy: float = ElevationMap.sample_surface_height(19.5, sz, ground) + 0.03
		var stp := MeshInstance3D.new()
		stp.mesh = step_box
		stp.material_override = stone_mat
		stp.position = Vector3(19.5, sy, sz)
		stair_root.add_child(stp)

	# Amber Canopy deck safety timber railings (south border z=6.92 & west edge x=28.08)
	var rail_root := Node3D.new()
	rail_root.name = "CanopyGuardrails3D"
	terrain_root.add_child(rail_root)
	var post_box := BoxMesh.new()
	post_box.size = Vector3(0.12, 0.56, 0.12)
	for rx in range(28, 38, 2):
		var py: float = ElevationMap.sample_surface_height(float(rx) + 0.5, 6.88, ground)
		var post := MeshInstance3D.new()
		post.mesh = post_box
		post.material_override = wood_mat
		post.position = Vector3(float(rx) + 0.5, py + 0.28, 6.88)
		rail_root.add_child(post)
	var beam := BoxMesh.new()
	beam.size = Vector3(9.6, 0.09, 0.10)
	var rail_top := MeshInstance3D.new()
	rail_top.mesh = beam
	rail_top.material_override = wood_mat
	rail_top.position = Vector3(33.0, ElevationMap.ELEV_AMBER_CANOPY_M + 0.50, 6.88)
	rail_root.add_child(rail_top)


static func _add_ridge_waterfall_and_rim(terrain_root: Node3D, _ground: Array) -> void:
	# Cascading Orchid Mist spring waterfall on north-west cliff lip
	var wf_mesh := PlaneMesh.new()
	wf_mesh.size = Vector2(1.4, 1.55)
	var wf_mat := ShaderMaterial.new()
	wf_mat.shader = WATER_SHADER
	var wf := MeshInstance3D.new()
	wf.name = "OrchidSpringWaterfall"
	wf.mesh = wf_mesh
	wf.material_override = wf_mat
	wf.position = Vector3(13.8, 0.72, 6.55)
	wf.rotation_degrees = Vector3(68.0, 0.0, 0.0)
	wf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	terrain_root.add_child(wf)

	# Soft Distant Valley Rim skirt so horizon edges never drop straight into sky void
	var rim_mesh := PlaneMesh.new()
	rim_mesh.size = Vector2(72.0, 56.0)
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.28, 0.39, 0.26, 1.0)
	rim_mat.roughness = 0.96
	var rim := MeshInstance3D.new()
	rim.name = "DistantValleyRim"
	rim.mesh = rim_mesh
	rim.material_override = rim_mat
	rim.position = Vector3(20.0, -2.55, 13.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	terrain_root.add_child(rim)
