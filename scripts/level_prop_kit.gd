extends RefCounted

const WIND_GRASS_SHADER = preload("res://shaders/wind_grass.gdshader")
const WATER_SHADER = preload("res://shaders/realistic_water.gdshader")

static var _mat_cache: Dictionary = {}
static var _tex_mat_cache: Dictionary = {}
static var _wind_grass_mat: ShaderMaterial = null
static var _water_mat: ShaderMaterial = null


static func get_mat(color: Color, roughness: float = 0.78, metallic: float = 0.0, emission_strength: float = 0.0, transparent: bool = false) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f_%.2f_%s" % [color.to_html(true), roughness, metallic, emission_strength, str(transparent)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_strength > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission_strength
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = mat
	return mat


static func _build_noise_material(
	cache_key: String,
	col_dark: Color,
	col_mid: Color,
	col_light: Color,
	noise_type: FastNoiseLite.NoiseType,
	freq: float,
	uv_scale: Vector3,
	roughness: float,
	bump_strength: float,
	normal_scale: float,
	seed_val: int = 101
) -> StandardMaterial3D:
	if _tex_mat_cache.has(cache_key):
		return _tex_mat_cache[cache_key]

	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = noise_type
	noise.frequency = freq
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.52

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([col_dark, col_mid, col_light])

	var albedo_tex := NoiseTexture2D.new()
	albedo_tex.width = 128
	albedo_tex.height = 128
	albedo_tex.seamless = true
	albedo_tex.noise = noise
	albedo_tex.color_ramp = grad

	var normal_tex := NoiseTexture2D.new()
	normal_tex.width = 128
	normal_tex.height = 128
	normal_tex.seamless = true
	normal_tex.as_normal_map = true
	normal_tex.bump_strength = bump_strength
	normal_tex.noise = noise

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = albedo_tex
	mat.normal_enabled = true
	mat.normal_texture = normal_tex
	mat.normal_scale = normal_scale
	mat.roughness = roughness
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = uv_scale

	_tex_mat_cache[cache_key] = mat
	return mat


static func get_grass_material() -> StandardMaterial3D:
	return _build_noise_material(
		"grass_olive_soft",
		Color(0.32, 0.49, 0.17),
		Color(0.39, 0.56, 0.21),
		Color(0.46, 0.63, 0.25),
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.032,
		Vector3(0.24, 0.24, 0.24),
		0.88,
		1.2,
		0.12,
		17
	)


static func get_asphalt_material() -> StandardMaterial3D:
	return _build_noise_material(
		"asphalt_soft",
		Color(0.23, 0.22, 0.22),
		Color(0.28, 0.27, 0.26),
		Color(0.33, 0.31, 0.30),
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		Vector3(0.5, 0.5, 0.5),
		0.88,
		1.6,
		0.16,
		33
	)


static func get_stone_material(darker: bool = false) -> StandardMaterial3D:
	if darker:
		return _build_noise_material(
			"stone_dark_soft",
			Color(0.50, 0.46, 0.40),
			Color(0.59, 0.54, 0.47),
			Color(0.67, 0.62, 0.54),
			FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
			0.045,
			Vector3(0.42, 0.42, 0.42),
			0.86,
			1.8,
			0.18,
			44
		)
	return _build_noise_material(
		"stone_light_soft",
		Color(0.64, 0.59, 0.52),
		Color(0.73, 0.68, 0.60),
		Color(0.80, 0.75, 0.67),
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.04,
		Vector3(0.4, 0.4, 0.4),
		0.85,
		1.6,
		0.16,
		41
	)


static func get_wall_plaster_material(base_tint: Color = Color(0.86, 0.81, 0.72)) -> StandardMaterial3D:
	var key := "wall_plaster_soft_" + base_tint.to_html(false)
	return _build_noise_material(
		key,
		base_tint.darkened(0.06),
		base_tint,
		base_tint.lightened(0.04),
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.035,
		Vector3(0.35, 0.4, 0.35),
		0.86,
		1.1,
		0.11,
		62
	)


static func get_roof_tile_material(base_col: Color = Color(0.76, 0.35, 0.24)) -> StandardMaterial3D:
	var key := "roof_tile_" + base_col.to_html(false)
	return _build_noise_material(
		key,
		base_col.darkened(0.14),
		base_col,
		base_col.lightened(0.08),
		FastNoiseLite.TYPE_CELLULAR,
		0.07,
		Vector3(0.75, 1.35, 0.75),
		0.76,
		2.2,
		0.22,
		77
	)


static func get_fabric_material(base_col: Color) -> StandardMaterial3D:
	var key := "fabric_" + base_col.to_html(false)
	return _build_noise_material(
		key,
		base_col.darkened(0.08),
		base_col,
		base_col.lightened(0.06),
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.08,
		Vector3(1.2, 1.2, 1.2),
		0.92,
		1.2,
		0.12,
		93
	)


static func get_wood_plank_material(base_wood: Color = Color(0.68, 0.51, 0.34)) -> StandardMaterial3D:
	var key := "wood_plank_soft_" + base_wood.to_html(false)
	return _build_noise_material(
		key,
		base_wood.darkened(0.12),
		base_wood,
		base_wood.lightened(0.07),
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.055,
		Vector3(1.4, 0.35, 0.22),
		0.74,
		1.8,
		0.18,
		88
	)


static func get_bark_material() -> StandardMaterial3D:
	return _build_noise_material(
		"tree_bark_soft",
		Color(0.32, 0.21, 0.12),
		Color(0.42, 0.29, 0.17),
		Color(0.50, 0.35, 0.21),
		FastNoiseLite.TYPE_PERLIN,
		0.06,
		Vector3(1.8, 0.3, 1.8),
		0.88,
		2.8,
		0.28,
		121
	)


static func get_pine_foliage_material(bright: bool = false) -> StandardMaterial3D:
	if bright:
		return _build_noise_material(
			"pine_foliage_bright_soft",
			Color(0.31, 0.52, 0.18),
			Color(0.39, 0.60, 0.22),
			Color(0.48, 0.68, 0.27),
			FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
			0.04,
			Vector3(0.45, 0.45, 0.45),
			0.84,
			1.2,
			0.12,
			155
		)
	return _build_noise_material(
		"pine_foliage_deep_soft",
		Color(0.22, 0.41, 0.15),
		Color(0.29, 0.50, 0.18),
		Color(0.36, 0.58, 0.22),
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.04,
		Vector3(0.45, 0.45, 0.45),
		0.86,
		1.2,
		0.12,
		151
	)


static func get_wind_grass_material() -> ShaderMaterial:
	if _wind_grass_mat == null:
		_wind_grass_mat = ShaderMaterial.new()
		_wind_grass_mat.shader = WIND_GRASS_SHADER
	return _wind_grass_mat


static func get_water_material() -> ShaderMaterial:
	if _water_mat == null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = WATER_SHADER
	return _water_mat


static func apply_tree_textures(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name.begins_with("Trunk") or mi.name.begins_with("Root"):
			mi.material_override = get_bark_material()
		elif mi.name.begins_with("ConeBright") or mi.name.begins_with("CrownBright"):
			mi.material_override = get_pine_foliage_material(true)
		elif mi.name.begins_with("ConeDeep") or mi.name.begins_with("CrownDeep") or mi.name.begins_with("Crown"):
			mi.material_override = get_pine_foliage_material(false)


static func add_box_mat(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, with_collider: bool = true, rot_y_deg: float = 0.0, cast_shadow: bool = true) -> Node3D:
	var holder: Node3D
	if with_collider:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		holder = body
	else:
		holder = Node3D.new()

	var mesh_inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mesh_inst.mesh = mesh
	if not cast_shadow or size.y <= 0.1:
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mesh_inst)

	holder.position = pos
	holder.rotation_degrees.y = rot_y_deg
	parent.add_child(holder)
	return holder


static func add_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, with_collider: bool = true, rot_y_deg: float = 0.0, roughness: float = 0.78, metallic: float = 0.0, cast_shadow: bool = true) -> Node3D:
	return add_box_mat(parent, pos, size, get_mat(color, roughness, metallic), with_collider, rot_y_deg, cast_shadow)


static func add_trimmed_wall(parent: Node3D, pos: Vector3, size: Vector3, wall_tint: Color = Color(0.85, 0.79, 0.69), rot_y_deg: float = 0.0, wood_baseboard: bool = false) -> Node3D:
	# Dinding bertekstur plester halus + trim atas + baseboard kayu (interior) atau plinth batu (eksterior)
	var wall_mat := get_wall_plaster_material(wall_tint)
	var trim_mat := get_stone_material(false)
	var base_mat := get_wood_plank_material(Color(0.42, 0.27, 0.16)) if wood_baseboard else trim_mat
	var root := add_box_mat(parent, pos, size, wall_mat, true, rot_y_deg)
	add_box_mat(root, Vector3(0, size.y * 0.5 + 0.07, 0), Vector3(size.x + 0.14, 0.14, size.z + 0.14), trim_mat, false, 0.0, false)
	add_box_mat(root, Vector3(0, -size.y * 0.5 + 0.12, 0), Vector3(size.x + 0.1, 0.24, size.z + 0.1), base_mat, false, 0.0, false)
	return root


static func add_wall_painting(parent: Node3D, pos: Vector3, rot_y_deg: float = 0.0, art_color: Color = Color(0.32, 0.58, 0.72)) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	var frame_mat := get_wood_plank_material(Color(0.42, 0.26, 0.14))
	add_box_mat(root, Vector3(0, 0, 0), Vector3(1.9, 1.35, 0.08), frame_mat, false, 0.0, false)
	add_box(root, Vector3(0, 0, 0.045), Vector3(1.66, 1.12, 0.03), Color(0.95, 0.92, 0.84), false, 0.0, 0.85, 0.0, false)
	add_box(root, Vector3(0, 0.18, 0.062), Vector3(1.52, 0.52, 0.02), art_color, false, 0.0, 0.8, 0.0, false)
	add_box(root, Vector3(0, -0.26, 0.062), Vector3(1.52, 0.42, 0.02), Color(0.38, 0.58, 0.24), false, 0.0, 0.85, 0.0, false)
	add_sphere(root, Vector3(0.42, 0.28, 0.07), 0.14, 0.28, Color(0.98, 0.84, 0.32), 0.5, 0.1, false)
	return root


