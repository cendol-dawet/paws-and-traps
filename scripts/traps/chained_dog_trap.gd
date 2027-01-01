extends TrapRhythm
## Anjing Rantai "Si Manis" (Zone 1, jalur kanan menuju ikan risiko). Kebohongan: "Si Manis lagi tidur pulas."
## Umpan: halaman rumput lembut di depan ikan; anjing tidur di depan kandang, rantai tergeletak di rumput.
## Jangkauan terbaca jujur: rumput botak melingkar (cincin aus paling gelap = ujung rantai) + rantai.
## Tell (wind-up ≥ 0,7 dtk, khas): kuping naik dari terkulai ke tegak, mata terbuka, geram kecil, badan bangkit.
## Commit: mengejar HANYA di dalam lingkaran. Akselerasi awal cepat, puncak 4,9 m/s (< sprint kucing 5,2),
## belok terbatas (kucing menang belokan sambil sprint). Hitbox = moncong + tengkorak, ≤ visual.
## Recovery: di ujung rantai anjing tersentak, rantai berdenting, terjungkal telentang → jendela lewat.
## Meong (ATTACK): anjing lari ke arah suara di dalam lingkaran; suara di luar = tersentak di sisi itu.
## Pola tetap (lolos 2× → berikutnya): 0 tidur pulas (bangun saat kucing masuk lingkaran);
## 1 tidur ayam (bangun saat kucing mendekat, berjaga di tepi lingkaran menghadap kucing; tetap hanya
## mengejar setelah kucing masuk, dengan geram yang sama).
## Lokal: tiang rantai = origin trap. Anjing menghadap -Z model; kandang di belakang tiang (-Z lokal).

const MODEL_PATH := "res://assets/characters/dog/chained_dog.glb"
const TEX_FUR_NORMAL := "res://assets/textures/characters/fur_normal.png"

## Jangkauan moncong (= jari-jari rumput botak), meter
@export var reach: float = 4.6
@export var top_speed: float = 4.9
@export var accel: float = 24.0
## Akselerasi awal: lompatan terkam anjing selama lunge_time pertama commit (lalu turun ke top_speed)
@export var lunge_speed: float = 6.6
@export var lunge_time: float = 0.4
@export var chase_time: float = 3.2
## Batas X lokal halaman (pagar semak kiri/kanan) untuk badan anjing
@export var yard_min_x: float = -2.95
@export var yard_max_x: float = 2.35
## Batas Z lokal badan anjing (tembok seberang lorong sempit). Default tanpa batas.
@export var yard_min_z: float = -99.0
@export var yard_max_z: float = 99.0
## Tahap 1 blockout: jejak wilayah disamarkan (bukan dihapus): cincin aus tipis + gores cakar di lantai
## abu-abu sebagai decal pudar, tanpa rumput botak/bibir rumput. Rantai & kandang tetap.
@export var territory_subtle: bool = false
## Posisi kandang (lokal, pusat alas) dan rumah tidur anjing
@export var kennel_pos: Vector3 = Vector3(-0.3, 0.0, -1.2)
@export var home_pos: Vector3 = Vector3(-0.3, 0.0, -0.2)
## Arah awal rantai tergeletak (lokal, menuju arah datang kucing)
@export var chain_rest_bend: Vector3 = Vector3(-1.2, 0.0, 2.05)

const COLLAR_OFF: float = 0.33     # leher di depan origin badan
const SNOUT_OFF: float = 0.64      # ujung moncong di depan origin badan
const HOME_YAW: float = PI         # menghadap +Z (arah datang kucing)
const BODY_Y: float = 0.42
const LIE_DROP: float = 0.27
const N_ROPE: int = 30
const LINK_STEP: float = 0.05
const ANCHOR_Y: float = 0.22

enum Mode { CHASE, LURE }
enum Rec { TUMBLE, KILL, PANT, SNIFF }

var _vis: Node3D          # akar visual (posisi + yaw anjing)
var _roll: Node3D         # terjungkal
var _body: Node3D
var _head: Node3D
var _jaw: Node3D
var _tail: Node3D
var _ears: Array[Node3D] = []
var _legs: Array[Node3D] = []   # FL, FR, BL, BR
var _lids: Array[Node3D] = []
var _collar: Node3D
var _hazard: Area3D
var _chain_mm: MultiMesh
var _rope: PackedVector3Array = PackedVector3Array()
var _rope_prev: PackedVector3Array = PackedVector3Array()
var _rope_seg: float = 0.1
var _rope_sleep: int = 0

var _pos: Vector3 = Vector3.ZERO
var _yaw: float = HOME_YAW
var _speed: float = 0.0
var _gait: float = 0.0
var _t: float = 0.0
var _mode: Mode = Mode.CHASE
var _target: Vector3 = Vector3.ZERO
var _rec: Rec = Rec.PANT
var _awake: float = 0.0       # 0 tidur, 1 bangun penuh (mata, kuping)
var _lie: float = 1.0
var _snore_t: float = 0.0
var _sniff_t: float = 0.0
const BARK_INTERVAL: float = 3.0
var _bark_t: float = 0.0
var _jerk_dir: Vector3 = Vector3.FORWARD
var _lunge_target: Vector3 = Vector3.ZERO
# pose sesaat (diisi tiap fase lalu diterapkan)
var _p_head_pitch: float = 0.0
var _p_head_yaw: float = 0.0
var _p_jaw: float = 0.0
var _p_wag: float = 0.0
var _p_body_pitch: float = 0.0
var _p_crouch: float = 0.0
var _p_flail: float = 0.0


func _build() -> void:
	if punchline == "":
		punchline = "Guk. (Puas.)"
	if death_caption == "":
		death_caption = "Rantai 4,6 m, kamu di 4,5 m."
	say_height = 1.3
	lure_mode = Lure.ATTACK
	# Tell bangun 0,8 dtk (mata, kuping, geram, bangkit): di atas batas 0,7 walau dipicu Meong di tengah frame
	windup_time = maxf(windup_time, 0.8)
	recovery_time = 1.05
	cooldown_time = 0.3
	tell_radius = reach + 4.5
	followup_radius = reach + 1.0
	fake_recovery = false
	fake_windups = 0
	pattern_variants = 2
	_build_yard()
	_build_dog()
	_build_chain()
	_home_reset()


