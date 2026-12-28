@tool
extends Node3D
## Visual & animasi sekunder kucing hitam (dipasang di PlayerCat/VisualRoot).
##
## - Membangun seluruh tubuh kucing secara prosedural (tanpa asset eksternal) di bawah pivot
##   lama yang dipakai scripts/player_cat.gd: BodyPivot, BodyPivot/HeadPivot,
##   BodyPivot/TailPivot, LegFL/LegFR/LegBL/LegBR. Path & transform pivot tidak berubah.
## - player_cat.gd tetap menggerakkan pivot utama (ayunan kaki, bounce badan, ekor, kepala).
##   Rig ini menambah lapisan: ekor berruas melengkung, lutut/hock menekuk, kedip, telinga
##   berkedut, squash & stretch saat lompat/mendarat, pose jatuh & mati, duduk senang saat menang.
## - Murni visual: tidak menyentuh velocity, collision, input, atau kamera.

const B = preload("res://scripts/visual/cat_mesh_builder.gd")
const SH_FUR = preload("res://shaders/characters/cat_fur.gdshader")
const SH_SHELL = preload("res://shaders/characters/cat_fur_shell.gdshader")
const SH_EYE = preload("res://shaders/characters/cat_eye.gdshader")
const TEX_STRANDS := "res://assets/textures/characters/fur_strands.png"
const TEX_FUR_N := "res://assets/textures/characters/fur_normal.png"
const TEX_COLLAR := "res://assets/textures/characters/collar_weave.png"
const TEX_COLLAR_N := "res://assets/textures/characters/collar_normal.png"

const TAIL_SEGMENTS := 7
const TAIL_SEG_LEN := 0.048
const TAIL_REST := [1.22, -0.16, -0.2, -0.22, -0.22, -0.2, -0.16]

# ---- model kucing ber-rig (utama). Bila file tidak ada, rig prosedural lama dipakai.
# "Black Cat" oleh vinish.dev, CC BY 4.0, ditambah kalung lewat tools/cat/prepare_black_cat.py.
const CAT_MODEL := "res://assets/characters/cat/black_cat.glb"
const POSE_MODIFIER := preload("res://scripts/visual/cat_pose_modifier.gd")
const SH_FUR_MODEL = preload("res://shaders/characters/cat_fur_model.gdshader")
const SH_FUR_MODEL_SHELL = preload("res://shaders/characters/cat_fur_model_shell.gdshader")
const SH_EYE_MODEL = preload("res://shaders/characters/cat_eye_model.gdshader")
const SH_OCCLUDED_RIM = preload("res://shaders/characters/cat_occluded_rim.gdshader")
const MODEL_SCALE := 1.35            # model asli 24 cm di bahu; disamakan dengan ukuran kucing lama
const MODEL_PITCH_H := 0.20          # tinggi titik putar pitch badan (ruang model, m)
const BELL_SOCKET := Vector3(0.0, 0.12619, 0.12838)   # titik depan-bawah kalung (ruang model, versi anggora berisi)
const BELL_OUT := Vector3(0.0, -0.9185, 0.3953)       # arah keluar dari leher di titik itu
const BELL_SIZE := 1.2               # lonceng sedikit diperbesar agar terbaca dari kamera gameplay
const MENU_SCALE := 1.5
## Skala visual kucing saat bermain (VisualRoot, seragam). Collider tidak ikut berubah.
## Zona luar 1.2; Zone 3 (rumah raksasa) menaikkannya lewat set_gameplay_scale().
const GAMEPLAY_SCALE := 1.2
const PROUD_HEAD := 0.10             # dagu sedikit terangkat: postur tegak percaya diri
const PROUD_TAIL := 0.35             # ekor plume dibawa lebih tinggi
const LEAP_T := 0.19                 # detik di klip Run saat kaki paling terentang
## Titik blend dalam m/s game: jalan 3,8 = Trot (diagonal), sprint 5,2 = Run (gallop)
const LOCO_POINTS := {"Idle": 0.0, "Walk": 1.0, "Trot": 3.8, "Run": 5.2}
## Laju telapak saat menapak di klip asli (m/s ruang model, skala 1), diukur dari tulang Front_Paw_L
const NAT_WALK := 0.148
const NAT_TROT := 0.40
const NAT_RUN := 0.745
## Pembesaran ayun kaki: jalan / sprint (langkah sprint lebih panjang dan terentang)
const STRIDE_WALK := 1.8
const STRIDE_RUN := 2.05

static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}

var _player: CharacterBody3D = null
var _menu_mode := false
var _t := 0.0
var _body: Node3D
var _head: Node3D
var _tail_pivot: Node3D
var _tail: Array[Node3D] = []
var _legs: Dictionary = {}      # nama -> {root, upper, lower, paw}
var _ears: Array[Node3D] = []
var _lids: Array[Node3D] = []
var _blink_timer := 2.0
var _blink := 0.0
var _twitch_timer := 3.0
var _twitch := 0.0
var _twitch_side := 0
var _sq := 0.0
var _sqv := 0.0
var _prev_floor := true
var _prev_vy := 0.0
var _sit := 0.0
var _dead := 0.0
var _idle_time := 0.0
var _base_body_y := 0.23
var _leg_base_pos: Dictionary = {}

var _model_mode := false
var _model_pitch: Node3D
var _anim_tree: AnimationTree
var _pose: SkeletonModifier3D
## Lidah menjulur saat stamina sprint ≤ 15% (visual saja), ikut tulang rahang
var _tongue: Node3D
var _bell_mount: Node3D
var _bell_hang: Node3D
var _air := 0.0
var _bell_ang := Vector2.ZERO
var _bell_vel := Vector2.ZERO
var _prev_root_pos := Vector3.ZERO
var _prev_root_vel := Vector3.ZERO
# Idle hidup (Tahap A+): bobot pose jilat / garuk / menguap + waktu aksi
var _skel: Skeleton3D
var _paw_f := -1
var _paw_h := -1
var _paw_f_up := true
var _paw_h_up := true
var _loco_pos := 0.0
var _was_climbing := false
var _w_lick := 0.0
var _w_scratch := 0.0
var _w_yawn := 0.0
var _act_t := 0.0
var _last_pose := 0


func _ready() -> void:
	_body = get_node_or_null("BodyPivot") as Node3D
	if _body == null:
		return
	_head = _body.get_node_or_null("HeadPivot") as Node3D
	_tail_pivot = _body.get_node_or_null("TailPivot") as Node3D
	_base_body_y = _body.position.y
	_model_mode = ResourceLoader.exists(CAT_MODEL)
	if _model_mode:
		_build_model()
	else:
		_build()
	if Engine.is_editor_hint():
		return
	_player = get_parent() as CharacterBody3D
	_menu_mode = _player == null
	if not _menu_mode:
		set_gameplay_scale(GAMEPLAY_SCALE)
	# jalan SETELAH player_cat.gd (prioritas default 0) supaya lapisan rig tidak tertimpa
	process_physics_priority = 10
	process_priority = 10
	set_physics_process(not _menu_mode)
	set_process(_menu_mode)


## Skala visual seragam (pivot, animasi, dan collider tidak berubah). Dipanggil zona bila
## ruangan menuntut kucing lebih besar (mis. Zone 3).
func set_gameplay_scale(s: float) -> void:
	scale = Vector3.ONE * s


# ================================================================== materials
static func _tex(p: String) -> Texture2D:
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