static func add_indoor_window(parent: Node3D, pos: Vector3, rot_y_deg: float = 0.0, curtain_col: Color = Color(0.86, 0.78, 0.66)) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	var frame := get_wood_plank_material(Color(0.86, 0.82, 0.76))
	var glass := get_mat(Color(0.78, 0.9, 0.98), 0.08, 0.2, 0.35)
	var curtain := get_fabric_material(curtain_col)
	add_box_mat(root, Vector3(0, 0, 0), Vector3(2.4, 1.85, 0.1), frame, false, 0.0, false)
	add_box_mat(root, Vector3(0, 0, 0.05), Vector3(2.1, 1.56, 0.04), glass, false, 0.0, false)
	add_box_mat(root, Vector3(0, 0, 0.08), Vector3(2.12, 0.07, 0.04), frame, false, 0.0, false)
	add_box_mat(root, Vector3(0, 0, 0.08), Vector3(0.07, 1.58, 0.04), frame, false, 0.0, false)
	# Rel & gorden kain kiri-kanan
	add_cylinder(root, Vector3(0, 1.06, 0.12), 0.04, 0.04, 2.95, Color(0.32, 0.24, 0.16), false, 0.4, 0.5, false).rotation_degrees.z = 90.0
	add_box_mat(root, Vector3(-1.18, -0.05, 0.12), Vector3(0.46, 2.15, 0.14), curtain, false, 0.0, false)
	add_box_mat(root, Vector3(1.18, -0.05, 0.12), Vector3(0.46, 2.15, 0.14), curtain, false, 0.0, false)
	return root


static func add_cylinder_mat(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, height: float, mat: Material, with_collider: bool = false, cast_shadow: bool = true) -> Node3D:
	var holder: Node3D
	if with_collider:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = maxf(top_r, bot_r)
		shape.height = height
		col.shape = shape
		body.add_child(col)
		holder = body
	else:
		holder = Node3D.new()

	var mesh_inst := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.material = mat
	mesh_inst.mesh = mesh
	if not cast_shadow or height <= 0.12:
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mesh_inst)

	holder.position = pos
	parent.add_child(holder)
	return holder


static func add_cylinder(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, height: float, color: Color, with_collider: bool = false, roughness: float = 0.78, metallic: float = 0.0, cast_shadow: bool = true) -> Node3D:
	return add_cylinder_mat(parent, pos, top_r, bot_r, height, get_mat(color, roughness, metallic), with_collider, cast_shadow)


static func add_sphere(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, roughness: float = 0.75, emission: float = 0.0, cast_shadow: bool = true) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.material = get_mat(color, roughness, 0.0, emission)
	mesh_inst.mesh = mesh
	mesh_inst.position = pos
	if not cast_shadow:
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_inst)
	return mesh_inst


static func add_tree(parent: Node3D, pos: Vector3, scale_val: float = 1.0) -> Node3D:
	# Model Pohon Pinus/Cemara Berlapis (4 susun kerucut lembut, serasi 100% dengan semua jebakan pohon!)
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * scale_val
	parent.add_child(root)

	var bark := get_bark_material()
	var pine_deep := get_pine_foliage_material(false)
	var pine_bright := get_pine_foliage_material(true)

	# Batang utama + pangkal akar melebar
	add_cylinder_mat(root, Vector3(0, 0.22, 0), 0.34, 0.5, 0.44, bark, false)
	add_cylinder_mat(root, Vector3(0, 1.2, 0), 0.2, 0.36, 2.4, bark, true)

	# 4 Susun kerucut cemara berlapis
	add_cylinder_mat(root, Vector3(0, 2.0, 0), 0.28, 1.62, 1.35, pine_deep, false)
	add_cylinder_mat(root, Vector3(0, 2.85, 0), 0.22, 1.34, 1.28, pine_bright, false)
	add_cylinder_mat(root, Vector3(0, 3.65, 0), 0.15, 1.02, 1.18, pine_deep, false)
	add_cylinder_mat(root, Vector3(0, 4.4, 0), 0.04, 0.68, 1.05, pine_bright, false)
	return root


static func add_grass_tuft(parent: Node3D, pos: Vector3, scale_val: float = 1.0) -> Node3D:
	return add_grass_tufts_batch(parent, [pos], scale_val)


static func add_grass_tufts_batch(parent: Node3D, positions: Array, scale_val: float = 1.0) -> Node3D:
	# Render seluruh helai rumput 3D bergoyang angin dalam 1 MultiMeshInstance3D (ShaderMaterial ringan, shadow OFF)
	var holder := Node3D.new()
	parent.add_child(holder)
	if positions.is_empty():
		return holder

	var blades := [
		[Vector3(0.0, 0.23, 0.0), Vector3(5, 0, -4), 1.08],
		[Vector3(0.14, 0.19, 0.08), Vector3(-14, 25, -18), 0.92],
		[Vector3(-0.14, 0.20, 0.06), Vector3(-11, -30, 18), 0.95],
		[Vector3(0.07, 0.18, -0.14), Vector3(16, 15, -10), 0.86],
		[Vector3(-0.09, 0.17, -0.11), Vector3(14, -40, 15), 0.82],
		[Vector3(0.20, 0.15, -0.05), Vector3(-8, 60, -24), 0.76],
		[Vector3(-0.19, 0.16, -0.04), Vector3(10, -55, 22), 0.78],
	]

	var mm_inst := MultiMeshInstance3D.new()
	mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mm_inst.material_override = get_wind_grass_material()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.008
	mesh.bottom_radius = 0.068
	mesh.height = 0.46
	mesh.radial_segments = 5
	mesh.rings = 3
	mm.mesh = mesh
	mm.instance_count = positions.size() * blades.size()

	var idx := 0
	for p in positions:
		var base_pos: Vector3 = p
		for bd in blades:
			var offset: Vector3 = bd[0] * scale_val
			var rot_deg: Vector3 = bd[1]
			var h_scale: float = float(bd[2]) * scale_val
			var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
			b = b.scaled(Vector3(scale_val, h_scale, scale_val))
			mm.set_instance_transform(idx, Transform3D(b, base_pos + offset))
			idx += 1

	mm_inst.multimesh = mm
	holder.add_child(mm_inst)
	return holder


static func add_cobble_path_batch(parent: Node3D, positions: Array, path_radius: float = 1.25) -> Node3D:
	# Batu pijakan taman (flagstones / stepping stones) abu-abu hangat tertanam rapi langsung di atas rumput!
	var holder := Node3D.new()
	parent.add_child(holder)
	if positions.is_empty():
		return holder

	var stone_offsets := [
		[Vector3(-0.34, 0.022, -0.26), Vector3(0.56, 1.0, 0.44), 14.0],
		[Vector3(0.38, 0.022, -0.20), Vector3(0.50, 1.0, 0.42), -16.0],
		[Vector3(-0.26, 0.022, 0.34), Vector3(0.52, 1.0, 0.44), 22.0],
		[Vector3(0.34, 0.022, 0.30), Vector3(0.46, 1.0, 0.48), -10.0],
		[Vector3(0.02, 0.024, 0.02), Vector3(0.44, 1.0, 0.40), 32.0],
	]
	var stone_colors := [
		Color(0.62, 0.59, 0.54), Color(0.56, 0.53, 0.49), Color(0.66, 0.63, 0.57),
		Color(0.52, 0.50, 0.46), Color(0.60, 0.57, 0.52)
	]

	var stone_inst := MultiMeshInstance3D.new()
	stone_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var stone_mm := MultiMesh.new()
	stone_mm.transform_format = MultiMesh.TRANSFORM_3D
	stone_mm.use_colors = true
	var stone_mesh := CylinderMesh.new()
	stone_mesh.top_radius = 0.72
	stone_mesh.bottom_radius = 0.78
	stone_mesh.height = 0.05
	stone_mesh.radial_segments = 7
	stone_mesh.rings = 1
	var stone_mat := StandardMaterial3D.new()
	stone_mat.vertex_color_use_as_albedo = true
	stone_mat.roughness = 0.88
	stone_mesh.material = stone_mat
	stone_mm.mesh = stone_mesh
	stone_mm.instance_count = positions.size() * stone_offsets.size()

	var idx := 0
	for pi in range(positions.size()):
		var p: Vector3 = positions[pi]
		var rot_base := float((pi * 37) % 360)
		var base_rot := Basis(Vector3.UP, deg_to_rad(rot_base))
		for si in range(stone_offsets.size()):
			var off: Vector3 = base_rot * (stone_offsets[si][0] * (path_radius / 1.25))
			var sc: Vector3 = stone_offsets[si][1] * (path_radius / 1.25)
			var yaw := deg_to_rad(float(stone_offsets[si][2]) + rot_base)
			var b := Basis(Vector3.UP, yaw).scaled(Vector3(sc.x, 1.0, sc.z))
			stone_mm.set_instance_transform(idx, Transform3D(b, Vector3(p.x + off.x, off.y, p.z + off.z)))
			stone_mm.set_instance_color(idx, stone_colors[(pi + si) % stone_colors.size()])
			idx += 1

	stone_inst.multimesh = stone_mm
	holder.add_child(stone_inst)
	return holder


