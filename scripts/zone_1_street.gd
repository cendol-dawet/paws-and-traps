extends Node3D

const WorldLook = preload("res://scripts/visual/world_look.gd")
const LevelPropKit = preload("res://scripts/level_prop_kit.gd")
const NatureKit = preload("res://scripts/visual/nature_kit.gd")
const NatureScatter = preload("res://scripts/visual/nature_scatter.gd")
const MAIN_MENU_SCENE: String = "res://scenes/main_menu.tscn"
const ZONE_2_SCENE: String = "res://scenes/zone_2_garden.tscn"
const LAMP_SCENE := preload("res://scenes/traps/street_lamp_trap.tscn")
const MAILBOX_SCENE := preload("res://scenes/traps/mailbox_trap.tscn")
const HYDRANT_SCENE := preload("res://scenes/traps/hydrant_trap.tscn")
const LEAF_GOT_SCENE := preload("res://scenes/traps/leaf_manhole_trap.tscn")
const TURN_SIGNAL_CAR := preload("res://scripts/traps/turn_signal_car_trap.gd")
const HOPPING_CAN := preload("res://scripts/traps/hopping_trash_can.gd")
const DecorTree = preload("res://scripts/visual/decor_tree.gd")
## Ikan berdecit (tell ikan risiko): umpan di belakang Mobil Alarm Seg1 dan umpan troll karpet merah
const SQUEAKY_FISH: Array[int] = [1, 5]

## Ikan: atap mobil (uji panjat E), umpan di belakang Mobil Alarm, kantong hidran penjaga,
## ceruk kandang Si Manis (risiko), umpan troll di karpet merah gerbang.
const FISH_SPOTS_BASE: Array[Vector3] = [
	Vector3(1.5, 1.62, 2.6),
	Vector3(2.2, 0.45, -10.8),   # di celah bagasi Mobil Alarm melintang (jalur risiko)
	Vector3(-5.2, 0.45, -1.4),
	Vector3(1.6, 0.45, -42.6),
	Vector3(15.8, 0.45, -41.3),
	Vector3(-1.0, 0.45, -99.2),
	# baru (ditambah di akhir: indeks SQUEAKY_FISH tetap): hadiah saku intip Babak 2, ujung cabang buntu jeda 3→4
	Vector3(10.9, 0.45, -14.3),
	Vector3(10.3, 0.45, -43.4),
]

## ---------------------------------------------------------------- Tahap 1 rombak: jalur utama
## Jalur utama tunggal berkelok, sempit, padat. Lantai (x0, x1, z0, z1) dunia; dinding 3 m dibuat
## otomatis mengelilingi gabungan lantai. Collider persis blockout Tahap 1; visualnya nuansa jalanan sore
## lama (pagar semak + tembok plester, aspal, mobil asli, rumah & pohon latar). Objek fungsional maksimal
## lima jenis: mobil loncat, kardus panjat, pagar tembok panjat, celah gerobak, trap. Tanpa jalur atas.
const FLOORS_BASE: Array = [
	[-2.6, 2.6, -20.8, 8.2],     # Seg1 gang start (5,2 m)
	[2.6, 22.0, -20.8, -16.0],   # Seg2 ke timur (4,8 m)
	[17.6, 22.0, -39.6, -20.8],  # Seg3 ke utara (4,4 m)
	[8.4, 17.6, -39.6, -35.2],   # lorong Si Manis: 4,4 m dibagi deret bangku/pot (lajur anjing 2,7 m + celah selinap ±1 m)
	[11.6, 16.4, -42.0, -39.6],  # ceruk kandang Si Manis
	[4.0, 8.4, -62.0, -36.6],    # Seg5 ke utara (4,4 m), mobil berjejer
	[3.2, 4.0, -46.8, -45.2],    # ceruk tong sampah Seg5
	[-4.0, 8.4, -66.4, -62.0],   # Seg6 ke barat, celah gerobak
	[-4.1, 2.1, -106.6, -66.4],  # Babak 5: lintasan final hujan sandal menuju gerbang mansion
	[8.4, 11.0, -44.4, -42.4],   # cabang buntu 2,6 m di jeda Babak 3→4: taman kecil + ikan di ujung (terlihat dari mulut)
]
## Halaman saku dangkal di balik pagar rendah (x0, x1, z0, z1, sumbu pagar "x"/"z", koordinat pagar).
## Tiga sisi lain tembok 3 m (buntu): bukan jalan pintas. Pagar 0,9 m bisa dilompati / dipanjat E.
const POCKETS_BASE: Array = [
	# Babak 1: halaman kursi plastik + ember + ikan. Pintu pagar terbuka 1,0 m (z −1,0) tepat di samping lajur sapuan
	# Mobil Sein: jawaban utama "minggir ke halaman" (indeks 6–7 = pusat & lebar celah pintu di sepanjang pagar)
	[-6.4, -2.6, -4.2, -0.2, "x", -2.6, -1.0, 1.0],
	[0.4, 4.0, -44.0, -40.0, "x", 4.0],    # Babak 4: halaman jemuran Emak + ikan
	[9.4, 12.4, -16.0, -13.4, "z", -16.0], # Babak 2: sudut intip di samping warung (lampu terlihat dari samping)
]
## Napas antarbabak (satu sumber): semua geometri Babak 4–5 (titik z < ACT4_SPLIT) digeser ACT4_DZ, agar jeda
## bebas trap Babak 3→4 (hitbox terakhir Si Manis → pemicu tong) 10–12 m. Data, trap & checkpoint scene, cerita,
## dekor, probe, scatter, gerbang semuanya lewat `_sh`/`_fz`. Ganti angka di sini saja.
const ACT4_SPLIT: float = -44.5
const ACT4_DZ: float = -4.0
static var FLOORS: Array = _shift_rects(FLOORS_BASE)
static var POCKETS: Array = _shift_rects(POCKETS_BASE)
static var LOW_SIGHT: Array = _shift_rects(LOW_SIGHT_BASE)
static var FISH_SPOTS: Array[Vector3] = _shift_points(FISH_SPOTS_BASE)


static func _fz(z: float) -> float:
	return z + ACT4_DZ if z < ACT4_SPLIT else z


static func _sh(v: Vector3) -> Vector3:
	return Vector3(v.x, v.y, _fz(v.z))


static func _shift_rects(src: Array) -> Array:
	var out: Array = []
	for r in src:
		var n: Array = (r as Array).duplicate()
		n[2] = _fz(float(n[2]))
		n[3] = _fz(float(n[3]))
		if n.size() > 5 and str(n[4]) == "z":
			n[5] = _fz(float(n[5]))
		out.append(n)
	return out


