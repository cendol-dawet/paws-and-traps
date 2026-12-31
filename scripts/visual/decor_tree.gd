extends RefCounted
## Pohon dekor prosedural (Zone 1 + menu), pengganti "bola hijau" KayKit. Tanpa file model (selalu tersedia).
## Bentuk: batang meruncing + akar menjalar, cabang terlihat, tajuk dari beberapa gugus daun bercelah
## (shader daun: noise 3D + discard → celah daun, bayangan matahari berbintik di aspal karena shadow pass
## memakai discard yang sama). Empat jenis bentuk (ketapang bertingkat, mangga rimbun, trembesi payung,
## glodokan ramping) × tinggi × rona. Ringan untuk Iris Xe: 4–7 gugus sphere low-poly per pohon, material dibagi.
## Fallback: QualityPreset FALLBACK memakai gugus lebih sedikit; pohon KayKit lama tetap tersedia di NatureKit.

const KINDS: int = 4
const LEAF_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec3 leaf_a : source_color = vec3(0.32, 0.5, 0.18);
uniform vec3 leaf_b : source_color = vec3(0.12, 0.26, 0.08);
uniform float cut = 0.24;
uniform float hole_scale = 5.2;
varying vec3 lp;
float h3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float vn(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	lp = VERTEX;
	// gumpalan tidak bulat: tonjolan noise di sepanjang normal
	VERTEX += NORMAL * (vn(VERTEX * 2.6 + NODE_POSITION_WORLD * 0.37) - 0.5) * 0.55;
	// angin sore pelan
	VERTEX.x += sin(TIME * 1.2 + NODE_POSITION_WORLD.x * 0.7 + VERTEX.y) * 0.025;
}
void fragment() {
	float n = vn(lp * hole_scale) * 0.62 + vn(lp * hole_scale * 2.3 + 7.1) * 0.38;
	// tepi gugus sedikit bercelah alami tanpa membuat pohon terlihat keropos/mati
	float edge = smoothstep(0.65, 1.0, length(lp));
	if (n < cut + edge * 0.11) {
		discard;
	}
	float top = clamp(lp.y * 0.5 + 0.5, 0.0, 1.0);
	ALBEDO = mix(leaf_b, leaf_a, smoothstep(0.42, 0.85, n)) * (0.72 + 0.4 * top);
	ROUGHNESS = 0.82;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.22, 0.28, 0.08);
}
"""

## Rona daun per variasi: [terang, gelap]
const HUES: Array = [
	[Color(0.36, 0.52, 0.17), Color(0.13, 0.27, 0.07)],   # hijau sore
	[Color(0.46, 0.55, 0.2), Color(0.2, 0.3, 0.09)],      # hijau kekuningan
	[Color(0.28, 0.46, 0.2), Color(0.1, 0.22, 0.1)],      # hijau tua kebiruan
	[Color(0.55, 0.5, 0.2), Color(0.27, 0.27, 0.08)],     # ketapang mulai menguning
]

static var _shader: Shader
static var _leaf_mats: Dictionary = {}
static var _core_mats: Dictionary = {}
static var _bark: StandardMaterial3D


static func _leaf_mat(hue: int) -> ShaderMaterial:
	if _leaf_mats.has(hue):
		return _leaf_mats[hue]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = LEAF_SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	var c: Array = HUES[hue % HUES.size()]
	m.set_shader_parameter("leaf_a", c[0])
	m.set_shader_parameter("leaf_b", c[1])
	_leaf_mats[hue] = m
	return m


## Material daun solid/opaque untuk inti tajuk agar pohon selalu tampak lebat & tidak bolong
static func _core_leaf_mat(hue: int) -> StandardMaterial3D:
	var k := hue % HUES.size()
	if _core_mats.has(k):
		return _core_mats[k]
	var c: Array = HUES[k]
	var dark: Color = (c[1] as Color).darkened(0.08)
	var mid: Color = (c[1] as Color).lerp(c[0] as Color, 0.45)
	var hi: Color = (c[0] as Color)
	var m := TrapMesh.noise_mat("decor_core_%d" % k, dark, mid, hi, 2.6, 4.0, 0.86, 2.6, 0.65, true)
	_core_mats[k] = m
	return m


static func _bark_mat() -> StandardMaterial3D:
	if _bark == null:
		_bark = TrapMesh.noise_mat("decor_bark", Color(0.22, 0.15, 0.1), Color(0.36, 0.26, 0.18),
			Color(0.48, 0.38, 0.28), 0.6, 3.0, 0.92, 4.0, 0.7)
	return _bark


## Satu pohon. `height` total (m), `seed` menentukan jenis, rona, dan arah (deterministik).
static func build(parent: Node3D, pos: Vector3, height: float, seed: int, lite: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "DecorTree"
	parent.add_child(root)
	root.position = pos
	root.rotation.y = float(seed % 360) * 0.0174533
	var kind := seed % KINDS
	var hue := (seed / 3 + kind) % HUES.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 13
	var bark := _bark_mat()
	var leaf := _leaf_mat(hue)
	var core := _core_leaf_mat(hue)
	# proporsi per jenis: [tinggi batang (fraksi), jari tajuk, jumlah gugus, sebaran datar, gepeng]
	var spec: Array = [[0.46, 0.25, 6, 1.0, 0.48], [0.36, 0.32, 7, 0.68, 0.78], [0.5, 0.28, 7, 1.2, 0.46], [0.3, 0.19, 6, 0.42, 1.05]][kind]
	var trunk_h: float = height * float(spec[0])
	var R: float = height * float(spec[1])
	var n_cl: int = int(spec[2]) - (1 if lite else 0)
	var spread: float = float(spec[3])
	var flat: float = float(spec[4])
	var base_r := clampf(height * 0.042, 0.14, 0.32)
	var lean := Vector3(rng.randf_range(-0.06, 0.06), 0.0, rng.randf_range(-0.06, 0.06))
	var top := Vector3(lean.x * trunk_h, trunk_h, lean.z * trunk_h)
	_limb(root, Vector3.ZERO, top, base_r, base_r * 0.55, bark, 10)
	# akar menjalar (flare) di kaki batang
	for i in 5:
		var a := TAU * float(i) / 5.0 + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0.0, sin(a))
		_limb(root, Vector3(0, base_r * 1.6, 0) + d * base_r * 0.3, d * base_r * rng.randf_range(2.6, 3.6) + Vector3(0, 0.02, 0),
			base_r * 0.42, base_r * 0.08, bark, 6)
	# gugus daun di ujung cabang, tersebar tak beraturan (siluet tidak bulat, ada langit di sela gugus)
	var crown_c := top + Vector3(0, R * 0.55 * flat + R * 0.2, 0)
	for i in n_cl:
		var a := TAU * float(i) / float(n_cl) + rng.randf_range(-0.45, 0.45)
		var ring := rng.randf_range(0.55, 1.05) * R * spread
		var up := rng.randf_range(-0.35, 0.55) * R * flat * 1.4
		if kind == 0:
			up = (float(i % 3) - 0.7) * R * 0.55   # ketapang: tingkat-tingkat mendatar
		if kind == 3:
			up = (float(i) / float(n_cl) - 0.3) * R * 2.6   # glodokan: tinggi menjulang
			ring *= 0.7
		var c := crown_c + Vector3(cos(a) * ring, up, sin(a) * ring)
		if i == 0:
			c = crown_c + Vector3(0, R * 0.45 * flat + (R * 1.1 if kind == 3 else 0.0), 0)
		var cr := R * rng.randf_range(0.55, 0.8)
		# cabang dari batang atas ke gugus (terlihat di sela daun)
		var from := top.lerp(Vector3(0, trunk_h * 0.72, 0), rng.randf_range(0.0, 0.6))
		_limb(root, from, c - (c - from).normalized() * cr * 0.4, base_r * 0.48, base_r * 0.16, bark, 6)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 14 if not lite else 10
		sm.rings = 7 if not lite else 5
		mi.mesh = sm
		mi.material_override = leaf
		mi.position = c
		var scl := Vector3(cr * rng.randf_range(1.05, 1.35), cr * flat * rng.randf_range(0.88, 1.12), cr * rng.randf_range(0.95, 1.25))
		mi.scale = scl
		mi.rotation.y = rng.randf() * TAU
		mi.extra_cull_margin = 0.6
		root.add_child(mi)
		# Inti daun solid di dalam gugus agar tajuk selalu tampak padat rimbun
		var inner := MeshInstance3D.new()
		inner.mesh = sm
		inner.material_override = core
		inner.position = c
		inner.scale = scl * 0.76
		inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(inner)
	return root


## Ruas kayu meruncing dari a ke b
static func _limb(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, m: Material, segs: int) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.01:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r1
	cm.bottom_radius = r0
	cm.height = L
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	var y := d / L
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	mi.transform = Transform3D(Basis(x, y, z), a + d * 0.5)
	parent.add_child(mi)
