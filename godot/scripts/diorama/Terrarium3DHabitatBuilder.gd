class_name Terrarium3DHabitatBuilder
extends RefCounted

## Builds the organically sculpted 2.5D Botanical Glass-Box Conservatory for TerrariumMain3D:
## Merbau-framed aquarium, textured moss mounds, smooth pebble rimmed water pool,
## branched moss-draped driftwood, multi-segment arching 3D orchid clusters, and sunlit shafts.

const TexFactory = preload("res://scripts/diorama/World3DTextureFactory.gd")
const WATER_SHADER: Shader = preload("res://shaders/water_plane_3d.gdshader")
const BG_TEX_PATH := "res://assets/sprites/backgrounds/terrarium_conservatory_bg.webp"


## Constructs the 3D aquarium enclosure inside box_root and populates organic 3D flora.
static func build_glass_box(box_root: Node3D, habitat_data: Dictionary, manifest_data: Dictionary) -> void:
	if not is_instance_valid(box_root):
		return
	for child in box_root.get_children():
		child.queue_free()

	_setup_conservatory_lighting(box_root)
	_build_backdrop_and_enclosure(box_root)
	_build_moss_mounds_and_water(box_root)
	_build_branched_driftwood_and_orchids(box_root)
	_spawn_host_plants_3d(box_root, habitat_data, manifest_data)


static func _setup_conservatory_lighting(box_root: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "ConservatorySun3D"
	sun.light_color = Color(1.0, 0.96, 0.86, 1.0)
	sun.light_energy = 1.40
	sun.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	sun.shadow_enabled = true
	box_root.add_child(sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.68, 0.84, 0.78, 1.0)
	sky_mat.sky_horizon_color = Color(0.92, 0.95, 0.88, 1.0)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.84, 0.88, 0.80, 1.0)
	env.ambient_light_energy = 0.78
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.48
	env.glow_bloom = 0.14

	var we := WorldEnvironment.new()
	we.environment = env
	box_root.add_child(we)


static func _build_backdrop_and_enclosure(box_root: Node3D) -> void:
	if ResourceLoader.exists(BG_TEX_PATH):
		var back_mesh := QuadMesh.new()
		back_mesh.size = Vector2(11.0, 6.4)
		var back_mat := StandardMaterial3D.new()
		back_mat.albedo_texture = load(BG_TEX_PATH) as Texture2D
		back_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var back := MeshInstance3D.new()
		back.name = "ConservatoryBackdrop3D"
		back.mesh = back_mesh
		back.material_override = back_mat
		back.position = Vector3(0.0, 1.4, -2.55)
		box_root.add_child(back)

	var wood_mat := TexFactory.make_textured_mat(TexFactory.get_timber_plank_tex(), 0.72)
	var brass_mat := _mat(Color(0.86, 0.68, 0.24, 1.0), 0.25)
	for post_x in [-4.55, 4.55]:
		_box(box_root, Vector3(0.20, 4.4, 3.65), Vector3(post_x, 0.9, -0.35), wood_mat)
		_box(box_root, Vector3(0.24, 0.14, 0.24), Vector3(post_x, -1.06, 1.42), brass_mat)
	_box(box_root, Vector3(9.35, 0.36, 3.90), Vector3(0.0, -1.25, -0.35), wood_mat)

	var glass_mat := TexFactory.make_textured_mat(TexFactory.get_conservatory_glass_tex(), 0.08, BaseMaterial3D.TRANSPARENCY_ALPHA)
	glass_mat.albedo_color = Color(0.90, 0.98, 0.96, 0.10)
	var glass_q := QuadMesh.new()
	glass_q.size = Vector2(8.9, 4.1)
	var front_glass := MeshInstance3D.new()
	front_glass.name = "FrontAquariumGlass"
	front_glass.mesh = glass_q
	front_glass.material_override = glass_mat
	front_glass.position = Vector3(0.0, 0.95, 1.42)
	front_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box_root.add_child(front_glass)


