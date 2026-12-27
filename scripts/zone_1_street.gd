extends Node3D

const WorldLook = preload("res://scripts/visual/world_look.gd")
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

## ---------------------------------------------------------------- Tahap 1 rombak: BLOCKOUT KASAR
## Jalur utama tunggal berkelok, sempit, padat; kotak abu-abu tanpa dekor final. Lantai (x0, x1, z0, z1)
## dunia; dinding 3 m dibuat otomatis mengelilingi gabungan lantai. Objek fungsional maksimal lima jenis:
## mobil loncat, kardus panjat, pagar tembok panjat, celah gerobak, trap. Tanpa jalur atas.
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
const COL_FLOOR := Color(0.41, 0.41, 0.42)
const COL_WALL := Color(0.6, 0.6, 0.62)
const COL_CLIMB_WALL := Color(0.74, 0.72, 0.64)
const COL_BOX := Color(0.66, 0.57, 0.43)
const COL_CAR := Color(0.38, 0.45, 0.56)
const COL_CART := Color(0.48, 0.37, 0.28)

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
	grass_mesh.material_override = _blockout_mat(COL_FLOOR, 0.92)
	_build_zone_1_blockout()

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


static var _grid_tex: ImageTexture

## Material blockout: warna polos + kisi 1 m tipis (triplanar dunia) agar skala & jarak terbaca
func _blockout_mat(col: Color, rough: float = 0.85) -> StandardMaterial3D:
	if _grid_tex == null:
		var sz := 64
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		for y in range(sz):
			for x in range(sz):
				var line := x < 2 or y < 2
				var half := x == sz / 2 or y == sz / 2
				var v := 0.78 if line else (0.92 if half else 1.0)
				img.set_pixel(x, y, Color(v, v, v))
		img.generate_mipmaps()
		_grid_tex = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = _grid_tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE
	m.roughness = rough
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _box(pos: Vector3, size: Vector3, mat: Material, climbable: bool = false, parent: Node3D = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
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


func _build_zone_1_blockout() -> void:
	var wall_mat := _blockout_mat(COL_WALL)
	# Dinding: pita setebal WALL_T di keempat sisi tiap lantai, dikurangi semua lantai (tanpa celah)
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
	for w in walls:
		var sx: float = w[1] - w[0]
		var sz: float = w[3] - w[2]
		if sx < 0.05 or sz < 0.05:
			continue
		_box(Vector3((w[0] + w[1]) * 0.5, WALL_H * 0.5, (w[2] + w[3]) * 0.5), Vector3(sx, WALL_H, sz), wall_mat)

	# --- objek fungsional
	# Mobil loncat (E: kap → atap → atap berikutnya). Seg1: satu mobil tutorial, ikan di atap.
	_car(Vector3(1.5, 0.0, 2.6))
	# Seg5: tiga mobil berjejer menempel dinding timur = jalur aman terlihat di atas got + Sandal Emak
	for cz in [-48.6, -53.4, -58.2]:
		_car(Vector3(7.3, 0.0, cz))
	# Kardus panjat: tumpukan menutup Seg2 (setinggi 1,4 m), satu kardus pijakan di depan
	_box_stack(Vector3(14.1, 0.0, -18.4), 4.8)
	# Pagar tembok panjat melintang Seg3 (1,6 m) sebelum lorong Si Manis
	var cw := _blockout_mat(COL_CLIMB_WALL, 0.8)
	var fence := _box(Vector3(19.8, 0.8, -33.0), Vector3(4.4, 1.6, 0.4), cw, true)
	# lis gelap di puncak (visual saja) = tanda "bisa dipanjat", beda dari tembok 3 m
	var lis := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(4.42, 0.08, 0.44)
	lis.mesh = lm
	lis.material_override = _blockout_mat(COL_CLIMB_WALL.darkened(0.4))
	lis.position = Vector3(0, 0.77, 0)
	fence.add_child(lis)
	# Celah gerobak Seg6: gerobak 1,7 m menutup lorong, sisa celah 0,6 m di sisi selatan
	var cart := _blockout_mat(COL_CART, 0.8)
	_box(Vector3(1.4, 0.95, -63.9), Vector3(1.6, 1.3, 3.8), cart)
	_box(Vector3(1.4, 1.75, -63.9), Vector3(1.9, 0.1, 4.0), _blockout_mat(COL_CART.darkened(0.3)))
	for wz in [-62.6, -65.2]:
		_box(Vector3(1.4, 0.2, wz), Vector3(1.7, 0.4, 0.4), _blockout_mat(Color(0.2, 0.2, 0.22)))

	# --- dekor pasif kembar trap (kebohongan tetap jalan), tanpa dekor final
	_decor(LAMP_SCENE, Vector3(2.45, 0.02, -5.5), 90.0)
	_decor(LAMP_SCENE, Vector3(17.75, 0.02, -24.5), -90.0)
	_decor(MAILBOX_SCENE, Vector3(-2.45, 0.02, 6.4), -90.0)
	_decor(LEAF_GOT_SCENE, Vector3(5.0, 0.02, -60.6), 30.0)


## Mobil blockout: badan bawah (kap & bagasi 0,75 m) dan kabin (atap 1,35 m) = dua permukaan climbable
func _car(pos: Vector3) -> void:
	var body_mat := _blockout_mat(COL_CAR, 0.55)
	var cab_mat := _blockout_mat(COL_CAR.darkened(0.25), 0.5)
	_box(pos + Vector3(0, 0.45, 0), Vector3(1.8, 0.6, 4.0), body_mat, true)
	_box(pos + Vector3(0, 1.05, 0.15), Vector3(1.6, 0.6, 2.0), cab_mat, true)
	for wx in [-0.8, 0.8]:
		for wz in [-1.3, 1.3]:
			_box(pos + Vector3(wx, 0.08, wz), Vector3(0.22, 0.16, 0.6), _blockout_mat(Color(0.12, 0.12, 0.13)))


## Kardus bertumpuk melintang lorong (dua lapis × 0,7 m) + kardus pijakan 0,6 m di sisi datang (−X)
func _box_stack(center: Vector3, width: float) -> void:
	var n := int(round(width / 1.2))
	var w := width / float(n)
	for i in range(n):
		var z := center.z - width * 0.5 + w * (float(i) + 0.5)
		var c := COL_BOX.lightened(0.06 * float(i % 2))
		# collider rapat tanpa celah (sinar panjat & kapsul kucing tidak lolos di sela kardus)
		_box(Vector3(center.x, 0.35, z), Vector3(1.0, 0.7, w), _blockout_mat(c), true)
		_box(Vector3(center.x + 0.05 * float((i % 3) - 1), 1.05, z), Vector3(0.9, 0.7, w), _blockout_mat(c.darkened(0.08)), true)
	_box(Vector3(center.x - 1.0, 0.3, center.z + width * 0.5 - 0.9), Vector3(0.8, 0.6, 0.8), _blockout_mat(COL_BOX.darkened(0.12)), true)


## Look Zone 1 (tanpa menyentuh Environment bersama menu/Zone 2). HIGH (GPU NVIDIA) saja:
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
