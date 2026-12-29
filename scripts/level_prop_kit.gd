extends RefCounted

const WATER_SHADER = preload("res://shaders/realistic_water.gdshader")
const WATER_VEIL_SHADER = preload("res://shaders/water_veil.gdshader")
const WOOD_FLOOR_SHADER = preload("res://shaders/interior/wood_floor.gdshader")
const TILE_SHADER = preload("res://shaders/interior/ceramic_tile.gdshader")
const RUG_SHADER = preload("res://shaders/interior/rug_fabric.gdshader")
const NatureKit = preload("res://scripts/visual/nature_kit.gd")

static var _mat_cache: Dictionary = {}
static var _tex_mat_cache: Dictionary = {}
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


## Tanah rumput dunia (tekstur detail + variasi makro). Lihat scripts/visual/nature_kit.gd
static func get_grass_material() -> Material:
	return NatureKit.ground_material()


static func get_asphalt_material() -> Material:
	return NatureKit.surface_material("asphalt", Color(1.0, 1.0, 1.0))


## Paving trotoar beton bersambungan
static func get_paving_material() -> Material:
	return NatureKit.surface_material("paving", Color(1.04, 1.02, 0.98))


static func get_stone_material(darker: bool = false) -> Material:
	if darker:
		return NatureKit.surface_material("stone", Color(1.02, 0.98, 0.9))
	return NatureKit.surface_material("stone", Color(1.28, 1.22, 1.1))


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


## Kulit kayu bertekstur (albedo + normal Quaternius CC0, triplanar object-space)
static func get_bark_material() -> Material:
	return NatureKit.kaykit_material(1)


## Dedaunan bertekstur (dipakai tanaman pot / mesh lama). Pagar semak memakai NatureKit.hedge_material().
static func get_pine_foliage_material(bright: bool = false) -> Material:
	var key := "foliage_%s" % str(bright)
	if _tex_mat_cache.has(key):
		return _tex_mat_cache[key]
	var m := NatureKit.kaykit_material(0).duplicate() as ShaderMaterial
	m.set_shader_parameter("leaf_tex_scale", 1.4)
	m.set_shader_parameter("wind_strength", 0.0)
	m.set_shader_parameter("flutter_strength", 0.0)
	if bright:
		m.set_shader_parameter("leaf_tint", Color(1.06, 1.06, 0.92))
	_tex_mat_cache[key] = m
	return m


static func get_wind_grass_material() -> ShaderMaterial:
	return NatureKit.grass_blade_material()


static func get_water_material() -> ShaderMaterial:
	if _water_mat == null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = WATER_SHADER
	return _water_mat


static func _shader_mat(key: String, shader: Shader, params: Dictionary) -> ShaderMaterial:
	if _tex_mat_cache.has(key):
		return _tex_mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = shader
	for k in params:
		m.set_shader_parameter(k, params[k])
	_tex_mat_cache[key] = m
	return m


## Lantai papan kayu interior (world-space, papan memanjang di sumbu Z)
static func get_wood_floor_material(light: Color = Color(0.56, 0.41, 0.27), dark: Color = Color(0.34, 0.23, 0.14)) -> ShaderMaterial:
	return _shader_mat("wood_floor_%s_%s" % [light.to_html(false), dark.to_html(false)], WOOD_FLOOR_SHADER,
		{"wood_light": light, "wood_dark": dark})


## Keramik lantai dengan nat, grid world 1 m
static func get_tile_material(color: Color) -> ShaderMaterial:
	return _shader_mat("tile_" + color.to_html(false), TILE_SHADER,
		{"tile_color": color, "grout_color": color.darkened(0.38)})


## Kain karpet tenun
static func get_rug_material(color: Color, size_xz: Vector2 = Vector2.ZERO) -> ShaderMaterial:
	var params := {"rug_color": color}
	var key := "rug_" + color.to_html(false)
	if size_xz != Vector2.ZERO:
		params["rug_half"] = size_xz * 0.5
		key += "_%.2fx%.2f" % [size_xz.x, size_xz.y]
	return _shader_mat(key, RUG_SHADER, params)