# ---------------------------------------------------------------- bangun visual
func _build_yard() -> void:
	# Tiang kayu lapuk + gelang besi tempat rantai terikat
	var post_mat := TrapMesh.noise_mat("dog_post", Color(0.24, 0.17, 0.11), Color(0.36, 0.26, 0.17),
		Color(0.46, 0.35, 0.24), 0.9, 3.0, 0.88, 3.5, 0.7)
	var iron := _steel_mat()
	TrapMesh.cyl(self, Vector3(0, 0.36, 0), 0.05, 0.062, 0.72, post_mat, Vector3.ZERO, 12)
	TrapMesh.cyl(self, Vector3(0, 0.735, 0), 0.0, 0.05, 0.05, post_mat, Vector3.ZERO, 12)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.058
	tm.outer_radius = 0.074
	tm.rings = 16
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = iron
	ring.position = Vector3(0, ANCHOR_Y, 0)
	add_child(ring)
	var post_body := StaticBody3D.new()
	add_child(post_body)
	var pcs := CollisionShape3D.new()
	var psh := CylinderShape3D.new()
	psh.radius = 0.055
	psh.height = 0.76
	pcs.shape = psh
	pcs.position = Vector3(0, 0.38, 0)
	post_body.add_child(pcs)
	_build_kennel()
	# Mangkuk makan baja penyok + tulang (material jelas: logam mengilap vs tulang kusam)
	var bowl := TrapMesh.cyl(self, kennel_pos + Vector3(0.85, 0.045, 0.75), 0.13, 0.1, 0.09, iron, Vector3.ZERO, 18)
	bowl.rotation.z = 0.05
	TrapMesh.cyl(self, kennel_pos + Vector3(0.85, 0.088, 0.75), 0.11, 0.11, 0.006,
		TrapMesh.mat("dog_bowl_in", Color(0.33, 0.2, 0.1), 0.9), Vector3.ZERO, 18)
	var bone_mat := TrapMesh.mat("dog_bone", Color(0.88, 0.84, 0.74), 0.8)
	var bone := TrapMesh.pivot(self, Vector3(-1.4, 0.025, 1.3))
	bone.rotation.y = 0.7
	TrapMesh.capsule(bone, Vector3.ZERO, 0.018, 0.2, bone_mat, Vector3(0, 0, PI * 0.5))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			TrapMesh.sphere(bone, Vector3(0.1 * sx, 0.0, 0.018 * sz), 0.024, bone_mat)
	if territory_subtle:
		_build_subtle_territory()
		return
	# Rumput botak melingkar (opaque, menerima shadow & SSAO; di luar lingkaran = tanah biasa)
	var patch := MeshInstance3D.new()
	patch.name = "BaldPatch"
	var pm := PlaneMesh.new()
	pm.size = Vector2(reach * 2.0 + 1.8, reach * 2.0 + 1.8)
	patch.mesh = pm
	patch.position = Vector3(0, 0.006, 0)
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.material_override = _bald_material()
	add_child(patch)
	# Bibir rumput: rumpun rendah tepat di luar jangkauan, menggambar batas lingkaran dari POV rendah
	var lip: Array = []
	var n := int(TAU * (reach + 0.4) / 0.5)
	for i in range(n):
		var a := TAU * float(i) / float(n)
		var q := Vector3(cos(a), 0.0, sin(a)) * (reach + 0.38 + 0.06 * sin(a * 7.0))
		if q.x > yard_min_x - 0.15 and q.x < yard_max_x + 0.15:
			lip.append(q + Vector3(0, 0.0, 0))
	load("res://scripts/level_prop_kit.gd").add_grass_tufts_batch(self, lip, 0.62)


## Jejak wilayah samar: decal cincin aus tipis di jangkauan rantai + gores cakar acak (tetap, tanpa acak
## per run) di dalam lingkaran. Terbaca bila dicari (setelah mati sekali), tidak mencolok dari jauh.
func _build_subtle_territory() -> void:
	var sz := 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var half := reach + 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 4646
	var scratches: Array = []
	for i in range(26):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (reach - 0.5)
		scratches.append([Vector2(cos(a), sin(a)) * r, rng.randf() * PI, rng.randf_range(0.18, 0.4)])
	var alpha := PackedFloat32Array()
	alpha.resize(sz * sz)
	var px := float(sz) / (half * 2.0)
	for y in range(sz):
		for x in range(sz):
			var p := (Vector2(x, y) / float(sz) * 2.0 - Vector2.ONE) * half
			var ring := 1.0 - smoothstep(0.06, 0.32, absf(p.length() - (reach - 0.2)))
			alpha[y * sz + x] = ring * 0.85
	# gores cakar: tiga garis sejajar pendek, hanya piksel di sekitar tiap goresan yang dihitung
	for sc in scratches:
		var c: Vector2 = sc[0]
		var dir := Vector2(cos(float(sc[1])), sin(float(sc[1])))
		var ln: float = sc[2]
		var cx := int((c.x + half) * px)
		var cy := int((c.y + half) * px)
		var rr := int((ln + 0.15) * px) + 1
		for y in range(maxi(cy - rr, 0), mini(cy + rr, sz)):
			for x in range(maxi(cx - rr, 0), mini(cx + rr, sz)):
				var q := (Vector2(x, y) / float(sz) * 2.0 - Vector2.ONE) * half - c
				var along := q.dot(dir)
				if absf(along) >= ln:
					continue
				var across := q.dot(Vector2(-dir.y, dir.x))
				for k in [-0.05, 0.0, 0.05]:
					if absf(across - k) < 0.012:
						alpha[y * sz + x] = maxf(alpha[y * sz + x], 0.7 * (1.0 - absf(along) / ln))
	for y in range(sz):
		for x in range(sz):
			var a := alpha[y * sz + x]
			if a > 0.004:
				var grain := 0.6 + 0.4 * fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)
				# Tahap cahaya: aspal tergerus = debu terang hangat (bukan noda gelap di aspal gelap): terbaca di teduh
				img.set_pixel(x, y, Color(0.8, 0.66, 0.48, a * grain))
	var dec := Decal.new()
	dec.name = "TerritoryDecal"
	dec.size = Vector3(half * 2.0, 0.6, half * 2.0)
	var itex := ImageTexture.create_from_image(img)
	dec.texture_albedo = itex
	# sedikit pancaran hangat di tepi aus (beda kilap/terang, menyatu dengan lantai, bukan ikon)
	dec.texture_emission = itex
	dec.emission_energy = 0.18
	# batas rantai terbaca dari kamera main (cincin aus jelas, gores tetap pudar)
	dec.modulate = Color(1, 1, 1, 0.7)
	dec.albedo_mix = 1.0
	dec.normal_fade = 0.4
	dec.cull_mask = 1
	dec.position = Vector3(0, 0.1, 0)
	add_child(dec)