static func fur_material() -> Material:
	if _mats.has("fur"):
		return _mats["fur"]
	var strands := _tex(TEX_STRANDS)
	var m: Material
	if strands == null:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.05, 0.045, 0.05)
		sm.roughness = 0.6
		sm.rim_enabled = true
		sm.rim = 0.6
		m = sm
	else:
		var fm := ShaderMaterial.new()
		fm.shader = SH_FUR
		fm.set_shader_parameter("strands", strands)
		fm.set_shader_parameter("fur_normal", _tex(TEX_FUR_N))
		var shell := ShaderMaterial.new()
		shell.shader = SH_SHELL
		shell.set_shader_parameter("strands", strands)
		fm.next_pass = shell
		m = fm
	_mats["fur"] = m
	return m


static func ear_inner_material() -> Material:
	if _mats.has("ear_inner"):
		return _mats["ear_inner"]
	var strands := _tex(TEX_STRANDS)
	var m: Material
	if strands == null:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.72, 0.36, 0.38)
		m = sm
	else:
		var fm := ShaderMaterial.new()
		fm.shader = SH_FUR
		fm.set_shader_parameter("strands", strands)
		fm.set_shader_parameter("fur_normal", _tex(TEX_FUR_N))
		fm.set_shader_parameter("col_black", Color(0.52, 0.22, 0.24))
		fm.set_shader_parameter("col_brown", Color(0.66, 0.32, 0.32))
		fm.set_shader_parameter("col_gray", Color(0.80, 0.52, 0.52))
		fm.set_shader_parameter("tabby", 0.0)
		fm.set_shader_parameter("tile_m", 0.06)
		fm.set_shader_parameter("rim_glow", 0.1)
		fm.set_shader_parameter("anisotropy", 0.2)
		m = fm
	_mats["ear_inner"] = m
	return m


static func _std(key: String, col: Color, rough: float, metal: float = 0.0, emis: float = 0.0, clear: float = 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emis
	if clear > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = clear
		m.clearcoat_roughness = 0.15
	_mats[key] = m
	return m


static func nose_material() -> Material:
	return _std("nose", Color(0.30, 0.12, 0.13), 0.22, 0.0, 0.0, 0.8)


static func pad_material() -> Material:
	return _std("pad", Color(0.26, 0.12, 0.13), 0.38, 0.0, 0.0, 0.4)


static func mouth_material() -> Material:
	return _std("mouth", Color(0.012, 0.008, 0.01), 0.6)


static func whisker_material() -> Material:
	if _mats.has("whisker"):
		return _mats["whisker"]
	var m := _std("whisker", Color(0.96, 0.95, 0.9), 0.35, 0.0, 0.35)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return m


static func eye_material() -> Material:
	if _mats.has("eye"):
		return _mats["eye"]
	var m := ShaderMaterial.new()
	m.shader = SH_EYE
	_mats["eye"] = m
	return m


static func collar_material() -> Material:
	if _mats.has("collar"):
		return _mats["collar"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.74, 0.07, 0.08)
	m.albedo_texture = _tex(TEX_COLLAR)
	m.normal_enabled = m.albedo_texture != null
	m.normal_texture = _tex(TEX_COLLAR_N)
	m.normal_scale = 0.8
	m.roughness = 0.72
	m.rim_enabled = true
	m.rim = 0.25
	m.emission_enabled = true
	m.emission = Color(0.35, 0.02, 0.02)
	m.emission_energy_multiplier = 0.12
	_mats["collar"] = m
	return m


static func gold_material() -> Material:
	return _std("gold", Color(1.0, 0.76, 0.30), 0.16, 1.0, 0.0, 0.5)


static func gold_dark_material() -> Material:
	return _std("gold_dark", Color(0.08, 0.05, 0.02), 0.5, 0.6)


## Lonceng merah (Tahap A+): logam berlapis lak merah, kilap jelas (roughness rendah) + clearcoat
static func bell_red_material() -> Material:
	return _std("bell_red", Color(0.78, 0.07, 0.06), 0.24, 0.55, 0.0, 0.7)


## Fresnel rim light tembus untuk kucing yang tertutup benda (gameplay saja)
static func occluded_rim_material() -> Material:
	if not _mats.has("occluded_rim"):
		var m := ShaderMaterial.new()
		m.shader = SH_OCCLUDED_RIM
		m.render_priority = 2
		_mats["occluded_rim"] = m
	return _mats["occluded_rim"]


# ================================================================== meshes (cache statis)
static func _mesh(key: String, ctor: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = ctor.call()
	return _meshes[key]


static func _torso_mesh() -> Mesh:
	var ctrl := [
		Vector3(0, -0.002, -0.212), Vector3(0, -0.004, -0.198), Vector3(0, -0.004, -0.165), Vector3(0, -0.006, -0.110),
		Vector3(0, 0.004, -0.040), Vector3(0, 0.008, 0.040), Vector3(0, 0.008, 0.112), Vector3(0, 0.010, 0.165),
		Vector3(0, 0.012, 0.196), Vector3(0, 0.012, 0.210)]
	var rad := [
		Vector2(0.008, 0.008), Vector2(0.050, 0.056), Vector2(0.078, 0.086), Vector2(0.086, 0.094),
		Vector2(0.075, 0.082), Vector2(0.074, 0.080), Vector2(0.086, 0.088), Vector2(0.076, 0.076),
		Vector2(0.044, 0.044), Vector2(0.006, 0.006)]
	# versi berisi: badan lebih lebar & dalam (proporsi anggora gemuk lembut)
	for i in range(rad.size()):
		rad[i] = Vector2(rad[i].x * 1.2, rad[i].y * 1.12)
	var s: Array = B.smooth_spine(ctrl, rad, 5)
	return B.loft(s[0], s[1], 28, fur_material())


static func _head_mesh() -> Mesh:
	return B.blob(Vector3(0.118, 0.098, 0.104), [
		[Vector3(-0.78, -0.38, -0.45), 0.020, 0.42], [Vector3(0.78, -0.38, -0.45), 0.020, 0.42],
		[Vector3(0, -0.42, -0.9), 0.016, 0.34], [Vector3(0, -0.65, 0.65), 0.012, 0.5],
		[Vector3(0, 1, 0.1), -0.008, 0.55], [Vector3(-0.4, 0.35, -0.85), 0.004, 0.3], [Vector3(0.4, 0.35, -0.85), 0.004, 0.3],
	], 26, 32, fur_material())


static func _muzzle_mesh() -> Mesh:
	return B.blob(Vector3(0.044, 0.027, 0.034), [
		[Vector3(-0.6, 0.0, -0.75), 0.008, 0.42], [Vector3(0.6, 0.0, -0.75), 0.008, 0.42], [Vector3(0, 1, 0), -0.004, 0.5]],
		12, 18, fur_material())


static func _chin_mesh() -> Mesh:
	return B.blob(Vector3(0.022, 0.013, 0.020), [], 8, 12, fur_material())


static func _nose_mesh() -> Mesh:
	return B.blob(Vector3(0.0125, 0.0075, 0.0085), [[Vector3(0, 1, -0.2), 0.003, 0.5], [Vector3(0, -1, -0.3), -0.003, 0.5]], 10, 14, nose_material())


static func _ear_mesh(inner: bool) -> Mesh:
	var k := 0.68 if inner else 1.0
	var ctrl := [Vector3(0, -0.012, 0), Vector3(0, 0.028, 0.0), Vector3(0, 0.058, 0.003), Vector3(0, 0.084 * (0.93 if inner else 1.0), 0.006), Vector3(0, 0.094 * (0.9 if inner else 1.0), 0.007)]
	var rad := [Vector2(0.046 * k, 0.019 * (0.5 if inner else 1.0)), Vector2(0.036 * k, 0.015 * (0.5 if inner else 1.0)), Vector2(0.021 * k, 0.010 * (0.5 if inner else 1.0)), Vector2(0.006 * k, 0.004), Vector2(0.0015, 0.0015)]
	var s: Array = B.smooth_spine(ctrl, rad, 4)
	return B.loft(s[0], s[1], 16, ear_inner_material() if inner else fur_material())


static func _cap(key: String, a: Vector3, b: Vector3, ra: float, rb: float, mat: Material, segs: int = 14) -> Mesh:
	return _mesh(key, func() -> Mesh: return B.capsule(a, b, ra, rb, segs, mat))


static func _sphere(key: String, radius: float, mat: Material, segs: int = 24) -> Mesh:
	return _mesh(key, func() -> Mesh:
		var sm := SphereMesh.new()
		sm.radius = radius
		sm.height = radius * 2.0
		sm.radial_segments = segs
		sm.rings = segs / 2
		sm.material = mat
		return sm)


# ================================================================== build
func _clear_generated(n: Node) -> void:
	for c in n.get_children():
		if c.has_meta("cat_gen"):
			n.remove_child(c)
			c.free()
		else:
			_clear_generated(c)


func _add(parent: Node3D, node_name: String, mesh: Mesh, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, shadow: bool = true) -> Node3D:
	var n: Node3D
	if mesh != null:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n = mi
	else:
		n = Node3D.new()
	n.name = node_name
	n.position = pos
	n.rotation = rot
	n.scale = scl
	n.set_meta("cat_gen", true)
	parent.add_child(n)
	return n


func _build() -> void:
	_clear_generated(self)
	_tail.clear()
	_ears.clear()
	_lids.clear()
	_legs.clear()
	var fur := fur_material()

	# ---------------- badan + kalung + lonceng
	_add(_body, "Torso", _mesh("torso", _torso_mesh))
	var collar := _add(_body, "Collar", _mesh("collar", func() -> Mesh: return B.strap_ring(0.061, 0.0125, 0.0055, 40, 10, collar_material())),
		Vector3(0, 0.092, -0.170), Vector3(-0.62, 0, 0))
	# lonceng menggantung di depan-bawah kalung (posisi dihitung di ruang BodyPivot agar tegak lurus gravitasi)
	var bell := _add(_body, "Bell", null, Vector3(0, 0.030, -0.232))
	_add_bell_parts(bell)
	collar.set_meta("bell", bell)
	_build_head_tail_legs(fur)


func _add_bell_parts(bell: Node3D) -> void:
	_add(bell, "BellBody", _sphere("bell_body_red", 0.021, bell_red_material(), 28), Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.94, 1.0))
	_add(bell, "BellRidge", _mesh("bell_ridge_red", func() -> Mesh:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.0198
		tm.outer_radius = 0.0222
		tm.rings = 32
		tm.ring_segments = 8
		tm.material = bell_red_material()
		return tm), Vector3(0, 0.002, 0))
	_add(bell, "BellSlot", _mesh("bell_slot", func() -> Mesh:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.026, 0.0028, 0.012)
		bm.material = gold_dark_material()
		return bm), Vector3(0, -0.012, -0.015), Vector3(-0.75, 0, 0), Vector3.ONE, false)
	_add(bell, "BellHole", _sphere("bell_hole", 0.0035, gold_dark_material(), 10), Vector3(0, -0.0205, -0.004), Vector3.ZERO, Vector3.ONE, false)
	_add(bell, "BellLoop", _mesh("bell_loop", func() -> Mesh:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.0045
		tm.outer_radius = 0.0075
		tm.rings = 16
		tm.ring_segments = 6
		tm.material = gold_material()
		return tm), Vector3(0, 0.024, 0.002), Vector3(0, 0, PI * 0.5), Vector3.ONE, false)


