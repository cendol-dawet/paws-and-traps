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
## Ikan berdecit (tell ikan risiko): umpan di belakang Mobil Alarm Seg1 dan umpan troll karpet merah
const SQUEAKY_FISH: Array[int] = [1, 4]

## Ikan: atap mobil (uji panjat E), umpan di belakang Mobil Alarm, kantong hidran penjaga,
## ceruk kandang Si Manis (risiko), umpan troll di karpet merah gerbang.
const FISH_SPOTS: Array[Vector3] = [
	Vector3(1.5, 1.62, 2.6),
	Vector3(-1.4, 0.45, -7.3),
	Vector3(1.9, 0.45, -41.8),
	Vector3(15.8, 0.45, -41.3),
	Vector3(-1.0, 0.45, -72.5),
]

## ---------------------------------------------------------------- Tahap 1 rombak: jalur utama
## Jalur utama tunggal berkelok, sempit, padat. Lantai (x0, x1, z0, z1) dunia; dinding 3 m dibuat
## otomatis mengelilingi gabungan lantai. Collider persis blockout Tahap 1; visualnya nuansa jalanan sore
## lama (pagar semak + tembok plester, aspal, mobil asli, rumah & pohon latar). Objek fungsional maksimal
## lima jenis: mobil loncat, kardus panjat, pagar tembok panjat, celah gerobak, trap. Tanpa jalur atas.
const FLOORS: Array = [
	[-2.6, 2.6, -20.8, 8.2],     # Seg1 gang start (5,2 m)
	[-3.4, -2.6, -2.0, -0.4],    # ceruk tong sampah Seg1
	[2.6, 22.0, -20.8, -16.0],   # Seg2 ke timur (4,8 m)
	[17.6, 22.0, -39.6, -20.8],  # Seg3 ke utara (4,4 m)
	[4.0, 17.6, -39.6, -36.6],   # lorong Si Manis (3,0 m, titik sempit tengah zona)
	[11.6, 16.4, -42.0, -39.6],  # ceruk kandang Si Manis
	[4.0, 8.4, -62.0, -36.6],    # Seg5 ke utara (4,4 m), mobil berjejer
	[0.8, 4.0, -43.4, -40.2],    # kantong hidran penjaga ikan
	[3.2, 4.0, -46.8, -45.2],    # ceruk tong sampah Seg5
	[-4.0, 8.4, -66.4, -62.0],   # Seg6 ke barat, celah gerobak
	[-4.1, 2.1, -80.0, -66.4],   # Seg7 menuju gerbang mansion
]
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
	grass_mesh.material_override = LevelPropKit.get_grass_material()
	_build_zone_1_environment()
	_build_zone_1_nature()

	if GameManager.has_checkpoint:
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


static func _rect_hits_floor(r: Array) -> bool:
	for g in FLOORS:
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