static func add_flowers_batch(parent: Node3D, positions: Array) -> void:
	if positions.is_empty():
		return
	add_grass_tufts_batch(parent, positions, 0.78)

	# Bunga kecil lucu warna ungu, kuning cerah, putih krem, & pink lembut (bukan bola besar!)
	var colors := [
		Color(0.68, 0.42, 0.86), Color(0.98, 0.82, 0.24),
		Color(0.96, 0.94, 0.86), Color(0.94, 0.52, 0.66), Color(0.96, 0.76, 0.22)
	]
	var offsets := [
		Vector3(-0.28, 0.14, -0.16), Vector3(0.24, 0.16, -0.14),
		Vector3(0.04, 0.15, 0.26), Vector3(-0.18, 0.13, 0.22), Vector3(0.16, 0.12, 0.08)
	]

	var mm_inst := MultiMeshInstance3D.new()
	mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var mesh := SphereMesh.new()
	mesh.radius = 0.085
	mesh.height = 0.12
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.68
	mesh.material = mat
	mm.mesh = mesh
	mm.instance_count = positions.size() * offsets.size()

	var idx := 0
	for pi in range(positions.size()):
		var base_pos: Vector3 = positions[pi]
		for oi in range(offsets.size()):
			mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, base_pos + offsets[oi]))
			mm.set_instance_color(idx, colors[(oi + pi) % colors.size()])
			idx += 1

	mm_inst.multimesh = mm
	parent.add_child(mm_inst)


static func add_signpost_arrow(parent: Node3D, pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	# Papan panah kayu penunjuk arah (bagus untuk memancing pemain masuk jalur tipuan!)
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	var post_mat := get_wood_plank_material(Color(0.44, 0.28, 0.15))
	var board_mat := get_wood_plank_material(Color(0.68, 0.48, 0.26))
	add_cylinder_mat(root, Vector3(0, 0.65, 0), 0.07, 0.08, 1.3, post_mat, false)
	add_box_mat(root, Vector3(0.16, 1.08, 0), Vector3(0.86, 0.28, 0.08), board_mat, false)
	# Ujung panah segitiga mengarah ke +X lokal
	var tip := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.38, 0.34, 0.08)
	pm.material = board_mat
	tip.mesh = pm
	tip.position = Vector3(0.72, 1.08, 0)
	tip.rotation_degrees.z = -90.0
	root.add_child(tip)
	# Garis cat hijau-kuning cerah di papan agar tampak seperti petunjuk resmi
	add_box(root, Vector3(0.24, 1.08, 0.045), Vector3(0.55, 0.08, 0.02), Color(0.26, 0.82, 0.36), false, 0.0, 0.5, 0.0, false)
	return root


static func add_decoy_gate(parent: Node3D, pos: Vector3, rot_y_deg: float = 0.0, blocker_width: float = 6.2) -> Node3D:
	# Gerbang besi hitam berkilau emas dengan collider solid transparan di belakangnya (pemandangan tetap tembus!)
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(blocker_width, 4.2, 0.85)
	col.shape = sh
	col.position = Vector3(0, 2.1, 0)
	root.add_child(col)

	var stone := get_stone_material(false)
	var iron := Color(0.18, 0.20, 0.23)
	var gold := get_mat(Color(0.98, 0.82, 0.26), 0.25, 0.55, 0.35)
	for px in [-2.1, 2.1]:
		var pxf: float = float(px)
		add_box_mat(root, Vector3(pxf, 1.25, 0), Vector3(0.58, 2.5, 0.58), stone, false)
		add_box_mat(root, Vector3(pxf, 2.58, 0), Vector3(0.72, 0.16, 0.72), stone, false)
		var orb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.44
		sm.material = gold
		orb.mesh = sm
		orb.position = Vector3(pxf, 2.86, 0)
		root.add_child(orb)
	add_box(root, Vector3(0, 2.35, 0), Vector3(4.0, 0.22, 0.2), iron, false, 0.0, 0.4, 0.5)
	add_box(root, Vector3(0, 0.42, 0), Vector3(4.0, 0.14, 0.16), iron, false, 0.0, 0.4, 0.5)
	for bx in [-1.5, -0.9, -0.3, 0.3, 0.9, 1.5]:
		add_cylinder(root, Vector3(float(bx), 1.35, 0), 0.04, 0.04, 2.1, iron, false, 0.4, 0.5)
	return root


static func add_hedge(parent: Node3D, pos: Vector3, size: Vector3, bright: bool = false) -> Node3D:
	var mat_main := get_pine_foliage_material(bright)
	var mat_top := get_pine_foliage_material(true)
	var h := add_box_mat(parent, pos, size, mat_main, true)
	add_box_mat(h, Vector3(0, size.y * 0.5 + 0.05, 0), Vector3(size.x - 0.14, 0.12, size.z - 0.14), mat_top, false)
	return h


static func add_wooden_arch(parent: Node3D, pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)

	var wood_post := get_wood_plank_material(Color(0.45, 0.29, 0.16))
	var wood_beam := get_wood_plank_material(Color(0.62, 0.42, 0.24))
	add_box_mat(root, Vector3(-1.45, 1.45, 0), Vector3(0.3, 2.9, 0.3), wood_post, true)
	add_box_mat(root, Vector3(1.45, 1.45, 0), Vector3(0.3, 2.9, 0.3), wood_post, true)
	add_box_mat(root, Vector3(0, 2.92, 0), Vector3(3.5, 0.34, 0.42), wood_beam, false)
	add_box_mat(root, Vector3(0, 3.2, 0), Vector3(3.85, 0.18, 0.56), wood_post, false)
	return root


static func add_parked_car(parent: Node3D, pos: Vector3, body_color: Color, rot_y_deg: float = 0.0) -> Node3D:
	var car := StaticBody3D.new()
	car.position = pos
	car.rotation_degrees.y = rot_y_deg
	parent.add_child(car)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.25, 1.75, 4.35)
	col.shape = shape
	col.position = Vector3(0, 0.88, 0)
	car.add_child(col)

	var paint := get_mat(body_color, 0.3, 0.25)
	var paint_top := get_mat(body_color.lightened(0.06), 0.28, 0.25)
	var glass := get_mat(Color(0.22, 0.32, 0.42), 0.1, 0.4)
	var bumper_col := Color(0.22, 0.23, 0.25)
	var chrome := get_mat(Color(0.82, 0.84, 0.87), 0.2, 0.78)
	var headlight := get_mat(Color(1.0, 0.95, 0.72), 0.18, 0.1, 1.35)
	var taillight := get_mat(Color(0.95, 0.18, 0.16), 0.22, 0.1, 1.1)

	# Bodi bawah, kap mesin sedikit lebih rendah, dan kabin atas proporsional
	add_box_mat(car, Vector3(0, 0.56, 0.05), Vector3(2.08, 0.64, 4.1), paint, false)
	add_box_mat(car, Vector3(0, 0.78, -1.42), Vector3(1.94, 0.28, 1.18), paint, false)
	add_box_mat(car, Vector3(0, 1.18, 0.18), Vector3(1.82, 0.62, 2.15), paint_top, false)
	add_box_mat(car, Vector3(0, 1.5, 0.2), Vector3(1.72, 0.06, 1.98), paint_top, false)

	# Kaca depan, belakang, dan jendela samping (reflektif mengilap)
	var ws_front := add_box_mat(car, Vector3(0, 1.16, -0.92), Vector3(1.66, 0.52, 0.08), glass, false)
	ws_front.rotation_degrees.x = -18.0
	var ws_back := add_box_mat(car, Vector3(0, 1.16, 1.28), Vector3(1.64, 0.5, 0.08), glass, false)
	ws_back.rotation_degrees.x = 16.0
	add_box_mat(car, Vector3(-0.92, 1.18, 0.18), Vector3(0.05, 0.46, 1.82), glass, false)
	add_box_mat(car, Vector3(0.92, 1.18, 0.18), Vector3(0.05, 0.46, 1.82), glass, false)
	# Pilar jendela tengah
	add_box_mat(car, Vector3(-0.93, 1.18, 0.18), Vector3(0.06, 0.5, 0.12), paint_top, false)
	add_box_mat(car, Vector3(0.93, 1.18, 0.18), Vector3(0.06, 0.5, 0.12), paint_top, false)

	# Bumper depan & belakang + gril depan + plat nomor
	add_box(car, Vector3(0, 0.3, -2.08), Vector3(2.12, 0.22, 0.22), bumper_col, false, 0.0, 0.45, 0.35)
	add_box(car, Vector3(0, 0.3, 2.14), Vector3(2.12, 0.22, 0.22), bumper_col, false, 0.0, 0.45, 0.35)
	add_box(car, Vector3(0, 0.56, -2.06), Vector3(0.92, 0.24, 0.08), Color(0.14, 0.15, 0.17), false, 0.0, 0.4, 0.4)
	add_box_mat(car, Vector3(0, 0.56, -2.1), Vector3(0.86, 0.04, 0.04), chrome, false)

	# Lampu depan (emissive kuning/putih) & lampu rem belakang (emissive merah)
	for lx in [-0.72, 0.72]:
		add_box_mat(car, Vector3(lx, 0.62, -2.06), Vector3(0.38, 0.2, 0.08), headlight, false)
		add_box_mat(car, Vector3(lx, 0.62, 2.12), Vector3(0.42, 0.2, 0.08), taillight, false)

	# Spion kiri & kanan
	for sx in [-1.08, 1.08]:
		add_box_mat(car, Vector3(sx, 0.98, -0.78), Vector3(0.24, 0.14, 0.14), paint_top, false)
		add_box(car, Vector3(sx * 0.92, 0.95, -0.78), Vector3(0.14, 0.06, 0.06), bumper_col, false, 0.0, 0.5)

	# 4 Roda lengkap dengan ban hitam & velg perak mengilap
	for wx in [-1.02, 1.02]:
		for wz in [-1.28, 1.32]:
			var tire := add_cylinder(car, Vector3(wx, 0.33, wz), 0.33, 0.33, 0.24, Color(0.11, 0.11, 0.13), false, 0.82)
			tire.rotation_degrees.z = 90.0
			var rim := add_cylinder_mat(car, Vector3(wx + signf(wx) * 0.04, 0.33, wz), 0.19, 0.19, 0.2, chrome, false)
			rim.rotation_degrees.z = 90.0
			var hub := add_cylinder(car, Vector3(wx + signf(wx) * 0.06, 0.33, wz), 0.07, 0.07, 0.2, bumper_col, false, 0.35, 0.6)
			hub.rotation_degrees.z = 90.0
	return car