static func _build_moss_mounds_and_water(box_root: Node3D) -> void:
	var moss_mat := _mat(Color(0.32, 0.52, 0.28, 1.0), 0.92)
	var light_moss_mat := _mat(Color(0.46, 0.66, 0.34, 1.0), 0.88)
	var pebble_mat := TexFactory.make_textured_mat(TexFactory.get_stone_masonry_tex(), 0.85)

	# Soil substrate + sculpted organic undulating moss mounds (no flat rectangular boxes)
	_box(box_root, Vector3(8.8, 0.45, 3.2), Vector3(0.0, -0.92, -0.35), _mat(Color(0.28, 0.22, 0.16, 1.0), 0.95))
	var mound_mesh := SphereMesh.new()
	mound_mesh.radius = 1.65
	mound_mesh.height = 0.72
	for spec in [
		{"pos": Vector3(-2.6, -0.68, -0.45), "sc": Vector3(1.15, 0.9, 0.95), "m": moss_mat},
		{"pos": Vector3(-0.3, -0.74, -0.25), "sc": Vector3(1.35, 0.72, 1.05), "m": light_moss_mat},
		{"pos": Vector3(2.8, -0.72, -0.75), "sc": Vector3(1.05, 0.80, 0.85), "m": moss_mat},
	]:
		var m := MeshInstance3D.new()
		m.mesh = mound_mesh
		m.material_override = spec["m"] as Material
		m.position = spec["pos"] as Vector3
		m.scale = spec["sc"] as Vector3
		box_root.add_child(m)

	# Reflection water basin ringed with smooth river pebbles
	var pool := PlaneMesh.new()
	pool.size = Vector2(2.6, 1.2)
	var w_mat := ShaderMaterial.new()
	w_mat.shader = WATER_SHADER
	var pool_inst := MeshInstance3D.new()
	pool_inst.name = "TerrariumPoolWater"
	pool_inst.mesh = pool
	pool_inst.material_override = w_mat
	pool_inst.position = Vector3(2.1, -0.64, 0.05)
	box_root.add_child(pool_inst)

	var peb := SphereMesh.new()
	peb.radius = 0.18
	peb.height = 0.16
	for idx in range(10):
		var ang: float = float(idx) / 10.0 * TAU
		var p_inst := MeshInstance3D.new()
		p_inst.mesh = peb
		p_inst.material_override = pebble_mat
		p_inst.position = Vector3(2.1 + cos(ang) * 1.25, -0.62, 0.05 + sin(ang) * 0.58)
		p_inst.scale = Vector3(1.1 + fmod(float(idx) * 0.23, 0.5), 0.7, 0.95)
		box_root.add_child(p_inst)


static func _build_branched_driftwood_and_orchids(box_root: Node3D) -> void:
	var bark_mat := TexFactory.make_textured_mat(TexFactory.get_timber_plank_tex(), 0.86)
	var moss_cap_mat := _mat(Color(0.38, 0.64, 0.30, 1.0), 0.90)

	# Multi-segment sculpted driftwood branch with side fork & velvet moss cushion
	var dw_root := Node3D.new()
	dw_root.name = "SculptedDriftwood3D"
	box_root.add_child(dw_root)
	for seg in [
		{"r0": 0.24, "r1": 0.17, "h": 2.3, "pos": Vector3(-1.35, -0.40, -0.20), "rot": Vector3(8, -14, 72)},
		{"r0": 0.17, "r1": 0.11, "h": 2.1, "pos": Vector3(0.42, -0.10, -0.28), "rot": Vector3(-6, -10, 86)},
		{"r0": 0.12, "r1": 0.05, "h": 1.35, "pos": Vector3(-0.35, 0.22, -0.42), "rot": Vector3(12, 22, 42)},
	]:
		var cm := CylinderMesh.new()
		cm.bottom_radius = float(seg["r0"])
		cm.top_radius = float(seg["r1"])
		cm.height = float(seg["h"])
		var ci := MeshInstance3D.new()
		ci.mesh = cm
		ci.material_override = bark_mat
		ci.position = seg["pos"] as Vector3
		ci.rotation_degrees = seg["rot"] as Vector3
		ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		dw_root.add_child(ci)
	var m_cap := SphereMesh.new()
	m_cap.radius = 0.22
	m_cap.height = 0.18
	for mx in [-1.1, -0.15, 0.55]:
		var mc := MeshInstance3D.new()
		mc.mesh = m_cap
		mc.material_override = moss_cap_mat
		mc.position = Vector3(mx, -0.15 + mx * 0.12, -0.24)
		mc.scale = Vector3(1.6, 0.75, 0.9)
		dw_root.add_child(mc)

	# Multi-joint arching Orchid branch crowned with blooming 3D orchid clusters!
	var orchid_root := Node3D.new()
	orchid_root.name = "OrchidCluster3D"
	box_root.add_child(orchid_root)
	var stem_mat := _mat(Color(0.28, 0.48, 0.22, 1.0), 0.76)
	var stem_pts := [Vector3(0.4, 0.05, -0.15), Vector3(1.15, 0.65, -0.12), Vector3(1.95, 1.15, -0.18), Vector3(2.65, 1.38, -0.10)]
	for i in range(stem_pts.size() - 1):
		var a: Vector3 = stem_pts[i]
		var b: Vector3 = stem_pts[i + 1]
		var sm := CylinderMesh.new()
		sm.bottom_radius = 0.075 - float(i) * 0.014
		sm.top_radius = 0.060 - float(i) * 0.014
		sm.height = a.distance_to(b)
		var si := MeshInstance3D.new()
		si.mesh = sm
		si.material_override = stem_mat
		si.position = (a + b) * 0.5
		si.look_at_from_position((a + b) * 0.5, b, Vector3.UP)
		si.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		orchid_root.add_child(si)

	for bloom_pos in [Vector3(1.85, 1.12, -0.02), Vector3(2.30, 1.32, 0.02), Vector3(2.65, 1.36, -0.08)]:
		_spawn_3d_orchid_bloom(orchid_root, bloom_pos)

	# Warm conservatory diagonal sun shafts
	var shaft_mat := StandardMaterial3D.new()
	shaft_mat.albedo_color = Color(1.0, 0.96, 0.78, 0.08)
	shaft_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shaft_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shaft_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for sx in [-1.8, 1.4]:
		var sm2 := QuadMesh.new()
		sm2.size = Vector2(1.4, 5.2)
		var sh := MeshInstance3D.new()
		sh.mesh = sm2
		sh.material_override = shaft_mat
		sh.position = Vector3(sx, 1.35, -0.65)
		sh.rotation_degrees = Vector3(0.0, 0.0, -22.0)
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		box_root.add_child(sh)


