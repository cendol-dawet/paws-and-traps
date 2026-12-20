@tool
extends RefCounted
## Pustaka alam terpadu: memuat model KayKit / Quaternius (GLB), memasang material & shader
## bersama (satu palet sore), dan menyediakan pengganti prosedural bila model gagal dimuat.
## Semua fungsi statis + cache, jadi aman dipanggil dari zona mana pun dan dari pohon trap.
##
## Prinsip: game TIDAK bergantung pada file eksternal. Jika GLB/tekstur hilang atau gagal
## import, get_mesh() mengembalikan mesh prosedural yang memakai shader yang sama.

const KAYKIT_DIR := "res://assets/nature/kaykit/"
const QUAT_DIR := "res://assets/nature/quaternius/"
const QUAT_TEX := "res://assets/nature/quaternius/textures/"
const TEX := "res://assets/textures/"

const SH_KAYKIT = preload("res://shaders/nature/kaykit_nature.gdshader")
const SH_CARD = preload("res://shaders/nature/foliage_card.gdshader")
const SH_GROUND = preload("res://shaders/nature/ground_terrain.gdshader")
const SH_SURFACE = preload("res://shaders/nature/world_surface.gdshader")
const SH_HEDGE = preload("res://shaders/nature/hedge.gdshader")
const SH_GRASS = preload("res://shaders/wind_grass.gdshader")

static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var _failed_models: Dictionary = {}


# ------------------------------------------------------------------ util
static func tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_tex_cache[path] = t
	return t


static func _set_tex(mat: ShaderMaterial, param: String, path: String) -> void:
	var t := tex(path)
	if t != null:
		mat.set_shader_parameter(param, t)


static func macro_noise() -> Texture2D:
	return tex(TEX + "common/macro_noise.png")


# ------------------------------------------------------------------ materials
## Material utama KayKit (pohon, semak, batu, rumput tuft) - satu instance dipakai semua model.
static func kaykit_material(force_class: int = -1) -> ShaderMaterial:
	var key := "kaykit_%d" % force_class
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = SH_KAYKIT
	m.set_shader_parameter("force_class", force_class)
	_set_tex(m, "leaf_albedo", TEX + "nature/leaf_canopy_albedo.png")
	_set_tex(m, "leaf_normal", TEX + "nature/leaf_canopy_normal.png")
	_set_tex(m, "leaf_rough", TEX + "nature/leaf_canopy_rough.png")
	_set_tex(m, "bark_albedo", TEX + "nature/bark_albedo.png")
	_set_tex(m, "bark_normal", TEX + "nature/bark_normal.png")
	_set_tex(m, "rock_albedo", TEX + "nature/rock_albedo.png")
	_set_tex(m, "rock_normal", TEX + "nature/rock_normal.png")
	_set_tex(m, "rock_rough", TEX + "nature/rock_rough.png")
	m.set_shader_parameter("macro_noise", macro_noise())
	_mat_cache[key] = m
	return m


## Varian KayKit untuk pohon trap: angin lebih kecil supaya visual tetap rapat dengan hitbox.
static func kaykit_trap_material() -> ShaderMaterial:
	if _mat_cache.has("kaykit_trap"):
		return _mat_cache["kaykit_trap"]
	var m := kaykit_material(-1).duplicate() as ShaderMaterial
	m.set_shader_parameter("wind_strength", 0.035)
	m.set_shader_parameter("flutter_strength", 0.008)
	_mat_cache["kaykit_trap"] = m
	return m