static func add_planter_pot(parent: Node3D, pos: Vector3) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.75
	sh.height = 1.6
	col.shape = sh
	col.position = Vector3(0, 0.8, 0)
	root.add_child(col)

	add_cylinder(root, Vector3(0, 0.4, 0), 0.68, 0.52, 0.8, Color(0.76, 0.4, 0.24), false, 0.78)
	var foliage := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.65
	sm.height = 1.1
	sm.material = get_pine_foliage_material(true)
	foliage.mesh = sm
	foliage.position = Vector3(0, 1.05, 0)
	root.add_child(foliage)
	return root


static func add_street_lamp(parent: Node3D, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var iron := Color(0.16, 0.18, 0.21)
	add_cylinder(root, Vector3(0, 0.18, 0), 0.18, 0.24, 0.36, iron, false, 0.45, 0.55)
	add_cylinder(root, Vector3(0, 2.05, 0), 0.065, 0.1, 3.9, iron, true, 0.45, 0.55)
	add_cylinder(root, Vector3(0, 3.85, 0), 0.12, 0.08, 0.18, iron, false, 0.45, 0.55)
	# Lengan lampu & kap lampu kerucut dengan bohlam hangat
	add_box(root, Vector3(0.28, 3.96, 0), Vector3(0.62, 0.08, 0.08), iron, false, 0.0, 0.45, 0.55)
	add_cylinder(root, Vector3(0.52, 3.84, 0), 0.12, 0.36, 0.22, iron, false, 0.4, 0.5)
	add_sphere(root, Vector3(0.52, 3.66, 0), 0.18, 0.26, Color(1.0, 0.9, 0.55), 0.2, 0.9)
	return root


static func add_mailbox(parent: Node3D, pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	add_cylinder_mat(root, Vector3(0, 0.55, 0), 0.08, 0.09, 1.1, get_bark_material(), true)
	add_box(root, Vector3(0, 1.15, 0), Vector3(0.42, 0.26, 0.62), Color(0.84, 0.24, 0.22), false, 0.0, 0.45)
	var arch := add_cylinder(root, Vector3(0, 1.28, 0), 0.21, 0.21, 0.62, Color(0.84, 0.24, 0.22), false, 0.45)
	arch.rotation_degrees.x = 90.0
	add_box(root, Vector3(0.23, 1.24, -0.05), Vector3(0.04, 0.22, 0.06), Color(0.98, 0.82, 0.22), false, 0.0, 0.4)
	return root


static func add_bench(parent: Node3D, pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.2, 1.1, 0.88)
	col.shape = sh
	col.position = Vector3(0, 0.55, 0)
	root.add_child(col)

	var wood := get_wood_plank_material(Color(0.58, 0.38, 0.21))
	var iron := Color(0.16, 0.18, 0.21)
	# 3 Bilah papan duduk kayu terpisah
	for sz in [-0.2, 0.0, 0.2]:
		add_box_mat(root, Vector3(0, 0.47, sz), Vector3(2.15, 0.07, 0.16), wood, false)
	# 2 Bilah papan sandaran miring sedikit
	var back_low := add_box_mat(root, Vector3(0, 0.74, -0.3), Vector3(2.15, 0.16, 0.07), wood, false)
	back_low.rotation_degrees.x = -12.0
	var back_high := add_box_mat(root, Vector3(0, 0.96, -0.35), Vector3(2.15, 0.16, 0.07), wood, false)
	back_high.rotation_degrees.x = -12.0
	# Rangka besi kiri & kanan (kaki depan-belakang, palang bawah, sandaran tangan)
	for lx in [-0.88, 0.88]:
		add_box(root, Vector3(lx, 0.24, 0.24), Vector3(0.08, 0.48, 0.08), iron, false, 0.0, 0.42, 0.55)
		add_box(root, Vector3(lx, 0.48, -0.28), Vector3(0.08, 0.96, 0.08), iron, false, 0.0, 0.42, 0.55)
		add_box(root, Vector3(lx, 0.42, -0.02), Vector3(0.08, 0.08, 0.62), iron, false, 0.0, 0.42, 0.55)
		add_box(root, Vector3(lx, 0.66, 0.02), Vector3(0.09, 0.06, 0.56), iron, false, 0.0, 0.42, 0.55)
	return root


static func add_flowers(parent: Node3D, pos: Vector3, seed_offset: int = 0) -> void:
	var colors := [Color(0.92, 0.44, 0.56), Color(0.96, 0.8, 0.26), Color(0.42, 0.68, 0.92), Color(0.92, 0.54, 0.26)]
	var offsets := [Vector3(-0.35, 0.16, -0.2), Vector3(0.28, 0.18, -0.15), Vector3(0.05, 0.16, 0.32), Vector3(-0.22, 0.15, 0.28)]
	add_grass_tuft(parent, pos, 0.85)
	for i in range(offsets.size()):
		add_sphere(parent, pos + offsets[i], 0.2, 0.28, colors[(i + seed_offset) % colors.size()], 0.65)


static func add_mansion(parent: Node3D, pos: Vector3, wall_color: Color, roof_color: Color, size: Vector3 = Vector3(9.5, 6.8, 12.0)) -> Node3D:
	# Fasad rumah realistis: pondasi batu, corner trim, atap overhang + genteng + cerobong, jendela berbingkai & mullions
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var wall_mat := get_wall_plaster_material(wall_color)
	var stone_base := get_stone_material(true)
	var wood_trim := get_wood_plank_material(Color(0.62, 0.44, 0.28))
	var wood_dark := get_wood_plank_material(Color(0.42, 0.26, 0.15))
	var glass_warm := get_mat(Color(0.95, 0.84, 0.54), 0.1, 0.22, 0.55)
	var shutter_col := roof_color.darkened(0.25)

	# Dinding utama + pondasi batu bawah + 4 bingkai sudut rumah (corner trim)
	add_box_mat(root, Vector3(0, size.y * 0.5, 0), size, wall_mat, false)
	add_box_mat(root, Vector3(0, 0.45, 0), Vector3(size.x + 0.28, 0.9, size.z + 0.28), stone_base, false)
	for cx in [-size.x * 0.5, size.x * 0.5]:
		for cz in [-size.z * 0.5, size.z * 0.5]:
			add_box_mat(root, Vector3(cx, size.y * 0.5, cz), Vector3(0.32, size.y, 0.32), stone_base, false)

	# Lisplang atap menjorok keluar (overhang) + atap genteng berpola + cerobong asap
	add_box_mat(root, Vector3(0, size.y + 0.08, 0), Vector3(size.x + 1.1, 0.28, size.z + 1.1), wood_trim, false)
	var roof := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(size.x + 1.55, 3.3, size.z + 1.55)
	pm.material = get_roof_tile_material(roof_color)
	roof.mesh = pm
	roof.position = Vector3(0, size.y + 1.8, 0)
	root.add_child(roof)
	add_box_mat(root, Vector3(size.x * 0.28, size.y + 2.4, -size.z * 0.18), Vector3(1.0, 2.3, 1.0), get_wall_plaster_material(Color(0.62, 0.32, 0.22)), false)
	add_box_mat(root, Vector3(size.x * 0.28, size.y + 3.6, -size.z * 0.18), Vector3(1.2, 0.18, 1.2), stone_base, false)

	# Jendela berbingkai + palang kaca (mullions) + daun jendela di sisi depan (+Z) & samping (±X)
	for side_z in [-1.0, 1.0]:
		var sz_f: float = float(side_z)
		var zf: float = sz_f * (size.z * 0.5 + 0.04)
		for wx in [-size.x * 0.26, size.x * 0.26]:
			var wx_f: float = float(wx)
			for wy in [2.3, 4.8]:
				var wy_f: float = float(wy)
				add_box_mat(root, Vector3(wx_f, wy_f, zf), Vector3(1.55, 1.45, 0.12), wood_trim, false, 0.0, false)
				add_box_mat(root, Vector3(wx_f, wy_f, zf + sz_f * 0.05), Vector3(1.28, 1.18, 0.05), glass_warm, false, 0.0, false)
				add_box_mat(root, Vector3(wx_f, wy_f, zf + sz_f * 0.08), Vector3(1.3, 0.07, 0.05), wood_dark, false, 0.0, false)
				add_box_mat(root, Vector3(wx_f, wy_f, zf + sz_f * 0.08), Vector3(0.07, 1.2, 0.05), wood_dark, false, 0.0, false)
				add_box(root, Vector3(wx_f - 0.92, wy_f, zf + sz_f * 0.04), Vector3(0.32, 1.38, 0.08), shutter_col, false, 0.0, 0.75, 0.0, false)
				add_box(root, Vector3(wx_f + 0.92, wy_f, zf + sz_f * 0.04), Vector3(0.32, 1.38, 0.08), shutter_col, false, 0.0, 0.75, 0.0, false)
	for side_x in [-1.0, 1.0]:
		var sx_f: float = float(side_x)
		var xf: float = sx_f * (size.x * 0.5 + 0.04)
		for wz in [-size.z * 0.26, size.z * 0.26]:
			var wz_f: float = float(wz)
			for wy in [2.3, 4.8]:
				var wy_f: float = float(wy)
				add_box_mat(root, Vector3(xf, wy_f, wz_f), Vector3(0.12, 1.45, 1.55), wood_trim, false, 0.0, false)
				add_box_mat(root, Vector3(xf + sx_f * 0.05, wy_f, wz_f), Vector3(0.05, 1.18, 1.28), glass_warm, false, 0.0, false)
				add_box_mat(root, Vector3(xf + sx_f * 0.08, wy_f, wz_f), Vector3(0.05, 0.07, 1.3), wood_dark, false, 0.0, false)
				add_box_mat(root, Vector3(xf + sx_f * 0.08, wy_f, wz_f), Vector3(0.05, 1.2, 0.07), wood_dark, false, 0.0, false)
	return root


static func add_fountain(parent: Node3D, pos: Vector3) -> Node3D:
	# Air mancur berongga nyata: dinding tepi melingkar berongga berisi permukaan air shader biru-tosca + buih percikan!
	var root := StaticBody3D.new()
	root.position = pos
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 2.68
	sh.height = 2.2
	col.shape = sh
	col.position = Vector3(0, 1.1, 0)
	root.add_child(col)

	var stone_mat := get_stone_material(false)
	var stone_wet := get_stone_material(true)
	var water_mat := get_water_material()

	# 1) Dinding bak bawah BERONGGA (16 segmen batu melingkar, bagian tengah terbuka berisi air!)
	add_cylinder_mat(root, Vector3(0, 0.12, 0), 2.52, 2.62, 0.24, stone_wet, false, false)
	for i in range(16):
		var ang := (TAU / 16.0) * float(i)
		var rx := cos(ang) * 2.50
		var rz := sin(ang) * 2.50
		var seg := add_box_mat(root, Vector3(rx, 0.42, rz), Vector3(0.32, 0.72, 1.04), stone_mat, false)
		seg.rotation.y = -ang
		var rim := add_box_mat(root, Vector3(cos(ang) * 2.52, 0.80, sin(ang) * 2.52), Vector3(0.42, 0.12, 1.08), stone_mat, false, 0.0, false)
		rim.rotation.y = -ang
	# Permukaan air shader biru-tosca transparan beriak di dalam bak bawah (y = 0.68, terlihat jelas!)
	add_cylinder_mat(root, Vector3(0, 0.68, 0), 2.38, 2.38, 0.04, water_mat, false, false)
	# Cincin riak buih putih halus tepat di garis jatuhnya tirai air (r = 1.32)
	var ripple_ring := CylinderMesh.new()
	ripple_ring.top_radius = 1.36
	ripple_ring.bottom_radius = 1.36
	ripple_ring.height = 0.025
	ripple_ring.cap_top = false
	ripple_ring.cap_bottom = false
	ripple_ring.radial_segments = 24
	ripple_ring.material = get_mat(Color(0.94, 0.99, 1.0, 0.72), 0.15, 0.0, 0.2, true)
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = ripple_ring
	ring_mi.position = Vector3(0, 0.71, 0)
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring_mi)

	# 2) Pilar tengah & mangkuk tingkat kedua BERONGGA berisi air shader
	add_cylinder_mat(root, Vector3(0, 1.12, 0), 0.36, 0.56, 1.25, stone_wet, false)
	add_cylinder_mat(root, Vector3(0, 1.72, 0), 1.26, 0.66, 0.24, stone_mat, false)
	for j in range(12):
		var ang2 := (TAU / 12.0) * float(j)
		var m_seg := add_box_mat(root, Vector3(cos(ang2) * 1.24, 1.94, sin(ang2) * 1.24), Vector3(0.18, 0.28, 0.68), stone_mat, false, 0.0, false)
		m_seg.rotation.y = -ang2
	add_cylinder_mat(root, Vector3(0, 1.96, 0), 1.18, 1.18, 0.04, water_mat, false, false)
	add_cylinder_mat(root, Vector3(0, 2.36, 0), 0.22, 0.30, 0.58, stone_wet, false)
	add_cylinder_mat(root, Vector3(0, 2.68, 0), 0.52, 0.26, 0.24, stone_mat, false)

	# 3) Tirai aliran air jatuh melingkar halus dari tepi mangkuk atas ke permukaan air di bak bawah
	var veil_mesh := CylinderMesh.new()
	veil_mesh.top_radius = 1.22
	veil_mesh.bottom_radius = 1.34
	veil_mesh.height = 1.26
	veil_mesh.cap_top = false
	veil_mesh.cap_bottom = false
	veil_mesh.radial_segments = 20
	veil_mesh.material = get_mat(Color(0.42, 0.84, 0.92, 0.42), 0.06, 0.08, 0.15, true)
	var veil := MeshInstance3D.new()
	veil.mesh = veil_mesh
	veil.position = Vector3(0, 1.32, 0)
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(veil)

	# 4) Partikel percikan buih putih di puncak & di permukaan air bawah tepat di garis jatuhnya air
	var foam_mesh := SphereMesh.new()
	foam_mesh.radius = 0.065
	foam_mesh.height = 0.13
	foam_mesh.radial_segments = 6
	foam_mesh.rings = 3
	foam_mesh.material = get_mat(Color(0.92, 0.98, 1.0, 0.85), 0.15, 0.0, 0.18, true)

	var top_spray := CPUParticles3D.new()
	top_spray.position = Vector3(0, 2.82, 0)
	top_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_spray.amount = 18
	top_spray.lifetime = 0.68
	top_spray.mesh = foam_mesh
	top_spray.direction = Vector3(0, 1, 0)
	top_spray.spread = 36.0
	top_spray.gravity = Vector3(0, -8.0, 0)
	top_spray.initial_velocity_min = 1.4
	top_spray.initial_velocity_max = 2.3
	top_spray.scale_amount_min = 0.5
	top_spray.scale_amount_max = 1.0
	root.add_child(top_spray)

	var splash_ring := CPUParticles3D.new()
	splash_ring.position = Vector3(0, 0.72, 0)
	splash_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splash_ring.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	splash_ring.emission_ring_radius = 1.35
	splash_ring.emission_ring_inner_radius = 1.25
	splash_ring.emission_ring_height = 0.04
	splash_ring.amount = 24
	splash_ring.lifetime = 0.45
	splash_ring.mesh = foam_mesh
	splash_ring.direction = Vector3(0, 1, 0)
	splash_ring.spread = 55.0
	splash_ring.gravity = Vector3(0, -5.5, 0)
	splash_ring.initial_velocity_min = 0.65
	splash_ring.initial_velocity_max = 1.35
	splash_ring.scale_amount_min = 0.45
	splash_ring.scale_amount_max = 0.9
	root.add_child(splash_ring)
	return root


static func add_ottoman(parent: Node3D, pos: Vector3, color: Color = Color(0.84, 0.66, 0.36)) -> Node3D:
	# Bangku pendek empuk (ottoman) setinggi ~0.52 unit sebagai pijakan aman sementara untuk menggocek Roomba!
	var root := StaticBody3D.new()
	root.position = pos
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.65, 0.52, 1.25)
	col.shape = sh
	col.position = Vector3(0, 0.26, 0)
	root.add_child(col)
	var wood := get_wood_plank_material(Color(0.45, 0.28, 0.15))
	for lx in [-0.66, 0.66]:
		for lz in [-0.46, 0.46]:
			add_cylinder_mat(root, Vector3(float(lx), 0.1, float(lz)), 0.07, 0.055, 0.2, wood, false, false)
	add_box_mat(root, Vector3(0, 0.34, 0), Vector3(1.62, 0.34, 1.22), get_fabric_material(color), false)
	add_box_mat(root, Vector3(0, 0.51, 0), Vector3(1.52, 0.06, 1.12), get_fabric_material(color.lightened(0.08)), false, 0.0, false)
	return root