static func _shift_points(src: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for v in src:
		out.append(_sh(v))
	return out


## Geser node scene Babak 4–5 (trap, checkpoint, gerbang, hujan sandal) sebelum _ready anak-anaknya
func _enter_tree() -> void:
	if _shifted:
		return
	_shifted = true
	for grp in [$Traps, $Checkpoints]:
		for n in grp.get_children():
			var n3 := n as Node3D
			if n3 != null and n3.position.z < ACT4_SPLIT:
				n3.position = _sh(n3.position)
	$GrandEstateGate.position = _sh($GrandEstateGate.position)
	var rain := $Traps.get_node_or_null("Final_SandalRain")
	if rain != null:
		var a: Vector2 = rain.get("a_z")
		var b: Vector2 = rain.get("b_z")
		rain.set("a_z", Vector2(_fz(a.x), _fz(a.y)))
		rain.set("b_z", Vector2(_fz(b.x), _fz(b.y)))
		# jendela pelempar = jendela siluet yang dibangun _build_story (lewat _sh), dan garis aktif = garis start final
		var wins: Array = (rain.get("windows") as Array).duplicate(true)
		for w in wins:
			w[0] = _sh(w[0] as Vector3)
		rain.set("windows", wins)
		rain.set("active_z_near", _fz(float(rain.get("active_z_near"))))


var _shifted: bool = false
const FENCE_H: float = 0.9
const WALL_H: float = 3.0
const WALL_T: float = 1.0

var _zone_completed: bool = false
var _fish_label: Label

@onready var directional_light: DirectionalLight3D = $DirectionalLight3D
@onready var grass_mesh: MeshInstance3D = $GroundBody/GrassMesh
@onready var player_cat: CharacterBody3D = $PlayerCat
@onready var spawn_point: Marker3D = $SpawnPoint
@onready var zone_exit: Area3D = $GrandEstateGate/ZoneExit
@onready var level_props: Node3D = $LevelProps
@onready var deaths_label: Label = $HUD/TopLeftBar/DeathsCard/DeathsLabel
@onready var btn_menu: Button = $HUD/TopLeftBar/BtnMenu


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	GameManager.current_scene_path = "res://scenes/zone_1_street.tscn"
	GameManager.initial_spawn_pos = spawn_point.global_position

	# Pencahayaan & atmosfer sore terpadu (visual saja)
	WorldLook.apply_outdoor($WorldEnvironment, directional_light)
	_apply_zone_1_look()
	_add_turn_signal_car()
	_add_hopping_can()
	grass_mesh.material_override = LevelPropKit.get_grass_material()
	_build_zone_1_environment()
	_build_zone_1_nature()
	_clear_sun_paths()

	if GameManager.has_checkpoint:
		_remap_saved_checkpoint()
		var cp := GameManager.current_checkpoint_pos
		player_cat.global_position = Vector3(cp.x, maxf(cp.y + 0.9, 1.0), cp.z)
	else:
		player_cat.global_position = Vector3(
			spawn_point.global_position.x,
			maxf(spawn_point.global_position.y, 1.0),
			spawn_point.global_position.z
		)

	if player_cat.has_method("snap_camera"):
		player_cat.call("snap_camera")

	for i in range(FISH_SPOTS.size()):
		FishPickup.spawn(level_props, FISH_SPOTS[i], SQUEAKY_FISH.has(i))
	_build_stats_hud()
	_begin_stats.call_deferred()

	_update_deaths_label(GameManager.deaths)
	GameManager.deaths_changed.connect(_update_deaths_label)
	GameManager.stats_changed.connect(_update_stats_labels)
	btn_menu.pressed.connect(_return_to_main_menu)
	zone_exit.body_entered.connect(_on_zone_exit_entered)


## Save lama menyimpan posisi checkpoint: cocokkan ke checkpoint (posisi lama sebelum geser babak / id),
## lalu pakai posisi node sekarang. Daftar checkpoint terbuka (menu) ikut diperbarui lewat id.
func _remap_saved_checkpoint() -> void:
	var saved := GameManager.current_checkpoint_pos
	for n in $Checkpoints.get_children():
		var c := n as Node3D
		if c == null:
			continue
		var now := c.global_position
		var old := Vector3(now.x, now.y, now.z - ACT4_DZ) if now.z < ACT4_SPLIT + ACT4_DZ else now
		if Vector2(saved.x - old.x, saved.z - old.z).length() < 1.0 or Vector2(saved.x - now.x, saved.z - now.z).length() < 1.0:
			GameManager.current_checkpoint_pos = now
			break
	for e in GameManager.unlocked_checkpoints:
		for n in $Checkpoints.get_children():
			if str(e.get("id", "")) == str(n.get("checkpoint_id")):
				e["position"] = (n as Node3D).global_position


## Hitung total ikan setelah semua siap
func _begin_stats() -> void:
	GameManager.begin_zone_stats(get_tree().get_nodes_in_group("fish").size())


func _build_stats_hud() -> void:
	var deaths_card := deaths_label.get_parent() as Control
	var card := deaths_card.duplicate() as Control
	deaths_card.get_parent().add_child(card)
	deaths_card.get_parent().move_child(card, deaths_card.get_index() + 1)
	_fish_label = card.get_node("DeathsLabel") as Label
	_update_stats_labels()


func _update_stats_labels() -> void:
	if _fish_label != null:
		_fish_label.text = "Ikan: %d/%d" % [GameManager.fish_collected, GameManager.fish_total]


## Dekorasi kota yang identik dengan versi trap (lampu, kotak surat, daun): kebohongannya tetap jalan
func _decor(scene: PackedScene, pos: Vector3, rot_y_deg: float = 0.0) -> void:
	var n := scene.instantiate() as Node3D
	n.set("decor_only", true)
	n.position = pos
	n.rotation_degrees.y = rot_y_deg
	level_props.add_child(n)


func _box(pos: Vector3, size: Vector3, mat: Material, climbable: bool = false, parent: Node3D = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	if mat != null:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		body.add_child(mi)
	(parent if parent != null else level_props).add_child(body)
	body.position = pos
	if climbable:
		body.add_to_group("climbable")
	return body


## Mesh visual saja (tanpa collision)
func _vis(pos: Vector3, size: Vector3, mat: Material, parent: Node3D = null, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if not shadow or size.y <= 0.1:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else level_props).add_child(mi)
	return mi


## Prop lama LevelPropKit sebagai dekor pasif: collider dibuang (gameplay & kamera tidak berubah)
func _passive(n: Node) -> Node:
	for c in n.find_children("*", "CollisionShape3D", true, false):
		c.get_parent().remove_child(c)
		c.free()
	return n


## Kurangi persegi b dari a (x0, x1, z0, z1): hasil 0–4 persegi
static func _rect_sub(a: Array, b: Array) -> Array:
	if b[0] >= a[1] or b[1] <= a[0] or b[2] >= a[3] or b[3] <= a[2]:
		return [a]
	var out: Array = []
	if b[0] > a[0]:
		out.append([a[0], b[0], a[2], a[3]])
	if b[1] < a[1]:
		out.append([b[1], a[1], a[2], a[3]])
	var x0: float = maxf(a[0], b[0])
	var x1: float = minf(a[1], b[1])
	if b[2] > a[2]:
		out.append([x0, x1, a[2], b[2]])
	if b[3] < a[3]:
		out.append([x0, x1, b[3], a[3]])
	return out


static func _walk_rects() -> Array:
	var out: Array = FLOORS.duplicate()
	for pk in POCKETS:
		out.append([pk[0], pk[1], pk[2], pk[3]])
	return out


static func _rect_hits_floor(r: Array) -> bool:
	for g in _walk_rects():
		if r[0] < g[1] - 0.01 and r[1] > g[0] + 0.01 and r[2] < g[3] - 0.01 and r[3] > g[2] + 0.01:
			return true
	return false


## Warna plester tembok per ruas (krem, persik, krem pasir) agar ruas mudah dibedakan
static func _wall_tint(c: Vector3) -> Color:
	if c.z > -15.0 and c.x < 4.0:
		return Color(0.76, 0.66, 0.55)
	if c.x > 16.0:
		return Color(0.78, 0.6, 0.48)
	if c.z < -50.0:
		return Color(0.72, 0.64, 0.56)
	return Color(0.77, 0.63, 0.5)


## Pagar semak (shader hedge: tepi membulat, gumpalan daun) setinggi `h`, tanpa collision
func _hedge_vis(center: Vector3, size: Vector3, bright: bool) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.subdivide_width = clampi(int(size.x / 0.3), 2, 140)
	bm.subdivide_height = clampi(int(size.y / 0.3), 2, 16)
	bm.subdivide_depth = clampi(int(size.z / 0.3), 2, 140)
	mi.mesh = bm
	mi.material_override = NatureKit.hedge_material(bright)
	mi.set_instance_shader_parameter("half_size", size * 0.5)
	mi.extra_cull_margin = 0.4
	mi.position = center
	level_props.add_child(mi)


const PLASTER_TINTS: Array = [Color(0.86, 0.74, 0.6), Color(0.8, 0.62, 0.5), Color(0.88, 0.8, 0.66),
	Color(0.74, 0.66, 0.58), Color(0.84, 0.68, 0.52), Color(0.78, 0.72, 0.6)]
const ROOF_TINTS: Array = [Color(0.72, 0.33, 0.22), Color(0.6, 0.28, 0.2), Color(0.38, 0.38, 0.42), Color(0.66, 0.4, 0.26)]
const FACADE_H: Array = [3.4, 4.6, 3.8, 5.4, 3.2, 4.2]
## ---------------------------------------------------------------- celah sinar (Tahap cahaya)
## Akar masalah: tembok ≥ 3 m + matahari 22° dari timur-selatan (+X+Z) → bayangan tembok timur ±7 m menutup penuh
## lantai gang utara-selatan (lebar 4–5 m). Di area trap, potongan tembok timur diganti pagar besi tembus pandang di
## atas plint 0,35 m (collider tetap 3 m, batas jujur), dan penghalang latar (rumah/pohon) yang bayangannya jatuh di
## petak sasaran tidak menebar bayangan. Hasilnya berkas sinar miring berpola jeruji di lantai area trap (acuan rasa:
## Babak 2). Koordinat sudah tergeser ACT4_DZ. [x0, x1, z0, z1]
const SUN_GAPS: Array = [
	[2.6, 3.6, -8.9, -5.0], [2.6, 3.6, -14.4, -10.4],   # Babak 1: Mobil Alarm melintang (jendela Emak di pilar tengah)
	[22.0, 23.0, -32.2, -25.4],                        # Babak 3: Tong Loncat + Kardus Kabur
	[8.4, 9.4, -50.6, -46.2],                          # Babak 4: lajur Tong Gelinding
	[8.4, 9.4, -56.8, -53.4],                          # Babak 4: got (berkas lewat sela mobil)
	[2.1, 3.1, -77.2, -72.6], [2.1, 3.1, -92.4, -87.8], # Babak 5: paruh A & B Perang Sandal
]
## Petak lantai yang harus kena sinar dari tiap celah (untuk memilih penghalang latar yang dimatikan bayangannya)
const SUN_TARGETS: Array = [
	[-2.6, 2.6, -14.5, -6.0], [17.6, 22.0, -34.0, -25.0], [4.0, 8.4, -52.0, -47.0], [4.0, 6.6, -58.4, -55.0],
	[-4.1, 2.1, -78.5, -73.0], [-4.1, 2.1, -94.0, -88.5],
]
var _bg_roots: Array = []


## Pagar besi tempa di atas plint plester (collider kotak 3 m = sama dengan tembok yang digantikannya)
func _sun_railing(r: Array) -> void:
	var sx: float = r[1] - r[0]
	var sz: float = r[3] - r[2]
	var along_x := sx >= sz
	var c := Vector3((r[0] + r[1]) * 0.5, 0.0, (r[2] + r[3]) * 0.5)
	var body := _box(c + Vector3(0, WALL_H * 0.5, 0), Vector3(sx, WALL_H, sz), null)
	body.name = "SunGapRailing"
	var plinth_h := 0.35
	var plaster := LevelPropKit.get_wall_plaster_material(Color(0.8, 0.68, 0.55))
	var stone := LevelPropKit.get_stone_material(false)
	var iron := LevelPropKit.get_mat(Color(0.1, 0.1, 0.11), 0.45, 0.6)
	var L := sx if along_x else sz
	var ax := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var thin := Vector3(0, 0, 0.3) if along_x else Vector3(0.3, 0, 0)
	_vis(c + Vector3(0, plinth_h * 0.5, 0), ax * L + thin + Vector3(0, plinth_h, 0), plaster)
	_vis(c + Vector3(0, plinth_h + 0.04, 0), ax * (L + 0.04) + thin * 1.25 + Vector3(0, 0.08, 0), stone)
	_vis(c + Vector3(0, WALL_H - 0.06, 0), ax * L + Vector3(0, 0.05, 0) + thin * 0.15, iron)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cm := CylinderMesh.new()
	cm.top_radius = 0.013
	cm.bottom_radius = 0.013
	cm.height = WALL_H - plinth_h
	cm.radial_segments = 6
	mm.mesh = cm
	var n := int(L / 0.21)
	mm.instance_count = maxi(n, 1)
	for i in range(mm.instance_count):
		var off := ax * (-L * 0.5 + (float(i) + 0.5) * L / float(mm.instance_count))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, off + Vector3(0, plinth_h + cm.height * 0.5, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = iron
	mmi.position = c
	level_props.add_child(mmi)
	# tiang ujung plester (bingkai bukaan)
	for e in [-1.0, 1.0]:
		_vis(c + ax * (L * 0.5 - 0.12) * e + Vector3(0, WALL_H * 0.5, 0), ax * 0.24 + thin * 1.2 + Vector3(0, WALL_H, 0), plaster)


## Matikan bayangan penghalang LATAR (rumah/pohon di balik batas) yang menutupi petak sasaran celah sinar.
## Tembok batas sendiri tidak disentuh (bentuk berkas sinar tetap jujur dari geometri tembok).
func _clear_sun_paths() -> void:
	var d := -directional_light.global_transform.basis.z.normalized()
	if d.y > -0.05:
		return
	var cleared := 0
	for root in _bg_roots:
		var n3 := root as Node3D
		if n3 == null or not is_instance_valid(n3):
			continue
		var geos := n3.find_children("*", "GeometryInstance3D", true, false)
		var box := AABB()
		var first := true
		for g in geos:
			var gi := g as GeometryInstance3D
			var b := gi.global_transform * gi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		if first:
			continue
		var hits := false
		for k in 8:
			var corner := box.position + Vector3(box.size.x * float(k & 1), box.size.y * float((k >> 1) & 1), box.size.z * float((k >> 2) & 1))
			if corner.y < 0.3:
				continue
			# sampel sepanjang tepi atas ke bawah: titik bayangan di tanah
			for f in [1.0, 0.6, 0.3]:
				var p := Vector3(corner.x, corner.y * f, corner.z)
				var gpt := p + d * (p.y / -d.y)
				for t in SUN_TARGETS:
					if gpt.x >= t[0] and gpt.x <= t[1] and gpt.z >= t[2] and gpt.z <= t[3]:
						hits = true
		if hits:
			cleared += 1
			for g in geos:
				(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print_verbose("Zone1 celah sinar: %d penghalang latar tanpa bayangan" % cleared)


## Garis pandang ke menara mansion: tembok ujung ruas di sini dibuat 3 m polos agar landmark mengintip
var _back_rects: Array = []
const LOW_SIGHT_BASE: Array = [[-4.0, 3.0, -22.2, -20.6], [16.6, 23.2, -41.0, -39.4], [3.0, 9.6, -63.6, -61.8]]


static func _in_rects(c: Vector3, rects: Array) -> bool:
	for r in rects:
		if c.x >= r[0] and c.x <= r[1] and c.z >= r[2] and c.z <= r[3]:
			return true
	return false


## Batas jujur satu potong tembok: collider persis sama dengan badan visual. Potong panjang dibagi ruas
## ±4 m; tiap ruas fasad rumah (tinggi/warna/jendela/atap bervariasi) atau tembok pagar 3 m ber-lis batu.
func _honest_border(w: Array, gi: int) -> int:
	var sx: float = w[1] - w[0]
	var sz: float = w[3] - w[2]
	var along_x := sx >= sz
	var L: float = sx if along_x else sz
	var D: float = sz if along_x else sx
	var inner := 0.0
	if along_x:
		if _rect_hits_floor([w[0], w[1], w[2] - 0.3, w[2]]):
			inner = -1.0
		elif _rect_hits_floor([w[0], w[1], w[3], w[3] + 0.3]):
			inner = 1.0
	else:
		if _rect_hits_floor([w[0] - 0.3, w[0], w[2], w[3]]):
			inner = -1.0
		elif _rect_hits_floor([w[1], w[1] + 0.3, w[2], w[3]]):
			inner = 1.0
	var c := Vector3((w[0] + w[1]) * 0.5, 0.0, (w[2] + w[3]) * 0.5)
	var stone := LevelPropKit.get_stone_material(false)
	if along_x and c.z < _fz(-106.6) and c.x > -6.0 and c.x < 4.0:
		_gate_railing(c, sx, sz)
		return gi
	if L < 1.4 or inner == 0.0:
		var tint: Color = PLASTER_TINTS[gi % PLASTER_TINTS.size()]
		var pil := _box(c + Vector3(0, WALL_H * 0.5, 0), Vector3(sx, WALL_H, sz), LevelPropKit.get_wall_plaster_material(tint))
		_vis(Vector3(0, WALL_H * 0.5 + 0.05, 0), Vector3(sx + 0.06, 0.1, sz + 0.06), stone, pil, false)
		return gi
	var ax := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var nrm := (Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)) * inner
	var n := maxi(1, int(round(L / 4.2)))
	var cl := L / float(n)
	for i in range(n):
		var mid := c + ax * (-L * 0.5 + cl * (float(i) + 0.5))
		gi += 1
		var facade := (gi % 3) != 1 and not _in_rects(mid, LOW_SIGHT) and cl >= 2.4
		var h: float = FACADE_H[gi % FACADE_H.size()] if facade else WALL_H
		var tint: Color = PLASTER_TINTS[(gi * 5) % PLASTER_TINTS.size()]
		var size := ax * cl + (Vector3(0, 0, D) if along_x else Vector3(D, 0, 0)) + Vector3(0, h, 0)
		var body := _box(mid + Vector3(0, h * 0.5, 0), size, LevelPropKit.get_wall_plaster_material(tint))
		var face := mid + nrm * (D * 0.5)
		# plint batu di kaki
		_vis(face + nrm * 0.03 + Vector3(0, 0.16, 0), ax * cl + Vector3(0, 0.32, 0) + Vector3(absf(nrm.x), 0, absf(nrm.z)) * 0.06, stone)
		if facade:
			_facade_detail(face, ax, nrm, cl, h, gi)
		else:
			_vis(Vector3(0, h * 0.5 + 0.05, 0), Vector3(size.x + 0.08, 0.1, size.z + 0.08), stone, body, false)
	return gi


## Fasad rumah di sisi jalan: jendela berdaun, pintu, lis atap + genteng miring ke jalan (visual di atas collider)
func _facade_detail(face: Vector3, ax: Vector3, nrm: Vector3, cl: float, h: float, gi: int) -> void:
	var dark := LevelPropKit.get_mat(Color(0.07, 0.06, 0.05), 0.4)
	var frame := LevelPropKit.get_wood_plank_material(Color(0.42, 0.28, 0.17))
	var shutter_cols := [Color(0.24, 0.42, 0.38), Color(0.55, 0.3, 0.2), Color(0.3, 0.36, 0.5), Color(0.62, 0.5, 0.3)]
	var shutter := LevelPropKit.get_wood_plank_material(shutter_cols[gi % shutter_cols.size()])
	var thick := Vector3(absf(nrm.x), 0, absf(nrm.z))
	var wins := 1 if cl < 3.6 else 2
	var door := gi % 4 == 0
	for k in range(wins):
		var off := (float(k) + 0.5) / float(wins) - 0.5
		if door and wins == 2 and k == 0:
			# pintu kayu (panel menempel di fasad)
			var dp := face + nrm * 0.02 + ax * (off * cl) + Vector3(0, 1.05, 0)
			_vis(dp, ax * 0.95 + Vector3(0, 2.1, 0) + thick * 0.04, frame)
			_vis(dp + nrm * 0.02 + Vector3(0, 0.0, 0), ax * 0.75 + Vector3(0, 1.85, 0) + thick * 0.02, shutter)
			continue
		var wy := 1.75 if h < 4.0 else 1.9
		var wp := face + nrm * 0.01 + ax * (off * cl) + Vector3(0, wy, 0)
		_vis(wp, ax * 0.86 + Vector3(0, 0.78, 0) + thick * 0.02, dark)
		_vis(wp + nrm * 0.03 + Vector3(0, 0.44, 0), ax * 1.0 + Vector3(0, 0.07, 0) + thick * 0.06, frame)
		_vis(wp + nrm * 0.05 + Vector3(0, -0.45, 0), ax * 1.06 + Vector3(0, 0.06, 0) + thick * 0.14, frame)
		for sd in [-1.0, 1.0]:
			_vis(wp + nrm * 0.03 + ax * (sd * 0.66), ax * 0.42 + Vector3(0, 0.8, 0) + thick * 0.03, shutter)
		if h >= 4.4:
			var up := wp + Vector3(0, 1.55, 0)
			_vis(up, ax * 0.7 + Vector3(0, 0.62, 0) + thick * 0.02, dark)
			_vis(up + nrm * 0.03 + Vector3(0, 0.36, 0), ax * 0.84 + Vector3(0, 0.06, 0) + thick * 0.06, frame)
	# lis atap + genteng miring ke jalan (overhang 0,45 m di atas 3 m: di luar jangkauan kucing & kamera)
	var roof := LevelPropKit.get_roof_tile_material(ROOF_TINTS[gi % ROOF_TINTS.size()])
	_vis(face + nrm * 0.05 + Vector3(0, h - 0.08, 0), ax * (cl + 0.04) + Vector3(0, 0.16, 0) + thick * 0.12, frame, null, false)
	var rm := _vis(face + nrm * 0.1 + Vector3(0, h + 0.28, 0), ax * (cl + 0.1) + Vector3(0, 0.1, 0) + thick * 1.3, roof)
	rm.basis = Basis(Vector3.UP.cross(nrm), deg_to_rad(24.0)) * rm.basis


## Pagar kayu rendah (1,0 m): tiang, dua palang, bilah rapat (MultiMesh)
func _picket_fence(line: Vector3, ax: Vector3, cl: float, along_x: bool) -> void:
	var wood := LevelPropKit.get_wood_plank_material(Color(0.66, 0.47, 0.3))
	var post_mat := LevelPropKit.get_wood_plank_material(Color(0.45, 0.3, 0.18))
	var rail := (Vector3(cl - 0.1, 0.07, 0.05) if along_x else Vector3(0.05, 0.07, cl - 0.1))
	for ry in [0.32, 0.78]:
		_vis(line + Vector3(0, ry, 0), rail, wood)
	var posts := maxi(2, int(round(cl / 1.6)) + 1)
	for i in range(posts):
		var pp := line + ax * (-cl * 0.5 + 0.06 + (cl - 0.12) * float(i) / float(posts - 1))
		_vis(pp + Vector3(0, 0.55, 0), Vector3(0.11, 1.1, 0.11), post_mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.085, 0.96, 0.025) if along_x else Vector3(0.025, 0.96, 0.085)
	mm.mesh = bm
	var cnt := int((cl - 0.2) / 0.17)
	mm.instance_count = maxi(cnt, 1)
	for i in range(mm.instance_count):
		var off := ax * (-cl * 0.5 + 0.1 + 0.17 * (float(i) + 0.5))
		var hy := 0.48 + 0.03 * float(i % 2)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, off + Vector3(0, hy, 0) + (Vector3(0, 0, 0.04) if along_x else Vector3(0.04, 0, 0))))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = wood
	mmi.position = line
	level_props.add_child(mmi)


## Tembok plester rendah + lis batu di puncak (visual saja)
func _low_wall(center: Vector3, size: Vector3, tint: Color) -> void:
	var wall := _vis(Vector3(center.x, size.y * 0.5, center.z), size, LevelPropKit.get_wall_plaster_material(tint))
	_vis(Vector3(0, size.y * 0.5 + 0.04, 0), Vector3(size.x + 0.08, 0.08, size.z + 0.08), LevelPropKit.get_stone_material(false), wall, false)


## Jalan belakang: lajur aspal 2 m sejajar ruas, 2 m di luar batas (terlihat lewat batas rendah, visual saja)
func _back_streets() -> void:
	var asphalt := LevelPropKit.get_asphalt_material()
	var pieces: Array = []
	for f in FLOORS:
		if (f[1] - f[0]) < 2.9 or (f[3] - f[2]) < 2.9:
			continue
		var o0 := 2.0
		var o1 := 4.0
		for band in [[f[0] - o1, f[0] - o0, f[2] - o1, f[3] + o1], [f[1] + o0, f[1] + o1, f[2] - o1, f[3] + o1],
				[f[0] - o1, f[1] + o1, f[2] - o1, f[2] - o0], [f[0] - o1, f[1] + o1, f[3] + o0, f[3] + o1]]:
			var ps: Array = [band]
			for g in FLOORS:
				var grown := [g[0] - o0, g[1] + o0, g[2] - o0, g[3] + o0]
				var nxt: Array = []
				for pc in ps:
					nxt.append_array(_rect_sub(pc, grown))
				ps = nxt
			pieces.append_array(ps)
	var i := 0
	for r in pieces:
		var w: float = r[1] - r[0]
		var d: float = r[3] - r[2]
		if w < 0.6 or d < 0.6:
			continue
		i += 1
		_vis(Vector3((r[0] + r[1]) * 0.5, 0.003 + 0.0004 * float(i % 5), (r[2] + r[3]) * 0.5), Vector3(w, 0.006, d), asphalt)
		_back_rects.append(Rect2(Vector2(r[0], r[2]), Vector2(w, d)))


## Babak 3 "kejar": Tong Loncat di kaki tembok timur, sebelum Kardus Kabur. Tampil sendirian dulu (trap baru).
func _add_hopping_can() -> void:
	var hop := Node3D.new()
	hop.set_script(HOPPING_CAN)
	hop.name = "Seg3_HoppingCan"
	hop.position = Vector3(21.3, 0.02, -27.0)
	$Traps.add_child(hop)


## Babak 1: Mobil Sein parkir di depan mobil tutorial, berhadapan dengan halaman saku (tempat aman).
## Tidak menyerang bersamaan dengan Mobil Alarm (saling rival).
func _add_turn_signal_car() -> void:
	var sein := Node3D.new()
	sein.set_script(TURN_SIGNAL_CAR)
	sein.name = "Seg1_TurnSignalCar"
	# Diukur: z −3,4 (bukan −2,2) agar sapuan moncong jatuh tepat di lajur sesudah jeda kombo Anjing Pagar;
	# bemper belakang 1,6 m dari mobil tutorial (panjat E kap tutorial tetap), moncong 2,8 m dari bagasi Mobil Alarm.
	sein.position = Vector3(1.5, 0.0, -3.4)
	$Traps.add_child(sein)
	var alarm := $Traps.get_node_or_null("Seg1_CarAlarm") as Node3D
	if alarm != null:
		(sein.get("rivals") as Array).append(alarm)
		(alarm.get("rivals") as Array).append(sein)
	sein.connect("parked_again", func(n: int) -> void:
		if n % 2 == 1:
			AudioManager.play_at(EMAK_WIN_1, "hus", -8.0, 1.05, 18.0)
			TrapRhythm.float_text(level_props, EMAK_WIN_1 + Vector3(-0.3, 0.7, 0), "Pak RT! Parkir yang bener!", Color(1.0, 0.85, 0.6), 1.8))


func _build_zone_1_environment() -> void:
	# Dinding: pita setebal WALL_T di keempat sisi tiap lantai, dikurangi semua lantai (tanpa celah).
	# Collider 3 m identik dengan blockout; visual = pagar semak hijau + tembok plester di belakangnya.
	var walls: Array = []
	var walk := _walk_rects()
	for f in walk:
		var x0: float = f[0]
		var x1: float = f[1]
		var z0: float = f[2]
		var z1: float = f[3]
		for band in [[x0 - WALL_T, x1 + WALL_T, z0 - WALL_T, z0], [x0 - WALL_T, x1 + WALL_T, z1, z1 + WALL_T],
				[x0 - WALL_T, x0, z0, z1], [x1, x1 + WALL_T, z0, z1]]:
			var pieces: Array = [band]
			# kurangi semua lantai + potongan tembok yang sudah ada (tanpa tumpang-tindih / z-fighting)
			for g in walk + walls:
				var nxt: Array = []
				for pc in pieces:
					nxt.append_array(_rect_sub(pc, g))
				pieces = nxt
			for pc in pieces:
				if pc[1] - pc[0] > 0.05 and pc[3] - pc[2] > 0.05:
					walls.append(pc)
	var paving := LevelPropKit.get_paving_material()
	var stone := LevelPropKit.get_stone_material(false)
	var gi := 0
	for w in walls:
		# Celah sinar: potongan tembok yang berpotongan dengan SUN_GAPS menjadi pagar besi di atas plint rendah
		# (collider tetap kotak 3 m = batas jujur yang sama); sisanya tembok/fasad biasa.
		var solid: Array = [w]
		for g in SUN_GAPS:
			var nxt: Array = []
			for pc in solid:
				nxt.append_array(_rect_sub(pc, g))
			solid = nxt
			var ix0: float = maxf(w[0], g[0])
			var ix1: float = minf(w[1], g[1])
			var iz0: float = maxf(w[2], g[2])
			var iz1: float = minf(w[3], g[3])
			if ix1 - ix0 > 0.05 and iz1 - iz0 > 0.05:
				_sun_railing([ix0, ix1, iz0, iz1])
		for pc in solid:
			if pc[1] - pc[0] > 0.05 and pc[3] - pc[2] > 0.05:
				# Batas jujur: collider = visual (tembok/fasad setinggi ≥ 3 m, di luar jangkauan lompat 1,2 m)
				gi = _honest_border(pc, gi)
		# trotoar paving tipis di kaki batas (sisi lantai saja)
		var e := [w[0] - 0.55, w[1] + 0.55, w[2] - 0.55, w[3] + 0.55]
		for g in FLOORS:
			var ix0: float = maxf(e[0], g[0])
			var ix1: float = minf(e[1], g[1])
			var iz0: float = maxf(e[2], g[2])
			var iz1: float = minf(e[3], g[3])
			if ix1 - ix0 > 0.05 and iz1 - iz0 > 0.05:
				_vis(Vector3((ix0 + ix1) * 0.5, 0.009, (iz0 + iz1) * 0.5), Vector3(ix1 - ix0, 0.018, iz1 - iz0), paving)
	_build_pockets()
	_back_streets()

	# Lantai: aspal di ruas jalan, paving di ceruk/kantong (visual saja; collider tanah tetap GroundBody)
	var asphalt := LevelPropKit.get_asphalt_material()
	for f in FLOORS:
		var fx: float = f[1] - f[0]
		var fz: float = f[3] - f[2]
		var mat: Material = asphalt if minf(fx, fz) >= 2.9 else paving
		_vis(Vector3((f[0] + f[1]) * 0.5, 0.004, (f[2] + f[3]) * 0.5), Vector3(fx, 0.008, fz), mat)
	_road_marks()

	# --- objek fungsional (collider identik blockout, visual bentuk asli)
	# Mobil loncat (E: kap → atap → atap berikutnya). Seg1: satu mobil tutorial, ikan di atap.
	_car(Vector3(1.5, 0.0, 2.6), Color(0.84, 0.22, 0.19))
	# Seg5: tiga mobil berjejer menempel dinding timur = jalur aman terlihat di atas got + Sandal Emak
	var row_cols := [Color(0.86, 0.68, 0.18), Color(0.92, 0.89, 0.81), Color(0.2, 0.34, 0.56)]
	for i in range(3):
		_car(_sh(Vector3(7.3, 0.0, [-48.6, -53.4, -58.2][i])), row_cols[i])
	# Kardus panjat: tumpukan menutup Seg2 (setinggi 1,4 m), satu kardus pijakan di depan
	_box_stack(Vector3(14.1, 0.0, -18.4), 4.8)
	# Pagar tembok panjat melintang Seg3 (1,6 m) sebelum lorong Si Manis: plester + lis gelap di puncak
	var fence := _box(Vector3(19.8, 0.8, -33.0), Vector3(4.4, 1.6, 0.4),
		LevelPropKit.get_wall_plaster_material(Color(0.8, 0.7, 0.58)), true)
	_vis(Vector3(0, 0.77, 0), Vector3(4.42, 0.08, 0.44), LevelPropKit.get_mat(Color(0.24, 0.19, 0.16), 0.7), fence, false)
	_vis(Vector3(0, -0.68, 0), Vector3(4.42, 0.24, 0.44), stone, fence, false)
	# Celah gerobak Seg6: gerobak 1,7 m menutup lorong, sisa celah 0,6 m di sisi selatan
	_cart(_sh(Vector3(1.4, 0.0, -63.9)))
	_build_decor()
	_build_story()
	_garden_dress()
	_act_boards()


## Marka jalan: garis putus tengah + zebra cross; dilewati di sekitar trap & checkpoint (tell tetap bersih)
func _road_marks() -> void:
	var avoid: Array[Vector3] = []
	for n in $Traps.get_children() + $Checkpoints.get_children():
		avoid.append((n as Node3D).global_position)
	var line := LevelPropKit.get_mat(Color(0.88, 0.84, 0.75), 0.85)
	var runs := [
		[Vector3(0.0, 0, 6.0), Vector3(0.0, 0, -15.0)],      # Seg1
		[Vector3(3.5, 0, -18.4), Vector3(12.4, 0, -18.4)],   # Seg2 sebelum kardus
		[Vector3(19.8, 0, -22.5), Vector3(19.8, 0, -31.8)],  # Seg3 sebelum pagar panjat
		[_sh(Vector3(-1.0, 0, -67.5)), _sh(Vector3(-1.0, 0, -73.0))],  # Seg7
	]
	for r in runs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var n := int(a.distance_to(b) / 3.2)
		for i in range(n + 1):
			var p := a.lerp(b, float(i) / float(maxi(n, 1)))
			var ok := true
			for q in avoid:
				if Vector2(p.x - q.x, p.z - q.z).length() < 1.6:
					ok = false
			if ok:
				var along_x := absf(b.x - a.x) > absf(b.z - a.z)
				_vis(Vector3(p.x, 0.012, p.z), Vector3(1.6, 0.006, 0.16) if along_x else Vector3(0.16, 0.006, 1.6), line)
	LevelPropKit.add_zebra_crossing(level_props, Vector3(0.0, 0.0, -7.6), 4.6, 0.0)
	LevelPropKit.add_zebra_crossing(level_props, _sh(Vector3(-1.0, 0.0, -69.6)), 5.4, 0.0)


## Mobil: collider blockout (badan bawah kap & bagasi 0,75 m, kabin atap 1,35 m = dua permukaan
## climbable, roda) tetap; visual mobil asli LevelPropKit diskalakan pas ke collider itu.
func _car(pos: Vector3, paint: Color) -> void:
	_box(pos + Vector3(0, 0.45, 0), Vector3(1.8, 0.6, 4.0), null, true)
	_box(pos + Vector3(0, 1.05, 0.15), Vector3(1.6, 0.6, 2.0), null, true)
	for wx in [-0.8, 0.8]:
		for wz in [-1.3, 1.3]:
			_box(pos + Vector3(wx, 0.08, wz), Vector3(0.22, 0.16, 0.6), null)
	var vis := Node3D.new()
	vis.position = pos
	vis.scale = Vector3(0.865, 0.86, 0.975)
	level_props.add_child(vis)
	LevelPropKit.add_car_visual(vis, paint)


## Kardus bertumpuk melintang lorong (dua lapis × 0,7 m) + kardus pijakan 0,6 m di sisi datang (−X).
## Material kardus sama dengan Kardus Kabur (aset lama), lakban di atas tiap kardus.
func _box_stack(center: Vector3, width: float) -> void:
	var card := TrapMesh.noise_mat("cardboard", Color(0.47, 0.32, 0.17), Color(0.63, 0.46, 0.27),
		Color(0.74, 0.57, 0.36), 0.09, 2.2, 0.93, 2.5, 0.45)
	var card_dark := TrapMesh.noise_mat("cardboard_old", Color(0.38, 0.26, 0.14), Color(0.52, 0.38, 0.22),
		Color(0.62, 0.47, 0.3), 0.09, 2.2, 0.95, 2.5, 0.45)
	var tape := TrapMesh.mat("box_tape", Color(0.78, 0.66, 0.42), 0.32, 0.0, 0.4)
	var n := int(round(width / 1.2))
	var w := width / float(n)
	for i in range(n):
		var z := center.z - width * 0.5 + w * (float(i) + 0.5)
		# collider rapat tanpa celah (sinar panjat & kapsul kucing tidak lolos di sela kardus)
		var lo := _box(Vector3(center.x, 0.35, z), Vector3(1.0, 0.7, w), card if i % 2 == 0 else card_dark, true)
		_vis(Vector3(0, 0.351, 0), Vector3(0.18, 0.004, w * 0.96), tape, lo, false)
		var hi := _box(Vector3(center.x + 0.05 * float((i % 3) - 1), 1.05, z), Vector3(0.9, 0.7, w), card_dark if i % 2 == 0 else card, true)
		_vis(Vector3(0, 0.351, 0), Vector3(0.18, 0.004, w * 0.96), tape, hi, false)
	var step := _box(Vector3(center.x - 1.0, 0.3, center.z + width * 0.5 - 0.9), Vector3(0.8, 0.6, 0.8), card, true)
	_vis(Vector3(0, 0.301, 0), Vector3(0.8, 0.004, 0.16), tape, step, false)


## Gerobak kayu: collider blockout (badan 1,3 m + papan atas 1,8 m + roda) tetap; visual kayu,
## roda karet, dan muatan peti di atas (visual saja, di atas jangkauan lompat).
func _cart(pos: Vector3) -> void:
	var wood := LevelPropKit.get_wood_plank_material(Color(0.6, 0.42, 0.26))
	var wood_dark := LevelPropKit.get_wood_plank_material(Color(0.42, 0.27, 0.16))
	var rubber := LevelPropKit.get_mat(Color(0.12, 0.12, 0.13), 0.85)
	_box(pos + Vector3(0, 0.95, 0), Vector3(1.6, 1.3, 3.8), wood)
	_box(pos + Vector3(0, 1.75, 0), Vector3(1.9, 0.1, 4.0), wood_dark)
	for wz in [-1.3, 1.3]:
		_box(pos + Vector3(0, 0.2, wz), Vector3(1.7, 0.4, 0.4), null)
		for sx in [-0.86, 0.86]:
			var tire := LevelPropKit.add_cylinder_mat(level_props, pos + Vector3(sx, 0.3, wz), 0.3, 0.3, 0.12, rubber, false)
			tire.rotation_degrees.z = 90.0
	_vis(pos + Vector3(0, 1.1, 1.91), Vector3(1.5, 0.08, 0.04), wood_dark)
	_vis(pos + Vector3(0, 0.7, 1.91), Vector3(1.5, 0.08, 0.04), wood_dark)
	for c in [[Vector3(0.1, 2.08, -1.1), 0.55], [Vector3(-0.2, 2.03, 0.4), 0.45], [Vector3(0.25, 2.02, 1.3), 0.42]]:
		var s: float = c[1]
		_vis(pos + (c[0] as Vector3), Vector3(s * 1.3, s, s), wood)
	var awning := LevelPropKit.get_fabric_material(Color(0.78, 0.3, 0.22))
	for pz in [-1.85, 1.85]:
		_vis(pos + Vector3(0.75, 2.3, pz), Vector3(0.06, 1.1, 0.06), wood_dark)
	_vis(pos + Vector3(0.3, 2.86, 0), Vector3(1.5, 0.05, 4.2), awning)


## Dekor pasif nuansa lama (tanpa collision): rumah & pohon latar, tiang lampu, pot, cone, bangku,
## pohon yang kanopinya menaungi jalur (bayangan sore berbintik), alam tersebar, kembar trap.
func _build_decor() -> void:
	# kembar trap (kebohongan tetap jalan)
	_decor(LAMP_SCENE, Vector3(2.45, 0.02, -5.5), 90.0)
	_decor(LAMP_SCENE, Vector3(17.75, 0.02, -24.5), -90.0)
	_decor(MAILBOX_SCENE, Vector3(-2.45, 0.02, 6.4), -90.0)
	_decor(LEAF_GOT_SCENE, _sh(Vector3(5.0, 0.02, -60.6)), 30.0)

	# Rumah latar (plester + genteng) di blok antar-ruas: mengisi paruh atas layar di atas pagar
	for m in [[Vector3(-11.0, 0, -4.0), Color(0.86, 0.8, 0.7), Color(0.74, 0.34, 0.24), Vector3(9.5, 6.8, 12.0)],
			[Vector3(11.0, 0, -4.5), Color(0.78, 0.82, 0.82), Color(0.35, 0.38, 0.42), Vector3(9.5, 6.8, 12.0)],
			[Vector3(10.6, 0, -28.6), Color(0.86, 0.79, 0.68), Color(0.74, 0.36, 0.24), Vector3(8.6, 6.8, 10.4)],
			[Vector3(29.5, 0, -28.0), Color(0.84, 0.78, 0.75), Color(0.38, 0.4, 0.46), Vector3(9.5, 6.8, 12.0)],
			[_sh(Vector3(-9.5, 0, -50.0)), Color(0.86, 0.81, 0.71), Color(0.74, 0.34, 0.24), Vector3(9.5, 6.8, 12.0)],
			[_sh(Vector3(17.5, 0, -55.0)), Color(0.82, 0.8, 0.74), Color(0.62, 0.3, 0.22), Vector3(9.5, 6.8, 12.0)],
			[_sh(Vector3(10.5, 0, -74.0)), Color(0.86, 0.8, 0.7), Color(0.35, 0.38, 0.42), Vector3(9.5, 6.8, 12.0)],
			[Vector3(0.0, 0, 17.5), Color(0.84, 0.78, 0.7), Color(0.74, 0.34, 0.24), Vector3(9.5, 6.8, 12.0)]]:
		_bg_roots.append(LevelPropKit.add_mansion(level_props, m[0], m[1], m[2], m[3]))

	# Pohon tepat di balik pagar: kanopi menjorok di atas jalur, bayangan panjang jatuh ke aspal
	for tp in [
		Vector3(-4.4, 0, 1.0), Vector3(4.3, 0, -9.0), Vector3(-4.4, 0, -14.0), Vector3(4.4, 0, 5.0),
		Vector3(8.0, 0, -14.9), Vector3(16.0, 0, -21.9), Vector3(23.2, 0, -26.0), Vector3(16.4, 0, -31.0),
		Vector3(23.2, 0, -36.0), Vector3(10.0, 0, -33.9), _sh(Vector3(2.9, 0, -48.0)), _sh(Vector3(9.6, 0, -45.0)),
		_sh(Vector3(2.9, 0, -57.0)), _sh(Vector3(9.6, 0, -61.0)), _sh(Vector3(-5.3, 0, -70.0)), _sh(Vector3(3.3, 0, -76.0)),
	]:
		_tree(tp, 5.4 + float(absi(int(tp.x * 3.0 + tp.z)) % 3) * 0.6)

	# Tiang lampu jalan di dalam pagar (kepala lampu emissive di atas jalur)
	for lp in [Vector3(-3.1, 0.0, -9.0), Vector3(8.0, 0.0, -15.6), Vector3(22.5, 0.0, -30.0),
			_sh(Vector3(3.6, 0.0, -51.0)), _sh(Vector3(2.6, 0.0, -72.0))]:
		_passive(LevelPropKit.add_street_lamp(level_props, lp))

	# (Tahap batas jujur: pot/cone/bangku pasif tanpa collider di lantai dihapus. Benda di lantai kini ber-collider.)


## Pohon dekor prosedural (batang meruncing, akar, cabang, gugus daun bercelah) tanpa collider.
## Posisi & tinggi sama dengan pohon lama; USE_KAYKIT_TREES = true mengembalikan model KayKit (fallback).
const USE_KAYKIT_TREES: bool = false
func _tree(pos: Vector3, height: float) -> void:
	if not USE_KAYKIT_TREES:
		var sd := absi(int(pos.x * 7.0) * 31 + int(pos.z * 5.0) * 17)
		_bg_roots.append(DecorTree.build(level_props, pos, height * 1.12, sd, QualityPreset.detect() != QualityPreset.Preset.HIGH))
		return
	_tree_kaykit(pos, height)


func _tree_kaykit(pos: Vector3, height: float) -> void:
	var models := ["kay_Tree_1_A", "kay_Tree_4_B", "kay_Tree_1_B", "kay_Tree_1_C", "kay_Tree_4_A"]
	var h := absi(int(pos.x * 7.0) * 31 + int(pos.z * 5.0) * 17)
	var mi := NatureKit.make_model(models[h % models.size()], 1.0, float(h % 360) * 0.0174533, true)
	var mh := maxf(mi.mesh.get_aabb().end.y, 0.1) if mi.mesh != null else 1.0
	mi.scale = Vector3.ONE * height / mh
	mi.position = pos
	level_props.add_child(mi)


# ---------------------------------------------------------------- gang bertaman & papan babak
## Gang plester bertaman: rumput lama hanya di kaki tembok/tepi trotoar & halaman saku, pot kecil bersemak
## berbunga (ber-collider, menempel tembok), tanaman rambat (gugus daun bercelah) di plester. Dijauhkan ≥ 2,6 m
## dari trap, checkpoint, ikan, dan objek panjat agar tidak menutupi tell; tidak pernah di tengah aspal.
func _garden_dress() -> void:
	var avoid: Array[Vector3] = []
	for n in $Traps.get_children() + $Checkpoints.get_children():
		avoid.append((n as Node3D).global_position)
	for f in FISH_SPOTS:
		avoid.append(f)
	for c in [Vector3(1.5, 0, 2.6), _sh(Vector3(7.3, 0, -48.6)), _sh(Vector3(7.3, 0, -53.4)), _sh(Vector3(7.3, 0, -58.2)),
			Vector3(14.1, 0, -18.4), Vector3(19.8, 0, -33.0), _sh(Vector3(1.4, 0, -63.9)), _sh(Vector3(-1.0, 0, -82.7)), _sh(Vector3(-1.0, 0, -104.0))]:
		avoid.append(c)
	var tufts: Array = []
	var ivy_mat: Material = DecorTree._leaf_mat(0)
	var flower_mat: Material = DecorTree._leaf_mat(1)
	var k := 0
	for f in FLOORS:
		var x0: float = f[0]
		var x1: float = f[1]
		var z0: float = f[2]
		var z1: float = f[3]
		if minf(x1 - x0, z1 - z0) < 2.9:
			continue
		# empat tepi: [titik awal, arah sepanjang tepi, normal ke dalam lajur, panjang]
		for e in [[Vector3(x0, 0, z0), Vector3(0, 0, 1), Vector3(1, 0, 0), z1 - z0], [Vector3(x1, 0, z0), Vector3(0, 0, 1), Vector3(-1, 0, 0), z1 - z0],
				[Vector3(x0, 0, z0), Vector3(1, 0, 0), Vector3(0, 0, 1), x1 - x0], [Vector3(x0, 0, z1), Vector3(1, 0, 0), Vector3(0, 0, -1), x1 - x0]]:
			var a0: Vector3 = e[0]
			var ax: Vector3 = e[1]
			var nr: Vector3 = e[2]
			var L: float = e[3]
			var n := int(L / 3.4)
			for i in range(n):
				var wall_pt := a0 + ax * (1.7 + 3.4 * float(i))
				var outside := wall_pt - nr * 0.4
				if _rect_hits_floor([outside.x - 0.05, outside.x + 0.05, outside.z - 0.05, outside.z + 0.05]):
					continue   # bukaan ke ruas lain, bukan tembok
				var foot := wall_pt + nr * 0.22
				var near := false
				for q in avoid:
					if Vector2(foot.x - q.x, foot.z - q.z).length() < 2.6:
						near = true
						break
				if near:
					continue
				k += 1
				for j in 3:
					tufts.append(foot + ax * (0.35 * float(j - 1)) + nr * (0.05 * float(j % 2)) + Vector3(0, 0.02, 0))
				if k % 3 == 0:
					_small_pot(wall_pt + nr * 0.3 + ax * 0.6, flower_mat, k)
				if k % 2 == 0:
					var ivy := MeshInstance3D.new()
					var sm := SphereMesh.new()
					sm.radial_segments = 10
					sm.rings = 6
					ivy.mesh = sm
					ivy.material_override = ivy_mat
					# merambat dari kaki tembok, di bawah ambang jendela (≤ 1,3 m)
					var h := 0.62 + 0.08 * float(k % 3)
					ivy.position = wall_pt + nr * 0.03 + Vector3(0, h, 0) - ax * 0.5
					ivy.scale = (ax.abs() * (0.55 + 0.1 * float(k % 2)) + Vector3(0, 0.62, 0) + nr.abs() * 0.07)
					ivy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					ivy.add_to_group("cam_fade")
					level_props.add_child(ivy)
	# halaman saku: rumput di sela pagar & sudut
	for pk in POCKETS:
		for c in [Vector3(pk[0] + 0.3, 0.02, pk[2] + 0.3), Vector3(pk[1] - 0.3, 0.02, pk[3] - 0.3), Vector3(pk[0] + 0.3, 0.02, pk[3] - 0.3)]:
			tufts.append(c)
	LevelPropKit.add_grass_tufts_batch(level_props, tufts, 0.75)


## Pot terakota kecil (Ø 0,44 m, 0,36 m, ber-collider) bersemak berbunga
func _small_pot(pos: Vector3, leaf: Material, seed: int) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.22
	sh.height = 0.36
	cs.shape = sh
	cs.position = Vector3(0, 0.18, 0)
	b.add_child(cs)
	level_props.add_child(b)
	b.position = pos
	b.add_to_group("cam_fade")
	var clay := LevelPropKit.get_terracotta_material()
	LevelPropKit.add_cylinder_mat(b, Vector3(0, 0.17, 0), 0.22, 0.16, 0.34, clay, false)
	LevelPropKit.add_cylinder_mat(b, Vector3(0, 0.35, 0), 0.24, 0.23, 0.05, clay, false)
	var bush := TrapMesh.sphere(b, Vector3(0, 0.55, 0), 0.3, leaf, Vector3(1.0, 0.8, 1.0), 12)
	bush.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cols := [Color(0.95, 0.35, 0.45), Color(0.98, 0.85, 0.3), Color(0.95, 0.95, 0.9), Color(0.85, 0.4, 0.75)]
	var fm := TrapMesh.mat("pot_flower_%d" % (seed % 4), cols[seed % 4], 0.6)
	for i in 5:
		var a := TAU * float(i) / 5.0 + float(seed)
		TrapMesh.sphere(b, Vector3(cos(a) * 0.2, 0.62 + 0.06 * float(i % 2), sin(a) * 0.2), 0.045, fm, Vector3.ONE, 6)


## Papan kayu bergaya menu di awal tiap babak (menempel tembok, tanpa collider di lantai):
## lelucon yang diam-diam memberi petunjuk trap babak itu.
static var ACT_BOARDS: Array = [
	[Vector3(-2.57, 1.35, 1.0), 90.0, "Sein nyala?\nMinggir, Pus."],
	[Vector3(3.7, 1.35, -20.77), 0.0, "Lampunya suka\nnyium aspal."],
	[Vector3(21.97, 1.35, -23.6), -90.0, "Si Manis bobo.\nNgeong? Tongnya jatuh."],
	[Vector3(8.37, 1.35, -43.2), -90.0, "Got licin.\nAtap mobil kering, lho."],
	[_sh(Vector3(2.07, 1.35, -67.9)), -90.0, "Perang sandal!\nNeduh di pos ronda."],
]


func _act_boards() -> void:
	var wood := LevelPropKit.get_wood_plank_material(Color(0.62, 0.42, 0.24))
	var frame := LevelPropKit.get_wood_plank_material(Color(0.36, 0.22, 0.12))
	for b in ACT_BOARDS:
		var root := Node3D.new()
		level_props.add_child(root)
		root.position = b[0]
		root.rotation_degrees.y = b[1]
		# papan kayu 1,6 × 0,56 m: bingkai berprofil (tepi tidak kotak polos) + dua paku; teks 2 baris pas di kayu
		TrapMesh.box(root, Vector3(0, 0, 0.0), Vector3(1.62, 0.66, 0.04), frame)
		TrapMesh.box(root, Vector3(0, 0, 0.02), Vector3(1.5, 0.54, 0.03), wood)
		for sy in [-0.29, 0.29]:
			TrapMesh.cyl(root, Vector3(0, sy, 0.03), 0.025, 0.025, 1.6, frame, Vector3(0, 0, PI * 0.5), 8)
		for sx in [-0.66, 0.66]:
			TrapMesh.sphere(root, Vector3(sx, 0.17, 0.04), 0.018, LevelPropKit.get_mat(Color(0.7, 0.68, 0.62), 0.3, 0.8), Vector3.ONE, 6)
		var l := Label3D.new()
		l.text = b[2]
		l.font_size = 34
		l.pixel_size = 0.0034
		l.modulate = Color(0.98, 0.93, 0.8)
		l.outline_modulate = Color(0.3, 0.16, 0.06)
		l.outline_size = 8
		l.line_spacing = -4.0
		l.position = Vector3(0, 0, 0.04)
		root.add_child(l)


# ---------------------------------------------------------------- halaman saku, cerita, sebab-akibat
## Halaman saku: lantai paving, pagar kayu 0,9 m (collider = tinggi pagar, climbable), isi per babak.
func _build_pockets() -> void:
	var paving := LevelPropKit.get_paving_material()
	for idx in range(POCKETS.size()):
		var pk: Array = POCKETS[idx]
		var x0: float = pk[0]
		var x1: float = pk[1]
		var z0: float = pk[2]
		var z1: float = pk[3]
		_vis(Vector3((x0 + x1) * 0.5, 0.006, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.012, z1 - z0), paving)
		var along_z: bool = pk[4] == "x"
		var fc: float = pk[5]
		var line := Vector3(fc, 0.0, (z0 + z1) * 0.5) if along_z else Vector3((x0 + x1) * 0.5, 0.0, fc)
		var flen: float = (z1 - z0) if along_z else (x1 - x0)
		var fsize := Vector3(0.12, FENCE_H, flen) if along_z else Vector3(flen, FENCE_H, 0.12)
		var ax := Vector3(0, 0, 1) if along_z else Vector3(1, 0, 0)
		if pk.size() > 7:
			# pagar dengan pintu terbuka: dua potong pagar + daun pintu menempel ke dalam halaman (visual)
			var g0: float = float(pk[6]) - float(pk[7]) * 0.5
			var g1: float = float(pk[6]) + float(pk[7]) * 0.5
			var a0: float = z0 if along_z else x0
			var a1: float = z1 if along_z else x1
			for seg in [[a0, g0], [g1, a1]]:
				var sl: float = seg[1] - seg[0]
				if sl < 0.2:
					continue
				var sc := (Vector3(fc, 0.0, (seg[0] + seg[1]) * 0.5) if along_z else Vector3((seg[0] + seg[1]) * 0.5, 0.0, fc))
				var fb2 := _box(sc + Vector3(0, FENCE_H * 0.5, 0), Vector3(0.12, FENCE_H, sl) if along_z else Vector3(sl, FENCE_H, 0.12), null, true)
				fb2.name = "PocketFence%d" % idx
				_picket_fence(sc, ax, sl, not along_z)
			var inward := -1.0 if (x0 + x1) * 0.5 < fc else 1.0
			var hinge := (Vector3(fc, 0.0, g0) if along_z else Vector3(g0, 0.0, fc))
			var leaf := Node3D.new()
			level_props.add_child(leaf)
			leaf.position = hinge
			leaf.rotation.y = deg_to_rad(80.0) * inward if along_z else deg_to_rad(-80.0) * inward
			var wood := LevelPropKit.get_wood_plank_material(Color(0.7, 0.5, 0.32))
			for k in range(5):
				_vis(ax * (0.1 + 0.19 * float(k)) + Vector3(0, 0.48, 0), Vector3(0.085, 0.92, 0.025) if not along_z else Vector3(0.025, 0.92, 0.085), wood, leaf)
			_vis(ax * (pk[7] as float) * 0.5 + Vector3(0, 0.75, 0), ax * (float(pk[7]) - 0.1) + Vector3(0, 0.06, 0) + Vector3(0.04, 0, 0.04), wood, leaf)
			# keset sabut di ambang pintu (warna sore): ruang masuk terbaca tanpa ikon
			_vis(Vector3(fc + 0.35 * inward, 0.008, float(pk[6])) if along_z else Vector3(float(pk[6]), 0.008, fc + 0.35 * inward),
				Vector3(0.55, 0.012, float(pk[7]) * 0.8) if along_z else Vector3(float(pk[7]) * 0.8, 0.012, 0.55),
				LevelPropKit.get_mat(Color(0.56, 0.4, 0.24), 0.95))
			continue
		var fb := _box(line + Vector3(0, FENCE_H * 0.5, 0), fsize, null, true)
		fb.name = "PocketFence%d" % idx
		_picket_fence(line, ax, flen, not along_z)
	# Babak 1: kursi plastik, ember, papan lelucon
	_plastic_chair(Vector3(-4.0, 0, -3.3), 20.0, Color(0.78, 0.16, 0.14))
	_bucket(Vector3(-5.8, 0, -0.8), Color(0.2, 0.42, 0.78))
	_sign(Vector3(-6.35, 1.5, -2.2), 90.0, "AWAS\nKUCING GALAK")
	# Babak 4: jemuran Emak di halaman (kain menggantung di atas tinggi kucing)
	_clothesline(Vector3(0.6, 0, -40.8), Vector3(3.6, 0, -40.8), 1.95)
	_bucket(Vector3(0.9, 0, -43.4), Color(0.85, 0.5, 0.15))
	# Babak 2: sudut intip (kursi menghadap lampu) + papan
	_plastic_chair(Vector3(10.4, 0, -14.2), 180.0, Color(0.2, 0.45, 0.7))
	_sign(Vector3(11.0, 1.55, -13.45), 0.0, "TEMPAT\nNGINTIP")
	# Jeda Babak 3→4 (bebas trap): taman kecil di cabang buntu + papan kayu, menara mansion terlihat di ujung Seg5
	_sign(Vector3(10.97, 1.5, -43.4), -90.0, "TAMAN WARGA\nIstirahat dulu, Pus.")
	LevelPropKit.add_flowers_batch(level_props, [Vector3(9.0, 0, -42.7), Vector3(9.9, 0, -44.1), Vector3(10.7, 0, -42.7),
		Vector3(4.4, 0, -42.0), Vector3(4.4, 0, -43.6)])
	_small_pot(Vector3(10.75, 0, -44.15), LevelPropKit.get_pine_foliage_material(true), 7)
	# Bangku taman warga (dekor, collider = dudukan + sandaran visual; skala 0,8 agar pas di cabang buntu)
	var bench := LevelPropKit.add_bench(level_props, Vector3(9.55, 0, -44.0), 0.0)
	bench.scale = Vector3.ONE * 0.8
	# Hidran dekor di sudut Seg6 (di luar jalur gerobak & lajur aman), bukan trap
	LevelPropKit.add_fire_hydrant(level_props, _sh(Vector3(8.0, 0.0, -65.95)))


func _plastic_chair(pos: Vector3, yaw: float, col: Color) -> void:
	var m := LevelPropKit.get_mat(col, 0.45)
	var root := _box(pos + Vector3(0, 0.23, 0), Vector3(0.46, 0.46, 0.46), null)
	root.rotation_degrees.y = yaw
	_vis(Vector3(0, 0.21, 0), Vector3(0.48, 0.05, 0.48), m, root)
	for lx in [-0.2, 0.2]:
		for lz in [-0.2, 0.2]:
			_vis(Vector3(lx, -0.02, lz), Vector3(0.05, 0.44, 0.05), m, root)
	_vis(Vector3(0, 0.5, -0.22), Vector3(0.46, 0.55, 0.04), m, root)


func _bucket(pos: Vector3, col: Color) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.2
	sh.height = 0.36
	cs.shape = sh
	cs.position = Vector3(0, 0.18, 0)
	b.add_child(cs)
	level_props.add_child(b)
	b.position = pos
	LevelPropKit.add_cylinder_mat(b, Vector3(0, 0.18, 0), 0.22, 0.18, 0.36, LevelPropKit.get_mat(col, 0.5), false)


func _sign(pos: Vector3, yaw: float, text: String) -> void:
	var board := _vis(pos, Vector3(0.9, 0.55, 0.04), LevelPropKit.get_wood_plank_material(Color(0.7, 0.55, 0.36)))
	board.rotation_degrees.y = yaw
	var l := Label3D.new()
	l.text = text
	l.font_size = 40
	l.pixel_size = 0.004
	l.modulate = Color(0.2, 0.1, 0.05)
	l.outline_size = 0
	l.position = Vector3(0, 0, 0.03)
	board.add_child(l)


func _clothesline(a: Vector3, b: Vector3, h: float) -> void:
	var wood := LevelPropKit.get_wood_plank_material(Color(0.5, 0.36, 0.22))
	for p in [a, b]:
		_vis(p + Vector3(0, h * 0.5, 0), Vector3(0.06, h, 0.06), wood)
	var d := b - a
	_vis((a + b) * 0.5 + Vector3(0, h, 0), Vector3(absf(d.x) + 0.02, 0.015, absf(d.z) + 0.02), LevelPropKit.get_mat(Color(0.9, 0.9, 0.85)))
	var cols := [Color(0.86, 0.3, 0.26), Color(0.95, 0.92, 0.82), Color(0.3, 0.5, 0.75), Color(0.9, 0.72, 0.3), Color(0.5, 0.65, 0.4)]
	var n := int(d.length() / 0.55)
	for i in range(n):
		var p := a + d * ((float(i) + 0.5) / float(n))
		var ch := 0.4 + 0.15 * float(i % 3)
		var cloth := _vis(p + Vector3(0, h - ch * 0.5 - 0.01, 0), Vector3(0.42, ch, 0.02) if absf(d.x) > absf(d.z) else Vector3(0.02, ch, 0.42),
			LevelPropKit.get_fabric_material(cols[i % cols.size()]))
		cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Babak 2, Kotak Surat warung (jawaban utama = BERLINDUNG DI BALIK BENDA): tumpukan krat galon warung di lajur,
## di antara mulut kotak surat dan jalur kucing. Collider = visual (0,9 × 0,95 × 0,55 m); koran yang menabraknya
## "poof". Koran-koran lama berserakan di sisi yang menghadap kotak surat = jejak tembakan sebelumnya (petunjuk diegetik).
const GALON_POS := Vector3(8.3, 0.0, -17.75)
func _galon_cover(pos: Vector3) -> void:
	var body := _box(pos + Vector3(0, 0.475, 0), Vector3(0.9, 0.95, 0.55), null)
	body.name = "GalonCover"
	var crate_r := LevelPropKit.get_mat(Color(0.72, 0.2, 0.16), 0.55)
	var crate_b := LevelPropKit.get_mat(Color(0.2, 0.36, 0.62), 0.55)
	var jug := LevelPropKit.get_mat(Color(0.45, 0.62, 0.8), 0.08, 0.0, 0.0, false)
	var cap := LevelPropKit.get_mat(Color(0.12, 0.3, 0.68), 0.4)
	for lv in 2:
		var y0 := 0.475 * float(lv)
		var m := crate_r if lv == 0 else crate_b
		for f in [[Vector3(0, y0 + 0.04, 0), Vector3(0.9, 0.08, 0.55)], [Vector3(0, y0 + 0.43, 0), Vector3(0.9, 0.05, 0.55)],
				[Vector3(-0.43, y0 + 0.24, 0), Vector3(0.04, 0.4, 0.55)], [Vector3(0.43, y0 + 0.24, 0), Vector3(0.04, 0.4, 0.55)],
				[Vector3(0, y0 + 0.24, 0.255), Vector3(0.9, 0.4, 0.04)], [Vector3(0, y0 + 0.24, -0.255), Vector3(0.9, 0.4, 0.04)]]:
			_vis(pos + (f[0] as Vector3), f[1], m)
		for jx in [-0.22, 0.22]:
			LevelPropKit.add_cylinder_mat(level_props, pos + Vector3(jx, y0 + 0.24, 0), 0.17, 0.17, 0.36, jug, false)
			LevelPropKit.add_cylinder_mat(level_props, pos + Vector3(jx, y0 + 0.46, 0), 0.05, 0.05, 0.06, cap, false)
	# koran tergulung & kusut yang pernah ditembakkan (sisi selatan = sisi mulut kotak surat)
	var paper := LevelPropKit.get_mat(Color(0.93, 0.9, 0.82), 0.9)
	for k in 3:
		var pp := pos + Vector3(-0.3 + 0.32 * float(k), 0.06, 0.42 + 0.05 * float(k % 2))
		var roll := LevelPropKit.add_cylinder_mat(level_props, pp, 0.06, 0.06, 0.32, paper, false)
		roll.rotation = Vector3(0.0, 0.5 * float(k) - 0.4, PI * 0.5)


## Sandal jepit dekor/proyektil cerita (bentuk sama dengan sandal Emak)
func _sandal_node(parent: Node3D, scale_k: float = 1.0) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var white := TrapMesh.mat("sandal_white", Color(0.93, 0.93, 0.9), 0.82)
	var blue := TrapMesh.mat("sandal_blue", Color(0.12, 0.32, 0.72), 0.7)
	TrapMesh.capsule(n, Vector3.ZERO, 0.055, 0.27, white, Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, 0.22))
	TrapMesh.capsule(n, Vector3(0, 0.011, 0), 0.052, 0.265, blue, Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, 0.08))
	for sx in [-1.0, 1.0]:
		TrapMesh.cyl(n, Vector3(0.025 * sx, 0.035, -0.035), 0.007, 0.007, 0.1, blue, Vector3(1.1, 0, -0.9 * sx), 6)
	n.scale = Vector3.ONE * scale_k
	return n


