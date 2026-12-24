class_name World3DArchitectureBuilder
extends RefCounted

## Builds collision-free, procedurally textured 2.5D architectural landmarks for VALLEY_HUB:
## Victorian Conservatory glasshouse (portal open at tile 19,10), Sekar's tiled bakery &
## striped awning (portal open at tile 24,10), arched river bridge, Bram's bench, and Raka's camp.

const ElevationMap = preload("res://scripts/diorama/World3DElevationMap.gd")
const TexFactory = preload("res://scripts/diorama/World3DTextureFactory.gd")
const WATER_SHADER: Shader = preload("res://shaders/water_plane_3d.gdshader")


## Instantiates textured landmarks, emissive windows, chimney smoke, and stream shader surface.
static func build_landmarks_and_water(arch_root: Node3D, map_data: Dictionary) -> Dictionary:
	if not is_instance_valid(arch_root):
		return {}
	for child in arch_root.get_children():
		child.queue_free()

	var ground: Array = map_data.get("groundLayer", [])
	var emissive_mats: Array = []

	var glass_mat := TexFactory.make_textured_mat(TexFactory.get_conservatory_glass_tex(), 0.14, BaseMaterial3D.TRANSPARENCY_ALPHA)
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(1.0, 0.90, 0.56, 1.0)
	glass_mat.emission_energy_multiplier = 0.14

	var window_glow_mat := StandardMaterial3D.new()
	window_glow_mat.albedo_color = Color(1.0, 0.88, 0.58, 1.0)
	window_glow_mat.roughness = 0.18
	window_glow_mat.emission_enabled = true
	window_glow_mat.emission = Color(1.0, 0.80, 0.36, 1.0)
	window_glow_mat.emission_energy_multiplier = 0.25

	emissive_mats.append({"mat": glass_mat, "dayEnergy": 0.14, "duskEnergy": 0.78, "nightEnergy": 1.20})
	emissive_mats.append({"mat": window_glow_mat, "dayEnergy": 0.25, "duskEnergy": 1.35, "nightEnergy": 1.95})

	_build_conservatory(arch_root, ground, glass_mat)
	_build_bakery_shop(arch_root, ground, window_glow_mat)
	_build_river_water_and_bridge(arch_root, ground)
	_build_biome_props(arch_root, ground)

	return {"emissive_mats": emissive_mats}


## Updates conservatory glass & bakery window glow intensity cleanly for circadian phases.
static func apply_lighting_phase(arch_refs: Dictionary, phase: String) -> void:
	for entry_raw in arch_refs.get("emissive_mats", []):
		var entry: Dictionary = entry_raw as Dictionary
		var mat: StandardMaterial3D = entry["mat"] as StandardMaterial3D
		if mat == null:
			continue
		mat.emission_energy_multiplier = float(entry["nightEnergy"]) if phase == "NIGHT" else (float(entry["duskEnergy"]) if phase == "DUSK" else float(entry["dayEnergy"]))


