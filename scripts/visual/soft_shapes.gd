class_name SoftShapes
extends RefCounted
## Mesh prosedural "empuk" untuk perabot interior Zone 3 (bantal, dudukan, selimut, daun) dan
## material PBR bersama (linen, kulit, oak, kuningan, krom, keramik). Semua murni visual: tidak
## pernah membuat collider. Mesh & material di-cache agar tiap varian hanya dibangun sekali.

const LINEN_DIR := "res://assets/interior/materials/rough_linen/rough_linen_"
const OAK_DIR := "res://assets/interior/materials/oak_wood_planks/oak_wood_planks_"

static var _mesh_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}


## Kotak membulat dengan opsi gembung (puff per sumbu muka), kerut acak, dan lipatan tegak.
## size = ukuran total; radius = jari-jari tepi; puff.x/y/z = tonjolan muka tegak lurus sumbu itu.
## wrinkle = amplitudo kerut permukaan; fold = amplitudo lipatan kain menggantung (bervariasi di XZ).
static func rounded_box(size: Vector3, radius: float, puff: Vector3 = Vector3.ZERO, wrinkle: float = 0.0,
		wrinkle_freq: float = 5.0, fold: float = 0.0, fold_freq: float = 6.0, phase: float = 0.0, steps: int = 4) -> ArrayMesh:
	var key := "rb|%s|%.3f|%s|%.3f|%.2f|%.3f|%.2f|%.2f|%d" % [size, radius, puff, wrinkle, wrinkle_freq, fold, fold_freq, phase, steps]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var h := size * 0.5
	var r := clampf(radius, 0.002, minf(h.x, minf(h.y, h.z)))
	var inner := Vector3(maxf(h.x - r, 0.0), maxf(h.y - r, 0.0), maxf(h.z - r, 0.0))
	var deform := puff != Vector3.ZERO or wrinkle > 0.0 or fold > 0.0
	var coords: Array = []
	for a in 3:
		var seg := 0.09 if deform else 1e9
		var mid := clampi(int(ceil(2.0 * inner[a] / seg)), 1, 32)
		coords.append(_axis_coords(h[a], inner[a], steps, mid))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in 3:
		var u := (a + 1) % 3
		var v := (a + 2) % 3
		var cu: PackedFloat32Array = coords[u]
		var cv: PackedFloat32Array = coords[v]
		for s in [-1.0, 1.0]:
			var outward := Vector3.ZERO
			outward[a] = s
			var grid: Array = []
			for i in cu.size():
				var row := PackedVector3Array()
				for j in cv.size():
					var p := Vector3.ZERO
					p[a] = s * h[a]
					p[u] = cu[i]
					p[v] = cv[j]
					row.append(_project(p, inner, r, a, u, v, puff, wrinkle, wrinkle_freq, fold, fold_freq, phase))
				grid.append(row)
			for i in cu.size() - 1:
				for j in cv.size() - 1:
					var p00: Vector3 = grid[i][j]
					var p10: Vector3 = grid[i + 1][j]
					var p01: Vector3 = grid[i][j + 1]
					var p11: Vector3 = grid[i + 1][j + 1]
					_tri(st, p00, p10, p11, outward)
					_tri(st, p00, p11, p01, outward)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	_mesh_cache[key] = mesh
	return mesh