func _build_zone_1_environment() -> void:
	# Dinding: pita setebal WALL_T di keempat sisi tiap lantai, dikurangi semua lantai (tanpa celah).
	# Collider 3 m identik dengan blockout; visual = pagar semak hijau + tembok plester di belakangnya.
	var walls: Array = []
	for f in FLOORS:
		var x0: float = f[0]
		var x1: float = f[1]
		var z0: float = f[2]
		var z1: float = f[3]
		for band in [[x0 - WALL_T, x1 + WALL_T, z0 - WALL_T, z0], [x0 - WALL_T, x1 + WALL_T, z1, z1 + WALL_T],
				[x0 - WALL_T, x0, z0, z1], [x1, x1 + WALL_T, z0, z1]]:
			var pieces: Array = [band]
			for g in FLOORS:
				var nxt: Array = []
				for pc in pieces:
					nxt.append_array(_rect_sub(pc, g))
				pieces = nxt
			walls.append_array(pieces)
	var stone := LevelPropKit.get_stone_material(false)
	var paving := LevelPropKit.get_paving_material()
	var wi := 0
	for w in walls:
		var sx: float = w[1] - w[0]
		var sz: float = w[3] - w[2]
		if sx < 0.05 or sz < 0.05:
			continue
		var c := Vector3((w[0] + w[1]) * 0.5, WALL_H * 0.5, (w[2] + w[3]) * 0.5)
		_box(c, Vector3(sx, WALL_H, sz), null)
		wi += 1
		# semak: diperpanjang 0,3 m di ujung yang tidak menyentuh lantai (sambungan antarpotong tanpa celah)
		var hx0: float = w[0]
		var hx1: float = w[1]
		var hz0: float = w[2]
		var hz1: float = w[3]
		if sx >= sz:
			if not _rect_hits_floor([w[0] - 0.3, w[0], w[2], w[3]]):
				hx0 -= 0.3
			if not _rect_hits_floor([w[1], w[1] + 0.3, w[2], w[3]]):
				hx1 += 0.3
		else:
			if not _rect_hits_floor([w[0], w[1], w[2] - 0.3, w[2]]):
				hz0 -= 0.3
			if not _rect_hits_floor([w[0], w[1], w[3], w[3] + 0.3]):
				hz1 += 0.3
		var hh := 2.1 + 0.004 * float(wi % 4)
		_hedge_vis(Vector3((hx0 + hx1) * 0.5, hh * 0.5, (hz0 + hz1) * 0.5), Vector3(hx1 - hx0, hh, hz1 - hz0), wi % 4 == 1)
		# tembok plester di belakang semak (pita tipis di tengah, tebal sedikit beda tiap potong: tanpa z-fight)
		var t := 0.46 + 0.012 * float(wi % 5)
		var ws := Vector3(minf(sx, t) if sx < sz else sx, WALL_H - 1.4, minf(sz, t) if sz <= sx else sz)
		if minf(sx, sz) < 0.9:
			ws = Vector3(sx, WALL_H - 1.4, sz)
		var wall := _vis(Vector3(c.x, 1.4 + ws.y * 0.5, c.z), ws, LevelPropKit.get_wall_plaster_material(_wall_tint(c)))
		_vis(Vector3(0, ws.y * 0.5 + 0.06, 0), Vector3(ws.x + 0.12, 0.12 + 0.004 * float(wi % 3), ws.z + 0.12), stone, wall, false)
		# trotoar paving tipis di kaki pagar (sisi lantai saja)
		var e := [w[0] - 0.55, w[1] + 0.55, w[2] - 0.55, w[3] + 0.55]
		for g in FLOORS:
			var ix0: float = maxf(e[0], g[0])
			var ix1: float = minf(e[1], g[1])
			var iz0: float = maxf(e[2], g[2])
			var iz1: float = minf(e[3], g[3])
			if ix1 - ix0 > 0.05 and iz1 - iz0 > 0.05:
				_vis(Vector3((ix0 + ix1) * 0.5, 0.009, (iz0 + iz1) * 0.5), Vector3(ix1 - ix0, 0.018, iz1 - iz0), paving)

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
		_car(Vector3(7.3, 0.0, [-48.6, -53.4, -58.2][i]), row_cols[i])
	# Kardus panjat: tumpukan menutup Seg2 (setinggi 1,4 m), satu kardus pijakan di depan
	_box_stack(Vector3(14.1, 0.0, -18.4), 4.8)
	# Pagar tembok panjat melintang Seg3 (1,6 m) sebelum lorong Si Manis: plester + lis gelap di puncak
	var fence := _box(Vector3(19.8, 0.8, -33.0), Vector3(4.4, 1.6, 0.4),
		LevelPropKit.get_wall_plaster_material(Color(0.8, 0.7, 0.58)), true)
	_vis(Vector3(0, 0.77, 0), Vector3(4.42, 0.08, 0.44), LevelPropKit.get_mat(Color(0.24, 0.19, 0.16), 0.7), fence, false)
	_vis(Vector3(0, -0.68, 0), Vector3(4.42, 0.24, 0.44), stone, fence, false)
	# Celah gerobak Seg6: gerobak 1,7 m menutup lorong, sisa celah 0,6 m di sisi selatan
	_cart(Vector3(1.4, 0.0, -63.9))

	_build_decor()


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
		[Vector3(-1.0, 0, -67.5), Vector3(-1.0, 0, -73.0)],  # Seg7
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
	LevelPropKit.add_zebra_crossing(level_props, Vector3(-1.0, 0.0, -69.6), 5.4, 0.0)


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
	_decor(LEAF_GOT_SCENE, Vector3(5.0, 0.02, -60.6), 30.0)

	# Rumah latar (plester + genteng) di blok antar-ruas: mengisi paruh atas layar di atas pagar
	LevelPropKit.add_mansion(level_props, Vector3(-11.0, 0, -4.0), Color(0.86, 0.8, 0.7), Color(0.74, 0.34, 0.24))
	LevelPropKit.add_mansion(level_props, Vector3(11.0, 0, -4.5), Color(0.78, 0.82, 0.82), Color(0.35, 0.38, 0.42))
	LevelPropKit.add_mansion(level_props, Vector3(10.6, 0, -28.6), Color(0.86, 0.79, 0.68), Color(0.74, 0.36, 0.24), Vector3(8.6, 6.8, 10.4))
	LevelPropKit.add_mansion(level_props, Vector3(29.5, 0, -28.0), Color(0.84, 0.78, 0.75), Color(0.38, 0.4, 0.46))
	LevelPropKit.add_mansion(level_props, Vector3(-9.5, 0, -50.0), Color(0.86, 0.81, 0.71), Color(0.74, 0.34, 0.24))
	LevelPropKit.add_mansion(level_props, Vector3(17.5, 0, -55.0), Color(0.82, 0.8, 0.74), Color(0.62, 0.3, 0.22))
	LevelPropKit.add_mansion(level_props, Vector3(10.5, 0, -74.0), Color(0.86, 0.8, 0.7), Color(0.35, 0.38, 0.42))
	LevelPropKit.add_mansion(level_props, Vector3(0.0, 0, 17.5), Color(0.84, 0.78, 0.7), Color(0.74, 0.34, 0.24))

	# Pohon tepat di balik pagar: kanopi menjorok di atas jalur, bayangan panjang jatuh ke aspal
	for tp in [
		Vector3(-4.4, 0, 1.0), Vector3(4.3, 0, -9.0), Vector3(-4.4, 0, -14.0), Vector3(4.4, 0, 5.0),
		Vector3(8.0, 0, -14.9), Vector3(16.0, 0, -21.9), Vector3(23.2, 0, -26.0), Vector3(16.4, 0, -31.0),
		Vector3(23.2, 0, -36.0), Vector3(9.5, 0, -35.5), Vector3(2.9, 0, -48.0), Vector3(9.6, 0, -45.0),
		Vector3(2.9, 0, -57.0), Vector3(9.6, 0, -61.0), Vector3(-5.3, 0, -70.0), Vector3(3.3, 0, -76.0),
	]:
		_tree(tp, 5.4 + float(absi(int(tp.x * 3.0 + tp.z)) % 3) * 0.6)

	# Tiang lampu jalan di dalam pagar (kepala lampu emissive di atas jalur)
	for lp in [Vector3(-3.1, 0.0, -9.0), Vector3(8.0, 0.0, -15.6), Vector3(22.5, 0.0, -30.0),
			Vector3(3.6, 0.0, -51.0), Vector3(2.6, 0.0, -72.0)]:
		_passive(LevelPropKit.add_street_lamp(level_props, lp))

	# Props foreground di sudut mati (bukan jalur, jauh dari tell trap): pot tanaman, cone, bangku
	for pp in [Vector3(-1.9, 0.0, -20.1), Vector3(21.3, 0.0, -16.7), Vector3(21.3, 0.0, -38.9),
			Vector3(4.6, 0.0, -37.2), Vector3(-3.4, 0.0, -62.6), Vector3(-2.0, 0.0, 7.6)]:
		_passive(LevelPropKit.add_planter_pot(level_props, pp))
	for cp in [Vector3(2.25, 0.0, -0.1), Vector3(21.6, 0.0, -18.0), Vector3(-2.6, 0.0, -62.4),
			Vector3(1.7, 0.0, 7.7), Vector3(7.9, 0.0, -65.9)]:
		_passive(LevelPropKit.add_traffic_cone(level_props, cp))
	_passive(LevelPropKit.add_bench(level_props, Vector3(2.15, 0.0, 6.8), -90.0))
	_passive(LevelPropKit.add_bench(level_props, Vector3(-3.7, 0.0, -66.1), 90.0))