## Dipanggil oleh semua trap pohon di _ready(). Visual pohon kini dibangun oleh node TreeModel
## (scripts/visual/trap_tree_visual.gd); fungsi ini tetap menangani mesh primitif lama (bila ada)
## dan mengganti partikel kotak hijau menjadi daun sungguhan. Tidak menyentuh hitbox/timing.
static func apply_tree_textures(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name.begins_with("Trunk") or mi.name.begins_with("Root"):
			mi.material_override = get_bark_material()
		elif mi.name.begins_with("ConeBright") or mi.name.begins_with("CrownBright"):
			mi.material_override = get_pine_foliage_material(true)
		elif mi.name.begins_with("ConeDeep") or mi.name.begins_with("CrownDeep") or mi.name.begins_with("Crown"):
			mi.material_override = get_pine_foliage_material(false)
	for n in root.find_children("*", "CPUParticles3D", true, false):
		var p := n as CPUParticles3D
		var pname := String(p.name)
		if pname.begins_with("Leaf") or pname.begins_with("Trail") or pname.begins_with("Impact"):
			p.mesh = get_leaf_particle_mesh()
			p.angular_velocity_min = -280.0
			p.angular_velocity_max = 280.0
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func get_leaf_particle_mesh() -> Mesh:
	if _mat_cache.has("_leaf_particle_mesh"):
		return _mat_cache["_leaf_particle_mesh"]
	# Daun hijau kecil dua sisi (quad ber-alpha) untuk percikan daun saat pohon trap beraksi
	var qm := QuadMesh.new()
	qm.size = Vector2(0.26, 0.16)
	var m := StandardMaterial3D.new()
	m.albedo_texture = NatureKit.tex("res://assets/nature/quaternius/textures/Leaves_NormalTree_C.png")
	m.albedo_color = Color(1.0, 1.05, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.7
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.uv1_scale = Vector3(0.45, 0.45, 1.0)
	m.uv1_offset = Vector3(0.3, 0.32, 0.0)
	if m.albedo_texture == null:
		m.albedo_color = Color(0.36, 0.58, 0.2)
		m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	qm.material = m
	_mat_cache["_leaf_particle_mesh"] = qm
	return qm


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


static func add_trimmed_wall(parent: Node3D, pos: Vector3, size: Vector3, wall_tint: Color = Color(0.85, 0.79, 0.69), rot_y_deg: float = 0.0, wood_baseboard: bool = false, visual_top: float = 0.0, visual_openings: Array = [], wall_mat_override: Material = null) -> Node3D:
	# Dinding bertekstur plester halus + trim atas + baseboard kayu (interior) atau plinth batu (eksterior)
	# Opsi tambahan (semua default mati → Zone 1 identik):
	#   visual_top: puncak lapis visual tanpa collision (y dunia, parent di y 0)
	#   visual_openings: bukaan di lapis visual, Vector4(pusat sepanjang sumbu panjang dinding (lokal), lebar, y bawah, y atas)
	#   wall_mat_override: material dinding pengganti plester prosedural
	var wall_mat: Material = wall_mat_override if wall_mat_override != null else get_wall_plaster_material(wall_tint)
	var trim_mat := get_stone_material(false)
	var base_mat := get_wood_plank_material(Color(0.42, 0.27, 0.16)) if wood_baseboard else trim_mat
	var root := add_box_mat(parent, pos, size, wall_mat, true, rot_y_deg)
	add_box_mat(root, Vector3(0, size.y * 0.5 + 0.07, 0), Vector3(size.x + 0.14, 0.14, size.z + 0.14), trim_mat, false, 0.0, false)
	add_box_mat(root, Vector3(0, -size.y * 0.5 + 0.12, 0), Vector3(size.x + 0.1, 0.24, size.z + 0.1), base_mat, false, 0.0, false)
	# Lapis visual opsional (default mati, Zone 1 tidak berubah): dinding tanpa collision dari puncak
	# collider sampai visual_top (y dunia), setebal collider, ikut melempar bayangan.
	var collider_top := pos.y + size.y * 0.5
	if visual_top > collider_top + 0.01:
		if visual_openings.is_empty():
			var h := visual_top - collider_top
			var upper := add_box_mat(root, Vector3(0, size.y * 0.5 + h * 0.5, 0), Vector3(size.x, h, size.z), wall_mat, false, 0.0, true)
			upper.name = "Dinding_Visual"
		else:
			var upper_root := Node3D.new()
			upper_root.name = "Dinding_Visual"
			root.add_child(upper_root)
			_add_wall_visual_with_openings(upper_root, pos.y, size, collider_top, visual_top, visual_openings, wall_mat)
	return root


## Lapis visual dinding dipotong-potong di sekitar bukaan (tanpa collision, melempar bayangan).
static func _add_wall_visual_with_openings(holder: Node3D, center_y: float, size: Vector3, y_lo: float, y_hi: float, openings: Array, mat: Material) -> void:
	var along_x := size.x >= size.z
	var length := size.x if along_x else size.z
	var thick := size.z if along_x else size.x
	var ops := openings.duplicate()
	ops.sort_custom(func(p: Vector4, q: Vector4) -> bool: return p.x < q.x)
	var piece := func(a: float, b: float, ya: float, yb: float) -> void:
		if b - a < 0.01 or yb - ya < 0.01:
			return
		var c := (a + b) * 0.5
		var lp := Vector3(c, (ya + yb) * 0.5 - center_y, 0.0) if along_x else Vector3(0.0, (ya + yb) * 0.5 - center_y, c)
		var sz := Vector3(b - a, yb - ya, thick) if along_x else Vector3(thick, yb - ya, b - a)
		add_box_mat(holder, lp, sz, mat, false, 0.0, true)
	var cursor := -length * 0.5
	for op in ops:
		var o: Vector4 = op
		var a := clampf(o.x - o.y * 0.5, -length * 0.5, length * 0.5)
		var b := clampf(o.x + o.y * 0.5, -length * 0.5, length * 0.5)
		piece.call(cursor, a, y_lo, y_hi)
		piece.call(a, b, y_lo, clampf(o.z, y_lo, y_hi))
		piece.call(a, b, clampf(o.w, y_lo, y_hi), y_hi)
		cursor = b
	piece.call(cursor, length * 0.5, y_lo, y_hi)


## --- Material PBR interior Zone 3 (Poly Haven CC0); fallback prosedural bila file tidak ada ---
const INTERIOR_MAT_DIR := "res://assets/interior/materials/"


static func _load_tex_or_null(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Lantai kayu Zone 3: oak_wood_planks, triplanar dunia (1 ulangan = 3.6 m, skala 3x dari 1.2 m nyata).
## Mengembalikan null bila tekstur tidak ada → pemanggil memakai get_wood_floor_material().
static func get_interior_floor_material() -> Material:
	var key := "interior_floor_oak"
	if _tex_mat_cache.has(key):
		return _tex_mat_cache[key]
	var d := INTERIOR_MAT_DIR + "oak_wood_planks/oak_wood_planks_"
	var diff := _load_tex_or_null(d + "diff_2k.jpg")
	if diff == null:
		return null
	var m := ORMMaterial3D.new()
	m.albedo_texture = diff
	m.orm_texture = _load_tex_or_null(d + "arm_2k.jpg")
	var nor := _load_tex_or_null(d + "nor_gl_2k.jpg")
	if nor != null:
		m.normal_enabled = true
		m.normal_texture = nor
		m.normal_scale = 0.8
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 3.6
	m.uv1_triplanar_sharpness = 4.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_tex_mat_cache[key] = m
	return m


## Dinding interior Zone 3: beige_wall_001 (albedo tekstur nyaris polos, jadi warna = tint ruangan;
## relief dari normal + ARM). Fallback: get_wall_plaster_material(tint). Zone 1 tidak memakai ini.
static func get_interior_wall_material(tint: Color) -> Material:
	var key := "interior_wall_" + tint.to_html(false)
	if _tex_mat_cache.has(key):
		return _tex_mat_cache[key]
	var d := INTERIOR_MAT_DIR + "beige_wall_001/beige_wall_001_"
	var nor := _load_tex_or_null(d + "nor_gl_2k.jpg")
	var arm := _load_tex_or_null(d + "arm_2k.jpg")
	if nor == null or arm == null:
		return get_wall_plaster_material(tint)
	var m := ORMMaterial3D.new()
	m.albedo_color = tint
	m.orm_texture = arm
	m.normal_enabled = true
	m.normal_texture = nor
	m.normal_scale = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 4.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_tex_mat_cache[key] = m
	return m


## Muat scene model (glb/gltf) bila ada; bila tidak ada/gagal, panggil fallback (Callable → Node3D).
## Tidak pernah melempar error dan selalu mengembalikan Node3D (pemanggil yang memasang ke parent).
static func load_or_fallback(glb_path: String, fallback: Callable) -> Node3D:
	if glb_path != "" and ResourceLoader.exists(glb_path):
		var res := load(glb_path)
		if res is PackedScene:
			var inst := (res as PackedScene).instantiate()
			if inst is Node3D:
				return inst
			if inst != null:
				inst.free()
	if fallback.is_valid():
		var n: Variant = fallback.call()
		if n is Node3D:
			return n
	return Node3D.new()


## Skala seragam ~3x (dibatasi 2.5–3.5x, K2) untuk akar visual model. Jangan dipakai pada node
## yang memuat CollisionShape3D (Jolt menolak skala pada body); collider dibuat terpisah.
static func apply_visual_scale(visual_root: Node3D, factor: float = 3.0) -> void:
	var f := clampf(factor, 2.5, 3.5)
	if not visual_root.find_children("*", "CollisionShape3D", true, false).is_empty():
		push_warning("apply_visual_scale: '%s' memuat CollisionShape3D, skala tidak diterapkan" % visual_root.name)
		return
	visual_root.scale = Vector3.ONE * f


static func add_wall_painting(parent: Node3D, pos: Vector3, rot_y_deg: float = 0.0, art_color: Color = Color(0.32, 0.58, 0.72)) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)
	# Bingkai kayu berprofil (4 bilah membulat) + bibir emas dalam + kanvas lanskap minyak (shader)
	var frame_mat := SoftShapes.oak(Color(0.5, 0.32, 0.2), 0.8)
	var w := 1.9
	var h := 1.35
	var t := 0.15
	for bar in [[Vector3(0, (h - t) * 0.5, 0), Vector3(w, t, 0.1)], [Vector3(0, -(h - t) * 0.5, 0), Vector3(w, t, 0.1)],
			[Vector3((w - t) * 0.5, 0, 0), Vector3(t, h - 2.0 * t + 0.02, 0.1)], [Vector3(-(w - t) * 0.5, 0, 0), Vector3(t, h - 2.0 * t + 0.02, 0.1)]]:
		SoftShapes.mesh_instance(root, SoftShapes.rounded_box(bar[1], 0.035), frame_mat, bar[0] + Vector3(0, 0, 0.03), Vector3.ZERO, false)
	var gilt := SoftShapes.brass()
	var iw := w - 2.0 * t
	var ih := h - 2.0 * t
	for lip in [[Vector3(0, ih * 0.5, 0), Vector3(iw + 0.02, 0.03, 0.03)], [Vector3(0, -ih * 0.5, 0), Vector3(iw + 0.02, 0.03, 0.03)],
			[Vector3(iw * 0.5, 0, 0), Vector3(0.03, ih, 0.03)], [Vector3(-iw * 0.5, 0, 0), Vector3(0.03, ih, 0.03)]]:
		add_box_mat(root, lip[0] + Vector3(0, 0, 0.06), lip[1], gilt, false, 0.0, false)
	var canvas := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(iw, ih)
	canvas.mesh = qm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/painting_landscape.gdshader")
	var sky := art_color.lerp(Color(0.62, 0.66, 0.7), 0.45)
	sm.set_shader_parameter("sky_top", sky)
	sm.set_shader_parameter("sky_low", Color(0.93, 0.82, 0.64).lerp(art_color, 0.15))
	sm.set_shader_parameter("hill_far", sky.lerp(Color(0.55, 0.58, 0.58), 0.5))
	sm.set_shader_parameter("seed", fmod(absf(pos.x * 3.1 + pos.z * 1.7), 50.0))
	sm.set_shader_parameter("sun_pos", Vector2(0.25 + fmod(absf(pos.x + pos.z), 0.5), 0.3))
	canvas.material_override = sm
	canvas.position = Vector3(0, 0, 0.045)
	canvas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(canvas)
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


## Pohon dekorasi: model KayKit yang SAMA dengan pohon trap (pemain tetap tidak bisa membedakan
## mana pohon biasa dan mana yang jebakan). Collider batang identik dengan versi lama
## (silinder r 0.36, tinggi 2.4, di y 1.2 x skala).
const DECOR_TREE_MODELS := [
	["kay_Tree_1_A", 4.7], ["kay_Tree_4_B", 7.2], ["kay_Tree_1_B", 5.1], ["kay_Tree_1_C", 6.4], ["kay_Tree_4_A", 6.2],
]


static func add_tree(parent: Node3D, pos: Vector3, scale_val: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "DecorTree"
	root.position = pos
	root.scale = Vector3.ONE * scale_val
	parent.add_child(root)

	var body := StaticBody3D.new()
	body.position = Vector3(0, 1.2, 0)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.36
	shape.height = 2.4
	col.shape = shape
	body.add_child(col)
	root.add_child(body)

	# Pilih model deterministik dari posisi -> variasi tanpa copy-paste, tetap stabil tiap run
	var h := absi(int(pos.x * 7.0) * 31 + int(pos.z * 5.0) * 17)
	var pick: Array = DECOR_TREE_MODELS[h % DECOR_TREE_MODELS.size()]
	var model: String = pick[0]
	var mi := NatureKit.make_model(model, 1.0, float(h % 360) * 0.0174533, true)
	var mh := maxf(mi.mesh.get_aabb().end.y, 0.1)
	var k := (float(pick[1]) * (0.94 + float(h % 13) * 0.01)) / mh
	mi.scale = Vector3.ONE * k
	root.add_child(mi)
	return root


static func add_grass_tuft(parent: Node3D, pos: Vector3, scale_val: float = 1.0) -> Node3D:
	return add_grass_tufts_batch(parent, [pos], scale_val)


## Helper: satu MultiMeshInstance3D untuk sekumpulan transform satu model.
static func add_model_multimesh(parent: Node3D, model: String, xforms: Array, cast_shadow: bool = false, vis_range: float = 0.0) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "MM_" + model
	if xforms.is_empty():
		parent.add_child(mmi)
		return mmi
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = NatureKit.get_mesh(model)
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_range > 0.0:
		mmi.visibility_range_end = vis_range
		mmi.visibility_range_end_margin = 2.0
	parent.add_child(mmi)
	return mmi


static func _yaw_scale(yaw: float, sx: float, sy: float, sz: float) -> Basis:
	return Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sz))


static func add_grass_tufts_batch(parent: Node3D, positions: Array, scale_val: float = 1.0) -> Node3D:
	# Rumpun rumput tinggi bergoyang angin (helai prosedural instanced + tuft KayKit), shadow OFF.
	var holder := Node3D.new()
	holder.name = "GrassTufts"
	parent.add_child(holder)
	if positions.is_empty():
		return holder
	var blades: Array = []
	var tufts: Array = []
	var rng := RandomNumberGenerator.new()
	for pi in range(positions.size()):
		var base_pos: Vector3 = positions[pi]
		rng.seed = hash(Vector2i(int(base_pos.x * 10.0), int(base_pos.z * 10.0)))
		for k in range(5):
			var a := rng.randf() * TAU
			var r := rng.randf_range(0.0, 0.32) * scale_val
			var p := base_pos + Vector3(cos(a) * r, -0.01, sin(a) * r)
			var h := rng.randf_range(0.32, 0.52) * scale_val
			var w := rng.randf_range(0.9, 1.3) * scale_val
			blades.append(Transform3D(_yaw_scale(rng.randf() * TAU, w, h, w), p))
		if rng.randf() < 0.55:
			var s := rng.randf_range(0.4, 0.55) * scale_val
			tufts.append(Transform3D(_yaw_scale(rng.randf() * TAU, s, s, s), base_pos + Vector3(rng.randf_range(-0.15, 0.15), -0.02, rng.randf_range(-0.15, 0.15))))
	add_model_multimesh(holder, "grass_tall", blades, false, 40.0)
	add_model_multimesh(holder, "kay_Grass_2_B", tufts, false, 40.0)
	return holder


static func add_cobble_path_batch(parent: Node3D, positions: Array, path_radius: float = 1.25) -> Node3D:
	# Batu pijakan taman: model batu jalan Quaternius (CC0) bertekstur batu terpadu, tertanam rata di rumput.
	# Visual saja (tanpa collision) seperti versi lama; tinggi tetap rendah (~2-4 cm di atas tanah).
	var holder := Node3D.new()
	holder.name = "StonePath"
	parent.add_child(holder)
	if positions.is_empty():
		return holder

	var stone_offsets := [
		[Vector3(-0.34, 0.0, -0.26), 0.56, 14.0],
		[Vector3(0.38, 0.0, -0.20), 0.50, -16.0],
		[Vector3(-0.26, 0.0, 0.34), 0.52, 22.0],
		[Vector3(0.34, 0.0, 0.30), 0.48, -10.0],
		[Vector3(0.02, 0.0, 0.02), 0.44, 32.0],
	]
	var models := ["quat_RockPath_Round_Small_1", "quat_RockPath_Round_Small_2", "quat_RockPath_Round_Small_3"]
	var per_model: Dictionary = {}
	for m in models:
		per_model[m] = []
	var centers: Array = []
	for pi in range(positions.size()):
		var p: Vector3 = positions[pi]
		var rot_base := float((pi * 37) % 360)
		var base_rot := Basis(Vector3.UP, deg_to_rad(rot_base))
		for si in range(stone_offsets.size()):
			var off: Vector3 = base_rot * (stone_offsets[si][0] * (path_radius / 1.25))
			var sc: float = float(stone_offsets[si][1]) * (path_radius / 1.25) * 1.25
			var yaw := deg_to_rad(float(stone_offsets[si][2]) + rot_base)
			var model: String = models[(pi + si) % models.size()]
			# tinggi batu ~0.11 -> skala Y kecil supaya tetap rata seperti flagstone lama
			var xf := Transform3D(_yaw_scale(yaw, sc, 0.45, sc), Vector3(p.x + off.x, -0.015, p.z + off.z))
			(per_model[model] as Array).append(xf)
			centers.append(xf)
	var path_mat := get_path_stone_material()
	for m in models:
		var mmi := add_model_multimesh(holder, m, per_model[m], false, 0.0)
		mmi.material_override = path_mat
		# scatter rumput/bunga menjauh dari batu pijakan supaya jalur tetap terbaca
		mmi.set_meta("scatter_block_radius", 0.85 * (path_radius / 1.25))
	return holder


## Batu pijakan terang hangat (kontras jelas terhadap rumput, seperti versi lama yang krem)
static func get_path_stone_material() -> Material:
	if _tex_mat_cache.has("path_stone"):
		return _tex_mat_cache["path_stone"]
	var m := NatureKit.kaykit_material(2).duplicate() as ShaderMaterial
	m.set_shader_parameter("rock_tint", Color(1.55, 1.48, 1.34))
	m.set_shader_parameter("moss_amount", 0.12)
	m.set_shader_parameter("rock_tex_scale", 0.8)
	_tex_mat_cache["path_stone"] = m
	return m


static func add_flowers_batch(parent: Node3D, positions: Array) -> void:
	# Petak bunga: grup bunga Quaternius (CC0) + rumput, satu palet warna sore.
	if positions.is_empty():
		return
	add_grass_tufts_batch(parent, positions, 0.78)
	var flower_models := ["quat_Flower_3_Group", "quat_Flower_4_Group", "quat_Flower_3_Single", "quat_Flower_4_Single"]
	var per_model: Dictionary = {}
	for m in flower_models:
		per_model[m] = []
	var clover: Array = []
	for pi in range(positions.size()):
		var base_pos: Vector3 = positions[pi]
		for k in range(3):
			var m: String = flower_models[(pi + k) % flower_models.size()]
			var a := float(pi * 2.1 + k * 2.4)
			var off := Vector3(cos(a), 0.0, sin(a)) * (0.18 + 0.1 * float(k))
			var s := 0.2 + 0.03 * float((pi + k) % 3)
			(per_model[m] as Array).append(Transform3D(_yaw_scale(a * 1.3, s, s, s), base_pos + off + Vector3(0, -0.02, 0)))
		clover.append(Transform3D(_yaw_scale(float(pi), 0.35, 0.3, 0.35), base_pos + Vector3(0.1, -0.02, -0.12)))
	for m in flower_models:
		add_model_multimesh(parent, m, per_model[m], false, 45.0)
	add_model_multimesh(parent, "quat_Clover_1", clover, false, 40.0)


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
	# Collider kotak identik dengan versi lama; visual = semak rimbun membulat (shader hedge).
	var body := StaticBody3D.new()
	body.name = "Hedge"
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "HedgeMesh"
	var mesh := BoxMesh.new()
	mesh.size = size
	var seg := 0.3
	mesh.subdivide_width = clampi(int(size.x / seg), 2, 140)
	mesh.subdivide_height = clampi(int(size.y / seg), 2, 16)
	mesh.subdivide_depth = clampi(int(size.z / seg), 2, 140)
	mesh_inst.mesh = mesh
	mesh_inst.material_override = NatureKit.hedge_material(bright)
	mesh_inst.set_instance_shader_parameter("half_size", size * 0.5)
	mesh_inst.extra_cull_margin = 0.4
	body.add_child(mesh_inst)

	# Perpanjangan tak terlihat di atas pagar semak (total ±3.6 m): pagar = batas level. Kini benda di
	# dekatnya bisa dipanjat (mobil, bangku, pot), jadi kucing tidak boleh melompat keluar lewat atas semak.
	# Layer 2 khusus "batas pemain": kucing menabraknya, kamera (SpringArm mask 1) tidak.
	var cap_h := maxf(3.6 - size.y, 0.0)
	if cap_h > 0.0:
		var cap_body := StaticBody3D.new()
		cap_body.name = "HedgeCap"
		cap_body.collision_layer = 2
		cap_body.collision_mask = 0
		var cap := CollisionShape3D.new()
		var cap_sh := BoxShape3D.new()
		cap_sh.size = Vector3(size.x, cap_h, size.z)
		cap.shape = cap_sh
		cap.position = Vector3(0.0, size.y * 0.5 + cap_h * 0.5, 0.0)
		cap_body.add_child(cap)
		body.add_child(cap_body)

	body.position = pos
	parent.add_child(body)
	return body


## Batu taman ber-collider. Collider = CylinderShape3D(radius, height) di `center`, identik dengan
## add_cylinder_mat(..., with_collider=true) versi lama; hanya visualnya yang menjadi batu alami.
static func add_garden_boulder(parent: Node3D, center: Vector3, radius: float, height: float) -> Node3D:
	var body := StaticBody3D.new()
	body.name = "GardenBoulder"
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	col.shape = sh
	body.add_child(col)
	body.position = center
	parent.add_child(body)
	# Rock_2_C: ~1.3 x 1.33 x 1.3 -> diskalakan agar mengisi tapak collider
	var model := "kay_Rock_2_C"
	var mi := NatureKit.make_model(model, 1.0, center.x * 1.7 + center.z, true)
	var aabb := mi.mesh.get_aabb()
	var sx := (radius * 2.05) / maxf(aabb.size.x, 0.1)
	var sz := (radius * 2.05) / maxf(aabb.size.z, 0.1)
	var sy := (height * 1.05) / maxf(aabb.end.y, 0.1)
	mi.scale = Vector3(sx, sy, sz)
	mi.position = Vector3(0, -height * 0.5 - 0.02, 0)
	body.add_child(mi)
	# rumput & tanaman kecil di kaki batu
	var tuft := NatureKit.make_model("quat_Grass_Wispy_Short", 0.32, center.z, false)
	tuft.position = Vector3(radius * 0.75, -height * 0.5, radius * 0.4)
	body.add_child(tuft)
	return body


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

	add_car_colliders(car)
	add_car_visual(car, body_color)
	return car


## Collider mobil bertingkat mengikuti visual: bodi bawah (kap/bagasi 0.92 m, bisa dipanjat kucing)
## + kabin (atap 1.57 m, bisa dicapai dari kap). Dulu satu kotak 1.75 m yang tidak bisa dipanjat.
static func add_car_colliders(body: CollisionObject3D) -> void:
	var low := CollisionShape3D.new()
	var low_sh := BoxShape3D.new()
	low_sh.size = Vector3(2.12, 0.92, 4.3)
	low.shape = low_sh
	low.position = Vector3(0, 0.46, 0.04)
	body.add_child(low)
	var cab := CollisionShape3D.new()
	var cab_sh := BoxShape3D.new()
	cab_sh.size = Vector3(1.82, 0.65, 2.15)
	cab.shape = cab_sh
	cab.position = Vector3(0, 1.245, 0.18)
	body.add_child(cab)


## Visual mobil saja (tanpa collider); dipakai mobil parkir statis dan trap Mobil Alarm
static func add_car_visual(car: Node3D, body_color: Color) -> void:
	# Roughness per area: cat mobil mengilap ber-clearcoat, kaca licin, bumper & ban karet kusam
	var paint := get_car_paint(body_color)
	var paint_top := get_car_paint(body_color.lightened(0.06))
	var glass := get_mat(Color(0.22, 0.32, 0.42), 0.05, 0.4)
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


## Cat mobil: dasar semi-kilap + lapisan clearcoat sangat licin (pantulan probe lingkungan terbaca jelas)
static func get_car_paint(color: Color) -> StandardMaterial3D:
	var key := "carpaint_" + color.to_html(true)
	if _tex_mat_cache.has(key):
		return _tex_mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.34
	m.metallic = 0.3
	m.clearcoat_enabled = true
	m.clearcoat = 0.85
	m.clearcoat_roughness = 0.08
	_tex_mat_cache[key] = m
	return m


static func add_planter_pot(parent: Node3D, pos: Vector3) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	parent.add_child(root)
	# Collider setinggi bibir pot (0.84 m) agar kucing bisa naik ke pot; semak di atasnya visual saja
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.72
	sh.height = 0.84
	col.shape = sh
	col.position = Vector3(0, 0.42, 0)
	root.add_child(col)

	# Pot terakota bertekstur + bibir pot + tanah, ditanami semak bulat KayKit & bunga Quaternius
	var clay := get_terracotta_material()
	add_cylinder_mat(root, Vector3(0, 0.38, 0), 0.66, 0.5, 0.76, clay, false)
	add_cylinder_mat(root, Vector3(0, 0.78, 0), 0.72, 0.7, 0.1, clay, false)
	add_cylinder_mat(root, Vector3(0, 0.8, 0), 0.62, 0.62, 0.06, NatureKit.surface_material("dirt"), false, false)
	var bush := NatureKit.make_model("kay_Bush_1_D", 0.82, float(int(absf(pos.x * 13.0)) % 6), true)
	bush.position = Vector3(0, 0.74, 0)
	root.add_child(bush)
	var fl := NatureKit.make_model("quat_Flower_4_Group", 0.2, 0.7, false)
	fl.position = Vector3(0.28, 0.78, 0.22)
	root.add_child(fl)
	return root


static func get_terracotta_material() -> Material:
	if _tex_mat_cache.has("terracotta"):
		return _tex_mat_cache["terracotta"]
	var m := NatureKit.surface_material("stone", Color(1.35, 0.78, 0.52)).duplicate() as ShaderMaterial
	m.set_shader_parameter("tile_size", 1.4)
	m.set_shader_parameter("normal_strength", 0.45)
	m.set_shader_parameter("macro_contrast", 0.1)
	_tex_mat_cache["terracotta"] = m
	return m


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
	# Collider mengikuti visual: dudukan 0.5 m (bisa dipanjat) + sandaran tipis di belakang
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.2, 0.51, 0.6)
	col.shape = sh
	col.position = Vector3(0, 0.255, 0.0)
	root.add_child(col)
	var back := CollisionShape3D.new()
	var back_sh := BoxShape3D.new()
	back_sh.size = Vector3(2.2, 1.0, 0.16)
	back.shape = back_sh
	back.position = Vector3(0, 0.5, -0.32)
	root.add_child(back)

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
	# Satu petak bunga (versi tunggal dari add_flowers_batch)
	add_flowers_batch(parent, [pos + Vector3(0.01 * float(seed_offset), 0.0, 0.0)])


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
	veil_mesh.material = _shader_mat("water_veil", WATER_VEIL_SHADER, {"veil_height": veil_mesh.height})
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
	# Visual: kaki oak bubut + bantal linen tebal menggembung bertombol (tufted), warna diredam
	# agar sekeluarga dengan sofa kulit & kasur linen. Puncak visual ±0.525 ≈ collider 0.52.
	var wood := SoftShapes.oak(Color(0.62, 0.42, 0.28), 1.2)
	var tint := color.lerp(Color(0.55, 0.45, 0.36), 0.35).darkened(0.12)
	for lx in [-0.66, 0.66]:
		for lz in [-0.46, 0.46]:
			add_cylinder_mat(root, Vector3(float(lx), 0.09, float(lz)), 0.065, 0.045, 0.18, wood, false, false)
	var fab := SoftShapes.fabric(tint, 0.9)
	var cushion := SoftShapes.rounded_box(Vector3(1.64, 0.34, 1.24), 0.11, Vector3(0.015, 0.03, 0.015), 0.006, 7.0, 0.0, 6.0, pos.x)
	SoftShapes.mesh_instance(root, cushion, fab, Vector3(0, 0.33, 0))
	# Lis kayu tipis di bawah bantal
	add_box_mat(root, Vector3(0, 0.17, 0), Vector3(1.5, 0.05, 1.1), wood, false, 0.0, false)
	# Tombol tufting sedikit tenggelam di permukaan atas
	var button_col := tint.darkened(0.35)
	for bx in [-0.42, 0.0, 0.42]:
		for bz in [-0.26, 0.26]:
			add_sphere(root, Vector3(bx, 0.515, bz), 0.035, 0.05, button_col, 0.6, 0.0, false)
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
	# collider = badan visual (alas r 0,30 → badan 0,21): tidak lebih besar dari yang terlihat
	sh.radius = 0.24
	sh.height = 1.02
	col.shape = sh
	col.position = Vector3(0, 0.51, 0)
	root.add_child(col)
	var red := Color(0.86, 0.18, 0.16)
	add_cylinder(root, Vector3(0, 0.08, 0), 0.26, 0.30, 0.16, red, false, 0.45, 0.2)
	add_cylinder(root, Vector3(0, 0.48, 0), 0.19, 0.21, 0.72, red, false, 0.4, 0.25)
	add_sphere(root, Vector3(0, 0.88, 0), 0.21, 0.28, red, 0.4)
	add_cylinder(root, Vector3(0, 0.62, 0), 0.08, 0.08, 0.52, Color(0.8, 0.82, 0.85), false, 0.3, 0.6, false).rotation_degrees.z = 90.0
	# bibir flens, tutup moncong depan, mur segi lima di puncak: siluet hidran asli
	add_cylinder(root, Vector3(0, 0.17, 0), 0.24, 0.24, 0.04, red.darkened(0.2), false, 0.45, 0.2)
	add_cylinder(root, Vector3(0, 0.83, 0), 0.23, 0.23, 0.05, red.darkened(0.2), false, 0.45, 0.2)
	add_cylinder(root, Vector3(0, 0.55, 0.2), 0.1, 0.1, 0.1, red.darkened(0.15), false, 0.4, 0.25).rotation_degrees.x = 90.0
	add_cylinder(root, Vector3(0, 1.0, 0), 0.05, 0.06, 0.06, Color(0.8, 0.82, 0.85), false, 0.3, 0.6)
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
	_add_lily_pads(root, [Vector3(-radius * 0.4, 0.125, 0.35), Vector3(radius * 0.35, 0.125, -0.4)])
	# batu & tanaman di bibir kolam (visual saja)
	var rim_pts: Array = []
	for i in range(10):
		var a := TAU * float(i) / 10.0 + 0.2
		rim_pts.append(Vector3(cos(a), 0.0, sin(a)) * (radius + 0.3))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var rocks: Array = []
	var plants: Array = []
	for i in range(rim_pts.size()):
		var p: Vector3 = rim_pts[i]
		var s := rng.randf_range(0.45, 0.7)
		rocks.append(Transform3D(_yaw_scale(rng.randf() * TAU, s, s * 0.6, s), p + Vector3(0, -0.05, 0)))
		if i % 2 == 0:
			var ps := rng.randf_range(0.3, 0.4)
			plants.append(Transform3D(_yaw_scale(rng.randf() * TAU, ps, ps * 1.1, ps), p * 1.18))
	add_model_multimesh(root, "kay_Rock_2_B", rocks, true, 60.0)
	add_model_multimesh(root, "quat_Grass_Wispy_Short", plants, false, 45.0)
	return root