static func _axis_coords(h: float, inner: float, steps: int, mid: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var band := h - inner
	for i in steps:
		out.append(-h + band * float(i) / float(steps))
	if inner < 1e-4:
		out.append(0.0)
	else:
		for j in mid + 1:
			out.append(-inner + 2.0 * inner * float(j) / float(mid))
	for i in range(1, steps + 1):
		out.append(inner + band * float(i) / float(steps))
	return out


static func _project(p: Vector3, inner: Vector3, r: float, a: int, u: int, v: int, puff: Vector3,
		wrinkle: float, wf: float, fold: float, ff: float, phase: float) -> Vector3:
	var c := p.clamp(-inner, inner)
	var n := p - c
	if n.length_squared() < 1e-12:
		n = Vector3.ZERO
		n[a] = signf(p[a])
	n = n.normalized()
	var disp := 0.0
	if puff[a] != 0.0:
		var qu := c[u] / inner[u] if inner[u] > 1e-4 else 0.0
		var qv := c[v] / inner[v] if inner[v] > 1e-4 else 0.0
		disp += puff[a] * (1.0 - qu * qu) * (1.0 - qv * qv)
	var base := c + n * r
	if wrinkle > 0.0:
		var x := base.x * wf + phase
		var z := base.z * wf - phase * 0.7
		var y := base.y * wf
		disp += wrinkle * (sin(x + 1.3 * sin(z * 0.7 + y)) * cos(z * 0.9 - x * 0.4) * 0.6 \
			+ sin(x * 2.3 + z * 1.9 + y * 1.1) * 0.25 + sin(z * 3.1 - x * 1.7) * 0.15)
	if fold > 0.0:
		var t := (base.x + base.z) * ff + phase
		disp += fold * (sin(t) * 0.7 + sin(t * 2.1 + 1.3) * 0.3)
	return base + n * disp


## Segitiga dengan arah depan Godot (searah jarum jam dilihat dari luar)
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	if (b - a).cross(c - a).dot(outward) > 0.0:
		var t := b
		b = c
		c = t
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


## Daun lonjong dengan lekuk tulang tengah dan ujung melengkung turun. Pangkal di origin,
## memanjang ke +Z sepanjang 1, lebar relatif `width`, permukaan menghadap +Y.
static func leaf_mesh(width: float = 0.42, droop: float = 0.28) -> ArrayMesh:
	var key := "leaf|%.2f|%.2f" % [width, droop]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var nl := 9
	var nw := 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for i in nl + 1:
		var t := float(i) / float(nl)
		var w := width * 0.5 * pow(sin(PI * pow(t, 0.75)), 0.9)
		var row := PackedVector3Array()
		for j in nw + 1:
			var s := -1.0 + 2.0 * float(j) / float(nw)
			row.append(Vector3(s * w, absf(s) * w * 0.32 - droop * t * t, t))
		pts.append(row)
	for i in nl:
		for j in nw:
			var p00: Vector3 = pts[i][j]
			var p10: Vector3 = pts[i + 1][j]
			var p01: Vector3 = pts[i][j + 1]
			var p11: Vector3 = pts[i + 1][j + 1]
			_tri(st, p00, p10, p11, Vector3.UP)
			_tri(st, p00, p11, p01, Vector3.UP)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	_mesh_cache[key] = mesh
	return mesh


static func mesh_instance(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO,
		cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# --- Material bersama ---

static func _tex(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Kain linen PBR (normal + ARM rough_linen, warna dari tint). Fallback: warna polos kasar.
static func fabric(tint: Color, uv_size: float = 1.6, world: bool = false) -> Material:
	var key := "fab|%s|%.2f|%s" % [tint, uv_size, world]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ORMMaterial3D.new()
	m.albedo_color = tint
	var nor := _tex(LINEN_DIR + "nor_gl_2k.jpg")
	if nor != null:
		m.orm_texture = _tex(LINEN_DIR + "arm_2k.jpg")
		m.normal_enabled = true
		m.normal_texture = nor
		m.normal_scale = 1.0
	else:
		m.roughness = 0.95
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_scale = Vector3.ONE / uv_size
	_mat_cache[key] = m
	return m


## Kulit jok: semi-kilap dengan clearcoat tipis dan butir halus dari normal linen skala kecil
static func leather(tint: Color) -> Material:
	var key := "lea|%s" % tint
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.42
	m.clearcoat_enabled = true
	m.clearcoat = 0.35
	m.clearcoat_roughness = 0.35
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.6
	var nor := _tex(LINEN_DIR + "nor_gl_2k.jpg")
	if nor != null:
		m.normal_enabled = true
		m.normal_texture = nor
		m.normal_scale = 0.3
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE / 0.35
	_mat_cache[key] = m
	return m


## Kayu oak PBR (triplanar lokal) dengan tint; fallback warna kayu
static func oak(tint: Color, uv_size: float = 2.4) -> Material:
	var key := "oak|%s|%.2f" % [tint, uv_size]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var diff := _tex(OAK_DIR + "diff_2k.jpg")
	var m := ORMMaterial3D.new()
	m.albedo_color = tint
	if diff != null:
		m.albedo_texture = diff
		m.orm_texture = _tex(OAK_DIR + "arm_2k.jpg")
		m.normal_enabled = true
		m.normal_texture = _tex(OAK_DIR + "nor_gl_2k.jpg")
		m.normal_scale = 0.6
	else:
		m.albedo_color = tint * Color(0.6, 0.42, 0.26)
		m.roughness = 0.6
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / uv_size
	_mat_cache[key] = m
	return m


static func brass() -> Material:
	return _simple("brass", Color(0.8, 0.62, 0.32), 0.28, 0.85)


## Krom yang tetap terbaca terang di FALLBACK (tanpa ReflectionProbe): albedo tinggi, metalik
## sedang + clearcoat supaya ada sorot spekular, bukan abu-abu gelap.
static func chrome() -> Material:
	if _mat_cache.has("chrome"):
		return _mat_cache["chrome"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.93, 0.94, 0.96)
	m.metallic = 0.62
	m.metallic_specular = 0.9
	m.roughness = 0.12
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.05
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.2
	_mat_cache["chrome"] = m
	return m


## Keramik/enamel mengilap
static func ceramic(tint: Color) -> Material:
	var key := "cer|%s" % tint
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.3
	m.clearcoat_enabled = true
	m.clearcoat = 0.7
	m.clearcoat_roughness = 0.15
	_mat_cache[key] = m
	return m


static func plain(tint: Color, roughness: float = 0.6, metallic: float = 0.0) -> Material:
	return _simple("pl|%s|%.2f|%.2f" % [tint, roughness, metallic], tint, roughness, metallic)


static func _simple(key: String, tint: Color, roughness: float, metallic: float) -> Material:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = roughness
	m.metallic = metallic
	_mat_cache[key] = m
	return m