func _bald_material() -> ShaderMaterial:
	var NatureKit = load("res://scripts/visual/nature_kit.gd")
	var g: ShaderMaterial = NatureKit.ground_material()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/nature/bald_patch.gdshader")
	for k in ["grass_albedo", "grass_normal", "grass_rough", "dirt_albedo", "dirt_normal", "macro_noise"]:
		m.set_shader_parameter(k, g.get_shader_parameter(k))
	var c := global_position if is_inside_tree() else position
	m.set_shader_parameter("center", Vector2(c.x, c.z))
	m.set_shader_parameter("radius", reach)
	return m


func _steel_mat() -> StandardMaterial3D:
	# roughness map: baja rantai mengilap di tonjolan, kusam berkarat di sela
	var key := "dog_chain_steel"
	if TrapMesh._mats.has(key):
		return TrapMesh._mats[key]
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 0.9
	var rough := NoiseTexture2D.new()
	rough.width = 64
	rough.height = 64
	rough.seamless = true
	rough.noise = noise
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.48, 0.46)
	m.metallic = 0.9
	m.roughness = 0.85
	m.roughness_texture = rough
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 6.0
	TrapMesh._mats[key] = m
	return m


func _build_kennel() -> void:
	var k := TrapMesh.pivot(self, kennel_pos, "Kennel")
	var wall := LevelPropKit_wood(Color(0.72, 0.5, 0.3))
	var trim := LevelPropKit_wood(Color(0.42, 0.27, 0.15))
	var roof := TrapMesh.noise_mat("kennel_roof", Color(0.45, 0.13, 0.09), Color(0.6, 0.2, 0.13),
		Color(0.68, 0.27, 0.17), 0.12, 2.0, 0.62, 1.6, 0.4)
	var dark := TrapMesh.mat("kennel_inside", Color(0.05, 0.035, 0.025), 1.0)
	var W := 1.1
	var D := 0.9
	var H := 0.62
	# dinding belakang, samping, depan (dua tiang di kiri-kanan pintu + ambang atas)
	TrapMesh.box(k, Vector3(0, H * 0.5, -D * 0.5 + 0.03), Vector3(W, H, 0.06), wall)
	TrapMesh.box(k, Vector3(-W * 0.5 + 0.03, H * 0.5, 0), Vector3(0.06, H, D), wall)
	TrapMesh.box(k, Vector3(W * 0.5 - 0.03, H * 0.5, 0), Vector3(0.06, H, D), wall)
	TrapMesh.box(k, Vector3(-0.38, H * 0.5, D * 0.5 - 0.03), Vector3(0.34, H, 0.06), wall)
	TrapMesh.box(k, Vector3(0.38, H * 0.5, D * 0.5 - 0.03), Vector3(0.34, H, 0.06), wall)
	TrapMesh.box(k, Vector3(0, H - 0.07, D * 0.5 - 0.03), Vector3(0.42, 0.14, 0.06), wall)
	TrapMesh.box(k, Vector3(0, 0.02, 0), Vector3(W - 0.08, 0.04, D - 0.08), trim)
	# rongga gelap (ambient occlusion alami di dalam kandang)
	TrapMesh.box(k, Vector3(0, 0.26, -0.05), Vector3(W - 0.14, 0.5, D - 0.2), dark)
	# rangka sudut
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			TrapMesh.box(k, Vector3(sx * (W * 0.5 - 0.02), H * 0.5, sz * (D * 0.5 - 0.02)), Vector3(0.07, H + 0.02, 0.07), trim)
	# atap pelana curam (kucing tidak bisa duduk di puncaknya)
	var pitch := deg_to_rad(50.0)
	var half_w := W * 0.5 + 0.1
	var slope := half_w / cos(pitch)
	var ridge_h := tan(pitch) * half_w
	for sx in [-1.0, 1.0]:
		# panel atap dari bubungan turun ke lisplang
		var rp := TrapMesh.pivot(k, Vector3(0, H + ridge_h, 0))
		rp.rotation.z = -sx * pitch
		TrapMesh.box(rp, Vector3(sx * slope * 0.5, 0.025, 0), Vector3(slope + 0.02, 0.05, D + 0.2), roof)
	var gable := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(W, ridge_h, D - 0.04)
	gable.mesh = prism
	gable.material_override = wall
	gable.position = Vector3(0, H + ridge_h * 0.5, 0)
	k.add_child(gable)
	# papan nama (bagian kebohongan: "Si Manis")
	var plate := TrapMesh.box(k, Vector3(0, H + 0.13, D * 0.5 + 0.005), Vector3(0.36, 0.11, 0.02), trim)
	plate.rotation.x = -0.05
	var lbl := Label3D.new()
	lbl.text = "SI MANIS"
	lbl.font_size = 44
	lbl.pixel_size = 0.0022
	lbl.modulate = Color(0.96, 0.9, 0.74)
	lbl.outline_size = 0
	lbl.double_sided = false
	lbl.position = Vector3(0, H + 0.13, D * 0.5 + 0.017)
	lbl.shaded = true
	k.add_child(lbl)
	# collision: dinding + atap prisma (lereng 50° → kucing merosot)
	var body := StaticBody3D.new()
	k.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(W, H, D)
	cs.shape = bs
	cs.position = Vector3(0, H * 0.5, 0)
	body.add_child(cs)
	var rc := CollisionShape3D.new()
	var cv := ConvexPolygonShape3D.new()
	cv.points = PackedVector3Array([
		Vector3(-half_w, 0, -D * 0.5 - 0.1), Vector3(half_w, 0, -D * 0.5 - 0.1),
		Vector3(-half_w, 0, D * 0.5 + 0.1), Vector3(half_w, 0, D * 0.5 + 0.1),
		Vector3(0, ridge_h, -D * 0.5 - 0.1), Vector3(0, ridge_h, D * 0.5 + 0.1)])
	rc.shape = cv
	rc.position = Vector3(0, H, 0)
	body.add_child(rc)


func LevelPropKit_wood(c: Color) -> StandardMaterial3D:
	return load("res://scripts/level_prop_kit.gd").get_wood_plank_material(c)