static func add_traffic_cone(parent: Node3D, pos: Vector3) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.36
	sh.height = 0.9
	col.shape = sh
	col.position = Vector3(0, 0.45, 0)
	root.add_child(col)
	add_box(root, Vector3(0, 0.04, 0), Vector3(0.62, 0.08, 0.62), Color(0.16, 0.16, 0.18), false, 0.0, 0.8, 0.0, false)
	add_cylinder(root, Vector3(0, 0.42, 0), 0.06, 0.25, 0.76, Color(0.95, 0.42, 0.12), false, 0.5)
	add_cylinder(root, Vector3(0, 0.48, 0), 0.13, 0.17, 0.14, Color(0.96, 0.96, 0.94), false, 0.35, 0.0, false)
	return root


static func add_fire_hydrant(parent: Node3D, pos: Vector3) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.36
	sh.height = 1.05
	col.shape = sh
	col.position = Vector3(0, 0.52, 0)
	root.add_child(col)
	var red := Color(0.86, 0.18, 0.16)
	add_cylinder(root, Vector3(0, 0.08, 0), 0.26, 0.30, 0.16, red, false, 0.45, 0.2)
	add_cylinder(root, Vector3(0, 0.48, 0), 0.19, 0.21, 0.72, red, false, 0.4, 0.25)
	add_sphere(root, Vector3(0, 0.88, 0), 0.21, 0.28, red, 0.4)
	add_cylinder(root, Vector3(0, 0.62, 0), 0.08, 0.08, 0.52, Color(0.8, 0.82, 0.85), false, 0.3, 0.6, false).rotation_degrees.z = 90.0
	return root