func _build_head_tail_legs(fur: Material) -> void:
	# ---------------- kepala
	if _head != null:
		var hc := Vector3(0, 0.035, -0.030)
		_add(_head, "Head", _mesh("head", _head_mesh), hc)
		# moncong pendek + pipi menonjol supaya profil samping terbaca kucing (bukan bola)
		_add(_head, "Muzzle", _mesh("muzzle", _muzzle_mesh), hc + Vector3(0, -0.034, -0.096))
		_add(_head, "Chin", _mesh("chin", _chin_mesh), hc + Vector3(0, -0.058, -0.084))
		_add(_head, "Nose", _mesh("nose", _nose_mesh), hc + Vector3(0, -0.017, -0.124), Vector3(-0.25, 0, 0))
		var mouth := mouth_material()
		_add(_head, "Philtrum", _cap("philtrum", Vector3(0, 0, 0), Vector3(0, -0.012, 0.0), 0.0016, 0.0016, mouth, 6), hc + Vector3(0, -0.026, -0.110), Vector3.ZERO, Vector3.ONE, false)
		for sx in [-1.0, 1.0]:
			var side := "L" if sx < 0.0 else "R"
			_add(_head, "Mouth" + side, _cap("mouth_" + side, Vector3(0, 0, 0), Vector3(sx * 0.014, 0.003, 0.004), 0.0015, 0.0013, mouth, 6), hc + Vector3(0, -0.038, -0.108), Vector3.ZERO, Vector3.ONE, false)
			# mata (bola satuan, shader mata) + kelopak bulu untuk berkedip
			var eye := _add(_head, "Eye" + side, _sphere("eye", 1.0, eye_material(), 32), hc + Vector3(sx * 0.050, 0.014, -0.083), Vector3(0, -sx * 0.34, 0), Vector3(0.034, 0.037, 0.021), false)
			var lid := _add(eye, "Lid" + side, _mesh("lid", func() -> Mesh:
				var sm := SphereMesh.new()
				sm.radius = 1.0
				sm.height = 1.0
				sm.is_hemisphere = true
				sm.radial_segments = 24
				sm.rings = 8
				sm.material = fur
				return sm), Vector3.ZERO, Vector3(1.5, 0, 0), Vector3.ONE * 1.1, false)
			_lids.append(lid)
			# telinga segitiga tegak + bagian dalam kemerahan berbulu
			var ear := _add(_head, "Ear" + side, _mesh("ear_out", func() -> Mesh: return _ear_mesh(false)), hc + Vector3(sx * 0.062, 0.070, 0.004), Vector3(-0.08, sx * 0.38, -sx * 0.30))
			_add(ear, "Inner", _mesh("ear_in", func() -> Mesh: return _ear_mesh(true)), Vector3(0, 0.004, -0.009), Vector3.ZERO, Vector3.ONE, false)
			ear.set_meta("rest", ear.rotation)
			_ears.append(ear)
			# kumis putih tipis (3 per sisi) dari bantalan kumis
			for k in range(3):
				var dy := 0.006 - float(k) * 0.006
				var tip := Vector3(sx * 0.088, dy * 2.2 + 0.006 - float(k) * 0.004, 0.022 + float(k) * 0.006)
				_add(_head, "Whisker%s%d" % [side, k], _cap("whisker_%s_%d" % [side, k], Vector3.ZERO, tip, 0.0016, 0.0006, whisker_material(), 5),
					hc + Vector3(sx * 0.030, -0.036 + dy, -0.100), Vector3.ZERO, Vector3.ONE, false)

	# ---------------- ekor berruas (ruas dianimasikan satu per satu)
	if _tail_pivot != null:
		var parent: Node3D = _tail_pivot
		for i in range(TAIL_SEGMENTS):
			# ekor plume: menebal di tengah, ujung membulat
			var r0 := 0.026 + sin(PI * float(i) / float(TAIL_SEGMENTS)) * 0.014
			var r1 := 0.026 + sin(PI * float(i + 1) / float(TAIL_SEGMENTS)) * 0.014
			if i == TAIL_SEGMENTS - 1:
				r1 = 0.016
			var seg := _add(parent, "Tail%d" % i, _cap("tail_%d" % i, Vector3.ZERO, Vector3(0, TAIL_SEG_LEN, 0), r0, r1, fur, 14),
				Vector3(0, TAIL_SEG_LEN if i > 0 else 0.0, 0), Vector3(TAIL_REST[i], 0, 0))
			_tail.append(seg)
			parent = seg

	# ---------------- kaki: depan lurus, belakang berpaha + hock khas kucing
	for leg_name in ["LegFL", "LegFR", "LegBL", "LegBR"]:
		var root := get_node_or_null(leg_name) as Node3D
		if root == null:
			continue
		var back: bool = leg_name.begins_with("LegB")
		var sx := -1.0 if leg_name.ends_with("L") else 1.0
		var upper := _add(root, "Upper", null)
		var lower: Node3D
		if back:
			# paha belakang kucing yang tebal (haunch) -> siluet belakang khas kucing
			_add(upper, "Thigh", _mesh("thigh", func() -> Mesh: return B.blob(Vector3(0.043, 0.068, 0.060), [[Vector3(0, -1, 0.3), 0.006, 0.5], [Vector3(0, 0.5, 1), 0.01, 0.5]], 12, 16, fur)), Vector3(sx * 0.006, 0.012, 0.010))
			_add(upper, "Shin", _cap("shin_b", Vector3(0, -0.02, 0.008), Vector3(0, -0.074, 0.034), 0.025, 0.019, fur), Vector3.ZERO)
			lower = _add(upper, "Lower", null, Vector3(0, -0.074, 0.034))
			_add(lower, "Hock", _cap("hock", Vector3.ZERO, Vector3(0, -0.058, -0.028), 0.018, 0.017, fur), Vector3.ZERO)
		else:
			_add(upper, "Arm", _cap("arm_f", Vector3(0, 0.03, 0.0), Vector3(0, -0.07, -0.004), 0.030, 0.022, fur), Vector3.ZERO)
			lower = _add(upper, "Lower", null, Vector3(0, -0.070, -0.004))
			_add(lower, "Forearm", _cap("forearm_f", Vector3.ZERO, Vector3(0, -0.060, 0.0), 0.021, 0.018, fur), Vector3.ZERO)
		var paw_pos := Vector3(0, -0.062, -0.030) if back else Vector3(0, -0.064, -0.004)
		var paw := _add(lower, "Paw", _mesh("paw", func() -> Mesh: return B.blob(Vector3(0.024, 0.0155, 0.030), [
			[Vector3(-0.45, 0.25, -0.85), 0.004, 0.25], [Vector3(0.0, 0.3, -0.95), 0.004, 0.25], [Vector3(0.45, 0.25, -0.85), 0.004, 0.25]], 10, 16, fur)),
			paw_pos + Vector3(0, 0, -0.008))
		# bantalan kaki (toe beans) kemerahan di telapak
		_add(paw, "Pad", _sphere("pad_main", 1.0, pad_material(), 12), Vector3(0, -0.0125, 0.006), Vector3.ZERO, Vector3(0.012, 0.0035, 0.010), false)
		for tx in [-0.011, 0.0, 0.011]:
			_add(paw, "Bean", _sphere("pad_main", 1.0, pad_material(), 12), Vector3(tx, -0.0115, -0.014 + absf(tx) * 0.3), Vector3.ZERO, Vector3(0.0048, 0.003, 0.0055), false)
		_legs[leg_name] = {"root": root, "upper": upper, "lower": lower, "paw": paw, "back": back, "sx": sx}
		_leg_base_pos[leg_name] = root.position