func _fur_mat() -> StandardMaterial3D:
	var key := "chained_dog_fur"
	if TrapMesh._mats.has(key):
		return TrapMesh._mats[key]
	var noise := FastNoiseLite.new()
	noise.seed = 31
	noise.frequency = 0.35
	noise.fractal_octaves = 3
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	grad.colors = PackedColorArray([Color(0.84, 0.82, 0.8), Color(1.04, 1.0, 0.96)])
	var alb := NoiseTexture2D.new()
	alb.width = 128
	alb.height = 128
	alb.seamless = true
	alb.noise = noise
	alb.color_ramp = grad
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = alb
	m.roughness = 0.84
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 7.0
	# normal mapping: serat bulu pendek
	if ResourceLoader.exists(TEX_FUR_NORMAL):
		m.normal_enabled = true
		m.normal_texture = load(TEX_FUR_NORMAL)
		m.normal_scale = 0.55
	TrapMesh._mats[key] = m
	return m


func _ear_mat() -> StandardMaterial3D:
	# subsurface scattering: daun telinga tipis tembus cahaya matahari sore saat backlit
	var key := "chained_dog_ear"
	if TrapMesh._mats.has(key):
		return TrapMesh._mats[key]
	var m := (_fur_mat().duplicate() as StandardMaterial3D)
	m.backlight_enabled = true
	m.backlight = Color(0.55, 0.22, 0.1)
	TrapMesh._mats[key] = m
	return m


func _build_dog() -> void:
	_vis = TrapMesh.pivot(self, Vector3.ZERO, "Dog")
	_roll = TrapMesh.pivot(_vis, Vector3.ZERO, "Roll")
	_body = TrapMesh.pivot(_roll, Vector3(0, BODY_Y, 0), "Body")
	var meshes := _load_parts()
	var fur := _fur_mat()
	var origin := {
		"Head": Vector3(0, 0.64, -0.36), "Jaw": Vector3(0, 0.635, -0.47),
		"EarL": Vector3(0.062, 0.775, -0.40), "EarR": Vector3(-0.062, 0.775, -0.40),
		"Tail": Vector3(0, 0.51, 0.37),
		"LegFL": Vector3(0.088, 0.40, -0.165), "LegFR": Vector3(-0.088, 0.40, -0.165),
		"LegBL": Vector3(0.09, 0.42, 0.25), "LegBR": Vector3(-0.09, 0.42, 0.25),
	}
	var body_o := Vector3(0, BODY_Y, 0)
	_add_part(_body, meshes, "Torso", fur)
	_head = TrapMesh.pivot(_body, origin["Head"] - body_o, "Head")
	_add_part(_head, meshes, "Head", fur)
	_jaw = TrapMesh.pivot(_head, origin["Jaw"] - origin["Head"], "Jaw")
	_add_part(_jaw, meshes, "Jaw", fur)
	for nm in ["EarL", "EarR"]:
		var e := TrapMesh.pivot(_head, origin[nm] - origin["Head"], nm)
		_add_part(e, meshes, nm, _ear_mat())
		_ears.append(e)
	_tail = TrapMesh.pivot(_body, origin["Tail"] - body_o, "Tail")
	_add_part(_tail, meshes, "Tail", fur)
	for nm in ["LegFL", "LegFR", "LegBL", "LegBR"]:
		var l := TrapMesh.pivot(_body, origin[nm] - body_o, nm)
		_add_part(l, meshes, nm, fur)
		_legs.append(l)
	# Mata basah mengilap + kelopak berbulu (tertutup saat tidur)
	var eye := TrapMesh.mat("dog_eye_wet", Color(0.06, 0.035, 0.02), 0.08, 0.0, 1.0)
	var lid := TrapMesh.mat("dog_lid", Color(0.5, 0.31, 0.15), 0.9)
	for sx in [1.0, -1.0]:
		var ep: Vector3 = Vector3(0.05 * sx, 0.722, -0.522) - (origin["Head"] as Vector3)
		TrapMesh.sphere(_head, ep, 0.019, eye, Vector3.ONE, 12)
		add_tell_glow(_head, ep + Vector3(0, 0, -0.012), 0.012, Color(1.0, 0.62, 0.2))
		var lp := TrapMesh.pivot(_head, ep + Vector3(0, 0.004, 0.0))
		TrapMesh.sphere(lp, Vector3.ZERO, 0.0235, lid, Vector3(1.05, 1.0, 1.08), 12)
		# garis kelopak gelap: mata terpejam terbaca dari jauh
		TrapMesh.box(lp, Vector3(0, -0.004, -0.021), Vector3(0.036, 0.005, 0.006), TrapMesh.mat("dog_lash", Color(0.08, 0.04, 0.02), 0.9))
		_lids.append(lp)
	# Kalung kulit biru + gelang rantai
	_collar = TrapMesh.pivot(_body, Vector3(0, 0.555, -0.285) - body_o, "Collar")
	_collar.rotation.x = deg_to_rad(-38.0)
	var cm := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.093
	tm.outer_radius = 0.118
	tm.rings = 24
	tm.ring_segments = 6
	cm.mesh = tm
	cm.material_override = TrapMesh.mat("dog_collar", Color(0.1, 0.24, 0.5), 0.5, 0.0, 0.3)
	cm.scale = Vector3(1.0, 0.7, 1.12)
	_collar.add_child(cm)
	TrapMesh.sphere(_collar, Vector3(0, -0.02, -0.122), 0.018, _steel_mat())
	# Hitbox: moncong + tengkorak (lebih kecil dari visual kepala; ujung = ujung hidung)
	_hazard = make_hazard(Vector3(0.17, 0.17, 0.27), Vector3(0, 0.03, -0.14), _head)


func _load_parts() -> Dictionary:
	var out := {}
	if not ResourceLoader.exists(MODEL_PATH):
		return out
	var ps := load(MODEL_PATH) as PackedScene
	if ps == null:
		return out
	var inst := ps.instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		out[String(mi.name)] = (mi as MeshInstance3D).mesh
	inst.free()
	return out