## Kartu daun/bunga ber-alpha (Quaternius): shader kustom dengan tint palet sore, variasi rona
## per instance, angin halus, dan tembus cahaya. (Driver Windows proyek = Vulkan; shader ini
## pernah memicu DEVICE_REMOVED di D3D12 pada Intel Iris Xe.)
static func card_material(albedo_path: String, tint: Color = Color.WHITE, wind: float = 0.035, ref_h: float = 1.2, sat: float = 1.0, bright: float = 1.0, hue_var: float = 0.4) -> Material:
	var key := "card_%s_%s_%.3f_%.2f_%.2f_%.2f" % [albedo_path, tint.to_html(false), wind, ref_h, sat, bright]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var albedo := tex(albedo_path)
	if albedo == null:
		# fallback bila tekstur hilang: daun hijau polos tanpa alpha
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(0.36, 0.56, 0.2)
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_cache[key] = fm
		return fm
	var m := ShaderMaterial.new()
	m.shader = SH_CARD
	m.set_shader_parameter("albedo_tex", albedo)
	_set_tex(m, "detail_normal", TEX + "nature/leaf_canopy_normal.png")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("wind_strength", wind)
	m.set_shader_parameter("wind_ref_height", ref_h)
	m.set_shader_parameter("saturation", sat)
	m.set_shader_parameter("brightness", bright)
	m.set_shader_parameter("hue_variation", hue_var)
	_mat_cache[key] = m
	return m


static func grass_blade_material() -> ShaderMaterial:
	if _mat_cache.has("grass_blades"):
		return _mat_cache["grass_blades"]
	var m := ShaderMaterial.new()
	m.shader = SH_GRASS
	m.set_shader_parameter("macro_noise", macro_noise())
	_mat_cache["grass_blades"] = m
	return m


static func ground_material() -> ShaderMaterial:
	if _mat_cache.has("ground"):
		return _mat_cache["ground"]
	var m := ShaderMaterial.new()
	m.shader = SH_GROUND
	_set_tex(m, "grass_albedo", TEX + "ground/grass_ground_albedo.png")
	_set_tex(m, "grass_normal", TEX + "ground/grass_ground_normal.png")
	_set_tex(m, "grass_rough", TEX + "ground/grass_ground_rough.png")
	_set_tex(m, "dirt_albedo", TEX + "ground/dirt_albedo.png")
	_set_tex(m, "dirt_normal", TEX + "ground/dirt_normal.png")
	m.set_shader_parameter("macro_noise", macro_noise())
	_mat_cache["ground"] = m
	return m


