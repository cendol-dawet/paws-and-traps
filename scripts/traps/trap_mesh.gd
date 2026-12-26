class_name TrapMesh
extends RefCounted
## Pembuat mesh & material kecil untuk trap Tahap A+ (prosedural, tanpa file model: fallback selalu ada).
## Material di-cache per kunci agar instance kembar (trap + dekorasi identik) berbagi material.

static var _mats: Dictionary = {}


static func mat(key: String, col: Color, rough: float = 0.7, metal: float = 0.0, clear: float = 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if clear > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = clear
		m.clearcoat_roughness = 0.2
	_mats[key] = m
	return m


## Material bertekstur procedural noise (variasi warna) + normal mapping (relief halus), triplanar
static func noise_mat(key: String, dark: Color, mid: Color, light: Color, freq: float, uv: float,
		rough: float, bump: float, normal_scale: float, cellular: bool = false) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var noise := FastNoiseLite.new()
	noise.seed = hash(key) & 0xffff
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR if cellular else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = freq
	noise.fractal_octaves = 4
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([dark, mid, light])
	var alb := NoiseTexture2D.new()
	alb.width = 128
	alb.height = 128
	alb.seamless = true
	alb.noise = noise
	alb.color_ramp = grad
	var nrm := NoiseTexture2D.new()
	nrm.width = 128
	nrm.height = 128
	nrm.seamless = true
	nrm.as_normal_map = true
	nrm.bump_strength = bump
	nrm.noise = noise
	var m := StandardMaterial3D.new()
	m.albedo_texture = alb
	m.normal_enabled = true
	m.normal_texture = nrm
	m.normal_scale = normal_scale
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * uv
	_mats[key] = m
	return m


static func emissive(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


static func box(parent: Node3D, pos: Vector3, size: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func sphere(parent: Node3D, pos: Vector3, radius: float, m: Material, scl: Vector3 = Vector3.ONE, segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = segs
	sm.rings = maxi(segs / 2, 4)
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, m: Material, rot: Vector3 = Vector3.ZERO, segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func capsule(parent: Node3D, pos: Vector3, radius: float, h: float, m: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = maxf(h, radius * 2.0)
	cm.radial_segments = 12
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func pivot(parent: Node3D, pos: Vector3, node_name: String = "") -> Node3D:
	var n := Node3D.new()
	if node_name != "":
		n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n


static func static_box(parent: Node3D, pos: Vector3, size: Vector3, animatable: bool = false) -> CollisionShape3D:
	var body: PhysicsBody3D = AnimatableBody3D.new() if animatable else StaticBody3D.new()
	if body is AnimatableBody3D:
		(body as AnimatableBody3D).sync_to_physics = false
	parent.add_child(body)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	body.add_child(cs)
	return cs


static func player() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("player") as Node3D if tree != null else null
