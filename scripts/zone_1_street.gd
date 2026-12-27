extends Node3D

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")
const WorldLook = preload("res://scripts/visual/world_look.gd")
const NatureScatter = preload("res://scripts/visual/nature_scatter.gd")
const MAIN_MENU_SCENE: String = "res://scenes/main_menu.tscn"
const ZONE_2_SCENE: String = "res://scenes/zone_2_garden.tscn"
const LAMP_SCENE := preload("res://scenes/traps/street_lamp_trap.tscn")
const MAILBOX_SCENE := preload("res://scenes/traps/mailbox_trap.tscn")
const HYDRANT_SCENE := preload("res://scenes/traps/hydrant_trap.tscn")
const BOX_SCENE := preload("res://scenes/traps/runaway_box_trap.tscn")
const LEAF_GOT_SCENE := preload("res://scenes/traps/leaf_manhole_trap.tscn")
const DOG_FENCE_SCENE := preload("res://scenes/traps/dog_fence_trap.tscn")
## Ikan berdecit (tell ikan risiko): umpan di belakang Mobil Alarm Seg1 dan umpan troll karpet merah
const SQUEAKY_FISH: Array[int] = [1, 4]

## Ikan: atap mobil (uji panjat), umpan di belakang Mobil Alarm, umpan di semburan hidran jalur tipuan,
## umpan troll di karpet merah gerbang, dan di depan lampu Seg2 (dalam jangkauan bantingannya).
const FISH_SPOTS: Array[Vector3] = [
	Vector3(1.65, 2.0, 2.9),
	Vector3(-1.65, 0.45, -7.3),
	Vector3(11.8, 0.45, -18.6),
	Vector3(37.2, 0.45, -44.5),
	Vector3(4.0, 0.45, -68.5),
]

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


## Dekorasi kota yang identik dengan versi trap (lampu, kotak surat, hidran)
func _decor(scene: PackedScene, pos: Vector3, rot_y_deg: float = 0.0) -> void:
	var n := scene.instantiate() as Node3D
	n.set("decor_only", true)
	n.position = pos
	n.rotation_degrees.y = rot_y_deg
	level_props.add_child(n)