static func surface_material(kind: String, tint: Color = Color.WHITE) -> ShaderMaterial:
	var key := "surf_%s_%s" % [kind, tint.to_html(false)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = SH_SURFACE
	m.set_shader_parameter("macro_noise", macro_noise())
	m.set_shader_parameter("tint", tint)
	match kind:
		"asphalt":
			_set_tex(m, "albedo_tex", TEX + "street/asphalt_albedo.png")
			_set_tex(m, "normal_tex", TEX + "street/asphalt_normal.png")
			_set_tex(m, "rough_tex", TEX + "street/asphalt_rough.png")
			m.set_shader_parameter("tile_size", 3.6)
			m.set_shader_parameter("macro_contrast", 0.26)
			m.set_shader_parameter("specular_amount", 0.35)
		"paving":
			_set_tex(m, "albedo_tex", TEX + "street/paving_albedo.png")
			_set_tex(m, "normal_tex", TEX + "street/paving_normal.png")
			_set_tex(m, "rough_tex", TEX + "street/paving_rough.png")
			m.set_shader_parameter("tile_size", 1.8)
			m.set_shader_parameter("second_sample", false)
			m.set_shader_parameter("macro_contrast", 0.16)
		"stone":
			_set_tex(m, "albedo_tex", TEX + "nature/rock_albedo.png")
			_set_tex(m, "normal_tex", TEX + "nature/rock_normal.png")
			_set_tex(m, "rough_tex", TEX + "nature/rock_rough.png")
			m.set_shader_parameter("tile_size", 2.2)
			m.set_shader_parameter("macro_contrast", 0.2)
			m.set_shader_parameter("tri_sharpness", 4.0)
		"dirt":
			_set_tex(m, "albedo_tex", TEX + "ground/dirt_albedo.png")
			_set_tex(m, "normal_tex", TEX + "ground/dirt_normal.png")
			_set_tex(m, "rough_tex", TEX + "ground/dirt_rough.png")
			m.set_shader_parameter("tile_size", 1.4)
	_mat_cache[key] = m
	return m


static func hedge_material(bright: bool = false) -> ShaderMaterial:
	var key := "hedge_%s" % str(bright)
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = SH_HEDGE
	_set_tex(m, "leaf_albedo", TEX + "nature/hedge_albedo.png")
	_set_tex(m, "leaf_normal", TEX + "nature/hedge_normal.png")
	m.set_shader_parameter("macro_noise", macro_noise())
	if bright:
		m.set_shader_parameter("tint", Color(1.08, 1.06, 0.92))
	_mat_cache[key] = m
	return m


static func mushroom_material() -> StandardMaterial3D:
	if _mat_cache.has("mushroom"):
		return _mat_cache["mushroom"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(QUAT_TEX + "Mushrooms.png")
	m.roughness = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_cache["mushroom"] = m
	return m


static func _material_for_surface(model: String, mat_name: String) -> Material:
	var n := mat_name.to_lower()
	if model.begins_with("kay_"):
		return kaykit_material(-1)
	if n.begins_with("leaves_normaltree") or n.begins_with("leaves_twistedtree"):
		return card_material(QUAT_TEX + "Leaves_NormalTree_C.png", Color(1.0, 1.02, 0.86), 0.05, 4.0, 1.0, 1.08)
	if n == "leaves":
		return card_material(QUAT_TEX + "Leaves.png", Color(1.0, 1.0, 0.9), 0.03, 1.0, 0.92, 1.0)
	if n == "flowers":
		return card_material(QUAT_TEX + "Flowers.png", Color(1.0, 0.97, 0.92), 0.03, 1.0, 0.95, 1.05, 0.15)
	if n == "grass":
		return card_material(QUAT_TEX + "Grass.png", Color(0.9, 1.0, 0.75), 0.05, 0.9, 0.85, 1.0)
	if n == "mushrooms":
		return mushroom_material()
	if n.begins_with("bark"):
		return kaykit_material(1)
	# PathRocks, Rocks, lain-lain -> batu triplanar terpadu
	return kaykit_material(2)


# ------------------------------------------------------------------ meshes
## Nama model: "kay_Tree_1_A", "quat_Flower_3_Group", atau "grass_lawn"/"grass_tall" (prosedural).
static func get_mesh(model: String) -> Mesh:
	if _mesh_cache.has(model):
		return _mesh_cache[model]
	var mesh: Mesh = null
	if model.begins_with("grass_"):
		mesh = build_grass_clump(model == "grass_tall")
	elif model.begins_with("leaf_litter"):
		mesh = build_leaf_litter_quad()
	else:
		mesh = _load_model_mesh(model)
		if mesh == null:
			mesh = _fallback_mesh(model)
	_mesh_cache[model] = mesh
	return mesh


static func model_available(model: String) -> bool:
	get_mesh(model)
	return not _failed_models.has(model)


static func _model_path(model: String) -> String:
	if model.begins_with("kay_"):
		return KAYKIT_DIR + model.substr(4) + ".glb"
	if model.begins_with("quat_"):
		return QUAT_DIR + model.substr(5) + ".glb"
	return ""


static func _load_model_mesh(model: String) -> Mesh:
	var path := _model_path(model)
	if path == "" or not ResourceLoader.exists(path):
		_failed_models[model] = true
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		_failed_models[model] = true
		return null
	var inst := ps.instantiate()
	var src: Mesh = null
	var mi_list := inst.find_children("*", "MeshInstance3D", true, false)
	if inst is MeshInstance3D:
		mi_list.insert(0, inst)
	for n in mi_list:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			src = mi.mesh
			break
	inst.free()
	if src == null:
		_failed_models[model] = true
		return null
	var mesh := src.duplicate() as Mesh
	for s in range(mesh.get_surface_count()):
		var sm := mesh.surface_get_material(s)
		var sname := sm.resource_name if sm != null else ""
		mesh.surface_set_material(s, _material_for_surface(model, sname))
	return mesh


## Node model siap pakai (MeshInstance3D) dengan skala & rotasi.
static func make_model(model: String, scale_val: float = 1.0, yaw: float = 0.0, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = model
	mi.mesh = get_mesh(model)
	mi.scale = Vector3.ONE * scale_val
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func mesh_height(model: String) -> float:
	var m := get_mesh(model)
	return m.get_aabb().end.y if m != null else 1.0


# ------------------------------------------------------------------ procedural meshes
static func build_grass_clump(tall: bool) -> ArrayMesh:
	## Rumpun helai rumput melengkung (tinggi 1.0 lokal, diskalakan per instance).
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331 if tall else 1337
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades := 9 if tall else 13
	var segs := 4
	for b in range(blades):
		var ang := rng.randf() * TAU
		var r := rng.randf_range(0.0, 0.16 if tall else 0.3)
		var base := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		var yaw := rng.randf() * TAU
		var face := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-face.z, 0.0, face.x)
		var lean_dir := (base.normalized() if r > 0.01 else face) * rng.randf_range(0.15, 0.45 if tall else 0.7)
		var h := rng.randf_range(0.7, 1.0) if tall else rng.randf_range(0.45, 1.0)
		var w := rng.randf_range(0.035, 0.05) if tall else rng.randf_range(0.03, 0.05)
		var col := Color(rng.randf(), rng.randf(), 0.0, 1.0)
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		for s in range(segs + 1):
			var t := float(s) / float(segs)
			var bend := lean_dir * (t * t) * h
			var center := base + Vector3(0.0, t * h, 0.0) + bend
			var hw := w * (1.0 - t * 0.92)
			var pl := center - side * hw
			var pr := center + side * hw
			if s > 0:
				var nrm := (face + Vector3(0, 0.6, 0)).normalized()
				st.set_color(col)
				var t0 := float(s - 1) / float(segs)
				for v in [[prev_l, 0.0, t0], [prev_r, 1.0, t0], [pr, 1.0, t], [prev_l, 0.0, t0], [pr, 1.0, t], [pl, 0.0, t]]:
					st.set_normal(nrm)
					st.set_color(col)
					st.set_uv(Vector2(v[1], v[2]))
					st.add_vertex(v[0])
			prev_l = pl
			prev_r = pr
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, grass_blade_material())
	return mesh


static func build_leaf_litter_quad() -> ArrayMesh:
	## Daun gugur tergeletak (dua daun kecil bersilang hampir rata tanah).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads := [[Vector3(0, 0.01, 0), 0.0, 0.16], [Vector3(0.09, 0.012, 0.05), 1.2, 0.13]]
	for q in quads:
		var c: Vector3 = q[0]
		var a: float = q[1]
		var s: float = q[2]
		var dx := Vector3(cos(a), 0.0, sin(a)) * s
		var dz := Vector3(-sin(a), 0.0, cos(a)) * s * 0.55
		var corners := [c - dx - dz, c + dx - dz, c + dx + dz, c - dx + dz]
		var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uvs[idx])
			st.add_vertex(corners[idx] + Vector3(0, 0.004 * float(idx % 2), 0))
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = _leaf_litter_texture()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.8
	m.vertex_color_use_as_albedo = false
	mesh.surface_set_material(0, m)
	return mesh