static func add_zebra_crossing(parent: Node3D, pos: Vector3, width: float = 5.0, rot_y_deg: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	var stripes := 5
	var spacing := width / float(stripes)
	for i in range(stripes):
		var sx := -width * 0.5 + spacing * (float(i) + 0.5)
		add_box(root, Vector3(sx, 0.026, 0), Vector3(spacing * 0.52, 0.01, 2.2), Color(0.90, 0.88, 0.82), false, 0.0, 0.82, 0.0, false)
	return root


static func add_nightstand_with_lamp(parent: Node3D, pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.5, 1.4, 1.4)
	col.shape = sh
	col.position = Vector3(0, 0.7, 0)
	root.add_child(col)
	var wood := get_wood_plank_material(Color(0.50, 0.32, 0.18))
	var chrome := get_mat(Color(0.82, 0.84, 0.87), 0.2, 0.72)
	add_box_mat(root, Vector3(0, 0.72, 0), Vector3(1.45, 1.24, 1.35), wood, false)
	add_box_mat(root, Vector3(0, 1.0, 0.69), Vector3(1.25, 0.45, 0.05), wood, false, 0.0, false)
	add_box_mat(root, Vector3(0, 0.44, 0.69), Vector3(1.25, 0.45, 0.05), wood, false, 0.0, false)
	add_box_mat(root, Vector3(0, 1.0, 0.74), Vector3(0.32, 0.06, 0.06), chrome, false, 0.0, false)
	add_box_mat(root, Vector3(0, 0.44, 0.74), Vector3(0.32, 0.06, 0.06), chrome, false, 0.0, false)
	# Lampu meja hangat
	add_cylinder_mat(root, Vector3(0, 1.56, 0), 0.16, 0.22, 0.42, get_mat(Color(0.76, 0.62, 0.32), 0.28, 0.65), false, false)
	add_cylinder_mat(root, Vector3(0, 1.98, 0), 0.26, 0.42, 0.52, get_mat(Color(1.0, 0.91, 0.70), 0.65, 0.0, 0.85), false, false)
	return root


static func add_pond(parent: Node3D, pos: Vector3, radius: float = 2.8) -> Node3D:
	# Kolam taman dengan air shader jernih semi-transparan, dasar batu terlihat, & daun teratai
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	add_cylinder_mat(root, Vector3(0, 0.05, 0), radius + 0.36, radius + 0.42, 0.1, get_stone_material(true), false, false)
	add_cylinder_mat(root, Vector3(0, 0.03, 0), radius, radius, 0.04, get_mat(Color(0.24, 0.26, 0.22), 0.92), false, false)
	add_cylinder_mat(root, Vector3(0, 0.095, 0), radius, radius, 0.04, get_water_material(), false, false)
	add_cylinder(root, Vector3(-radius * 0.4, 0.125, 0.35), 0.4, 0.4, 0.03, Color(0.28, 0.56, 0.22), false, 0.78, 0.0, false)
	add_cylinder(root, Vector3(radius * 0.35, 0.125, -0.4), 0.34, 0.34, 0.03, Color(0.32, 0.60, 0.25), false, 0.78, 0.0, false)
	add_sphere(root, Vector3(-radius * 0.4 + 0.08, 0.17, 0.36), 0.09, 0.11, Color(0.96, 0.68, 0.78), 0.55, 0.0, false)
	return root


static func add_garden_lake(parent: Node3D, pos: Vector3, size_xz: Vector2 = Vector2(14.5, 11.5)) -> Node3D:
	# Danau taman luas dengan air shader realistis, tepian batu alam, daun teratai, & bunga teratai
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var stone_dark := get_stone_material(true)
	var water_mat := get_water_material()

	# Dasar danau gelap terlihat samar di balik air semi-transparan + permukaan air shader luas
	add_box_mat(root, Vector3(0, 0.015, 0), Vector3(size_xz.x, 0.03, size_xz.y), get_mat(Color(0.18, 0.22, 0.20), 0.94), false, 0.0, false)
	add_box_mat(root, Vector3(0, 0.07, 0), Vector3(size_xz.x - 0.3, 0.04, size_xz.y - 0.3), water_mat, false, 0.0, false)

	# Pinggiran batu alam mengelilingi tepian danau
	var hx := size_xz.x * 0.5
	var hz := size_xz.y * 0.5
	for i in range(9):
		var t := -1.0 + 2.0 * (float(i) / 8.0)
		var r_sz := 0.48 + float(i % 3) * 0.14
		add_cylinder_mat(root, Vector3(t * (hx - 0.2), 0.18, -hz + 0.1), r_sz * 0.85, r_sz, 0.36, stone_dark, false, false)
		add_cylinder_mat(root, Vector3(t * (hx - 0.2), 0.18, hz - 0.1), r_sz * 0.85, r_sz, 0.36, stone_dark, false, false)
	for j in range(6):
		var t := -0.85 + 1.7 * (float(j) / 5.0)
		var r_sz := 0.50 + float(j % 2) * 0.16
		add_cylinder_mat(root, Vector3(-hx + 0.1, 0.18, t * (hz - 0.2)), r_sz * 0.85, r_sz, 0.36, stone_dark, false, false)
		add_cylinder_mat(root, Vector3(hx - 0.1, 0.18, t * (hz - 0.2)), r_sz * 0.85, r_sz, 0.36, stone_dark, false, false)

	# Beberapa daun teratai (lily pads) & bunga teratai mengapung di permukaan danau
	var pads := [
		Vector3(-3.8, 0.105, -2.4), Vector3(-2.6, 0.105, -1.8), Vector3(-4.2, 0.105, 1.9),
		Vector3(0.8, 0.105, -3.1), Vector3(2.2, 0.105, 2.4), Vector3(3.6, 0.105, 1.6),
		Vector3(-0.6, 0.105, 0.9), Vector3(4.5, 0.105, -1.8)
	]
	for idx in range(pads.size()):
		var pad_p: Vector3 = pads[idx]
		var r_pad := 0.36 + float(idx % 3) * 0.08
		add_cylinder(root, pad_p, r_pad, r_pad, 0.03, Color(0.27, 0.56, 0.21), false, 0.78, 0.0, false)
		if idx % 3 == 0:
			add_sphere(root, pad_p + Vector3(0.06, 0.06, 0.04), 0.1, 0.12, Color(0.98, 0.72, 0.82), 0.5, 0.0, false)
	return root


static func add_wood_fence(parent: Node3D, pos: Vector3, length: float, rot_y_deg: float = 0.0) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(length, 1.4, 0.35)
	col.shape = sh
	col.position = Vector3(0, 0.7, 0)
	root.add_child(col)

	var rail_mat := get_wood_plank_material(Color(0.62, 0.42, 0.24))
	var post_mat := get_wood_plank_material(Color(0.48, 0.31, 0.17))
	add_box_mat(root, Vector3(0, 0.45, 0), Vector3(length, 0.16, 0.14), rail_mat, false)
	add_box_mat(root, Vector3(0, 1.0, 0), Vector3(length, 0.16, 0.14), rail_mat, false)
	var post_count := maxi(2, int(round(length / 1.8)) + 1)
	for i in range(post_count):
		var px := -length * 0.5 + (length * float(i) / float(post_count - 1))
		add_box_mat(root, Vector3(px, 0.68, 0), Vector3(0.24, 1.36, 0.24), post_mat, false)
		add_box_mat(root, Vector3(px, 1.39, 0), Vector3(0.3, 0.08, 0.3), rail_mat, false)
	return root


static func add_indoor_plant(parent: Node3D, pos: Vector3) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.62
	sh.height = 1.95
	col.shape = sh
	col.position = Vector3(0, 0.98, 0)
	root.add_child(col)

	var pot_mat := get_stone_material(false)
	add_cylinder_mat(root, Vector3(0, 0.4, 0), 0.54, 0.38, 0.8, pot_mat, false)
	add_cylinder_mat(root, Vector3(0, 0.8, 0), 0.58, 0.56, 0.12, pot_mat, false)
	add_cylinder(root, Vector3(0, 0.82, 0), 0.48, 0.48, 0.06, Color(0.24, 0.17, 0.11), false, 0.92)
	add_cylinder_mat(root, Vector3(0, 1.15, 0), 0.06, 0.09, 0.7, get_bark_material(), false)

	# Daun rimbun berlapis dengan beberapa gugusan organik
	var leaf_deep := get_pine_foliage_material(false)
	var leaf_bright := get_pine_foliage_material(true)
	var clusters := [
		[Vector3(0.0, 1.38, 0.0), 0.52, 0.82, leaf_deep],
		[Vector3(-0.34, 1.24, 0.24), 0.38, 0.56, leaf_bright],
		[Vector3(0.35, 1.28, 0.2), 0.36, 0.54, leaf_bright],
		[Vector3(0.18, 1.68, -0.16), 0.4, 0.64, leaf_bright],
		[Vector3(-0.22, 1.56, -0.24), 0.34, 0.55, leaf_deep],
	]
	for cl in clusters:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = cl[1]
		sm.height = cl[2]
		sm.material = cl[3]
		mi.mesh = sm
		mi.position = cl[0]
		root.add_child(mi)
	return root


static func add_floor_lamp(parent: Node3D, pos: Vector3) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.4
	sh.height = 3.2
	col.shape = sh
	col.position = Vector3(0, 1.6, 0)
	root.add_child(col)

	var brass := get_mat(Color(0.76, 0.62, 0.32), 0.28, 0.68)
	var shade := get_mat(Color(1.0, 0.91, 0.72), 0.65, 0.0, 0.72)
	add_cylinder_mat(root, Vector3(0, 0.06, 0), 0.38, 0.42, 0.12, brass, false)
	add_cylinder_mat(root, Vector3(0, 1.4, 0), 0.055, 0.065, 2.68, brass, false)
	add_cylinder_mat(root, Vector3(0, 2.86, 0), 0.32, 0.52, 0.68, shade, false)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.7, 0)
	light.light_color = Color(1.0, 0.88, 0.64)
	light.light_energy = 1.4
	light.omni_range = 8.5
	root.add_child(light)
	return root