## Jendela dengan siluet Emak (tirai hangat + bayangan kepala & bahu), dekor di fasad
func _emak_window(face: Vector3, nrm: Vector3, with_silhouette: bool = true, pak: bool = false) -> Node3D:
	var root := Node3D.new()
	level_props.add_child(root)
	root.position = face
	root.basis = Basis(Vector3.UP, atan2(nrm.x, nrm.z))
	var frame := LevelPropKit.get_wood_plank_material(Color(0.4, 0.26, 0.16))
	TrapMesh.box(root, Vector3(0, 0, 0.02), Vector3(1.0, 0.9, 0.02), LevelPropKit.get_fabric_material(Color(0.9, 0.62, 0.32)))
	for f in [[Vector3(0, 0.49, 0.05), Vector3(1.14, 0.08, 0.08)], [Vector3(0, -0.49, 0.07), Vector3(1.2, 0.07, 0.16)],
			[Vector3(-0.55, 0, 0.05), Vector3(0.07, 0.98, 0.08)], [Vector3(0.55, 0, 0.05), Vector3(0.07, 0.98, 0.08)]]:
		TrapMesh.box(root, f[0], f[1], frame)
	if with_silhouette:
		var sil := TrapMesh.mat("emak_sil", Color(0.09, 0.06, 0.05), 0.9)
		TrapMesh.sphere(root, Vector3(0.08, 0.12, 0.035), 0.14, sil, Vector3(1.0, 1.15, 0.12))
		if pak:
			# Pak Tetangga: peci hitam (kotak rendah di atas kepala), bahu lebih lebar
			TrapMesh.box(root, Vector3(0.08, 0.27, 0.034), Vector3(0.24, 0.1, 0.006), sil)
			TrapMesh.box(root, Vector3(0.06, -0.27, 0.035), Vector3(0.62, 0.34, 0.006), sil)
		else:
			TrapMesh.sphere(root, Vector3(0.0, 0.18, 0.034), 0.1, sil, Vector3(1.2, 1.0, 0.1))   # sanggul
		TrapMesh.box(root, Vector3(0.06, -0.26, 0.035), Vector3(0.5, 0.36, 0.006), sil)
	return root