static func _leaf_litter_texture() -> Texture2D:
	if _tex_cache.has("_litter"):
		return _tex_cache["_litter"]
	# Daun kering kecil digambar prosedural (64x64) - tidak butuh file eksternal
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var u := (float(x) - 31.5) / 31.5
			var v := (float(y) - 31.5) / 31.5
			var prof := sqrt(maxf(0.0, 1.0 - u * u)) * 0.55
			var inside := absf(v) < prof
			if inside:
				var vein := 1.0 - clampf(absf(v) / 0.05, 0.0, 1.0)
				var c := Color(0.72, 0.46, 0.18).lerp(Color(0.86, 0.62, 0.22), (u + 1.0) * 0.5)
				c = c.lerp(Color(0.95, 0.78, 0.4), vein * 0.5)
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex_cache["_litter"] = t
	return t


# ------------------------------------------------------------------ fallback procedural (bila GLB gagal)
static func _fallback_mesh(model: String) -> Mesh:
	push_warning("NatureKit: model '%s' tidak tersedia, memakai fallback prosedural." % model)
	var m := model.to_lower()
	var seed_val := absi(hash(model))
	if m.contains("tree"):
		var tall := m.contains("tree_4") or m.contains("commontree_3")
		var big := m.ends_with("_c") or m.contains("commontree")
		return build_procedural_tree(seed_val, 7.0 if tall else (6.5 if big else 4.6), 1.3 if tall else (2.2 if big else 1.6), tall)
	if m.contains("bush") or m.contains("fern") or m.contains("plant") or m.contains("clover"):
		return build_procedural_bush(seed_val, 0.9 if m.contains("_b") else 1.3)
	if m.contains("rock") or m.contains("pebble") or m.contains("rockpath"):
		var flat := m.contains("rockpath") or m.contains("pebble")
		return build_procedural_rock(seed_val, 0.55 if flat else 0.9, 0.18 if flat else 0.75)
	if m.contains("flower"):
		return build_procedural_flower(seed_val)
	if m.contains("grass"):
		return build_grass_clump(true)
	return build_procedural_bush(seed_val, 0.8)