## Bagian dari model Blender; fallback prosedural bila file model tidak ada
func _add_part(parent: Node3D, meshes: Dictionary, nm: String, m: Material) -> void:
	if meshes.has(nm):
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[nm]
		mi.material_override = m
		parent.add_child(mi)
		return
	var tan := TrapMesh.mat("dog_fb_tan", Color(0.6, 0.39, 0.19), 0.85)
	var dark := TrapMesh.mat("dog_fb_dark", Color(0.3, 0.17, 0.08), 0.85)
	match nm:
		"Torso":
			TrapMesh.capsule(parent, Vector3(0, 0.02, 0), 0.15, 0.7, tan, Vector3(PI * 0.5, 0, 0))
			TrapMesh.capsule(parent, Vector3(0, 0.15, -0.3), 0.1, 0.3, tan, Vector3(-0.6, 0, 0))
		"Head":
			TrapMesh.sphere(parent, Vector3(0, 0.06, -0.06), 0.115, tan)
			TrapMesh.capsule(parent, Vector3(0, 0.03, -0.2), 0.055, 0.2, tan, Vector3(PI * 0.5, 0, 0))
			TrapMesh.sphere(parent, Vector3(0, 0.045, -0.275), 0.026, TrapMesh.mat("dog_nose", Color(0.04, 0.035, 0.035), 0.18, 0.0, 0.6))
		"Jaw":
			TrapMesh.box(parent, Vector3(0, -0.01, -0.06), Vector3(0.08, 0.03, 0.14), tan)
		"EarL", "EarR":
			TrapMesh.sphere(parent, Vector3(0, 0.06, 0), 0.05, dark, Vector3(0.9, 1.4, 0.35))
		"Tail":
			TrapMesh.capsule(parent, Vector3(0, 0.14, 0.08), 0.03, 0.32, tan, Vector3(0.5, 0, 0))
		_:
			TrapMesh.capsule(parent, Vector3(0, -0.2, 0), 0.04, 0.42, tan)


func _build_chain() -> void:
	var link := TorusMesh.new()
	link.inner_radius = 0.011
	link.outer_radius = 0.02
	link.rings = 8
	link.ring_segments = 5
	_chain_mm = MultiMesh.new()
	_chain_mm.transform_format = MultiMesh.TRANSFORM_3D
	_chain_mm.mesh = link
	var length := _chain_len()
	_chain_mm.instance_count = int(length / LINK_STEP) + 1
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Chain"
	mmi.multimesh = _chain_mm
	mmi.material_override = _steel_mat()
	add_child(mmi)
	_rope.resize(N_ROPE)
	_rope_prev.resize(N_ROPE)
	_rope_seg = length / float(N_ROPE - 1)


func _chain_len() -> float:
	return reach - (SNOUT_OFF - COLLAR_OFF)