# ================================================================== animation
func _physics_process(delta: float) -> void:
	_animate(delta)


func _process(delta: float) -> void:
	_animate(delta)


func _animate(delta: float) -> void:
	if _body == null:
		return
	if _model_mode:
		_animate_model(delta)
		return
	_t += delta
	var vel := Vector3.ZERO
	var on_floor := true
	var dead := false
	var locked := false
	if _player != null:
		vel = _player.velocity
		on_floor = _player.is_on_floor()
		dead = _player.get("is_dead") == true
		locked = _player.get("controls_locked") == true
	var speed := Vector2(vel.x, vel.z).length()
	var run := clampf(speed / 5.4, 0.0, 1.0)
	var idle_pose := int(_player.get("idle_pose")) if _player != null else 0
	var idle_sit := idle_pose >= 1 and on_floor and not dead
	var sit_target := 1.0 if (_menu_mode or (locked and on_floor and not dead) or idle_sit) else 0.0
	_sit = move_toward(_sit, sit_target, delta * (2.5 if sit_target > _sit else 10.0))
	_update_idle_weights(delta, idle_pose if idle_sit else 0)
	_dead = move_toward(_dead, 1.0 if dead else 0.0, delta * 8.0)
	if speed < 0.15 and on_floor and not dead:
		_idle_time += delta
	else:
		_idle_time = 0.0

	# ---- squash & stretch (pegas) : lompat = stretch, mendarat = squash, di udara = sedikit memanjang
	if _player != null and not dead:
		if _prev_floor and not on_floor and vel.y > 2.5:
			_sqv += 3.2
		if on_floor and not _prev_floor and _prev_vy < -2.0:
			_sq = clampf(_prev_vy * 0.03, -0.24, -0.1)
			_sqv = 0.0
	var air_target := 0.0 if on_floor else clampf(absf(vel.y) * 0.012, 0.0, 0.09)
	var acc := -170.0 * (_sq - air_target) - 18.0 * _sqv
	_sqv += acc * delta
	_sq += _sqv * delta
	if dead or _menu_mode:
		_sq = lerpf(_sq, 0.0, delta * 10.0)
		_sqv = 0.0
	_body.scale = Vector3(1.0 - 0.5 * _sq, 1.0 + _sq, 1.0 - 0.15 * _sq)
	_prev_floor = on_floor
	_prev_vy = vel.y

	# ---- pose duduk (menang di kardus / main menu)
	if _sit > 0.001:
		var e := _sit * _sit * (3.0 - 2.0 * _sit)
		_body.rotation.x = lerpf(_body.rotation.x, 0.42, e)
		if _menu_mode:
			_body.position.y += -0.035 * e
		else:
			_body.position.y = lerpf(_body.position.y, _base_body_y - 0.035, e)

	# ---- ekor: gelombang menjalar dari pangkal ke ujung
	var wave_speed := lerpf(3.0, 7.5, run)
	var wave_amp := lerpf(0.22, 0.14, run) * (1.0 - _dead)
	for i in range(_tail.size()):
		var seg := _tail[i]
		var f := float(i + 1) / float(_tail.size())
		var rest: float = TAIL_REST[i]
		if not on_floor and not dead:
			rest *= 0.6 if i > 0 else 1.15            # ekor terangkat lurus saat melompat/jatuh
		rest = lerpf(rest, (0.25 if i == 0 else 0.02), run * 0.45 if i == 0 else run * 0.5)
		rest = lerpf(rest, (2.05 if i == 0 else 0.0), _sit) # duduk: ekor turun ke tanah
		var curl := _sit * (0.42 if i > 0 else 0.0)        # duduk: ekor melingkar ke samping
		var limp := _dead * (0.9 if i == 0 else 0.25)
		seg.rotation.x = rest + sin(_t * wave_speed * 0.5 - f * 2.0) * 0.06 + limp
		seg.rotation.z = sin(_t * wave_speed - f * 2.6) * wave_amp * f * (1.0 - _sit * 0.6) + curl + sin(_t * 1.8 - f * 2.0) * 0.08 * _sit

	# ---- kaki: tekuk lutut/hock mengikuti ayunan dari player_cat.gd, splay saat mati, lipat saat duduk
	for leg_name in _legs.keys():
		var L: Dictionary = _legs[leg_name]
		var root: Node3D = L["root"]
		var lower: Node3D = L["lower"]
		var upper: Node3D = L["upper"]
		var back: bool = L["back"]
		var sx: float = L["sx"]
		var swing := root.rotation.x
		var bend := 0.0
		if on_floor:
			# kaki yang terayun ke belakang menekuk (fase angkat), memberi kesan langkah kucing
			bend = clampf((swing if back else -swing), 0.0, 1.0) * (1.1 if back else 0.9) * run
		else:
			bend = 0.55 if back else 0.25
		lower.rotation.x = lerpf(lower.rotation.x, (-bend if back else bend), clampf(delta * 18.0, 0.0, 1.0))
		upper.rotation.z = lerpf(upper.rotation.z, sx * 0.55 * _dead, clampf(delta * 12.0, 0.0, 1.0))
		var base_pos: Vector3 = _leg_base_pos[leg_name]
		if back:
			upper.rotation.x = lerpf(upper.rotation.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
			if _sit > 0.001:
				var e2 := _sit
				root.position = base_pos + Vector3(sx * 0.012, -0.072, -0.01) * e2
				upper.rotation.x = 1.25 * e2
				lower.rotation.x = -2.35 * e2
			else:
				root.position = base_pos
		elif _sit > 0.001:
			upper.rotation.x = -0.12 * _sit
		else:
			upper.rotation.x = 0.0

	# ---- telinga: kedutan acak, rebah ke belakang saat kena trap / jatuh
	_twitch_timer -= delta
	if _twitch_timer <= 0.0:
		_twitch_timer = randf_range(2.5, 6.0)
		_twitch = 1.0
		_twitch_side = randi() % 2
	_twitch = maxf(0.0, _twitch - delta * 6.0)
	for i in range(_ears.size()):
		var ear := _ears[i]
		var r: Vector3 = ear.get_meta("rest")
		var tw := sin(_twitch * PI) * 0.35 if i == _twitch_side else 0.0
		var back_amt := _dead * 0.75 + (0.18 if (not on_floor and vel.y < -1.0) else 0.0) \
			+ (float(_player.get("fatigue_ears")) * 0.5 if _player != null else 0.0)
		ear.rotation = Vector3(r.x + back_amt, r.y, r.z + (tw if i == 0 else -tw))

	# ---- kedip mata; mata terpejam saat mati, menyipit senang saat duduk menang
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.2, 5.0)
		_blink = 1.0
	_blink = maxf(0.0, _blink - delta * 7.0)
	var close := maxf(sin(_blink * PI), _dead)
	var lid_open := 1.5
	var lid_happy := 0.35
	var lid_closed := -1.5
	var target_lid := lerpf(lid_open, lid_happy, _sit * (0.0 if _menu_mode else 1.0))
	target_lid = lerpf(target_lid, lid_closed, close)
	for lid in _lids:
		lid.rotation.x = target_lid

	# ---- kepala: menoleh pelan saat diam lama (main menu mengatur kepala sendiri)
	if _head != null and not _menu_mode:
		var look := clampf((_idle_time - 1.5) * 0.5, 0.0, 1.0) * (1.0 - _dead)
		_head.rotation.y = lerpf(_head.rotation.y, sin(_t * 0.6) * 0.35 * look, clampf(delta * 4.0, 0.0, 1.0))
		_head.rotation.z = lerpf(_head.rotation.z, (sin(_t * 0.9) * 0.08 * look) + 0.12 * _sit, clampf(delta * 4.0, 0.0, 1.0))
		if _sit > 0.001:
			_head.rotation.x = lerpf(_head.rotation.x, -0.38, _sit)
		# Idle (versi prosedural): jilat = menunduk ke kaki, garuk = miring, menguap = mendongak
		_head.rotation.x += (-0.35 + sin(_act_t * 12.0) * 0.06) * _w_lick + 0.4 * _w_yawn
		_head.rotation.z += 0.35 * _w_scratch * (1.0 + 0.2 * sin(_act_t * 40.0))
	elif _head != null and _menu_mode:
		# main_menu.gd menulis rotasi kepala tiap frame; kompensasi badan yang duduk tegak
		_head.rotation.x += -0.38 * _sit