func _build_zone_1_environment() -> void:
	var asphalt_mat := LevelPropKit.get_asphalt_material()
	var stone_mat := LevelPropKit.get_paving_material()  # trotoar paving beton
	var stone_dark_mat := LevelPropKit.get_stone_material(true)
	var line_col := Color(0.88, 0.84, 0.75)
	var wall_tint := Color(0.85, 0.79, 0.69)

	# --- 1. JALAN ASPAL BERTEKSTUR (DIPERSEMPIT ~5.4-5.6 UNIT AGAR LEBIH MENEGANGKAN DI POV THIRD-PERSON) ---
	# Segmen A: Start Utara (x: -2.8..+2.8, z: -21.3..+8.0)
	LevelPropKit.add_box_mat(level_props, Vector3(0.0, 0.0, -6.65), Vector3(5.6, 0.04, 29.3), asphalt_mat, true)
	for dz in [5, 1, -3, -7, -11, -15]:
		LevelPropKit.add_box(level_props, Vector3(0.0, 0.025, float(dz)), Vector3(0.24, 0.01, 1.9), line_col, false)

	# Segmen B: Belok Kanan Timur (x: +2.8..+28.8, z: -21.3..-15.7, center z = -18.5)
	LevelPropKit.add_box_mat(level_props, Vector3(15.8, 0.0, -18.5), Vector3(26.0, 0.04, 5.6), asphalt_mat, true)
	for dx in [6, 11, 16, 21]:
		LevelPropKit.add_box(level_props, Vector3(float(dx), 0.025, -18.5), Vector3(1.9, 0.01, 0.24), line_col, false)

	# Segmen C: Plaza Percabangan 3 Gerbang (x: +23.2..+28.8, z: -30.6..-21.3)
	LevelPropKit.add_box_mat(level_props, Vector3(26.0, 0.0, -25.95), Vector3(5.6, 0.04, 9.3), asphalt_mat, true)

	# GERBANG 1 (KIRI - JALUR BENAR): Barat ke x=12.0 -> Utara sepanjang x=12.0 (lebar 5.6: x=9.2..14.8) -> Barat ke x=4.0 -> Gerbang (-70)
	LevelPropKit.add_box_mat(level_props, Vector3(16.2, 0.0, -27.5), Vector3(14.0, 0.04, 5.6), asphalt_mat, true)
	LevelPropKit.add_box_mat(level_props, Vector3(12.0, 0.0, -44.6), Vector3(5.6, 0.04, 28.6), asphalt_mat, true)
	for dz in [-34, -39, -44, -49, -54]:
		LevelPropKit.add_box(level_props, Vector3(12.0, 0.025, float(dz)), Vector3(0.24, 0.01, 1.9), line_col, false)
	LevelPropKit.add_box_mat(level_props, Vector3(5.2, 0.0, -56.0), Vector3(8.0, 0.04, 5.8), asphalt_mat, true)
	LevelPropKit.add_box_mat(level_props, Vector3(4.0, 0.0, -64.45), Vector3(5.8, 0.04, 11.1), asphalt_mat, true)
	for dz in [-61, -66]:
		LevelPropKit.add_box(level_props, Vector3(4.0, 0.025, float(dz)), Vector3(0.24, 0.01, 1.8), line_col, false)

	# GERBANG 2 (TENGAH - LORONG JEBAKAN TEMBUS KE UTARA): x=26.0, lebar 4.8 (x: 23.6..28.4)
	LevelPropKit.add_box_mat(level_props, Vector3(26.0, 0.0, -37.55), Vector3(4.8, 0.04, 13.9), stone_dark_mat, true)

	# GERBANG 3 (KANAN - TAMAN JEBAKAN BUNTU): Timur ke x=38.0 -> Utara sepanjang x=38.0 (lebar 5.6)
	LevelPropKit.add_box_mat(level_props, Vector3(34.8, 0.0, -27.5), Vector3(12.0, 0.04, 5.6), stone_dark_mat, true)
	# z -30.3..-43.0 = halaman rumput anjing rantai (ForkRight_ChainedDog): tanah rumput, bukan batu
	LevelPropKit.add_box_mat(level_props, Vector3(38.0, 0.0, -46.0), Vector3(5.8, 0.04, 6.0), stone_dark_mat, true)

	# Trotoar bertekstur batu ramping (lebar 0.9) di antara tepi aspal & pagar semak (y = 0.05)
	LevelPropKit.add_box_mat(level_props, Vector3(-3.25, 0.025, -7.1), Vector3(0.9, 0.05, 30.6), stone_mat, false)
	LevelPropKit.add_box_mat(level_props, Vector3(3.25, 0.025, -3.45), Vector3(0.9, 0.05, 22.9), stone_mat, false)
	LevelPropKit.add_box_mat(level_props, Vector3(2.8, 0.025, -21.75), Vector3(11.2, 0.05, 0.9), stone_mat, false)
	LevelPropKit.add_box_mat(level_props, Vector3(16.7, 0.025, -15.25), Vector3(26.0, 0.05, 0.9), stone_mat, false)
	LevelPropKit.add_box_mat(level_props, Vector3(29.25, 0.025, -19.8), Vector3(0.9, 0.05, 9.8), stone_mat, false)
	LevelPropKit.add_box_mat(level_props, Vector3(8.75, 0.025, -39.4), Vector3(0.9, 0.05, 27.6), stone_mat, false)
	LevelPropKit.add_box_mat(level_props, Vector3(15.25, 0.025, -44.6), Vector3(0.9, 0.05, 28.6), stone_mat, false)
	LevelPropKit.add_box_mat(level_props, Vector3(0.65, 0.025, -61.5), Vector3(0.9, 0.05, 17.0), stone_mat, false)
	LevelPropKit.add_box_mat(level_props, Vector3(7.35, 0.025, -64.45), Vector3(0.9, 0.05, 11.1), stone_mat, false)

	# --- 2. DINDING TRIMMED & PAGAR SEMAK RAPAT (KORIDOR SEMPIT & 100% BEBAS CELAH) ---
	LevelPropKit.add_trimmed_wall(level_props, Vector3(0.0, 1.4, 8.6), Vector3(10.8, 2.8, 0.8), wall_tint)

	# Segmen A Kiri & Kanan (inner face x = ±3.7)
	LevelPropKit.add_hedge(level_props, Vector3(-4.4, 0.9, -7.2), Vector3(1.4, 1.8, 32.4))
	LevelPropKit.add_trimmed_wall(level_props, Vector3(-5.5, 1.4, -7.2), Vector3(0.7, 2.8, 32.8), wall_tint)
	LevelPropKit.add_hedge(level_props, Vector3(4.4, 0.9, -3.1), Vector3(1.4, 1.8, 23.8))
	LevelPropKit.add_trimmed_wall(level_props, Vector3(5.5, 1.4, -3.1), Vector3(0.7, 2.8, 24.2), wall_tint)

	# Mobil Parkir Segmen A: rapi di tepi aspal + penghalang cone/hidran rapat menutup celah samping!
	LevelPropKit.add_parked_car(level_props, Vector3(1.65, 0.02, 2.6), Color(0.84, 0.22, 0.19), 0.0)
	_decor(HYDRANT_SCENE, Vector3(3.25, 0.05, 2.6), 90.0)
	LevelPropKit.add_traffic_cone(level_props, Vector3(3.25, 0.05, 0.6))
	# Mobil biru di (-1.65, -10.8) kini trap Seg1_CarAlarm (Traps)
	LevelPropKit.add_traffic_cone(level_props, Vector3(-3.25, 0.05, -10.8))
	LevelPropKit.add_traffic_cone(level_props, Vector3(-3.25, 0.05, -12.8))

	# Segmen B Utara & Selatan (inner face z = -22.2 & -14.8 -> ruang jalan + trotoar sempit & padat!)
	LevelPropKit.add_hedge(level_props, Vector3(1.9, 0.9, -22.95), Vector3(14.0, 1.8, 1.5))
	LevelPropKit.add_trimmed_wall(level_props, Vector3(1.9, 1.4, -24.05), Vector3(14.6, 2.8, 0.7), wall_tint)
	LevelPropKit.add_hedge(level_props, Vector3(15.6, 0.9, -23.0), Vector3(15.4, 1.8, 3.4))
	LevelPropKit.add_hedge(level_props, Vector3(17.1, 0.9, -14.05), Vector3(26.8, 1.8, 1.5))
	LevelPropKit.add_trimmed_wall(level_props, Vector3(17.1, 1.4, -12.95), Vector3(27.4, 2.8, 0.7), wall_tint)

	# Mobil Parkir Segmen B: kuning mustard & putih krem + cone/pot penutup celah samping trotoar!
	LevelPropKit.add_parked_car(level_props, Vector3(8.8, 0.02, -20.15), Color(0.86, 0.68, 0.18), 90.0)
	LevelPropKit.add_traffic_cone(level_props, Vector3(8.8, 0.05, -21.65))
	LevelPropKit.add_traffic_cone(level_props, Vector3(10.8, 0.05, -21.65))
	LevelPropKit.add_parked_car(level_props, Vector3(15.2, 0.02, -16.85), Color(0.92, 0.89, 0.81), -90.0)
	_decor(HYDRANT_SCENE, Vector3(15.2, 0.05, -15.35))
	LevelPropKit.add_traffic_cone(level_props, Vector3(13.2, 0.05, -15.35))

	# Sisi Timur Segmen C menuju Gerbang Kanan (tersambung rapat tanpa celah)
	LevelPropKit.add_hedge(level_props, Vector3(30.4, 0.9, -19.0), Vector3(1.4, 1.8, 11.4))
	LevelPropKit.add_hedge(level_props, Vector3(36.2, 0.9, -23.95), Vector3(12.8, 1.8, 1.5))

	# DUA PULAU PEMBATAS RAPI (Di balik gerbang hitam Lorong Tengah & Kanan DIBUKA jadi halaman terbuka!)
	# Pulau Barat (x: 15.7..23.6, z: -30.3..-60.4 -> menutup rapat sisi kanan jalan x=12!)
	LevelPropKit.add_hedge(level_props, Vector3(19.65, 1.0, -45.35), Vector3(7.9, 2.0, 30.1), true)

	# Pulau Timur (x: 28.4..35.1, z: -30.3..-50.4)
	LevelPropKit.add_hedge(level_props, Vector3(31.75, 1.0, -40.35), Vector3(6.7, 2.0, 20.1), true)

	# Batas Luar Jalur Kanan (x = 38.0) tanpa dinding buntu di balik gerbang hitam!
	LevelPropKit.add_hedge(level_props, Vector3(41.7, 0.9, -36.8), Vector3(1.6, 1.8, 27.2))
	LevelPropKit.add_trimmed_wall(level_props, Vector3(42.85, 1.4, -36.8), Vector3(0.7, 2.8, 27.8), wall_tint)

	# Batas Jalur Kiri (Benar) sepanjang x=12.0 dan tikungan ke Gerbang Akhir (x=4.0, z=-70)
	LevelPropKit.add_hedge(level_props, Vector3(7.5, 0.9, -38.1), Vector3(1.6, 1.8, 30.6))
	LevelPropKit.add_hedge(level_props, Vector3(3.6, 0.9, -52.35), Vector3(9.4, 1.8, 1.5))
	LevelPropKit.add_hedge(level_props, Vector3(-0.6, 0.9, -61.2), Vector3(1.6, 1.8, 19.2))
	LevelPropKit.add_hedge(level_props, Vector3(12.6, 0.9, -59.65), Vector3(9.8, 1.8, 1.5))
	LevelPropKit.add_hedge(level_props, Vector3(8.6, 0.9, -64.9), Vector3(1.6, 1.8, 11.4))
	# Penutup sayap kiri-kanan GrandEstateGate
	LevelPropKit.add_hedge(level_props, Vector3(-0.7, 1.0, -70.0), Vector3(2.2, 2.0, 1.5))
	LevelPropKit.add_hedge(level_props, Vector3(8.7, 1.0, -70.0), Vector3(2.2, 2.0, 1.5))
	# Mobil Parkir mendekati Gerbang Akhir: biru tua + penutup celah samping
	# Mobil di depan gerbang kini trap Seg4_CarAlarm (Traps)

	# Zebra cross & properti sudut jalan agar persimpangan tidak kosong
	LevelPropKit.add_zebra_crossing(level_props, Vector3(0.0, 0.02, -15.2), 5.2, 0.0)
	LevelPropKit.add_zebra_crossing(level_props, Vector3(26.0, 0.02, -22.2), 5.2, 0.0)
	LevelPropKit.add_zebra_crossing(level_props, Vector3(4.0, 0.02, -67.5), 5.2, 0.0)
	LevelPropKit.add_planter_pot(level_props, Vector3(29.1, 0.05, -15.6))
	LevelPropKit.add_planter_pot(level_props, Vector3(7.3, 0.05, -60.5))

	# --- 3. DEKORASI JALAN TIPUAN (DECOY PATH) AGAR TERLIHAT MEYAKINKAN SEPERTI JALUR UTAMA! ---
	# Papan panah menyesatkan di Plaza Checkpoint 2 yang menunjuk lurus ke Lorong Tengah & Kanan
	LevelPropKit.add_signpost_arrow(level_props, Vector3(24.0, 0.02, -29.6), 90.0)
	LevelPropKit.add_signpost_arrow(level_props, Vector3(29.2, 0.02, -25.4), 0.0)

	# Cobblestone rapi & gerbang hitam solid + kelanjutan jalan terbuka di balik gerbang (tidak ketahuan buntu!)
	LevelPropKit.add_cobble_path_batch(level_props, [
		Vector3(26.0, 0.02, -32.2), Vector3(26.0, 0.02, -35.0),
		Vector3(26.0, 0.02, -37.8), Vector3(26.0, 0.02, -40.6), Vector3(26.0, 0.02, -42.8),
		# Kelanjutan jalan di balik gerbang hitam menuju pekarangan rumah
		Vector3(26.0, 0.02, -46.0), Vector3(26.0, 0.02, -49.0), Vector3(26.0, 0.02, -52.0), Vector3(26.0, 0.02, -55.0)
	], 1.35)
	LevelPropKit.add_decoy_gate(level_props, Vector3(26.0, 0.02, -43.6), 0.0, 6.2)
	_decor(LAMP_SCENE, Vector3(27.9, 0.02, -40.2), 180.0)

	# Cobblestone & gerbang hitam solid di Cabang Kanan + kelanjutan jalan terbuka di belakangnya
	LevelPropKit.add_cobble_path_batch(level_props, [
		Vector3(32.5, 0.02, -27.5), Vector3(35.8, 0.02, -27.5),
		Vector3(38.0, 0.02, -44.5), Vector3(38.0, 0.02, -47.2),
		Vector3(38.0, 0.02, -51.5), Vector3(38.0, 0.02, -54.5), Vector3(38.0, 0.02, -57.5)
	], 1.35)
	LevelPropKit.add_decoy_gate(level_props, Vector3(38.0, 0.02, -49.1), 0.0, 7.6)

	# --- 4. DEKORASI RAME, POHON CEMARA PUFFY, & RUMPUT BERGOYANG ANGIN ---
	for lp in [
		Vector3(-3.3, 0.05, 2.0), Vector3(3.3, 0.05, -12.5), Vector3(18.0, 0.05, -15.2),
		Vector3(29.2, 0.05, -22.2), Vector3(15.2, 0.05, -33.5), Vector3(8.7, 0.05, -50.0),
		Vector3(0.65, 0.05, -60.5), Vector3(40.3, 0.02, -30.9)
	]:
		_decor(LAMP_SCENE, lp, 0.0)

	# Kotak surat di (8, -15.2) & lajur barat (18, -25.15) kini trap; sisanya dekorasi identik
	# (yang di lajur x=12 sengaja kembar dengan trap: kebohongannya tetap jalan)
	_decor(MAILBOX_SCENE, Vector3(-3.3, 0.05, 6.5), -90.0)
	_decor(MAILBOX_SCENE, Vector3(15.2, 0.05, -47.8), 90.0)

	# Tahap A+: kembaran dekorasi trap baru (kebohongannya tetap jalan): kardus yang memang kardus,
	# tumpukan daun yang memang daun, pagar kayu tanpa anjing
	_decor(BOX_SCENE, Vector3(-2.95, 0.05, 7.4), 12.0)
	_decor(BOX_SCENE, Vector3(8.85, 0.05, -31.4), 80.0)
	_decor(BOX_SCENE, Vector3(29.2, 0.05, -17.2), -20.0)
	_decor(LEAF_GOT_SCENE, Vector3(-3.25, 0.05, -5.4), 0.0)
	_decor(LEAF_GOT_SCENE, Vector3(15.25, 0.05, -36.2), 40.0)
	_decor(LEAF_GOT_SCENE, Vector3(0.65, 0.05, -58.8), 110.0)
	_decor(DOG_FENCE_SCENE, Vector3(24.0, 0.05, -14.9), 180.0)
	_decor(MAILBOX_SCENE, Vector3(7.35, 0.05, -63.5), 90.0)

	# Bangku taman berdiri bersih di tepi trotoar/plaza
	LevelPropKit.add_bench(level_props, Vector3(-3.15, 0.05, -18.5), 90.0)
	LevelPropKit.add_bench(level_props, Vector3(40.1, 0.02, -41.5), -90.0)
	LevelPropKit.add_bench(level_props, Vector3(0.75, 0.05, -66.0), 90.0)

	# Pohon cemara berlapis dekorasi di halaman rumput luar pagar
	for tp in [
		Vector3(-8.2, 0, 3.5), Vector3(-8.2, 0, -15.5), Vector3(8.2, 0, -5.5),
		Vector3(19.0, 0, -9.8), Vector3(34.2, 0, -15.0), Vector3(45.5, 0, -30.5),
		Vector3(45.5, 0, -44.5), Vector3(3.2, 0, -36.0), Vector3(3.2, 0, -45.5),
		Vector3(-4.2, 0, -58.0), Vector3(-4.2, 0, -67.0), Vector3(12.2, 0, -65.5)
	]:
		LevelPropKit.add_tree(level_props, tp, 1.0)

	# Kelompok helai rumput 3D bergoyang angin & bunga (MultiMeshInstance3D: sangat hemat draw calls!)
	LevelPropKit.add_grass_tufts_batch(level_props, [
		Vector3(-3.3, 0.05, 6.4), Vector3(3.3, 0.05, 5.5), Vector3(-3.3, 0.05, -3.5),
		Vector3(3.3, 0.05, -8.5), Vector3(-3.3, 0.05, -15.2), Vector3(6.5, 0.05, -15.3),
		Vector3(2.0, 0.05, -21.8), Vector3(23.2, 0.05, -15.3), Vector3(29.3, 0.05, -17.5),
		Vector3(24.0, 0.02, -32.2), Vector3(28.0, 0.02, -34.5), Vector3(24.0, 0.02, -37.5),
		Vector3(28.0, 0.02, -40.8), Vector3(24.0, 0.02, -42.5),
		Vector3(35.5, 0.02, -31.2), Vector3(40.4, 0.02, -42.6), Vector3(8.7, 0.05, -31.0),
		Vector3(15.3, 0.05, -36.5), Vector3(8.7, 0.05, -44.0), Vector3(15.3, 0.05, -55.5),
		Vector3(0.65, 0.05, -54.5), Vector3(7.4, 0.05, -61.2), Vector3(0.65, 0.05, -68.0),
		Vector3(7.4, 0.05, -68.0), Vector3(-3.3, 0.05, 0.8), Vector3(3.3, 0.05, -1.8),
		Vector3(11.5, 0.05, -15.3), Vector3(16.0, 0.05, -21.8)
	], 1.1)

	LevelPropKit.add_flowers_batch(level_props, [
		Vector3(-3.3, 0.05, 3.8), Vector3(3.3, 0.05, -10.5), Vector3(21.5, 0.05, -15.2),
		Vector3(24.2, 0.02, -35.8), Vector3(27.8, 0.02, -33.2), Vector3(27.8, 0.02, -42.0),
		Vector3(40.2, 0.02, -32.2), Vector3(35.8, 0.02, -42.5), Vector3(15.2, 0.05, -50.0),
		Vector3(0.65, 0.05, -67.5), Vector3(7.35, 0.05, -66.5)
	])

	# Deretan rumah mewah bertekstur plester
	LevelPropKit.add_mansion(level_props, Vector3(-15.5, 0, -5.0), Color(0.86, 0.8, 0.7), Color(0.74, 0.34, 0.24))
	LevelPropKit.add_mansion(level_props, Vector3(15.5, 0, -2.0), Color(0.78, 0.82, 0.82), Color(0.35, 0.38, 0.42))
	LevelPropKit.add_mansion(level_props, Vector3(-11.5, 0, -36.0), Color(0.86, 0.79, 0.68), Color(0.74, 0.36, 0.24))
	LevelPropKit.add_mansion(level_props, Vector3(52.0, 0, -38.0), Color(0.84, 0.78, 0.75), Color(0.38, 0.4, 0.46))
	LevelPropKit.add_mansion(level_props, Vector3(25.5, 0, -68.5), Color(0.86, 0.81, 0.71), Color(0.74, 0.34, 0.24))