var _tong: Node3D
var _tong_col: CollisionShape3D
var _stray: Node3D
var _intro_done: bool = false
var _car_prev: int = -1
var _dog_prev: int = -1
var _chain_car_t: float = -1.0
var _car_scold: float = 0.0
var _jam_t: float = 0.0
## Hitungan pemicu sebab-akibat (dibaca uji headless)
var chain_car_count: int = 0
var chain_dog_count: int = 0
const EMAK_WIN_1 := Vector3(2.62, 2.35, -9.6)
const TONG_POS := Vector3(16.92, 0.0, -36.33)


func _build_story() -> void:
	# Babak 1: jendela Emak di fasad timur (suara omelan + satu sandal nyasar saat alarm mobil)
	_emak_window(EMAK_WIN_1, Vector3(-1, 0, 0), false)
	_stray = _sandal_node(level_props, 1.0)
	_stray.visible = false
	# Babak 2: warung (etalase ber-collider, tenda di atas jangkauan) + kursi plastik
	var wood := LevelPropKit.get_wood_plank_material(Color(0.58, 0.4, 0.24))
	var counter := _box(Vector3(5.4, 0.45, -16.3), Vector3(3.4, 0.9, 0.56), wood)
	_vis(Vector3(0, 0.47, 0), Vector3(3.46, 0.05, 0.62), LevelPropKit.get_mat(Color(0.85, 0.82, 0.74), 0.3), counter, false)
	for i in 6:
		var jar_c: Color = [Color(0.9, 0.55, 0.2), Color(0.85, 0.25, 0.2), Color(0.95, 0.85, 0.3)][i % 3]
		LevelPropKit.add_cylinder_mat(level_props, Vector3(4.0 + 0.55 * float(i), 1.02, -16.32), 0.12, 0.12, 0.2, LevelPropKit.get_mat(jar_c, 0.2, 0.0, 0.0, false), false)
	var stripes := [Color(0.85, 0.25, 0.2), Color(0.95, 0.9, 0.8)]
	for i in 8:
		var aw := _vis(Vector3(3.75 + 0.47 * float(i), 2.42, -16.55), Vector3(0.47, 0.05, 1.2), LevelPropKit.get_fabric_material(stripes[i % 2]))
		aw.rotation_degrees.x = -12.0
	var sign_l := Label3D.new()
	sign_l.text = "WARUNG BU EMAK"
	sign_l.font_size = 64
	sign_l.pixel_size = 0.006
	sign_l.modulate = Color(0.95, 0.9, 0.75)
	sign_l.outline_modulate = Color(0.3, 0.12, 0.05)
	sign_l.outline_size = 10
	sign_l.position = Vector3(5.6, 2.95, -15.93)
	level_props.add_child(sign_l)
	_plastic_chair(Vector3(3.6, 0, -17.4), 140.0, Color(0.85, 0.2, 0.16))
	_galon_cover(GALON_POS)
	# Babak 3: tong sampah di ujung jangkauan rantai Si Manis (di samping kotak surat Si Manis)
	_tong = Node3D.new()
	_tong.name = "TongSiManis"
	level_props.add_child(_tong)
	_tong.position = TONG_POS
	var tb := StaticBody3D.new()
	_tong.add_child(tb)
	_tong_col = CollisionShape3D.new()
	var tsh := CylinderShape3D.new()
	tsh.radius = 0.3
	tsh.height = 0.82
	_tong_col.shape = tsh
	_tong_col.position = Vector3(0, 0.41, 0)
	tb.add_child(_tong_col)
	var galv := LevelPropKit.get_mat(Color(0.55, 0.58, 0.6), 0.35, 0.6)
	LevelPropKit.add_cylinder_mat(_tong, Vector3(0, 0.41, 0), 0.31, 0.27, 0.82, galv, false)
	LevelPropKit.add_cylinder_mat(_tong, Vector3(0, 0.85, 0), 0.33, 0.33, 0.06, LevelPropKit.get_mat(Color(0.42, 0.45, 0.47), 0.4, 0.5), false)
	# Babak 4: jemuran melintang di atas jalur bawah (kain di atas 2,1 m), siluet Emak di jendela gang
	_clothesline(_sh(Vector3(4.05, 0, -45.0)), _sh(Vector3(6.3, 0, -45.0)), 2.75)
	_emak_window(_sh(Vector3(4.02, 2.0, -49.5)), Vector3(1, 0, 0))
	var sp := _sandal_node(level_props, 1.0)
	sp.position = _sh(Vector3(4.5, 0.02, -50.6))
	sp.rotation.y = 0.8
	# Babak 5: pos ronda (satu-satunya atap di lintasan final), siluet Emak di jendela kiri-kanan
	_pos_ronda(_sh(Vector3(-1.0, 0.0, -82.7)))
	for wpos in [[_sh(Vector3(-4.08, 1.9, -73.0)), Vector3(1, 0, 0)], [_sh(Vector3(2.08, 2.0, -77.5)), Vector3(-1, 0, 0)],
			[_sh(Vector3(-4.08, 2.1, -88.0)), Vector3(1, 0, 0)], [_sh(Vector3(2.08, 1.9, -92.5)), Vector3(-1, 0, 0)]]:
		# kiri (x −4) = Emak, kanan (x +2) = Pak Tetangga: Perang Sandal
		_emak_window(wpos[0], wpos[1], true, (wpos[1] as Vector3).x < 0.0)
	# Landmark: rumah mansion + menara bersungkup emas di balik gerbang (terlihat dari gang awal)
	LevelPropKit.add_mansion(level_props, _sh(Vector3(-1.0, 0, -121.0)), Color(0.9, 0.85, 0.76), Color(0.32, 0.36, 0.42), Vector3(22.0, 11.0, 12.0))
	var plaster := LevelPropKit.get_wall_plaster_material(Color(0.92, 0.88, 0.8))
	_vis(_sh(Vector3(-1.0, 22.0, -118.0)), Vector3(5.0, 24.0, 5.0), plaster)
	_vis(_sh(Vector3(-1.0, 34.3, -118.0)), Vector3(6.0, 0.7, 6.0), LevelPropKit.get_stone_material(false))
	var dome := LevelPropKit.add_sphere(level_props, _sh(Vector3(-1.0, 36.2, -118.0)), 2.6, 4.4, Color(0.95, 0.75, 0.25), 0.3, 0.15)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gate_destination()
	GameManager.player_respawned.connect(_on_story_respawn)