static func add_garden_lake(parent: Node3D, pos: Vector3, size_xz: Vector2 = Vector2(14.5, 11.5)) -> Node3D:
	# Danau taman luas dengan air shader realistis, tepian batu alam, daun teratai, & bunga teratai
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var stone_dark := get_stone_material(true)
	var water_mat := get_water_material()

	# Dasar danau gelap terlihat samar di balik air semi-transparan + permukaan air shader luas
	# warna lumpur berlumut: sisi box ini terlihat di sela batu tepi, jadi jangan abu-abu gelap
	add_box_mat(root, Vector3(0, 0.015, 0), Vector3(size_xz.x, 0.03, size_xz.y), get_mat(Color(0.23, 0.21, 0.13), 0.94), false, 0.0, false)
	add_box_mat(root, Vector3(0, 0.07, 0), Vector3(size_xz.x - 0.3, 0.04, size_xz.y - 0.3), water_mat, false, 0.0, false)

	# Pinggiran batu alam (model batu KayKit/Quaternius, visual saja seperti versi lama)
	var hx := size_xz.x * 0.5
	var hz := size_xz.y * 0.5
	var edge_pts: Array = []
	for i in range(13):
		var t := -1.0 + 2.0 * (float(i) / 12.0)
		edge_pts.append(Vector3(t * (hx - 0.2), 0.0, -hz + 0.1))
		edge_pts.append(Vector3(t * (hx - 0.2), 0.0, hz - 0.1))
	for j in range(9):
		var t := -0.85 + 1.7 * (float(j) / 8.0)
		edge_pts.append(Vector3(-hx + 0.1, 0.0, t * (hz - 0.2)))
		edge_pts.append(Vector3(hx - 0.1, 0.0, t * (hz - 0.2)))
	_add_shoreline(root, edge_pts, Vector2(hx, hz))

	# Daun teratai bertekstur & bunga teratai mengapung di permukaan danau
	var pads := [
		Vector3(-3.8, 0.105, -2.4), Vector3(-2.6, 0.105, -1.8), Vector3(-4.2, 0.105, 1.9),
		Vector3(0.8, 0.105, -3.1), Vector3(2.2, 0.105, 2.4), Vector3(3.6, 0.105, 1.6),
		Vector3(-0.6, 0.105, 0.9), Vector3(4.5, 0.105, -1.8)
	]
	_add_lily_pads(root, pads)
	return root