static func _build_conservatory(arch_root: Node3D, ground: Array, glass_mat: StandardMaterial3D) -> void:
	var base_y: float = ElevationMap.sample_surface_height(19.5, 8.5, ground)
	var wood_mat := TexFactory.make_textured_mat(TexFactory.get_timber_plank_tex(), 0.78)
	var stone_mat := TexFactory.make_textured_mat(TexFactory.get_stone_masonry_tex(), 0.90)
	var fern_mat := _solid_mat(Color(0.24, 0.56, 0.28, 1.0), 0.84)

	# Centered strictly inside solid grid (x=17..22, z=7..9.9) leaving portal (19,10) 100% clear!
	var root := Node3D.new()
	root.name = "ConservatoryGlasshouse3D"
	root.position = Vector3(19.5, base_y, 8.45)
	arch_root.add_child(root)

	_add_box(root, Vector3(4.8, 0.44, 2.85), Vector3(0.0, 0.22, 0.0), stone_mat)
	_add_box(root, Vector3(4.45, 1.75, 2.55), Vector3(0.0, 1.30, 0.0), glass_mat, false)
	for side in [-1.0, 1.0]:
		var roof := _add_box(root, Vector3(4.85, 0.12, 1.75), Vector3(0.0, 2.58, side * 0.68), glass_mat, true)
		roof.rotation_degrees.x = side * 32.0
	_add_box(root, Vector3(4.95, 0.18, 0.22), Vector3(0.0, 3.02, 0.0), wood_mat)

	# Structural corner timber posts & open-floor portico canopy hovering high above doorway (z=10.4)
	for cx in [-2.22, -0.78, 0.78, 2.22]:
		for cz in [-1.28, 1.28]:
			_add_box(root, Vector3(0.16, 1.85, 0.16), Vector3(cx, 1.34, cz), wood_mat)
	# Flanking facade alcoves on tiles (17..18, 10) & (20..21, 10), keeping x=19..20 doormat open!
	for side_x in [-1.52, 1.52]:
		_add_box(root, Vector3(1.55, 0.44, 0.55), Vector3(side_x, 0.22, 1.72), stone_mat)
		_add_box(root, Vector3(1.45, 1.45, 0.48), Vector3(side_x, 1.15, 1.70), glass_mat, false)
	_add_box(root, Vector3(1.60, 0.22, 0.90), Vector3(0.0, 2.15, 1.78), wood_mat)

	# Interior lush conservatory flora visible behind translucent stained glass
	var foliage := SphereMesh.new()
	foliage.radius = 0.48
	foliage.height = 0.88
	for fx in [-1.35, 0.0, 1.35]:
		var bush := MeshInstance3D.new()
		bush.mesh = foliage
		bush.material_override = fern_mat
		bush.position = Vector3(fx, 0.92, -0.15)
		root.add_child(bush)