static func add_kitchen_counter_with_sink(parent: Node3D, pos: Vector3, length: float, counter_col: Color) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(length, 2.5, 1.65)
	col.shape = sh
	col.position = Vector3(0, 1.25, 0)
	root.add_child(col)

	var stone_top := get_stone_material(false)
	var chrome := get_mat(Color(0.8, 0.83, 0.86), 0.2, 0.75)
	# Kabinet bawah & permukaan atas marmer/batu
	add_box(root, Vector3(0, 1.18, 0), Vector3(length, 2.36, 1.5), counter_col, false, 0.0, 0.55)
	add_box_mat(root, Vector3(0, 2.44, 0), Vector3(length + 0.24, 0.18, 1.7), stone_top, false)
	# Pintu-pintu kabinet & pegangan logam menghadap -Z (ke tengah dapur)
	var door_count := maxi(3, int(round(length / 1.9)))
	var door_w := (length - 0.4) / float(door_count)
	for i in range(door_count):
		var dx := -length * 0.5 + 0.2 + door_w * (float(i) + 0.5)
		add_box(root, Vector3(dx, 1.05, -0.76), Vector3(door_w - 0.14, 1.65, 0.06), counter_col.darkened(0.08), false, 0.0, 0.55)
		add_box_mat(root, Vector3(dx + door_w * 0.26, 1.45, -0.82), Vector3(0.06, 0.36, 0.08), chrome, false)

	# Bak cuci piring (sink) + keran leher angsa logam di bagian kiri-tengah konter
	add_box_mat(root, Vector3(-1.8, 2.54, 0.0), Vector3(1.85, 0.05, 1.15), chrome, false, 0.0, false)
	add_box(root, Vector3(-1.8, 2.55, 0.0), Vector3(1.58, 0.06, 0.9), Color(0.45, 0.5, 0.55), false, 0.0, 0.3, 0.6, false)
	add_cylinder_mat(root, Vector3(-1.8, 2.86, 0.46), 0.05, 0.06, 0.62, chrome, false, false)
	add_box_mat(root, Vector3(-1.8, 3.14, 0.26), Vector3(0.08, 0.08, 0.46), chrome, false, 0.0, false)
	add_cylinder_mat(root, Vector3(-1.8, 3.04, 0.06), 0.04, 0.04, 0.2, chrome, false, false)

	# Kompor 4 tungku + panci kecil di bagian kanan-tengah konter
	add_box(root, Vector3(1.9, 2.55, 0.0), Vector3(2.1, 0.06, 1.25), Color(0.14, 0.15, 0.18), false, 0.0, 0.25, 0.4, false)
	for bx in [-0.48, 0.48]:
		for bz in [-0.3, 0.3]:
			add_cylinder(root, Vector3(1.9 + float(bx), 2.59, float(bz)), 0.22, 0.22, 0.03, Color(0.28, 0.3, 0.34), false, 0.35, 0.6, false)
	add_cylinder_mat(root, Vector3(1.42, 2.74, -0.3), 0.26, 0.24, 0.28, chrome, false, false)
	add_box(root, Vector3(1.06, 2.8, -0.3), Vector3(0.32, 0.06, 0.07), Color(0.16, 0.16, 0.18), false, 0.0, 0.45, 0.0, false)
	return root


static func add_patterned_rug(parent: Node3D, pos: Vector3, size: Vector2, outer_col: Color, inner_col: Color) -> void:
	add_box_mat(parent, Vector3(pos.x, 0.015, pos.z), Vector3(size.x, 0.025, size.y), get_fabric_material(outer_col), false, 0.0, false)
	add_box_mat(parent, Vector3(pos.x, 0.022, pos.z), Vector3(size.x - 1.1, 0.02, size.y - 1.1), get_fabric_material(inner_col), false, 0.0, false)
	add_box_mat(parent, Vector3(pos.x, 0.028, pos.z), Vector3(size.x * 0.45, 0.018, size.y * 0.45), get_fabric_material(outer_col.lightened(0.12)), false, 0.0, false)


static func add_sofa(parent: Node3D, pos: Vector3, size: Vector3, color: Color, rot_y_deg: float = 0.0) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(size.x, size.y, size.z)
	col.shape = sh
	col.position = Vector3(0, size.y * 0.5, 0)
	root.add_child(col)

	var wood_leg := get_wood_plank_material(Color(0.42, 0.26, 0.14))
	var fab_main := get_fabric_material(color)
	var fab_light := get_fabric_material(color.lightened(0.06))
	var fab_dark := get_fabric_material(color.darkened(0.12))
	# 4 Kaki kayu + rangka bawah
	for lx in [-size.x * 0.44, size.x * 0.44]:
		for lz in [-size.z * 0.38, size.z * 0.38]:
			add_cylinder_mat(root, Vector3(lx, 0.16, lz), 0.1, 0.08, 0.32, wood_leg, false)
	add_box_mat(root, Vector3(0, 0.5, 0.05), Vector3(size.x - 0.1, 0.42, size.z * 0.88), fab_dark, false)

	# 3 Bantalan duduk empuk & 3 bantalan sandaran bertekstur kain
	var inner_w := size.x * 0.76
	var cush_w := (inner_w / 3.0) - 0.08
	for i in range(3):
		var cx := -inner_w * 0.5 + (inner_w / 3.0) * (float(i) + 0.5)
		add_box_mat(root, Vector3(cx, 0.92, 0.22), Vector3(cush_w, 0.46, size.z * 0.64), fab_light, false)
		var back_c := add_box_mat(root, Vector3(cx, 1.56, -size.z * 0.24), Vector3(cush_w, 0.96, size.z * 0.26), fab_main, false)
		back_c.rotation_degrees.x = -8.0

	# 2 Bantal lempar (throw pillows) warna kontras miring alami
	var p1 := add_box_mat(root, Vector3(-size.x * 0.28, 1.38, 0.02), Vector3(0.76, 0.72, 0.24), get_fabric_material(Color(0.95, 0.84, 0.44)), false, 18.0, false)
	p1.rotation_degrees.x = -14.0
	var p2 := add_box_mat(root, Vector3(size.x * 0.28, 1.38, 0.02), Vector3(0.76, 0.72, 0.24), get_fabric_material(Color(0.94, 0.91, 0.84)), false, -16.0, false)
	p2.rotation_degrees.x = -12.0

	# Rangka sandaran belakang & sandaran tangan kiri-kanan membulat
	add_box_mat(root, Vector3(0, 1.32, -size.z * 0.38), Vector3(size.x, 1.95, size.z * 0.2), fab_dark, false)
	for ax in [-size.x * 0.44, size.x * 0.44]:
		add_box_mat(root, Vector3(ax, 1.05, 0.04), Vector3(size.x * 0.13, 1.38, size.z * 0.92), fab_main, false)
		var arm_top := add_cylinder_mat(root, Vector3(ax, 1.72, 0.04), size.x * 0.068, size.x * 0.068, size.z * 0.92, fab_light, false)
		arm_top.rotation_degrees.x = 90.0
	return root