## Batas ujung lintasan final di balik gerbang: pagar besi tempa 3 m (collider = kotak visual, jeruji rapat 0,12 m,
## tidak bisa dipanjat/dilompati) menggantikan tembok buntu, agar taman mansion Zone 2 terlihat menembus jeruji.
func _gate_railing(c: Vector3, sx: float, sz: float) -> void:
	var iron := LevelPropKit.get_mat(Color(0.1, 0.11, 0.12), 0.45, 0.6)
	var gold := LevelPropKit.get_mat(Color(0.86, 0.66, 0.24), 0.3, 0.8)
	var zf := c.z + sz * 0.5 - 0.08
	var body := _box(Vector3(c.x, WALL_H * 0.5, zf), Vector3(sx, WALL_H, 0.16), null)
	body.name = "GateBackRailing"
	for ry in [0.12, 1.4, 2.9]:
		_vis(Vector3(c.x, ry, zf), Vector3(sx, 0.08, 0.08), iron)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cm := CylinderMesh.new()
	cm.top_radius = 0.022
	cm.bottom_radius = 0.022
	cm.height = WALL_H
	cm.radial_segments = 6
	mm.mesh = cm
	var n := int(sx / 0.12)
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(-sx * 0.5 + 0.06 + 0.12 * float(i), WALL_H * 0.5, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = iron
	mmi.position = Vector3(c.x, 0, zf)
	level_props.add_child(mmi)
	for px in [c.x - sx * 0.5 + 0.1, c.x + sx * 0.5 - 0.1]:
		_vis(Vector3(px, WALL_H * 0.5 + 0.1, zf), Vector3(0.22, WALL_H + 0.2, 0.22), iron)
		TrapMesh.sphere(level_props, Vector3(px, WALL_H + 0.3, zf), 0.12, gold)


## Pembuka taman mansion berbahasa Zone 2 di balik gerbang (visual saja, tanpa collider, di luar jangkauan kucing):
## jalan batu cobble selebar koridor Zone 2 (r 1,32) lurus searah −Z seperti spawn Zone 2, pagar semak tinggi
## 2,6 m di kedua sisi (koridor ±4,4 m), bunga di kaki semak, air mancur di poros, mansion di ujung poros.
func _gate_garden() -> void:
	var z0 := _fz(-106.6) - 1.0
	var pts: Array = []
	var z := z0
	while z > z0 - 16.0:
		pts.append(Vector3(-1.0, 0.02, z))
		z -= 2.8
	LevelPropKit.add_cobble_path_batch(level_props, pts, 1.32)
	for hx in [-4.0, 2.0]:
		_hedge_vis(Vector3(hx, 1.3, z0 - 7.5), Vector3(1.2, 2.6, 15.0), hx > 0.0)
	var fl: Array = []
	for i in 12:
		var fz := z0 - 0.8 - float(i) * 1.2
		fl.append(Vector3(-3.2, 0.0, fz))
		fl.append(Vector3(1.2, 0.0, fz - 0.6))
	LevelPropKit.add_flowers_batch(level_props, fl)
	var fc := Vector3(-1.0, 0.0, z0 - 11.0)
	LevelPropKit.add_cylinder_mat(level_props, fc + Vector3(0, 0.015, 0), 3.0, 3.1, 0.05, LevelPropKit.get_stone_material(true), false)
	LevelPropKit.add_fountain(level_props, fc + Vector3(0, 0.02, 0))


## Tujuan akhir terbaca dari lintasan final: fasad mansion berjendela hangat menjulang di balik tembok ujung,
## lentera di pilar gerbang, papan kayu bergaya menu. Visual saja, di luar jangkauan kucing (tembok 3 m tetap batas).
func _gate_destination() -> void:
	var plaster := LevelPropKit.get_wall_plaster_material(Color(0.93, 0.87, 0.76))
	var wood := LevelPropKit.get_wood_plank_material(Color(0.45, 0.29, 0.17))
	var warm := TrapMesh.emissive(Color(1.0, 0.8, 0.46), 1.6)
	_gate_garden()
	# lentera hangat di puncak kedua pilar gerbang
	for px in [-4.9, 2.9]:
		# pilar ikut geser Babak 4–5 (ACT4_DZ): lentera menempel di puncak pilar, bukan melayang di depannya
		var lp := _sh(Vector3(px, 5.95, -104.0))
		_vis(lp, Vector3(0.34, 0.42, 0.34), LevelPropKit.get_mat(Color(0.14, 0.14, 0.16), 0.4, 0.5))
		var lg := _vis(lp, Vector3(0.26, 0.32, 0.36), warm, null, false)
		lg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sign_root := Node3D.new()
	level_props.add_child(sign_root)
	sign_root.position = _sh(Vector3(-3.97, 1.35, -100.2))
	sign_root.rotation_degrees.y = 90.0
	TrapMesh.box(sign_root, Vector3.ZERO, Vector3(1.32, 0.62, 0.04), LevelPropKit.get_wood_plank_material(Color(0.36, 0.22, 0.12)))
	TrapMesh.box(sign_root, Vector3(0, 0, 0.02), Vector3(1.2, 0.5, 0.03), LevelPropKit.get_wood_plank_material(Color(0.62, 0.42, 0.24)))
	var l := Label3D.new()
	l.text = "Taman mansion.\nKucing masuk gratis."
	l.font_size = 30
	l.pixel_size = 0.0034
	l.modulate = Color(0.98, 0.93, 0.8)
	l.outline_modulate = Color(0.3, 0.16, 0.06)
	l.outline_size = 8
	l.width = 340.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = Vector3(0, 0, 0.04)
	sign_root.add_child(l)


## Pos ronda: tiang menempel tembok (ber-collider), atap kayu + genteng 2,4 m menaungi lintasan selebar jalan
func _pos_ronda(c: Vector3) -> void:
	var wood := LevelPropKit.get_wood_plank_material(Color(0.5, 0.33, 0.2))
	for px in [-3.0, 3.0]:
		for pz in [-1.2, 1.2]:
			_box(c + Vector3(px, 1.2, pz), Vector3(0.14, 2.4, 0.14), wood)
	_vis(c + Vector3(0, 2.45, 0), Vector3(6.4, 0.1, 2.8), wood)
	var roof := _vis(c + Vector3(0, 2.62, 0), Vector3(6.6, 0.12, 3.2), LevelPropKit.get_roof_tile_material(Color(0.7, 0.33, 0.22)))
	roof.rotation_degrees.x = 6.0
	var l := Label3D.new()
	l.text = "POS RONDA"
	l.font_size = 56
	l.pixel_size = 0.005
	l.modulate = Color(0.98, 0.92, 0.75)
	l.outline_modulate = Color(0.25, 0.12, 0.05)
	l.outline_size = 10
	l.position = c + Vector3(0, 2.25, 1.42)
	level_props.add_child(l)
	# kentongan menggantung di tiang
	var k := LevelPropKit.add_cylinder_mat(level_props, c + Vector3(1.75, 1.75, 1.3), 0.07, 0.07, 0.45, LevelPropKit.get_wood_plank_material(Color(0.62, 0.45, 0.25)), false)
	k.rotation_degrees.z = 8.0


func _physics_process(delta: float) -> void:
	var p := player_cat
	if not _intro_done and p.global_position.z < 1.5 and p.global_position.x < 4.0:
		# Babak 1, Emak belum terlihat: cuma suara omelan dari jendela
		_intro_done = true
		AudioManager.play_at(EMAK_WIN_1, "hus", -4.0, 0.95, 18.0)
		TrapRhythm.float_text(level_props, EMAK_WIN_1 + Vector3(-0.3, 0.7, 0), "PUUS! Jauhi mobil Pak RT!", Color(1.0, 0.85, 0.6), 2.4)
	_chain_car(delta)
	_chain_dog(delta)


## Sebab-akibat 1 (Babak 1): alarm Mobil Alarm → Emak mengomel dan melempar satu sandal nyasar ke mobil (tanpa
## hitbox). Mobil "ditegur": diam CAR_SCOLD dtk = jendela lewat/ambil ikan bagasi. Lemparan ≥ 0,6 dtk setelah alarm.
const CAR_SCOLD: float = 3.0
func _chain_car(delta: float) -> void:
	var car := get_node_or_null("Traps/Seg1_CarAlarm") as Node3D
	if car == null:
		return
	var ph := int(car.get("phase"))
	if ph == TrapRhythm.Phase.RECOVERY and _car_prev != TrapRhythm.Phase.RECOVERY and _chain_car_t < 0.0 and _car_scold <= 0.0:
		_chain_car_t = 0.6
		AudioManager.play_at(EMAK_WIN_1, "hus", -2.0, 1.05, 18.0)
		TrapRhythm.float_text(level_props, EMAK_WIN_1 + Vector3(-0.3, 0.7, 0), "BERISIK!!", Color(1.0, 0.7, 0.5), 1.6)
	_car_prev = ph
	if _chain_car_t >= 0.0:
		_chain_car_t -= delta
		if _chain_car_t < 0.0:
			_throw_stray(car)
	if _car_scold > 0.0:
		_car_scold -= delta
		if ph == TrapRhythm.Phase.IDLE or ph == TrapRhythm.Phase.TELL or ph == TrapRhythm.Phase.COOLDOWN:
			car.set("_respawn_block", maxf(float(car.get("_respawn_block")), 0.1))


func _throw_stray(car: Node3D) -> void:
	var from := EMAK_WIN_1 + Vector3(-0.2, 0.0, 0.0)
	var to := car.global_position + Vector3(0.1, 1.42, 0.2)
	_stray.visible = true
	_stray.global_position = from
	var tw := _stray.create_tween()
	tw.tween_method(func(k: float) -> void:
		_stray.global_position = from.lerp(to, k) + Vector3(0, sin(k * PI) * 1.0, 0)
		_stray.rotation = Vector3(k * 14.0, 0.6, 0.0), 0.0, 1.0, 0.5)
	tw.tween_callback(func() -> void:
		AudioManager.play_at(to, "slap", -2.0, 1.1, 16.0)
		chain_car_count += 1
		_car_scold = CAR_SCOLD
		_stray.rotation = Vector3(0, 0.6, 0)
		# alarm berhenti: mobil "ditegur" (sirene padam = jendela lewat terdengar)
		var cr := car.get_node_or_null("Carrier") as Node3D
		AudioManager.loop_stop(cr, "siren"))


## Sebab-akibat 2 (Babak 3): Meong memancing Si Manis ke arah tong; rantai tersentak di ujung jangkauan dan
## menyenggol tong, tong rebah menutup mulut Kotak Surat Si Manis (macet JAM_TIME dtk) = jendela lewat.
## Anjing tetap terjungkal & bangun lagi seperti biasa; kotak surat aktif lagi setelah tong berdiri.
const JAM_TIME: float = 2.8
func _chain_dog(delta: float) -> void:
	var dog := get_node_or_null("Traps/ForkRight_ChainedDog") as Node3D
	var mb := get_node_or_null("Traps/Seg3_Mailbox") as Node3D
	if dog == null or mb == null:
		return
	var ph := int(dog.get("phase"))
	if ph == TrapRhythm.Phase.RECOVERY and _dog_prev == TrapRhythm.Phase.COMMIT and int(dog.get("_rec")) == 0 and _jam_t <= 0.0:
		var jd: Vector3 = dog.global_transform.basis * (dog.get("_jerk_dir") as Vector3)
		var to_t := TONG_POS - dog.global_position
		to_t.y = 0.0
		if jd.normalized().dot(to_t.normalized()) > 0.75:
			_tong_fall(mb)
	_dog_prev = ph
	if _jam_t > 0.0:
		_jam_t -= delta
		var mph := int(mb.get("phase"))
		if mph == TrapRhythm.Phase.IDLE or mph == TrapRhythm.Phase.TELL or mph == TrapRhythm.Phase.COOLDOWN:
			mb.set("_respawn_block", maxf(float(mb.get("_respawn_block")), 0.1))
		if _jam_t <= 0.0:
			_tong_up()


func _tong_fall(mb: Node3D) -> void:
	chain_dog_count += 1
	_jam_t = JAM_TIME
	_tong_col.set_deferred("disabled", true)
	var d := mb.global_position - TONG_POS
	d.y = 0.0
	var axis := Vector3.UP.cross(d.normalized())
	var tw := _tong.create_tween()
	tw.tween_property(_tong, "quaternion", Quaternion(axis, deg_to_rad(78.0)), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		AudioManager.play_at(TONG_POS + Vector3(0, 0.5, 0), "bin_crash", -2.0, 1.0, 18.0))


func _tong_up() -> void:
	_jam_t = 0.0
	var tw := _tong.create_tween()
	tw.tween_property(_tong, "quaternion", Quaternion.IDENTITY, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: _tong_col.set_deferred("disabled", false))


func _on_story_respawn(_p: Node3D) -> void:
	_chain_car_t = -1.0
	_car_scold = 0.0
	_stray.visible = false
	_jam_t = 0.0
	_tong.quaternion = Quaternion.IDENTITY
	_tong_col.set_deferred("disabled", false)
	_car_prev = -1
	_dog_prev = -1


func _build_zone_1_nature() -> void:
	# Alam otomatis tanpa collision: bunga & rumput di kaki pagar, daun gugur, pohon latar di balik pagar.
	# Area trap, checkpoint, dan lingkaran Si Manis dikosongkan supaya tell tetap terlihat adil.
	NatureScatter.scatter(self, level_props, {
		"seed": 101,
		"bounds": Rect2(Vector2(-18.0, -88.0 + ACT4_DZ), Vector2(56.0, 112.0 - ACT4_DZ)),
		"spawn": spawn_point.global_position,
		"lawn_density": 0.16,
		"lawn_far_density": 0.05,
		"lawn_band": 24,
		"verge_density": 0.07,
		"verge_on_floor": true,
		"verge_floor_max": 0.35,
		"verge_max": 0.6,
		# hanya tanaman rendah di kaki pagar & mobil (semak besar di aspal menutupi tell)
		"verge_models": [["quat_Flower_3_Group", 0.22, 0.3], ["quat_Flower_4_Group", 0.18, 0.24],
			["quat_Clover_1", 0.35, 0.45], ["quat_Plant_7", 0.4, 0.5], ["kay_Grass_2_B", 0.4, 0.5],
			["quat_Flower_3_Single", 0.22, 0.28]],
		"verge_weights": [3, 3, 2, 2, 3, 2],
		"rock_density": 0.002,
		"far_tree_count": 30,
		"far_tree_builder": func(p: Vector3, _yaw: float, sc: float) -> void:
			_bg_roots.append(DecorTree.build(level_props, p, 5.6 * sc, absi(int(p.x * 13.0) + int(p.z * 7.0) * 3), true)),
		"far_tree_min_band": 14,
		"far_tree_max_band": 60,
		"falling_leaf_emitters": 8,
		"trap_clear_radius": 2.0,
		"extra_clear_circles": [Vector3(14.0, 4.9, -39.75)],
		"extra_floor_rects": _back_rects,
	})


## Look Zone 1 (tanpa menyentuh Environment bersama menu/Zone 2) + probe pantulan per ruas. HIGH (GPU NVIDIA) saja:
## volumetric fog hangat tipis + SSR. FALLBACK tetap kabut eksponensial + sun scatter.
func _apply_zone_1_look() -> void:
	var env := ($WorldEnvironment as WorldEnvironment).environment.duplicate() as Environment
	if QualityPreset.detect() == QualityPreset.Preset.HIGH:
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.008
		env.volumetric_fog_albedo = Color(1.0, 0.8, 0.6)
		env.volumetric_fog_anisotropy = 0.6
		env.volumetric_fog_length = 48.0
		env.volumetric_fog_sky_affect = 0.0
		env.ssr_enabled = true
		env.ssr_max_steps = 48
		env.ssr_fade_in = 0.15
		env.ssr_fade_out = 2.0
	($WorldEnvironment as WorldEnvironment).environment = env
	# ReflectionProbe statis per ruas (sekali render, box projection): cat mobil & kaca memantulkan pagar sore
	for r in [
		[Vector3(0.0, 2.5, -6.0), Vector3(7.0, 6.0, 30.0)],     # Seg1
		[Vector3(12.0, 2.5, -18.4), Vector3(21.0, 6.0, 7.0)],   # Seg2
		[Vector3(19.8, 2.5, -30.0), Vector3(6.5, 6.0, 20.0)],   # Seg3
		[_sh(Vector3(6.2, 2.5, -50.0)), Vector3(6.5, 6.0, 26.0)],    # Seg5 mobil berjejer
		[_sh(Vector3(0.0, 2.5, -70.0)), Vector3(14.0, 6.0, 18.0)],   # Seg6–7
	]:
		var probe := ReflectionProbe.new()
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.box_projection = true
		probe.size = r[1]
		probe.position = r[0]
		probe.max_distance = 60.0
		probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		probe.blend_distance = 1.5
		probe.mesh_lod_threshold = 4.0
		level_props.add_child(probe)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_main_menu()


func _update_deaths_label(new_deaths: int) -> void:
	deaths_label.text = "Deaths: %d" % new_deaths


func _on_zone_exit_entered(body: Node3D) -> void:
	if _zone_completed:
		return
	if body != null and (body.is_in_group("player") or body.name == "PlayerCat"):
		if body.get("is_dead") == true:
			return
		_zone_completed = true
		# Gerbang membuka lagi dengan sebal dulu (punchline), baru pindah zona
		var gate := $GrandEstateGate
		if gate.has_method("on_cat_passed"):
			gate.call("on_cat_passed")
		await get_tree().create_timer(1.1).timeout
		if is_inside_tree():
			GameManager.advance_to_zone(ZONE_2_SCENE)


func _return_to_main_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