## UV pita atlas: daun v=0..0.25, kulit kayu v=0.25..0.5, batu v=0.5..0.75
static func _band_uv(cls: int, shade: float) -> Vector2:
	return Vector2(0.06, (float(cls) + clampf(1.0 - shade, 0.02, 0.98)) * 0.25)


static func _add_blob(st: SurfaceTool, center: Vector3, radius: Vector3, cls: int, rng: RandomNumberGenerator, lumpy: float, rings: int = 8, segs: int = 12) -> void:
	var verts: Array = []
	for r in range(rings + 1):
		var phi := PI * float(r) / float(rings)
		var row: Array = []
		for s in range(segs + 1):
			var th := TAU * float(s % segs) / float(segs)
			var dir := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			var n := 1.0 + (sin(dir.x * 5.1 + float(rng.seed % 7)) * cos(dir.z * 4.3) + sin(dir.y * 6.7)) * lumpy * 0.5
			row.append(dir * radius * n)
		verts.append(row)
	for r in range(rings):
		for s in range(segs):
			var quad := [verts[r][s], verts[r][s + 1], verts[r + 1][s + 1], verts[r + 1][s]]
			for idx in [0, 1, 2, 0, 2, 3]:
				var p: Vector3 = quad[idx]
				var shade := clampf(0.5 + p.y / maxf(radius.y, 0.01) * 0.5, 0.0, 1.0)
				st.set_uv(_band_uv(cls, shade))
				st.set_normal(p.normalized())
				st.add_vertex(center + p)


static func _add_tube(st: SurfaceTool, pts: Array, radii: Array, cls: int, sides: int = 8) -> void:
	for i in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var dir := (b - a).normalized()
		var side := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(dir).normalized()
		for s in range(sides):
			var t0 := TAU * float(s) / float(sides)
			var t1 := TAU * float(s + 1) / float(sides)
			var n0 := side * cos(t0) + up * sin(t0)
			var n1 := side * cos(t1) + up * sin(t1)
			var ra: float = radii[i]
			var rb: float = radii[i + 1]
			var shade_a := 1.0 - float(i) / float(pts.size())
			var shade_b := 1.0 - float(i + 1) / float(pts.size())
			var quad := [[a + n0 * ra, n0, shade_a], [a + n1 * ra, n1, shade_a], [b + n1 * rb, n1, shade_b], [b + n0 * rb, n0, shade_b]]
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_uv(_band_uv(cls, 1.0 - quad[idx][2] * 0.6))
				st.set_normal(quad[idx][1])
				st.add_vertex(quad[idx][0])