## Visual §6 khusus Zone 1 (tanpa menyentuh Environment bersama menu/Zone 2):
## - ReflectionProbe statis (UPDATE_ONCE, box projection) per ruas jalan: cat mobil, kaca, dan genangan
##   memantulkan rumah/pagar/langit sore, bukan hanya langit. Murah di Iris Xe (dirender sekali).
## - HIGH (GPU NVIDIA) saja: volumetric fog hangat tipis + SSR. FALLBACK tetap kabut eksponensial + sun scatter.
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
	for r in [
		[Vector3(0.0, 2.5, -6.0), Vector3(9.0, 6.0, 30.0)],     # Seg1
		[Vector3(15.8, 2.5, -18.5), Vector3(28.0, 6.0, 9.0)],   # Seg2
		[Vector3(18.0, 2.5, -27.5), Vector3(20.0, 6.0, 8.0)],   # plaza + lajur barat
		[Vector3(12.0, 2.5, -44.0), Vector3(9.0, 6.0, 28.0)],   # Seg3
		[Vector3(4.0, 2.5, -62.0), Vector3(10.0, 6.0, 16.0)],   # Seg4 + gerbang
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


func _build_zone_1_nature() -> void:
	# Dekorasi alam otomatis (tanpa collision): bunga & rumput di kaki pagar semak,
	# rumput halaman, batu kecil, daun gugur, dan pohon latar di balik pagar.
	# Area trap & checkpoint otomatis dikosongkan supaya tanda bahaya tetap terlihat.
	NatureScatter.scatter(self, level_props, {
		"seed": 101,
		"bounds": Rect2(Vector2(-16.0, -78.0), Vector2(68.0, 92.0)),
		"spawn": spawn_point.global_position,
		"lawn_density": 0.16,
		"lawn_far_density": 0.05,
		"lawn_band": 24,
		"verge_density": 0.06,
		"verge_on_floor": true,
		"verge_floor_max": 0.3,
		"verge_max": 0.6,
		"rock_density": 0.002,
		"far_tree_count": 34,
		"far_tree_min_band": 10,
		"far_tree_max_band": 60,
		"falling_leaf_emitters": 8,
		"trap_clear_radius": 2.0,
		# rumput botak halaman anjing rantai: lingkaran jangkauan bebas rumput 3D
		"extra_clear_circles": [Vector3(38.3, 4.75, -36.8)],
	})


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