static func add_tv_stand(parent: Node3D, pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(5.2, 3.1, 1.5)
	col.shape = sh
	col.position = Vector3(0, 1.55, 0)
	root.add_child(col)

	var wood := get_wood_plank_material(Color(0.5, 0.32, 0.19))
	var dark_wood := get_wood_plank_material(Color(0.36, 0.22, 0.13))
	var chrome := get_mat(Color(0.82, 0.85, 0.88), 0.2, 0.78)
	# Kaki meja TV & kabinet berlaci dengan gagang logam
	for lx in [-2.2, 2.2]:
		for lz in [-0.52, 0.52]:
			add_cylinder_mat(root, Vector3(lx, 0.14, lz), 0.08, 0.06, 0.28, dark_wood, false)
	add_box_mat(root, Vector3(0, 0.32, 0), Vector3(5.0, 0.14, 1.42), wood, false)
	add_box_mat(root, Vector3(0, 1.18, 0), Vector3(5.1, 0.16, 1.48), wood, false)
	for sx in [-2.42, -0.82, 0.82, 2.42]:
		add_box_mat(root, Vector3(sx, 0.75, 0), Vector3(0.14, 0.78, 1.36), dark_wood, false)
	add_box_mat(root, Vector3(0, 0.75, -0.66), Vector3(4.9, 0.78, 0.08), dark_wood, false)
	# 2 Laci kiri-kanan + gagang krom
	for dx in [-1.62, 1.62]:
		add_box_mat(root, Vector3(dx, 0.75, 0.66), Vector3(1.42, 0.66, 0.08), wood, false, 0.0, false)
		add_box_mat(root, Vector3(dx, 0.78, 0.72), Vector3(0.42, 0.06, 0.08), chrome, false, 0.0, false)
	# Konsol mini & pajangan vas + speaker (shadow off untuk detail kecil)
	add_box(root, Vector3(0, 0.5, 0.05), Vector3(1.15, 0.2, 0.75), Color(0.15, 0.16, 0.19), false, 0.0, 0.35, 0.4, false)
	add_cylinder(root, Vector3(-2.1, 1.52, 0.15), 0.18, 0.14, 0.52, Color(0.84, 0.45, 0.32), false, 0.45, 0.0, false)
	add_box(root, Vector3(2.15, 1.52, 0.12), Vector3(0.34, 0.56, 0.34), Color(0.18, 0.19, 0.22), false, 0.0, 0.4, 0.2, false)

	# Layar TV widescreen berbingkai hitam tipis glossy + lampu indikator standby + refleksi halus
	add_box(root, Vector3(0, 1.32, -0.02), Vector3(1.1, 0.1, 0.46), Color(0.14, 0.15, 0.18), false, 0.0, 0.25, 0.5)
	add_box(root, Vector3(0, 1.52, -0.05), Vector3(0.24, 0.36, 0.14), Color(0.14, 0.15, 0.18), false, 0.0, 0.25, 0.5)
	add_box(root, Vector3(0, 2.45, 0), Vector3(3.75, 1.98, 0.16), Color(0.08, 0.09, 0.11), false, 0.0, 0.18, 0.35)
	add_box_mat(root, Vector3(0, 2.45, 0.09), Vector3(3.55, 1.78, 0.04), get_mat(Color(0.22, 0.36, 0.48), 0.06, 0.4, 0.22), false, 0.0, false)
	add_sphere(root, Vector3(1.66, 1.54, 0.1), 0.035, 0.07, Color(0.2, 0.95, 0.36), 0.2, 1.4, false)
	return root


static func add_coffee_table(parent: Node3D, pos: Vector3, size: Vector3 = Vector3(3.4, 1.1, 2.0)) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	col.shape = sh
	col.position = Vector3(0, size.y * 0.5, 0)
	root.add_child(col)

	var wood_mat := get_wood_plank_material(Color(0.58, 0.39, 0.22))
	add_box_mat(root, Vector3(0, size.y - 0.1, 0), Vector3(size.x, 0.18, size.z), wood_mat, false)
	add_box_mat(root, Vector3(0, size.y * 0.36, 0), Vector3(size.x * 0.82, 0.1, size.z * 0.76), wood_mat, false)
	for lx in [-size.x * 0.42, size.x * 0.42]:
		for lz in [-size.z * 0.4, size.z * 0.4]:
			add_box_mat(root, Vector3(lx, size.y * 0.45, lz), Vector3(0.2, size.y * 0.9, 0.2), wood_mat, false)
	# Majalah & cangkir kecil di atas meja
	add_box(root, Vector3(-0.45, size.y + 0.03, 0.1), Vector3(0.75, 0.06, 0.56), Color(0.92, 0.88, 0.78), false, 12.0, 0.7)
	add_cylinder(root, Vector3(0.55, size.y + 0.14, -0.15), 0.14, 0.12, 0.26, Color(0.86, 0.34, 0.28), false, 0.35)
	return root


static func add_fridge(parent: Node3D, pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.4, 4.6, 2.3)
	col.shape = sh
	col.position = Vector3(0, 2.3, 0)
	root.add_child(col)

	var body_col := Color(0.85, 0.87, 0.89)
	var chrome := get_mat(Color(0.76, 0.79, 0.82), 0.2, 0.72)
	add_box(root, Vector3(0, 0.12, 0), Vector3(2.26, 0.24, 2.04), Color(0.22, 0.24, 0.26), false, 0.0, 0.5)
	add_box(root, Vector3(0, 2.4, -0.06), Vector3(2.3, 4.35, 1.98), body_col, false, 0.0, 0.32, 0.15)
	# 2 Pintu atas & bawah terpisah menghadap -Z (atau +Z sesuai rot_y_deg)
	add_box(root, Vector3(0, 3.68, 0.98), Vector3(2.24, 1.56, 0.18), body_col.lightened(0.03), false, 0.0, 0.26, 0.18)
	add_box(root, Vector3(0, 1.48, 0.98), Vector3(2.24, 2.66, 0.18), body_col.lightened(0.03), false, 0.0, 0.26, 0.18)
	add_box(root, Vector3(0, 2.86, 1.0), Vector3(2.22, 0.08, 0.12), Color(0.32, 0.35, 0.38), false, 0.0, 0.45)
	# Gagang logam vertikal & dispenser kecil
	add_box_mat(root, Vector3(-0.86, 3.58, 1.14), Vector3(0.1, 0.88, 0.12), chrome, false)
	add_box_mat(root, Vector3(-0.86, 1.85, 1.14), Vector3(0.1, 1.15, 0.12), chrome, false)
	add_box(root, Vector3(0.38, 3.55, 1.08), Vector3(0.52, 0.72, 0.05), Color(0.24, 0.27, 0.3), false, 0.0, 0.35)
	return root


static func add_dining_set(parent: Node3D, pos: Vector3) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(4.8, 2.4, 3.6)
	col.shape = sh
	col.position = Vector3(0, 1.2, 0)
	root.add_child(col)

	var wood_mat := get_wood_plank_material(Color(0.54, 0.35, 0.2))
	add_box_mat(root, Vector3(0, 2.02, 0), Vector3(4.1, 0.22, 2.5), wood_mat, false)
	# Taplak meja kain + 4 piring & 2 gelas (shadow off untuk hemat FPS)
	add_box_mat(root, Vector3(0, 2.14, 0), Vector3(3.2, 0.03, 1.15), get_fabric_material(Color(0.94, 0.9, 0.82)), false, 0.0, false)
	for px in [-1.05, 1.05]:
		for pz in [-0.72, 0.72]:
			add_cylinder(root, Vector3(float(px), 2.16, float(pz)), 0.3, 0.24, 0.04, Color(0.96, 0.96, 0.95), false, 0.3, 0.0, false)
	add_cylinder(root, Vector3(-0.35, 2.25, 0.12), 0.1, 0.08, 0.22, Color(0.84, 0.36, 0.28), false, 0.35, 0.0, false)
	add_cylinder(root, Vector3(0.4, 2.25, -0.1), 0.1, 0.08, 0.22, Color(0.32, 0.62, 0.76), false, 0.35, 0.0, false)
	for lx in [-1.72, 1.72]:
		for lz in [-0.98, 0.98]:
			add_box_mat(root, Vector3(lx, 0.98, lz), Vector3(0.24, 1.96, 0.24), wood_mat, false)
	# 4 Kursi makan lengkap dengan 4 kaki + dudukan empuk + sandaran berbilah
	for cx in [-1.05, 1.05]:
		for side in [-1.0, 1.0]:
			var s_f: float = float(side)
			var cx_f: float = float(cx)
			var cz: float = s_f * 1.55
			add_box(root, Vector3(cx_f, 0.96, cz), Vector3(0.92, 0.14, 0.86), Color(0.86, 0.79, 0.67), false, 0.0, 0.82)
			for clx in [-0.36, 0.36]:
				for clz in [-0.34, 0.34]:
					add_box_mat(root, Vector3(cx_f + float(clx), 0.46, cz + float(clz)), Vector3(0.11, 0.92, 0.11), wood_mat, false)
			var back_z: float = cz + s_f * 0.38
			add_box_mat(root, Vector3(cx_f - 0.36, 1.56, back_z), Vector3(0.11, 1.15, 0.11), wood_mat, false)
			add_box_mat(root, Vector3(cx_f + 0.36, 1.56, back_z), Vector3(0.11, 1.15, 0.11), wood_mat, false)
			add_box_mat(root, Vector3(cx_f, 2.02, back_z), Vector3(0.84, 0.2, 0.12), wood_mat, false)
			add_box_mat(root, Vector3(cx_f, 1.6, back_z), Vector3(0.82, 0.16, 0.1), wood_mat, false)
	return root


static func add_bed(parent: Node3D, pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(4.2, 2.0, 5.4)
	col.shape = sh
	col.position = Vector3(0, 1.0, 0)
	root.add_child(col)

	var wood_mat := get_wood_plank_material(Color(0.5, 0.32, 0.18))
	add_box_mat(root, Vector3(0, 0.55, 0), Vector3(4.1, 0.85, 5.2), wood_mat, false)
	add_box(root, Vector3(0, 1.12, 0.2), Vector3(3.85, 0.45, 4.6), Color(0.89, 0.86, 0.8), false, 0.0, 0.88)
	add_box(root, Vector3(0, 1.2, 0.95), Vector3(3.9, 0.42, 3.0), Color(0.36, 0.58, 0.72), false, 0.0, 0.88)
	add_box_mat(root, Vector3(0, 1.55, -2.45), Vector3(4.2, 2.2, 0.32), wood_mat, false)
	add_box(root, Vector3(-0.95, 1.48, -1.65), Vector3(1.4, 0.34, 0.9), Color(0.92, 0.87, 0.77), false, 0.0, 0.9)
	add_box(root, Vector3(0.95, 1.48, -1.65), Vector3(1.4, 0.34, 0.9), Color(0.92, 0.87, 0.77), false, 0.0, 0.9)
	return root


static func add_bookshelf(parent: Node3D, pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(4.1, 4.2, 1.4)
	col.shape = sh
	col.position = Vector3(0, 2.1, 0)
	root.add_child(col)

	var wood_mat := get_wood_plank_material(Color(0.52, 0.34, 0.19))
	var dark_wood := get_wood_plank_material(Color(0.38, 0.24, 0.13))
	# Rangka rak bertingkat terbuka (kiri, kanan, belakang, atas, & 4 papan rak)
	add_box_mat(root, Vector3(-1.96, 2.1, 0), Vector3(0.18, 4.2, 1.32), wood_mat, false)
	add_box_mat(root, Vector3(1.96, 2.1, 0), Vector3(0.18, 4.2, 1.32), wood_mat, false)
	add_box_mat(root, Vector3(0, 2.1, -0.58), Vector3(4.0, 4.16, 0.14), dark_wood, false)
	var shelf_ys := [0.14, 1.12, 2.1, 3.08, 4.12]
	for sy in shelf_ys:
		add_box_mat(root, Vector3(0, sy, 0.0), Vector3(4.08, 0.14, 1.32), wood_mat, false)

	# Deretan buku warna-warni beda tinggi & ketebalan di 4 tingkat rak
	var book_colors := [
		Color(0.82, 0.28, 0.24), Color(0.24, 0.48, 0.74), Color(0.86, 0.68, 0.22),
		Color(0.28, 0.62, 0.36), Color(0.68, 0.34, 0.58), Color(0.88, 0.48, 0.22)
	]
	for row_idx in range(4):
		var base_y: float = float(shelf_ys[row_idx]) + 0.07
		var bx := -1.68
		var bi := 0
		while bx < 1.56:
			var bw := 0.2 + float((bi + row_idx) % 3) * 0.06
			var bh := 0.56 + float((bi * 2 + row_idx) % 4) * 0.09
			var bcol: Color = book_colors[(bi + row_idx * 2) % book_colors.size()]
			add_box(root, Vector3(bx + bw * 0.5, base_y + bh * 0.5, 0.12), Vector3(bw - 0.02, bh, 0.72), bcol, false, 0.0, 0.68, 0.0, false)
			bx += bw + 0.04
			bi += 1
	return root