# ================================================================== idle hidup
## Bobot aksi idle naik pelan (0,25 dtk), turun cepat (≤ 0,1 dtk) saat kucing bangun.
func _update_idle_weights(delta: float, pose: int) -> void:
	if pose != _last_pose:
		_last_pose = pose
		_act_t = 0.0
	_act_t += delta
	var fast := pose == 0
	var rate_up := delta * 4.0
	var rate_dn := delta * (10.0 if fast else 4.0)
	var tl := 1.0 if pose == 2 else 0.0
	var ts := 1.0 if pose == 3 else 0.0
	var ty := 1.0 if pose == 4 else 0.0
	# Tunggu badan duduk dulu sebelum aksi
	if _sit < 0.85:
		tl = 0.0
		ts = 0.0
		ty = 0.0
	_w_lick = move_toward(_w_lick, tl, rate_up if tl > _w_lick else rate_dn)
	_w_scratch = move_toward(_w_scratch, ts, rate_up if ts > _w_scratch else rate_dn)
	_w_yawn = move_toward(_w_yawn, ty, rate_up if ty > _w_yawn else rate_dn)


func _idle_act_w() -> float:
	return maxf(_w_lick, maxf(_w_scratch, _w_yawn))


# ================================================================== model ber-rig
static func fur_model_material(fur_tex: Texture2D, fur_n: Texture2D) -> Material:
	if _mats.has("fur_model"):
		return _mats["fur_model"]
	var strands := _tex(TEX_STRANDS)
	var fm := ShaderMaterial.new()
	fm.shader = SH_FUR_MODEL
	fm.set_shader_parameter("fur_tex", fur_tex)
	fm.set_shader_parameter("fur_normal", fur_n)
	fm.set_shader_parameter("strands", strands if strands != null else fur_tex)
	var shell := ShaderMaterial.new()
	shell.shader = SH_FUR_MODEL_SHELL
	shell.set_shader_parameter("strands", strands if strands != null else fur_tex)
	fm.next_pass = shell
	_mats["fur_model"] = fm
	return fm