## Pohon KayKit lama (model sama dengan add_tree) tanpa collider
func _tree(pos: Vector3, height: float) -> void:
	var models := ["kay_Tree_1_A", "kay_Tree_4_B", "kay_Tree_1_B", "kay_Tree_1_C", "kay_Tree_4_A"]
	var h := absi(int(pos.x * 7.0) * 31 + int(pos.z * 5.0) * 17)
	var mi := NatureKit.make_model(models[h % models.size()], 1.0, float(h % 360) * 0.0174533, true)
	var mh := maxf(mi.mesh.get_aabb().end.y, 0.1) if mi.mesh != null else 1.0
	mi.scale = Vector3.ONE * height / mh
	mi.position = pos
	level_props.add_child(mi)


func _build_zone_1_nature() -> void:
	# Alam otomatis tanpa collision: bunga & rumput di kaki pagar, daun gugur, pohon latar di balik pagar.
	# Area trap, checkpoint, dan lingkaran Si Manis dikosongkan supaya tell tetap terlihat adil.
	NatureScatter.scatter(self, level_props, {
		"seed": 101,
		"bounds": Rect2(Vector2(-18.0, -88.0), Vector2(56.0, 112.0)),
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
		"far_tree_min_band": 14,
		"far_tree_max_band": 60,
		"falling_leaf_emitters": 8,
		"trap_clear_radius": 2.0,
		"extra_clear_circles": [Vector3(14.0, 4.9, -39.75)],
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
		[Vector3(6.2, 2.5, -50.0), Vector3(6.5, 6.0, 26.0)],    # Seg5 mobil berjejer
		[Vector3(0.0, 2.5, -70.0), Vector3(14.0, 6.0, 18.0)],   # Seg6–7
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