# ---------------------------------------------------------------- geometri
func _fwd(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _player_local() -> Vector3:
	var p := get_player()
	return to_local(p.global_position) if p != null else Vector3(999, 0, 999)


func _player_inside() -> bool:
	var p := get_player()
	if p == null or p.get("is_dead") == true:
		return false
	var lp := to_local(p.global_position)
	return _flat(lp).length() < reach and lp.y < 1.2


## Titik pancingan Meong: titik halaman (dalam jangkauan) yang paling dekat ke kucing
func get_meow_point() -> Vector3:
	var lp := _flat(_player_local())
	if lp.length() > reach:
		lp = lp.normalized() * reach
	return to_global(lp)


func get_kill_focus() -> Vector3:
	return _head.global_position if _head != null else global_position


func _should_trigger() -> bool:
	return _player_inside()


## Kucing terpental menjauh dari moncong anjing
func _knock_dir(player: Node3D) -> Vector3:
	var d := _flat(player.global_position - to_global(_pos))
	return d.normalized() if d.length_squared() > 0.01 else _fwd(_yaw)


# ---------------------------------------------------------------- gerak anjing
## Satu langkah kejar. Kembalikan true bila tersentak di ujung rantai.
func _step(delta: float, target: Vector3, max_speed: float, can_jerk: bool, turn_cap: float = 99.0, stop_dist: float = 0.06) -> bool:
	var to := _flat(target - _pos)
	var dist := to.length()
	var diff := 0.0
	if dist > 0.05:
		var want_yaw := atan2(-to.x, -to.z)
		diff = wrapf(want_yaw - _yaw, -PI, PI)
		var turn := minf(lerpf(9.0, 3.2, clampf(_speed / top_speed, 0.0, 1.0)), turn_cap)
		_yaw += clampf(diff, -turn * delta, turn * delta)
	var want := max_speed * clampf(cos(diff), 0.0, 1.0)
	var acc := accel * (1.4 if max_speed > top_speed else 1.0)
	if dist < stop_dist:
		want = 0.0
	if want > _speed:
		_speed = minf(_speed + acc * delta, want)
	else:
		_speed = maxf(_speed - 20.0 * delta, want)
	var f := _fwd(_yaw)
	var np := _pos + f * _speed * delta
	np.x = clampf(np.x, yard_min_x, yard_max_x)
	np.z = clampf(np.z, yard_min_z, yard_max_z)
	np = _avoid_kennel(np)
	var collar := np + f * COLLAR_OFF
	var L := _chain_len()
	var cl := _flat(collar).length()
	if cl > L:
		var outward := _flat(collar).normalized()
		var target_out := _flat(target).length() > reach - 0.1
		if can_jerk and target_out and f.dot(outward) * _speed > 1.6:
			collar = outward * L
			_pos = collar - f * COLLAR_OFF
			_jerk_dir = outward
			return true
		collar = outward * L
		np = collar - f * COLLAR_OFF
		_speed *= 0.6
	_pos = np
	_gait += _speed * delta * 3.1
	return false


## Anjing membidik ke depan lari kucing (lead ≤ 0,55 dtk). Lari lurus = tertangkap;
## kucing yang berbelok tajam membuat bidikan meleset (kucing menang belokan).
func _intercept() -> Vector3:
	var p := get_player()
	var lp := _flat(_player_local())
	if p == null:
		return lp
	var v := p.get("velocity") as Vector3
	var lv := _flat(global_transform.basis.inverse() * v)
	var lead := clampf((_flat(lp - _pos).length() - SNOUT_OFF) / lunge_speed, 0.0, 0.5)
	return lp + lv * lead


func _avoid_kennel(p: Vector3) -> Vector3:
	var half := Vector2(0.55 + 0.2, 0.45 + 0.2)
	var rel := p - kennel_pos
	if absf(rel.x) < half.x and absf(rel.z) < half.y:
		var px := half.x - absf(rel.x)
		var pz := half.y - absf(rel.z)
		if px < pz:
			p.x = kennel_pos.x + signf(rel.x) * half.x
		else:
			p.z = kennel_pos.z + signf(rel.z if rel.z != 0.0 else 1.0) * half.y
	return p


func _walk_to(delta: float, target: Vector3, face: Vector3, spd: float) -> bool:
	var to := _flat(target - _pos)
	if to.length() > 0.12:
		_step(delta, target, spd, false)
		return false
	_speed = maxf(_speed - 10.0 * delta, 0.0)
	var fd := _flat(face - _pos)
	if fd.length() > 0.05:
		var want_yaw := atan2(-fd.x, -fd.z)
		_yaw += clampf(wrapf(want_yaw - _yaw, -PI, PI), -4.0 * delta, 4.0 * delta)
	return true


func _home_reset() -> void:
	_pos = home_pos
	_yaw = HOME_YAW
	_speed = 0.0
	_awake = 0.0
	_lie = 1.0
	_p_flail = 0.0
	_bark_t = 0.0
	_mode = Mode.CHASE
	if _roll != null:
		_roll.transform = Transform3D.IDENTITY
	_rest_rope()
	_apply_pose(0.0)


# ---------------------------------------------------------------- hook ritme
func _variant_setup(v: int) -> void:
	# 0 = tidur pulas, 1 = tidur ayam (berjaga di tepi lingkaran). Tell & jangkauan sama.
	fake_recovery = false
	_cycle_fake = false
	windup_time = _base_windup
	set_meta("guard", v == 1)


func _is_guard() -> bool:
	return bool(get_meta("guard", false))


func _idle_process(delta: float, near: bool) -> void:
	_t += delta
	var lp := _player_local()
	var cat_d := _flat(lp).length()
	var p := get_player()
	var cat_ok: bool = p != null and p.get("is_dead") != true
	var guard: bool = _is_guard() and near and cat_ok and cat_d < reach + 2.6
	_reset_pose_vars()
	# Gonggong setiap 3 detik saat melihat kucing mendekat dalam pandangan halaman
	if cat_ok and near and cat_d < reach + 2.8 and (_awake > 0.3 or guard):
		_bark_t -= delta
		if _bark_t <= 0.0:
			_bark_t = BARK_INTERVAL
			AudioManager.play_dog_bark(to_global(_pos), randf_range(0.84, 0.96), -2.5)
	if guard:
		# Tidur ayam: bangun, berjaga di tepi menghadap kucing (tanpa geram: geram = tanda mengejar)
		_awake = minf(_awake + delta * 4.0, 1.0)
		_lie = maxf(_lie - delta * 3.0, 0.0)
		var g := _flat(lp).normalized() * (_chain_len() * 0.72)
		_walk_to(delta, g, lp, 1.8)
		_sniff_t -= delta
		if _sniff_t <= 0.0:
			_sniff_t = 1.7
			AudioManager.play_at(global_transform * _pos, "sniff", -10.0, 0.9, 10.0)
		_p_wag = 0.25
	else:
		var home := _pos.distance_to(home_pos) < 0.12
		if not home:
			_awake = minf(_awake + delta * 4.0, 1.0)
			_lie = maxf(_lie - delta * 3.0, 0.0)
			_walk_to(delta, home_pos, home_pos + _fwd(HOME_YAW), 1.6)
		else:
			_yaw = lerp_angle(_yaw, HOME_YAW, minf(delta * 5.0, 1.0))
			_speed = 0.0
			_lie = minf(_lie + delta * 1.6, 1.0)
			if _lie > 0.6:
				_awake = maxf(_awake - delta * 1.5, 0.0)
		if _awake < 0.05 and near:
			# dengkur hanya saat kucing di sekitar halaman (audio diegetik, bukan tanda bahaya)
			_snore_t -= delta
			if _snore_t <= 0.0:
				_snore_t = 2.6
				AudioManager.play_at(global_transform * _pos, "snore", -11.0, 1.0, 9.0)
	_apply_pose(delta)
	_rope_step(delta)


func _reset_pose_vars() -> void:
	_p_head_pitch = 0.0
	_p_head_yaw = 0.0
	_p_jaw = 0.0
	_p_wag = 0.0
	_p_body_pitch = 0.0
	_p_crouch = 0.0
	_p_flail = 0.0


func _on_windup_start() -> void:
	AudioManager.play_at(to_global(_pos), "growl", -5.0, 0.92, 16.0)


func _windup_process(delta: float, progress: float) -> void:
	_t += delta
	_reset_pose_vars()
	# mata terbuka dulu, kuping naik, badan bangkit; geram + bibir terangkat; badan menghadap kucing
	_awake = maxf(_awake, clampf(progress * 3.0, 0.0, 1.0))
	_lie = minf(_lie, 1.0 - clampf((progress - 0.15) * 2.2, 0.0, 1.0))
	var tgt := to_local(lure_pos) if lured else _player_local()
	var fd := _flat(tgt - _pos)
	if fd.length() > 0.05:
		_yaw = lerp_angle(_yaw, atan2(-fd.x, -fd.z), minf(delta * 7.0, 1.0))
	_speed = 0.0
	_p_crouch = clampf((progress - 0.5) * 2.0, 0.0, 1.0)
	_p_jaw = 0.12 + sin(_t * 40.0) * 0.03
	_p_head_pitch = -0.12 * _p_crouch
	_apply_pose(delta)
	_rope_step(delta)


func _on_commit_start() -> void:
	_bark_t = BARK_INTERVAL
	AudioManager.play_dog_bark(to_global(_pos), 0.86, -1.5)
	AudioManager.play_at(to_global(_pos), "chain", -9.0, 1.1, 16.0)
	set_hazard(_hazard, true)
	_awake = 1.0
	_lie = 0.0
	_mode = Mode.LURE if lured else Mode.CHASE
	_target = _flat(to_local(lure_pos)) if lured else Vector3.ZERO
	_lunge_target = _intercept()
	var lt := _flat(_lunge_target - _pos)
	if lt.length() > 0.05:
		_yaw = atan2(-lt.x, -lt.z)
	_speed = maxf(_speed, 1.2)


func _commit_process(delta: float, t: float) -> bool:
	_t += delta
	_reset_pose_vars()
	var p := get_player()
	if p != null and p.get("is_dead") == true:
		_rec = Rec.KILL
		return true
	# Gonggong rutin setiap 3 detik selama melihat & mengejar kucing!
	_bark_t -= delta
	if _bark_t <= 0.0:
		_bark_t = BARK_INTERVAL
		AudioManager.play_dog_bark(to_global(_pos), randf_range(0.82, 0.95), -1.5)
	var target := _target
	var turn_cap := 99.0
	if _mode == Mode.CHASE:
		# Lompatan awal terkunci ke titik cegat saat commit (kucing yang belok tajam saat itu lolos),
		# sesudahnya mengejar biasa dengan bidikan ke depan
		if t < lunge_time and not lured:
			target = _lunge_target
			turn_cap = 1.6
		else:
			target = _intercept()
	elif _flat(_pos + _fwd(_yaw) * SNOUT_OFF - _target).length() < 0.4 or _flat(_pos - _target).length() < 0.5:
		# sampai di sumber suara: kejar bila kucing di dalam lingkaran, selain itu mengendus
		if _player_inside():
			_mode = Mode.CHASE
		else:
			_rec = Rec.SNIFF
			return true
	var vmax := lunge_speed if t < lunge_time else top_speed
	# berhenti saat MONCONG (bukan pusat badan) sampai di sasaran
	var jerked := _step(delta, target, vmax, true, turn_cap, SNOUT_OFF * 0.8)
	# kepala rendah menjulur; makin dekat kucing makin menunduk menggigit (hitbox ikut kepala)
	var snout := _pos + _fwd(_yaw) * SNOUT_OFF
	var near_cat := 1.0 - clampf((_flat(_player_local() - snout).length() - 0.25) / 0.9, 0.0, 1.0)
	_p_head_pitch = -0.3 - 0.4 * near_cat
	_p_jaw = 0.25 + absf(sin(_t * 9.0)) * 0.15 + 0.2 * near_cat
	_p_body_pitch = sin(_gait) * 0.06 - 0.08
	_p_crouch = 0.35
	_apply_pose(delta)
	_rope_step(delta)
	if jerked:
		_rec = Rec.TUMBLE
		return true
	if t >= chase_time:
		_rec = Rec.PANT
		return true
	return false


func _on_recovery_start() -> void:
	match _rec:
		Rec.TUMBLE:
			recovery_time = 1.05
			AudioManager.play_at(to_global(_pos), "chain", -1.0, 1.0, 16.0)
			AudioManager.play_at(to_global(_pos), "yelp", -5.0, 1.0, 16.0)
			var p := get_player()
			if p != null and p.has_method("shake_commit"):
				p.call("shake_commit", to_global(_pos))
			# rantai mencambuk lurus sesaat
			for i in range(1, N_ROPE - 1):
				_rope_prev[i] = _rope[i] - Vector3(0, 0.05, 0)
		Rec.KILL:
			recovery_time = 1.2
			AudioManager.play_at(to_global(_pos), "smug", -6.0, 0.8, 16.0)
		Rec.SNIFF:
			recovery_time = 0.75
			AudioManager.play_at(to_global(_pos), "sniff", -6.0, 1.0, 16.0)
		_:
			recovery_time = 0.7
	_speed = 0.0


func _recovery_process(delta: float, t: float) -> void:
	_t += delta
	_reset_pose_vars()
	match _rec:
		Rec.TUMBLE:
			_tumble(t)
		Rec.KILL:
			_lie = 0.0
			_p_crouch = -0.4   # duduk tegak, bangga
			_p_wag = 1.0
			_p_head_pitch = 0.25
			_p_jaw = 0.18
		Rec.SNIFF:
			_p_head_pitch = -0.45
			_p_head_yaw = sin(t * 9.0) * 0.35
			_p_wag = 0.3
		_:
			_p_jaw = 0.3 + absf(sin(t * 16.0)) * 0.15
			_p_wag = 0.4
	_apply_pose(delta)
	_rope_step(delta)


## Terjungkal: leher tersentak ke belakang, badan terbalik telentang, kaki mengayuh, lalu bangun sebal
func _tumble(t: float) -> void:
	var T := recovery_time
	var a := clampf(t / 0.13, 0.0, 1.0)
	var flip := smoothstep(0.1, 0.42, t)
	var back := smoothstep(T - 0.3, T - 0.05, t)
	var roll := PI * flip + PI * back
	var hop := sin(clampf((t - 0.1) / 0.32, 0.0, 1.0) * PI) * 0.22
	var up := absf(sin(roll * 0.5))
	var h := lerpf(0.34, 0.2, up)
	var side := 1.0 if wrapf(_yaw, -PI, PI) > 0.0 else -1.0
	var b := Basis(Vector3.FORWARD, roll * side) * Basis(Vector3.RIGHT, 0.7 * a * (1.0 - flip))
	_roll.transform = Transform3D(Basis.IDENTITY, Vector3(0, h + hop, 0)) * Transform3D(b, Vector3.ZERO) \
		* Transform3D(Basis.IDENTITY, Vector3(0, -0.34, 0))
	_p_head_pitch = 0.5 * a * (1.0 - flip) + 0.3 * up
	_p_head_yaw = sin(t * 30.0) * 0.4 * back
	_p_jaw = 0.35 * up
	_p_flail = up
	_p_wag = 0.0
	if t > T - 0.06:
		_roll.transform = Transform3D.IDENTITY


func _on_reset() -> void:
	# Siklus selesai: anjing tetap di tempat; _idle_process membawanya pulang lalu tidur
	if _roll != null:
		_roll.transform = Transform3D.IDENTITY
	_mode = Mode.CHASE


func _on_kill_gag() -> void:
	AudioManager.play_at(to_global(_pos), "bark", -6.0, 1.15, 16.0)


## Respawn: anjing selalu kembali tidur di depan kandang (juga bila kucing respawn > 14 m)
func _on_player_respawned(p: Node3D) -> void:
	if phase == Phase.FROZEN:
		return
	super(p)
	end_tell(self)
	_set_all_hazards(false)
	_late_t = -1.0
	lured = false
	is_followup = false
	_followup_used = false
	_engaged = false
	_killed_this_cycle = false
	if phase != Phase.IDLE:
		_enter(Phase.IDLE)
	_home_reset()


# ---------------------------------------------------------------- pose
func _apply_pose(_delta: float) -> void:
	if _vis == null:
		return
	_vis.position = _pos
	_vis.rotation = Vector3(0, _yaw, 0)
	var lie := _lie
	var run := clampf(_speed / top_speed, 0.0, 1.0)
	var breathe := sin(_t * (2.0 if _awake < 0.5 else 4.5)) * (0.006 + 0.004 * _awake)
	var crouch := _p_crouch
	_body.position.y = BODY_Y - LIE_DROP * lie - 0.06 * maxf(crouch, 0.0) + 0.05 * maxf(-crouch, 0.0) \
		+ absf(sin(_gait)) * 0.035 * run + breathe
	_body.rotation.x = _p_body_pitch - 0.12 * maxf(crouch, 0.0) + 0.38 * maxf(-crouch, 0.0) + 0.04 * lie
	_body.scale = Vector3(1.0 + breathe * 1.5, 1.0 + breathe * 1.5, 1.0)
	# kaki: lari (gallop), rebah (sphinx), mengayuh saat telentang
	var sw := 0.85 * run
	var paddle := _p_flail
	for i in range(4):
		var l := _legs[i]
		var front := i < 2
		var ph := _gait + (0.0 if front else PI) + (0.35 if i % 2 == 1 else 0.0)
		var rx := sin(ph) * sw
		var rz := 0.0
		if lie > 0.0:
			rx = lerpf(rx, 1.45 if front else 1.25, lie)
			rz = lerpf(0.0, (0.0 if front else 0.45) * (1.0 if i % 2 == 0 else -1.0), lie)
		if paddle > 0.0:
			rx = lerpf(rx, sin(_t * 26.0 + float(i) * 1.7) * 0.7, paddle)
		if not front and crouch < 0.0:
			rx = lerpf(rx, 1.2, -crouch)
		if front and crouch > 0.0:
			rx = lerpf(rx, -0.35, crouch * (1.0 - run))
		l.rotation = Vector3(rx, 0.0, rz)
	# kepala: tidur = dagu di kaki depan; bangun = tegak menatap
	var sleepy := lie * (1.0 - _awake)
	_head.rotation.x = lerpf(_p_head_pitch, -0.42, lie * (1.0 - _awake * 0.7)) - 0.2 * sleepy + sin(_gait * 2.0) * 0.05 * run
	_head.rotation.y = _p_head_yaw + 0.22 * sleepy
	_head.rotation.z = 0.28 * sleepy
	_jaw.rotation.x = -_p_jaw
	# kuping: terkulai rebah ke belakang saat tidur → tegak saat bangun (tell utama)
	var up := smoothstep(0.0, 1.0, _awake)
	for i in range(_ears.size()):
		var s := 1.0 if i == 0 else -1.0
		_ears[i].rotation = Vector3(lerpf(1.25, -0.12, up) + 0.18 * run, 0.0, lerpf(-0.55 * s, -0.08 * s, up))
	# kelopak mata
	var open := clampf(_awake * 1.4, 0.0, 1.0)
	for lp in _lids:
		lp.scale = Vector3(1.0, lerpf(1.0, 0.12, open), 1.0)
		lp.position.y = 0.722 - 0.64 + 0.004 + 0.018 * open
	# ekor
	var wag := _p_wag
	_tail.rotation = Vector3(lerpf(-0.2 + 0.25 * run, 1.0, lie), sin(_t * 18.0) * 0.6 * wag, 0.0)


# ---------------------------------------------------------------- rantai (verlet)
func _collar_local() -> Vector3:
	if _collar == null:
		return home_pos + Vector3(0, 0.3, 0)
	return to_local(_collar.global_position + _collar.global_transform.basis * Vector3(0, -0.02, -0.122))


func _rest_rope() -> void:
	if _rope.size() != N_ROPE:
		return
	var a := Vector3(0, ANCHOR_Y, 0)
	_apply_pose(0.0)
	var c := _collar_local()
	# rantai tergeletak membentuk lengkung ke arah datang kucing: memperlihatkan panjangnya
	var b := chain_rest_bend
	var la := a.distance_to(b)
	var lb := b.distance_to(c)
	for i in range(N_ROPE):
		var s := float(i) / float(N_ROPE - 1) * (la + lb)
		var p: Vector3
		if s < la:
			p = a.lerp(b, s / la)
		else:
			p = b.lerp(c, (s - la) / lb)
		_rope[i] = p
		_rope_prev[i] = p
	_rope_sleep = 0
	for k in 60:
		_rope_sim(1.0 / 60.0)
	_update_links()


func _rope_step(delta: float) -> void:
	var moving := _speed > 0.05 or phase == Phase.RECOVERY or phase == Phase.COMMIT
	if moving:
		_rope_sleep = 45
	elif _rope_sleep <= 0:
		return
	_rope_sleep -= 1
	_rope_sim(minf(delta, 1.0 / 30.0))
	_update_links()


func _rope_sim(dt: float) -> void:
	var g := Vector3(0, -9.8 * dt * dt, 0)
	var ground := 0.022
	for i in range(1, N_ROPE - 1):
		var p := _rope[i]
		var v := (p - _rope_prev[i]) * 0.985
		if p.y <= ground + 0.005:
			v.x *= 0.55   # gesekan tanah: rantai terseret, tidak meluncur
			v.z *= 0.55
		_rope_prev[i] = p
		_rope[i] = p + v + g
	_rope[0] = Vector3(0, ANCHOR_Y, 0)
	_rope[N_ROPE - 1] = _collar_local()
	for it in 14:
		for i in range(N_ROPE - 1):
			var a := _rope[i]
			var b := _rope[i + 1]
			var d := b - a
			var len := d.length()
			if len < 0.0001:
				continue
			var corr := d * ((len - _rope_seg) / len)
			if i == 0:
				_rope[i + 1] = b - corr
			elif i + 1 == N_ROPE - 1:
				_rope[i] = a + corr
			else:
				_rope[i] = a + corr * 0.5
				_rope[i + 1] = b - corr * 0.5
		for i in range(1, N_ROPE - 1):
			if _rope[i].y < ground:
				_rope[i].y = ground


func _update_links() -> void:
	if _chain_mm == null:
		return
	var n := _chain_mm.instance_count
	var seg_i := 0
	var seg_s := 0.0
	var acc := 0.0
	for k in range(n):
		var s := float(k) * LINK_STEP
		while seg_i < N_ROPE - 2 and acc + _rope[seg_i].distance_to(_rope[seg_i + 1]) < s:
			acc += _rope[seg_i].distance_to(_rope[seg_i + 1])
			seg_i += 1
		var a := _rope[seg_i]
		var b := _rope[seg_i + 1]
		var sl := maxf(a.distance_to(b), 0.0001)
		seg_s = clampf((s - acc) / sl, 0.0, 1.0)
		var p := a.lerp(b, seg_s)
		var tdir := (b - a) / sl
		var up := Vector3.UP if absf(tdir.y) < 0.95 else Vector3.RIGHT
		var x := up.cross(tdir).normalized()
		var y := tdir.cross(x).normalized()
		var basis := Basis(x, y, tdir)
		if k % 2 == 1:
			basis = basis * Basis(Vector3.BACK, PI * 0.5)
		basis = basis * Basis.from_scale(Vector3(1.0, 1.0, 1.55))
		_chain_mm.set_instance_transform(k, Transform3D(basis, p))