static func _model_surface_material(src: Material) -> Material:
	var key := "model_" + src.resource_name
	if _mats.has(key):
		return _mats[key]
	var m: Material = src
	if src.resource_name == "Eye_Gold" and src is StandardMaterial3D:
		var em := ShaderMaterial.new()
		em.shader = SH_EYE_MODEL
		em.set_shader_parameter("iris_tex", (src as StandardMaterial3D).albedo_texture)
		m = em
	elif src is StandardMaterial3D:
		var sm := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
		match src.resource_name:
			"Nose":
				# hidung kulit gelap agak lembap, bukan plastik mengilap
				sm.albedo_color = Color(0.075, 0.058, 0.060)
				sm.roughness = 0.42
				sm.metallic_specular = 0.4
			"Pad":
				sm.albedo_color = Color(0.20, 0.12, 0.12)
			"Whisker":
				sm.roughness = 0.4
		m = sm
	_mats[key] = m
	return m


## Animasi satu pose (loop) yang diambil dari klip lain pada waktu t.
static func _pose_animation(src: Animation, t: float) -> Animation:
	var a := Animation.new()
	a.length = 0.1
	a.loop_mode = Animation.LOOP_LINEAR
	for i in range(src.get_track_count()):
		var type := src.track_get_type(i)
		if type != Animation.TYPE_POSITION_3D and type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_SCALE_3D:
			continue
		var ni := a.add_track(type)
		a.track_set_path(ni, src.track_get_path(i))
		match type:
			Animation.TYPE_POSITION_3D:
				a.position_track_insert_key(ni, 0.0, src.position_track_interpolate(i, t))
			Animation.TYPE_ROTATION_3D:
				a.rotation_track_insert_key(ni, 0.0, src.rotation_track_interpolate(i, t))
			Animation.TYPE_SCALE_3D:
				a.scale_track_insert_key(ni, 0.0, src.scale_track_interpolate(i, t))
	return a


var _pending_ref: Dictionary = {}


## Pose berdiri (Idle t=0) tiap tulang kaki = acuan pembesaran ayun langkah
func _stride_ref_from(idle: Animation, skels: Array) -> void:
	_pending_ref = {}
	if skels.is_empty():
		return
	var sk := skels[0] as Skeleton3D
	for bn in ["Front_Upper_L", "Front_Upper_R", "Hind_Upper_L", "Hind_Upper_R",
			"Front_Lower_L", "Front_Lower_R", "Hind_Lower_L", "Hind_Lower_R"]:
		var bi := sk.find_bone(bn)
		if bi < 0:
			continue
		var q := sk.get_bone_rest(bi).basis.get_rotation_quaternion()
		if idle != null:
			for i in range(idle.get_track_count()):
				if idle.track_get_type(i) == Animation.TYPE_ROTATION_3D and String(idle.track_get_path(i)).ends_with(":" + bn):
					q = idle.rotation_track_interpolate(i, 0.0)
					break
		_pending_ref[bn] = q


func _build_model() -> void:
	_clear_generated(self)
	var ps := load(CAT_MODEL) as PackedScene
	if ps == null:
		_model_mode = false
		_build()
		return
	_model_pitch = _add(self, "CatPitch", null, Vector3(0, MODEL_PITCH_H * MODEL_SCALE, 0))
	var model := ps.instantiate() as Node3D
	model.name = "CatModel"
	model.position = Vector3(0, -MODEL_PITCH_H * MODEL_SCALE, 0)
	model.rotation = Vector3(0, PI, 0)      # model menghadap +Z, kucing game menghadap -Z
	model.scale = Vector3.ONE * MODEL_SCALE
	_model_pitch.add_child(model)
	if not (get_parent() is CharacterBody3D):
		# main menu: proporsi kucing asli berkepala kecil, jadi diperbesar agar tetap menonjol
		# seperti maskot lama (kaki tetap menapak di titik yang sama)
		_model_pitch.scale = Vector3.ONE * MENU_SCALE
		_model_pitch.position.y = MODEL_PITCH_H * MODEL_SCALE * MENU_SCALE

	var skels := model.find_children("*", "Skeleton3D", true, false)
	var aps := model.find_children("*", "AnimationPlayer", true, false)
	var skel: Skeleton3D = skels[0] as Skeleton3D if not skels.is_empty() else null
	var ap: AnimationPlayer = aps[0] as AnimationPlayer if not aps.is_empty() else null
	# ---- material: bulu shader sendiri, kalung kain merah, mata/hidung dipoles
	var gameplay := get_parent() is CharacterBody3D
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if gameplay:
			mi.material_overlay = occluded_rim_material()
		for s in range(mi.mesh.get_surface_count()):
			var src := mi.mesh.surface_get_material(s)
			if src == null:
				continue
			var mat: Material = null
			match src.resource_name:
				"Fur":
					var sm := src as StandardMaterial3D
					mat = fur_model_material(sm.albedo_texture, sm.normal_texture)
				"Collar":
					mat = collar_material()
				_:
					mat = _model_surface_material(src)
			mi.set_surface_override_material(s, mat)

	# ---- klip: loop + pose lompat (diambil dari klip Run saat kaki paling terentang)
	if ap != null:
		var lib := ap.get_animation_library("")
		for n in ["Idle", "Walk", "Trot", "Run", "Sit"]:
			if lib.has_animation(n):
				lib.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		if not lib.has_animation("Leap") and lib.has_animation("Run"):
			lib.add_animation("Leap", _pose_animation(lib.get_animation("Run"), LEAP_T))
		ap.stop()
		_stride_ref_from(lib.get_animation("Idle") if lib.has_animation("Idle") else null, skels)
		_anim_tree = AnimationTree.new()
		_anim_tree.name = "CatAnimTree"
		var bt := AnimationNodeBlendTree.new()
		var bs := AnimationNodeBlendSpace1D.new()
		bs.min_space = 0.0
		bs.max_space = 6.0
		for k in LOCO_POINTS.keys():
			var an := AnimationNodeAnimation.new()
			an.animation = k
			bs.add_blend_point(an, LOCO_POINTS[k], -1, StringName(k))
		bt.add_node("loco", bs, Vector2(0, 0))
		bt.add_node("speed", AnimationNodeTimeScale.new(), Vector2(200, 0))
		var leap := AnimationNodeAnimation.new()
		leap.animation = "Leap"
		bt.add_node("leap", leap, Vector2(200, 150))
		bt.add_node("air", AnimationNodeBlend2.new(), Vector2(400, 0))
		var sit := AnimationNodeAnimation.new()
		sit.animation = "Sit"
		bt.add_node("sit_anim", sit, Vector2(400, 150))
		bt.add_node("sit", AnimationNodeBlend2.new(), Vector2(600, 0))
		bt.connect_node("speed", 0, "loco")
		bt.connect_node("air", 0, "speed")
		bt.connect_node("air", 1, "leap")
		bt.connect_node("sit", 0, "air")
		bt.connect_node("sit", 1, "sit_anim")
		bt.connect_node("output", 0, "sit")
		_anim_tree.tree_root = bt
		model.add_child(_anim_tree)
		_anim_tree.root_node = _anim_tree.get_path_to(model)
		_anim_tree.anim_player = _anim_tree.get_path_to(ap)
		_anim_tree.active = true
		var start_sit := 0.0 if get_parent() is CharacterBody3D else 1.0
		_anim_tree.set("parameters/sit/blend_amount", start_sit)
		_sit = start_sit

	if skel != null:
		# ---- lapisan pose (kepala/ekor/telinga) di atas klip
		_pose = POSE_MODIFIER.new()
		_pose.name = "CatPose"
		skel.add_child(_pose)
		_pose.set("stride_ref", _pending_ref)
		_skel = skel
		_paw_f = skel.find_bone("Front_Paw_L")
		_paw_h = skel.find_bone("Hind_Paw_L")
		# ---- lonceng emas di depan-bawah kalung, ikut tulang leher
		var neck := skel.find_bone("Neck1")
		if neck >= 0:
			var att := BoneAttachment3D.new()
			att.name = "CollarBell"
			att.bone_name = "Neck1"
			skel.add_child(att)
			_bell_mount = Node3D.new()
			_bell_mount.name = "BellMount"
			var sock := BELL_SOCKET + BELL_OUT.normalized() * 0.002
			_bell_mount.transform = skel.get_bone_global_rest(neck).affine_inverse() * Transform3D(Basis.IDENTITY, sock)
			att.add_child(_bell_mount)
			_bell_hang = Node3D.new()
			_bell_hang.name = "BellHang"
			_bell_mount.add_child(_bell_hang)
			var bell := _add(_bell_hang, "Bell", null, Vector3(0, -0.026, 0))
			_add_bell_parts(bell)
		# ---- lidah (tersembunyi; menjulur saat sangat lelah)
		if skel.find_bone("Jaw") >= 0 and get_parent() is CharacterBody3D:
			var jatt := BoneAttachment3D.new()
			jatt.name = "JawTongue"
			jatt.bone_name = "Jaw"
			skel.add_child(jatt)
			var ji := skel.find_bone("Jaw")
			_tongue = Node3D.new()
			_tongue.name = "Tongue"
			_tongue.transform = skel.get_bone_global_rest(ji).affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.214, 0.232))
			jatt.add_child(_tongue)
			var tmi := MeshInstance3D.new()
			var cm := CapsuleMesh.new()
			cm.radius = 0.011
			cm.height = 0.05
			cm.radial_segments = 10
			cm.rings = 3
			tmi.mesh = cm
			tmi.material_override = _std("tongue", Color(0.86, 0.36, 0.42), 0.45)
			tmi.rotation = Vector3(deg_to_rad(118.0), 0.0, 0.0)
			tmi.position = Vector3(0.0, -0.01, 0.014)
			tmi.scale = Vector3(1.5, 1.0, 0.55)
			tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_tongue.add_child(tmi)
			_tongue.scale = Vector3.ONE * 0.001
			_tongue.visible = false
	model.set_meta("cat_gen", true)