static func build_procedural_tree(seed_val: int, height: float, canopy_r: float, conical: bool = false) -> ArrayMesh:
	## Pohon berbatang melengkung + tajuk berlapis dari beberapa massa daun.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk_h := height * (0.55 if conical else 0.45)
	var bend := Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.3, 0.3))
	var pts: Array = []
	var radii: Array = []
	for i in range(7):
		var t := float(i) / 6.0
		pts.append(Vector3(0, t * trunk_h, 0) + bend * sin(t * PI * 0.9))
		radii.append(lerpf(0.36, 0.14, pow(t, 0.7)) * (1.35 if i == 0 else 1.0))
	_add_tube(st, pts, radii, 1)
	var top: Vector3 = pts[pts.size() - 1]
	if conical:
		for k in range(4):
			var y := trunk_h * 0.55 + float(k) * (height - trunk_h * 0.55) / 4.2
			var rr := canopy_r * (1.0 - float(k) * 0.2)
			_add_blob(st, Vector3(top.x, y + rr * 0.35, top.z), Vector3(rr, rr * 0.62, rr), 0, rng, 0.12)
	else:
		_add_blob(st, top + Vector3(0, canopy_r * 0.55, 0), Vector3(canopy_r, canopy_r * 0.86, canopy_r), 0, rng, 0.1, 10, 14)
		for k in range(5):
			var a := TAU * float(k) / 5.0 + rng.randf() * 0.6
			var off := Vector3(cos(a), rng.randf_range(-0.25, 0.35), sin(a)) * canopy_r * 0.72
			var rr := canopy_r * rng.randf_range(0.48, 0.66)
			_add_blob(st, top + Vector3(0, canopy_r * 0.45, 0) + off, Vector3(rr, rr * 0.85, rr), 0, rng, 0.12)
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, kaykit_material(-1))
	return mesh


static func build_procedural_bush(seed_val: int, size: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 4
	for k in range(n):
		var a := TAU * float(k) / float(n) + rng.randf() * 0.8
		var r := size * rng.randf_range(0.35, 0.5)
		var off := Vector3(cos(a), 0.0, sin(a)) * size * 0.32 if k > 0 else Vector3.ZERO
		_add_blob(st, off + Vector3(0, r * 0.65, 0), Vector3(r, r * 0.8, r), 0, rng, 0.14, 7, 10)
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, kaykit_material(-1))
	return mesh


static func build_procedural_rock(seed_val: int, size: float, flat: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_blob(st, Vector3(0, size * flat * 0.45, 0), Vector3(size, size * flat, size * 0.85), 2, rng, 0.22, 6, 9)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, kaykit_material(2))
	return mesh


static func build_procedural_flower(seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heads: Array = []
	for k in range(5):
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.25)
		var h := rng.randf_range(0.5, 0.9)
		_add_tube(st, [base, base + Vector3(0.03, h * 0.5, 0.0), base + Vector3(0.0, h, 0.02)], [0.018, 0.015, 0.012], 0, 5)
		heads.append(base + Vector3(0.0, h, 0.02))
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, kaykit_material(-1))
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := [Color(0.98, 0.84, 0.3), Color(0.96, 0.56, 0.68), Color(0.98, 0.96, 0.9), Color(0.7, 0.5, 0.9)]
	for i in range(heads.size()):
		var c: Vector3 = heads[i]
		var col: Color = cols[(i + seed_val) % cols.size()]
		for p in range(6):
			var a0 := TAU * float(p) / 6.0
			var tip := c + Vector3(cos(a0), 0.15, sin(a0)) * 0.11
			var l := c + Vector3(cos(a0 - 0.4), 0.05, sin(a0 - 0.4)) * 0.05
			var r := c + Vector3(cos(a0 + 0.4), 0.05, sin(a0 + 0.4)) * 0.05
			for v in [c, l, tip, c, tip, r]:
				st2.set_color(col)
				st2.set_normal(Vector3.UP)
				st2.add_vertex(v)
	var pm := StandardMaterial3D.new()
	pm.vertex_color_use_as_albedo = true
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	pm.roughness = 0.6
	st2.set_material(pm)
	st2.commit(mesh)
	return mesh