static func _build_bakery_shop(arch_root: Node3D, ground: Array, window_glow_mat: StandardMaterial3D) -> void:
	var base_y: float = ElevationMap.sample_surface_height(24.5, 8.8, ground)
	var wall_mat := TexFactory.make_textured_mat(TexFactory.get_stucco_wall_tex(), 0.86)
	var roof_mat := TexFactory.make_textured_mat(TexFactory.get_terracotta_roof_tex(), 0.78)
	var awning_mat := TexFactory.make_textured_mat(TexFactory.get_striped_awning_tex(), 0.82, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
	var wood_mat := TexFactory.make_textured_mat(TexFactory.get_timber_plank_tex(), 0.82)
	var stone_mat := TexFactory.make_textured_mat(TexFactory.get_stone_masonry_tex(), 0.90)
	var blossom_mat := _solid_mat(Color(0.96, 0.50, 0.30, 1.0), 0.65)

	# Main massing sits at z=8.75 (7.45..10.05) keeping tile (24,10) doorway open!
	var root := Node3D.new()
	root.name = "BakeryCottage3D"
	root.position = Vector3(24.5, base_y, 8.75)
	arch_root.add_child(root)

	_add_box(root, Vector3(4.6, 2.05, 2.45), Vector3(0.0, 1.02, 0.0), wall_mat)
	for side in [-1.0, 1.0]:
		var roof := _add_box(root, Vector3(5.05, 0.18, 1.75), Vector3(0.0, 2.38, side * 0.65), roof_mat)
		roof.rotation_degrees.x = side * 28.0
	# Striped Citampi cafe awning overhanging courtyard cleanly overhead (y=1.74m)
	var awning := _add_box(root, Vector3(4.35, 0.08, 1.05), Vector3(0.0, 1.74, 1.62), awning_mat)
	awning.rotation_degrees.x = 22.0

	# Glowing storefront display windows + flowerboxes on flanking bays
	for wx in [-1.35, 1.35]:
		_add_box(root, Vector3(1.00, 0.78, 0.12), Vector3(wx, 1.04, 1.24), window_glow_mat, false)
		_add_box(root, Vector3(1.12, 0.24, 0.28), Vector3(wx, 0.54, 1.30), wood_mat)
		_add_box(root, Vector3(0.98, 0.18, 0.22), Vector3(wx, 0.72, 1.30), blossom_mat, false)
	# Oak entrance door frame & cozy signboard
	_add_box(root, Vector3(0.92, 1.35, 0.14), Vector3(0.0, 0.68, 1.24), wood_mat)
	_add_box(root, Vector3(1.30, 0.34, 0.12), Vector3(0.0, 1.98, 1.32), wood_mat)

	# Cozy stone chimney with soft rising woodfire bakery smoke
	_add_box(root, Vector3(0.55, 1.10, 0.55), Vector3(1.45, 2.75, -0.45), stone_mat)
	var smoke := CPUParticles3D.new()
	smoke.name = "BakeryChimneySmoke"
	smoke.position = Vector3(1.45, 3.38, -0.45)
	smoke.amount = 8
	smoke.lifetime = 2.8
	smoke.gravity = Vector3(0.18, 0.42, 0.0)
	smoke.initial_velocity_min = 0.22
	smoke.initial_velocity_max = 0.45
	var puff := SphereMesh.new()
	puff.radius = 0.13
	puff.height = 0.22
	var puff_mat := StandardMaterial3D.new()
	puff_mat.albedo_color = Color(0.96, 0.94, 0.90, 0.45)
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = puff_mat
	smoke.mesh = puff
	root.add_child(smoke)


static func _build_river_water_and_bridge(arch_root: Node3D, ground: Array) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(14.0, 1.35)
	plane.subdivide_width = 24
	plane.subdivide_depth = 4
	var water_mat := ShaderMaterial.new()
	water_mat.shader = WATER_SHADER

	var water := MeshInstance3D.new()
	water.name = "ValleyStreamWater3D"
	water.mesh = plane
	water.material_override = water_mat
	water.position = Vector3(20.0, -0.94, 20.5)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arch_root.add_child(water)

	var rail_mat := TexFactory.make_textured_mat(TexFactory.get_timber_plank_tex(), 0.84)
	var br_y: float = ElevationMap.sample_surface_height(19.5, 20.5, ground)
	for rx in [18.08, 20.92]:
		_add_box(arch_root, Vector3(0.14, 0.56, 1.25), Vector3(rx, br_y + 0.28, 20.5), rail_mat)


static func _build_biome_props(arch_root: Node3D, ground: Array) -> void:
	var wood_mat := TexFactory.make_textured_mat(TexFactory.get_timber_plank_tex(), 0.84)
	var canvas_mat := _solid_mat(Color(0.68, 0.72, 0.54, 1.0), 0.90)
	var lily_mat := _solid_mat(Color(0.28, 0.62, 0.34, 1.0), 0.78)
	var jar_mat := _solid_mat(Color(0.56, 0.92, 0.68, 0.82), 0.16)

	# Pak Bram workbench in Mossy Hollow + glowing moss jar prop
	var bram_y: float = ElevationMap.sample_surface_height(8.5, 11.2, ground)
	_add_box(arch_root, Vector3(1.5, 0.68, 0.78), Vector3(8.5, bram_y + 0.34, 11.2), wood_mat)
	_add_box(arch_root, Vector3(0.28, 0.34, 0.28), Vector3(8.2, bram_y + 0.85, 11.2), jar_mat, false)

	# Raka canopy tent & camera tripod
	var raka_y: float = ElevationMap.sample_surface_height(33.5, 3.2, ground)
	var tent := _add_box(arch_root, Vector3(1.75, 1.25, 1.55), Vector3(33.5, raka_y + 0.62, 3.2), canvas_mat)
	tent.rotation_degrees.y = -18.0

	var disc := CylinderMesh.new()
	disc.top_radius = 0.26
	disc.bottom_radius = 0.24
	disc.height = 0.04
	for lx in [14.4, 16.2, 22.8, 24.9]:
		var pad := MeshInstance3D.new()
		pad.mesh = disc
		pad.material_override = lily_mat
		pad.position = Vector3(lx, -0.92, 20.55)
		arch_root.add_child(pad)


static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = sz
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.position = pos
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst


static func _solid_mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m