func _animate_model(delta: float) -> void:
	_t += delta
	var vel := Vector3.ZERO
	var on_floor := true
	var dead := false
	var locked := false
	if _player != null:
		vel = _player.velocity
		on_floor = _player.is_on_floor()
		dead = _player.get("is_dead") == true
		locked = _player.get("controls_locked") == true
	var speed := Vector2(vel.x, vel.z).length()
	var idle_pose := int(_player.get("idle_pose")) if _player != null else 0
	var idle_sit := idle_pose >= 1 and on_floor and not dead
	var sit_target := 1.0 if (_menu_mode or (locked and on_floor and not dead and speed < 0.3) or idle_sit) else 0.0
	# Duduk pelan (0,5 dtk), bangun cepat (≤ 0,1 dtk) agar gerak tidak pernah terasa tertahan
	_sit = move_toward(_sit, sit_target, delta * (2.0 if sit_target > _sit else 10.0))
	_dead = move_toward(_dead, 1.0 if dead else 0.0, delta * 8.0)
	_update_idle_weights(delta, idle_pose if idle_sit else 0)
	var climbing: bool = _player != null and _player.get("is_climbing") == true
	var air_target := 1.0 if (dead or not on_floor or climbing) else 0.0
	_air = move_toward(_air, air_target, delta * (7.0 if air_target > _air else 9.0))
	if speed < 0.15 and on_floor and not dead:
		_idle_time += delta
	else:
		_idle_time = 0.0

	var sk_spr: float = float(_player.get("sprint_blend")) if _player != null else 0.0
	sk_spr *= 1.0 - _dead
	if _anim_tree != null:
		var e := _sit * _sit * (3.0 - 2.0 * _sit)
		# Gait berpindah halus (±0,18 dtk) Trot → Run; laju klip disetel dari laju telapak klip yang sedang
		# dominan supaya panjang langkah × irama = laju gerak (telapak menapak, tidak meluncur)
		_loco_pos = move_toward(_loco_pos, minf(speed, 5.6), delta * (8.0 if speed > _loco_pos else 14.0))
		_anim_tree.set("parameters/loco/blend_position", _loco_pos)
		var nat: float
		if _loco_pos <= 1.0:
			nat = NAT_WALK
		elif _loco_pos <= 3.8:
			nat = lerpf(NAT_WALK, NAT_TROT, (_loco_pos - 1.0) / 2.8)
		else:
			nat = lerpf(NAT_TROT, NAT_RUN, clampf((_loco_pos - 3.8) / 1.4, 0.0, 1.0))
		var amp := lerpf(1.0, STRIDE_WALK, clampf(_loco_pos / 3.8, 0.0, 1.0))
		amp = lerpf(amp, STRIDE_RUN, clampf((_loco_pos - 3.8) / 1.4, 0.0, 1.0))
		amp = lerpf(amp, 1.0, maxf(_air, _sit))
		var sc := MODEL_SCALE * scale.x
		var ts := clampf(speed / maxf(nat * amp * sc, 0.01), 0.6, 4.0) if speed > 0.2 else 1.0
		_anim_tree.set("parameters/speed/scale", ts)
		_anim_tree.set("parameters/air/blend_amount", _air)
		_anim_tree.set("parameters/sit/blend_amount", e)
		if _pose != null:
			_pose.set("stride_amp", amp)
	_paw_steps(on_floor and not dead and speed > 0.6 and _air < 0.3, sk_spr)

	# squash & stretch pegas (visual saja): mendarat = squash, lepas landas = sedikit stretch
	if _player != null and not dead:
		if _prev_floor and not on_floor and vel.y > 2.5:
			_sqv += 2.6
		if on_floor and not _prev_floor and _prev_vy < -2.0:
			_sq = clampf(_prev_vy * 0.022, -0.17, -0.07)
			_sqv = 0.0
		# mendarat dari panjat: squash lembut, pegas mengembalikan ke pose jalan/idle
		if _was_climbing and not climbing:
			_sq = -0.1
			_sqv = 0.0
	_was_climbing = climbing
	var acc_sq := -170.0 * _sq - 18.0 * _sqv
	_sqv += acc_sq * delta
	_sq += _sqv * delta
	if dead or _menu_mode:
		_sq = 0.0
		_sqv = 0.0
	_prev_floor = on_floor
	_prev_vy = vel.y

	# pitch badan saat di udara (dari player_cat.gd), lean tikungan/akselerasi di lantai, sisanya dari klip
	if _model_pitch != null:
		var lr: float = float(_player.get("lean_roll")) if _player != null else 0.0
		var lp: float = float(_player.get("lean_pitch")) if _player != null else 0.0
		# sprint: badan condong ke depan dan sedikit merendah (halus lewat sprint_blend)
		var pitch_x := _body.rotation.x * _air * (1.0 - _dead) + (lp - 0.085 * sk_spr) * (1.0 - _air) * (1.0 - _sit)
		var crouch := 0.0
		if climbing:
			pitch_x = float(_player.get("climb_pitch"))
			crouch = float(_player.get("climb_crouch"))
		_model_pitch.rotation.x = lerpf(_model_pitch.rotation.x, pitch_x, clampf(delta * 18.0, 0.0, 1.0))
		_model_pitch.rotation.z = lr * (1.0 - _dead) * (1.0 - _sit)
		if not _menu_mode:
			var puff: float = float(_player.get("startle_amt")) if _player != null else 0.0
			var f := 1.0 + _sq
			_model_pitch.scale = Vector3(1.0 - 0.45 * _sq + 0.06 * puff, f + 0.05 * puff, 1.0 - 0.15 * _sq)
			_model_pitch.position.y = MODEL_PITCH_H * MODEL_SCALE * f - 0.03 * sk_spr * (1.0 - _air) - 0.07 * crouch

	# kepala: menoleh pelan saat diam lama; menoleh netral ke sumber bahaya/umpan (player_cat.gd)
	var lw := 0.0
	if _head != null and not _menu_mode:
		var look := clampf((_idle_time - 1.5) * 0.5, 0.0, 1.0) * (1.0 - _dead) * (1.0 - _idle_act_w())
		lw = (float(_player.get("look_w")) if _player != null else 0.0) * (1.0 - _dead)
		var ly: float = float(_player.get("look_yaw")) if _player != null else 0.0
		var yaw_t := lerpf(sin(_t * 0.6) * 0.35 * look, ly, lw)
		_head.rotation.y = lerpf(_head.rotation.y, yaw_t, clampf(delta * 9.0, 0.0, 1.0))
		_head.rotation.z = lerpf(_head.rotation.z, sin(_t * 0.9) * 0.08 * look * (1.0 - lw), clampf(delta * 4.0, 0.0, 1.0))
	if _pose != null:
		var lpitch: float = float(_player.get("look_pitch")) * lw if _player != null else 0.0
		_pose.set("lick", _w_lick)
		_pose.set("scratch", _w_scratch)
		_pose.set("yawn", _w_yawn)
		_pose.set("act_t", _act_t)
		if _head != null:
			var ch: float = float(_player.get("climb_head")) if (_player != null and climbing) else 0.0
			_pose.set("head_pitch", _head.rotation.x * 0.6 + lpitch + PROUD_HEAD * (1.0 - _dead) * (1.0 - _air * 0.5) - 0.06 * sk_spr + ch)
			_pose.set("head_yaw", _head.rotation.y)
			_pose.set("head_roll", -_head.rotation.z)
		if _tail_pivot != null:
			# sprint: ekor rendah lurus ke belakang, mengalir (gelombang kecil), bukan dikibas
			var ty := _tail_pivot.rotation.y * 0.55 * (1.0 - _sit * 0.4) * (1.0 - 0.7 * sk_spr) + sin(_t * 9.0) * 0.1 * sk_spr
			var tl := clampf(0.3 - _tail_pivot.rotation.x, -0.2, 0.8) * 0.7 * (1.0 - _sit) * (1.0 - 0.6 * sk_spr) \
				+ PROUD_TAIL * (1.0 - _sit) * (1.0 - _dead) * (1.0 - 0.95 * sk_spr) - 0.12 * sk_spr + _dead * 0.4
			if climbing:
				# ekor menyeimbangkan: turun sedikit dan berayun lawan arah badan
				ty = sin(_t * 6.5) * 0.45
				tl = -0.2 + 0.15 * sin(_t * 4.0)
			_pose.set("tail_yaw", ty)
			_pose.set("tail_lift", tl)
		_pose.set("climb_reach", float(_player.get("climb_reach_w")) if _player != null else 0.0)
		_pose.set("climb_push", float(_player.get("climb_push_w")) if _player != null else 0.0)
		_pose.set("climb_tuck", float(_player.get("climb_tuck_w")) if _player != null else 0.0)
		_pose.set("climb_t", float(_player.get("_climb_t")) if _player != null else 0.0)
		var startle: float = float(_player.get("startle_amt")) if _player != null else 0.0
		# kelelahan sprint (player_cat.gd): telinga turun ≤ 30%, rahang terengah, lidah ≤ 15%
		var f_ears: float = float(_player.get("fatigue_ears")) if _player != null else 0.0
		var f_pant: float = float(_player.get("fatigue_pant")) if _player != null else 0.0
		var f_tongue: float = float(_player.get("fatigue_tongue")) if _player != null else 0.0
		f_ears *= 1.0 - _dead
		f_tongue *= 1.0 - _dead
		_pose.set("ear_back", maxf(maxf(maxf(maxf(_dead, startle * 0.9), 0.25 if (not on_floor and vel.y < -1.0) else 0.0), f_ears * 0.6), 0.55 * sk_spr))
		_pose.set("pant", (0.2 * f_tongue + 0.07 * f_pant * (0.5 + 0.5 * sin(_t * 15.0))) * (1.0 - _dead))
		if _tongue != null:
			var tg := f_tongue * (0.92 + 0.08 * sin(_t * 15.0))
			_tongue.visible = tg > 0.02
			_tongue.scale = Vector3.ONE * maxf(tg, 0.001)

	# lonceng: menggantung mengikuti gravitasi + ayunan pegas dari percepatan badan
	if _bell_hang != null:
		var gp := global_position
		var v := (gp - _prev_root_pos) / maxf(delta, 0.0001)
		var acc := (v - _prev_root_vel) / maxf(delta, 0.0001)
		_prev_root_pos = gp
		_prev_root_vel = v
		var up_basis := global_transform.basis.orthonormalized()
		if delta > 0.0 and acc.length() < 200.0:
			var a_local := up_basis.inverse() * acc
			_bell_vel += Vector2(-a_local.z, a_local.x) * 0.02 * delta
		_bell_vel += (-_bell_ang * 140.0 - _bell_vel * 9.0) * delta
		_bell_ang += _bell_vel * delta
		_bell_ang = _bell_ang.clampf(-0.6, 0.6)
		var hang := Basis.IDENTITY
		if _dead < 0.5:
			# ruang VisualRoot: lonceng tegak, sedikit condong ke depan supaya tidak masuk dada
			hang = up_basis * Basis.from_euler(Vector3(0.28 + _bell_ang.x, 0.0, _bell_ang.y))
		else:
			hang = _bell_mount.global_transform.basis.orthonormalized()
		var sc := _model_pitch.global_transform.basis.get_scale().x * 0.85 * BELL_SIZE
		_bell_hang.global_basis = hang * Basis.from_scale(Vector3.ONE * sc)


## Suara langkah sinkron telapak klip: jalan = satu ketukan lembut per siklus (depan kiri),
## sprint = depan + belakang kiri (ketukan rapat gallop). Deteksi dari tinggi telapak di ruang skeleton.
func _paw_steps(active: bool, sprint_k: float) -> void:
	if _skel == null or _paw_f < 0 or _player == null:
		return
	var yf := _skel.get_bone_global_pose(_paw_f).origin.y
	if active and _paw_f_up and yf < 0.017:
		_player.call("paw_step", false, sprint_k)
	if yf < 0.017:
		_paw_f_up = false
	elif yf > 0.024:
		_paw_f_up = true
	if _paw_h >= 0:
		var yh := _skel.get_bone_global_pose(_paw_h).origin.y
		if active and sprint_k > 0.5 and _paw_h_up and yh < 0.017:
			_player.call("paw_step", true, sprint_k)
		if yh < 0.017:
			_paw_h_up = false
		elif yh > 0.024:
			_paw_h_up = true