static func _add_lily_pads(root: Node3D, pads: Array) -> void:
	var pad_mat := get_pine_foliage_material(true)
	for idx in range(pads.size()):
		var pad_p: Vector3 = pads[idx]
		var r_pad := 0.36 + float(idx % 3) * 0.08
		var pad := add_cylinder_mat(root, pad_p, r_pad, r_pad, 0.03, pad_mat, false, false)
		pad.rotation.y = float(idx) * 1.3
		if idx % 3 == 0:
			var lotus := NatureKit.make_model("quat_Flower_3_Single", 0.12, float(idx), false)
			lotus.position = pad_p + Vector3(0.06, -0.08, 0.04)
			root.add_child(lotus)


## Tepi air: batu bulat KayKit + batu medium Quaternius, rumput tepi air, tanaman & semak rendah.
static func _add_shoreline(root: Node3D, pts: Array, half: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + pts.size()
	var rocks := {"kay_Rock_2_B": [], "kay_Rock_2_C": [], "quat_Rock_Medium_1": [], "quat_Rock_Medium_2": []}
	var rock_keys := rocks.keys()
	var reeds: Array = []
	var plants: Array = []
	var low_bush: Array = []
	for i in range(pts.size()):
		var p: Vector3 = pts[i]
		var key: String = rock_keys[i % rock_keys.size()]
		var s := rng.randf_range(0.55, 0.85) if key.begins_with("kay_") else rng.randf_range(0.2, 0.3)
		(rocks[key] as Array).append(Transform3D(_yaw_scale(rng.randf() * TAU, s, s * rng.randf_range(0.55, 0.8), s), p + Vector3(0, -0.06, 0)))
		# arah keluar dari danau -> tanaman di sisi darat batu
		var out := Vector3(signf(p.x) if absf(absf(p.x) - (half.x - 0.1)) < 0.3 else 0.0, 0.0, signf(p.z) if absf(absf(p.z) - (half.y - 0.1)) < 0.3 else 0.0).normalized()
		var land := p + out * rng.randf_range(0.55, 0.9) + Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.3, 0.3))
		var rs := rng.randf_range(0.32, 0.45)
		reeds.append(Transform3D(_yaw_scale(rng.randf() * TAU, rs, rs * 1.2, rs), land + Vector3(0, -0.02, 0)))
		if i % 2 == 0:
			var ps := rng.randf_range(0.35, 0.5)
			plants.append(Transform3D(_yaw_scale(rng.randf() * TAU, ps, ps, ps), land + out * 0.35))
		if i % 3 == 1:
			var bs := rng.randf_range(0.5, 0.7)
			low_bush.append(Transform3D(_yaw_scale(rng.randf() * TAU, bs, bs, bs), land + out * 0.6))
	for k in rocks.keys():
		add_model_multimesh(root, k, rocks[k], true, 80.0)
	add_model_multimesh(root, "quat_Grass_Wispy_Short", reeds, false, 50.0)
	add_model_multimesh(root, "quat_Plant_1", plants, false, 50.0)
	add_model_multimesh(root, "kay_Bush_3_A", low_bush, true, 60.0)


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

	# Pot keramik glasir terakota-krem berbibir tebal + alas tatakan, tanah gelap
	var glaze := SoftShapes.ceramic(Color(0.72, 0.46, 0.32))
	add_cylinder_mat(root, Vector3(0, 0.04, 0), 0.5, 0.52, 0.08, SoftShapes.ceramic(Color(0.5, 0.32, 0.22)), false, false)
	add_cylinder_mat(root, Vector3(0, 0.44, 0), 0.54, 0.4, 0.76, glaze, false)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.48
	tm.outer_radius = 0.6
	tm.rings = 32
	tm.ring_segments = 12
	rim.mesh = tm
	rim.material_override = glaze
	rim.position = Vector3(0, 0.82, 0)
	root.add_child(rim)
	add_cylinder(root, Vector3(0, 0.8, 0), 0.5, 0.5, 0.04, Color(0.2, 0.14, 0.1), false, 0.95, 0.0, false)

	# Tanaman karet (Ficus elastica): 3 batang miring dengan daun lonjong mengilap (MultiMesh)
	var stem_mat := SoftShapes.plain(Color(0.3, 0.22, 0.14), 0.8)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(pos.x) * 131.0 + absf(pos.z) * 71.0)
	var leaves: Array = []
	for si in 4:
		var ang := TAU * float(si) / 4.0 + rng.randf() * 0.8
		var tilt := rng.randf_range(0.12, 0.3)
		var dir := Vector3(sin(tilt) * cos(ang), cos(tilt), sin(tilt) * sin(ang))
		var stem_len := rng.randf_range(0.95, 1.25)
		var stem := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.018
		cm.bottom_radius = 0.035
		cm.height = stem_len
		cm.radial_segments = 8
		cm.rings = 1
		stem.mesh = cm
		stem.material_override = stem_mat
		var base := Vector3(cos(ang) * 0.1, 0.82, sin(ang) * 0.1)
		stem.transform = Transform3D(Basis(Quaternion(Vector3.UP, dir)), base + dir * stem_len * 0.5)
		root.add_child(stem)
		var n_leaf := rng.randi_range(13, 16)
		for li in n_leaf:
			var t := 0.18 + 0.82 * float(li) / float(n_leaf - 1)
			var p := base + dir * stem_len * t
			var yaw := float(li) * 2.4 + ang + rng.randf_range(-0.3, 0.3)
			var sz := lerpf(0.7, 0.46, t) * rng.randf_range(0.85, 1.1)
			var pitch := lerpf(0.35, -0.35, t) + rng.randf_range(-0.15, 0.15) # bawah merunduk, atas tegak
			var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis.from_scale(Vector3.ONE * sz)
			var leaf_col := Color(0.1, 0.2, 0.08).lerp(Color(0.17, 0.3, 0.11), t) * rng.randf_range(0.85, 1.1)
			leaf_col.a = 1.0
			leaves.append([Transform3D(b, p), leaf_col])
		# Pucuk daun muda menggulung di ujung batang
		leaves.append([Transform3D(Basis(Quaternion(Vector3.BACK, dir)) * Basis.from_scale(Vector3(0.5, 0.5, 0.18)), base + dir * stem_len), Color(0.42, 0.3, 0.16)])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = SoftShapes.leaf_mesh(0.56, 0.24)
	mm.instance_count = leaves.size()
	for i in leaves.size():
		mm.set_instance_transform(i, leaves[i][0])
		mm.set_instance_color(i, leaves[i][1])
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.vertex_color_use_as_albedo = true
	leaf_mat.roughness = 0.38
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf_mat.backlight_enabled = true
	leaf_mat.backlight = Color(0.12, 0.2, 0.06)
	leaf_mat.clearcoat_enabled = true
	leaf_mat.clearcoat = 0.4
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "DaunFicus"
	mmi.multimesh = mm
	mmi.material_override = leaf_mat
	root.add_child(mmi)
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

	var brass := SoftShapes.brass()
	# Kap linen hangat: tekstur kain + cahaya tembus (emisi lembut) agar terbaca menyala
	var shade := SoftShapes.fabric(Color(0.96, 0.88, 0.72), 0.5).duplicate() as BaseMaterial3D
	shade.emission_enabled = true
	shade.emission = Color(1.0, 0.82, 0.55)
	shade.emission_energy_multiplier = 0.55
	shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Alas berundak, tiang dengan cincin bubut, leher & finial kuningan
	add_cylinder_mat(root, Vector3(0, 0.04, 0), 0.4, 0.42, 0.08, SoftShapes.plain(Color(0.14, 0.11, 0.09), 0.4), false)
	add_cylinder_mat(root, Vector3(0, 0.11, 0), 0.26, 0.36, 0.08, brass, false)
	add_cylinder_mat(root, Vector3(0, 1.4, 0), 0.04, 0.05, 2.56, brass, false)
	for ry in [0.22, 1.1, 2.0]:
		add_sphere(root, Vector3(0, ry, 0), 0.075, 0.1, Color(0.8, 0.62, 0.32), 0.28, 0.0, false)
	add_cylinder_mat(root, Vector3(0, 2.74, 0), 0.03, 0.03, 0.34, brass, false, false)
	add_cylinder_mat(root, Vector3(0, 2.86, 0), 0.34, 0.5, 0.62, shade, false)
	for t_y in [2.55, 3.17]:
		var trim := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.33 if t_y > 3.0 else 0.49
		tm.outer_radius = tm.inner_radius + 0.025
		trim.mesh = tm
		trim.material_override = brass
		trim.position = Vector3(0, t_y, 0)
		trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(trim)
	add_sphere(root, Vector3(0, 3.24, 0), 0.05, 0.1, Color(0.8, 0.62, 0.32), 0.28, 0.0, false)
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
	var inner_size := size - Vector2(1.1, 1.1)
	var center_size := size * 0.45
	add_box_mat(parent, Vector3(pos.x, 0.015, pos.z), Vector3(size.x, 0.025, size.y), get_rug_material(outer_col, size), false, 0.0, false)
	add_box_mat(parent, Vector3(pos.x, 0.022, pos.z), Vector3(inner_size.x, 0.02, inner_size.y), get_rug_material(inner_col, inner_size), false, 0.0, false)
	add_box_mat(parent, Vector3(pos.x, 0.028, pos.z), Vector3(center_size.x, 0.018, center_size.y), get_rug_material(outer_col.lightened(0.12), center_size), false, 0.0, false)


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

	# Oak PBR sekeluarga dengan meja kopi & kasur; gagang kuningan (bukan krom dingin)
	var wood := SoftShapes.oak(Color(0.72, 0.5, 0.34))
	var dark_wood := SoftShapes.oak(Color(0.5, 0.33, 0.22))
	var chrome := SoftShapes.brass()
	# Kaki meja TV & kabinet berlaci dengan gagang logam
	for lx in [-2.2, 2.2]:
		for lz in [-0.52, 0.52]:
			add_cylinder_mat(root, Vector3(lx, 0.14, lz), 0.08, 0.06, 0.28, dark_wood, false)
	add_box_mat(root, Vector3(0, 0.32, 0), Vector3(5.0, 0.14, 1.42), wood, false)
	SoftShapes.mesh_instance(root, SoftShapes.rounded_box(Vector3(5.1, 0.16, 1.48), 0.05), wood, Vector3(0, 1.18, 0))
	for sx in [-2.42, -0.82, 0.82, 2.42]:
		add_box_mat(root, Vector3(sx, 0.75, 0), Vector3(0.14, 0.78, 1.36), dark_wood, false)
	add_box_mat(root, Vector3(0, 0.75, -0.66), Vector3(4.9, 0.78, 0.08), dark_wood, false)
	# 2 Laci kiri-kanan + gagang krom
	for dx in [-1.62, 1.62]:
		add_box_mat(root, Vector3(dx, 0.75, 0.66), Vector3(1.42, 0.66, 0.08), wood, false, 0.0, false)
		add_box_mat(root, Vector3(dx, 0.78, 0.72), Vector3(0.42, 0.06, 0.08), chrome, false, 0.0, false)
	# Konsol mini & pajangan vas + speaker (shadow off untuk detail kecil)
	add_box(root, Vector3(0, 0.5, 0.05), Vector3(1.15, 0.2, 0.75), Color(0.15, 0.16, 0.19), false, 0.0, 0.35, 0.4, false)
	add_cylinder_mat(root, Vector3(-2.1, 1.52, 0.15), 0.18, 0.14, 0.52, SoftShapes.ceramic(Color(0.56, 0.62, 0.52)), false, false)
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