static func _spawn_3d_orchid_bloom(parent: Node3D, center_pos: Vector3) -> void:
	var petal_mat := _mat(Color(0.99, 0.84, 0.90, 1.0), 0.45)
	var lip_mat := _mat(Color(1.0, 0.79, 0.24, 1.0), 0.35)
	var petal_m := SphereMesh.new()
	petal_m.radius = 0.14
	petal_m.height = 0.20
	for p_off in [Vector3(-0.14, 0.06, 0.0), Vector3(0.14, 0.06, 0.0), Vector3(0.0, 0.16, -0.02), Vector3(-0.10, -0.10, 0.02), Vector3(0.10, -0.10, 0.02)]:
		var p := MeshInstance3D.new()
		p.mesh = petal_m
		p.material_override = petal_mat
		p.position = center_pos + p_off
		p.scale = Vector3(1.0, 1.2, 0.35)
		parent.add_child(p)
	var lip_m := SphereMesh.new()
	lip_m.radius = 0.075
	lip_m.height = 0.11
	var lip := MeshInstance3D.new()
	lip.mesh = lip_m
	lip.material_override = lip_mat
	lip.position = center_pos + Vector3(0.0, -0.02, 0.04)
	parent.add_child(lip)


static func _spawn_host_plants_3d(box_root: Node3D, habitat_data: Dictionary, manifest_data: Dictionary) -> void:
	var species_map: Dictionary = manifest_data.get("speciesSprites", {})
	var idx: int = 0
	for prop_raw in habitat_data.get("hardscapeProps", []):
		var prop: Dictionary = prop_raw as Dictionary
		if not prop.has("speciesRef"):
			continue
		var host_rel: String = str(species_map.get(str(prop["speciesRef"]), {}).get("hostPlant", ""))
		if host_rel.is_empty() or not ResourceLoader.exists("res://" + host_rel):
			continue
		var sp := Sprite3D.new()
		sp.texture = load("res://" + host_rel) as Texture2D
		sp.pixel_size = 0.0026 * (float(prop.get("scale", 0.25)) / 0.25)
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.shaded = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var nx: float = (float(prop.get("x", 0.5)) - 0.5) * 7.6
		var ny: float = (0.65 - float(prop.get("y", 0.5))) * 3.8
		var nz: float = -1.15 + fmod(float(idx) * 0.45, 1.65)
		sp.position = Vector3(nx, clampf(ny, -0.35, 1.55), nz)
		box_root.add_child(sp)
		idx += 1


static func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = sz
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.position = pos
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(inst)
	return inst


static func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m
