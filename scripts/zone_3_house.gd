extends Node3D

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")
const MAIN_MENU_SCENE: String = "res://scenes/main_menu.tscn"

# Tahap 1 "tutup langit" (docs/RENCANA_ZONE_3.md K3): semuanya visual, collider dinding tetap 3.2 m.
const WALL_VISUAL_TOP: float = 8.0 # puncak Dinding_Visual (y dunia)
const DOOR_HEAD_Y: float = 6.3 # kusen pintu raksasa (2.1 m nyata x 3)
const CEILING_THICK: float = 0.45
const ROOF_THICK: float = 0.6
const WALL_THICK: float = 0.7
const INDOOR_LIGHT_Y: float = 6.4 # di bawah plafon 8 m (ruang berlampu gantung: dipindah ke lampu)
const INDOOR_LIGHT_ENERGY: float = 1.7 # sesi cahaya sore: lampu jadi titik hangat, bukan pengisi rata
const INDOOR_LIGHT_ATTENUATION: float = 1.7
const INDOOR_LIGHT_RANGE: float = 15.0
const INDOOR_LIGHT_COLOR := Color(1.0, 0.76, 0.52)
# Lampu meja/lantai (practical): oranye tungsten, jangkauan pendek
const PRACTICAL_COLOR := Color(1.0, 0.68, 0.40)
const ROOF_MARGIN: float = 0.6

# Footprint plafon per ruangan [pusat xz, ukuran xz], sampai muka luar dinding (7 Babak, 10 Ruangan!)
const ROOMS: Array = [
	[Vector2(0.0, -2.8), Vector2(15.1, 20.7)],     # R0: Ruang Tamu (Babak 1)
	[Vector2(13.85, -9.1), Vector2(14.0, 8.1)],    # R1: Lorong Timur-Barat (Babak 2)
	[Vector2(16.75, -25.35), Vector2(8.2, 24.4)],  # R2: Lorong Utara (Babak 2)
	[Vector2(26.55, -19.7), Vector2(12.8, 11.7)],  # R3: Kamar Tidur Saku 1 (Babak 2)
	[Vector2(1.75, -31.1), Vector2(23.2, 12.9)],   # R4: Dapur Panas & Dingin (Babak 3)
	[Vector2(-0.5, -45.2), Vector2(18.7, 16.7)],   # R5: Perpustakaan & Ruang Kerja (Babak 4 - BARU)
	[Vector2(16.5, -54.2), Vector2(16.7, 18.7)],   # R6: Ruang Cuci & Lorong Servis (Babak 5 - BARU)
	[Vector2(8.0, -70.2), Vector2(33.7, 14.7)],    # R7: Aula Prasmanan / Ballroom (Babak 6 - BARU)
	[Vector2(29.5, -70.2), Vector2(10.7, 12.7)],   # R8: Kamar Tamu Saku 2 (Babak 6 - BARU)
	[Vector2(0.0, -87.7), Vector2(22.7, 21.7)],    # R9: Ruang Keluarga Utama / Arena Bos (Babak 7)
]

# Tahap 2: jendela besar di lapis Dinding_Visual (di atas collider 3.2 m), menghadap matahari (+X/+Z).
const WINDOW_Y0: float = 3.6
const WINDOW_Y1: float = 6.6
const WINDOWS: Array = [
	["z", 7.2, 1.0, 6.0, 1.0, true],       # Ruang Tamu, dinding timur
	["x", 7.2, 4.85, 3.5, 1.0, false],     # Ruang Tamu, dinding depan (sinar jatuh di spawn)
	["z", 20.5, -7.5, 3.6, 1.0, false],    # Lorong, dinding timur
	["z", 32.6, -19.7, 5.0, 1.0, false],   # Kamar Tidur Saku 1, dinding timur
	["x", -25.0, 0.0, 6.0, 1.0, false],    # Dapur, dinding selatan (+Z)
	["z", 8.5, -41.5, 4.6, 1.0, false],    # Perpustakaan, dinding timur
	["z", 24.5, -54.2, 6.0, 1.0, false],   # Ruang Cuci, dinding timur
	["x", -63.2, 2.0, 6.0, 1.0, false],    # Aula Prasmanan, dinding selatan (+Z)
	["z", 34.5, -70.2, 5.0, 1.0, false],   # Kamar Tamu Saku 2, dinding timur
	["z", 11.0, -87.7, 6.2, 1.0, true],    # Arena Bos Roomba Raja, dinding timur
]
# Celah pintu dari tata letak dinding: [sumbu dinding, koordinat garis dinding, ujung celah a, ujung celah b]
const DOORWAYS: Array = [
	["z", 7.2, -12.45, -5.45],   # Ruang Tamu -> Lorong
	["z", 20.5, -23.35, -15.9],  # Lorong -> Kamar Tidur Saku 1
	["z", 13.0, -36.85, -25.35], # Lorong -> Dapur
	["x", -37.2, -9.15, -2.85],  # Dapur -> Perpustakaan
	["z", 8.5, -51.8, -45.8],    # Perpustakaan -> Ruang Cuci
	["x", -63.2, 13.5, 19.5],    # Ruang Cuci -> Aula Prasmanan
	["z", 24.5, -73.4, -67.0],   # Aula Prasmanan -> Kamar Tamu Saku 2
	["x", -77.2, -3.2, 3.2],     # Aula Prasmanan -> Arena Bos Roomba Raja
]
const BACKDROP_HDR := "res://assets/interior/backdrop/rosendal_park_sunset_2k.hdr"
const BACKDROP_SHADER = preload("res://shaders/interior/window_backdrop.gdshader")
const GOD_RAY_SHADER = preload("res://shaders/interior/god_ray.gdshader")
const CHANDELIER_PATH := "res://assets/interior/models/Chandelier_03/Chandelier_03_1k.gltf"
const INTERIOR_MODEL_DIR := "res://assets/interior/models/"
const TV_STAND_TOP: float = 1.26 # permukaan atas meja TV (add_tv_stand)
const DINING_Y_STRETCH: float = 1.41 # 0.877 m x 1.9 x 1.41 ≈ 2.35 (collider set makan 2.4)
const CHANDELIER_SCALE: float = 2.8 # 1.04 m nyata → ±2.9 m; titik terendah ±5.1 m
# Lampu gantung [posisi xz, nama OmniLight di IndoorLights yang dipindah ke lampu ("" = buat baru)]
const CHANDELIERS: Array = [
	[Vector2(0.0, -4.0), "LivingRoomLight"],
	[Vector2(26.5, -19.7), ""],
	[Vector2(2.0, -31.0), "KitchenLight"],
	[Vector2(-0.5, -45.2), "StudyLight"],
	[Vector2(16.5, -54.2), "LaundryLight"],
	[Vector2(16.0, -70.2), "BallroomLightE"],
	[Vector2(0.0, -70.2), "BallroomLightW"],
	[Vector2(29.5, -70.2), ""],
	[Vector2(0.0, -87.7), "FinalRoomLight"],
]

## 12 Ikan (FishPickup) tersebar di 7 babak — 100% di permukaan bebas/climbable E (bukan di dalam collider!)
const FISH_SPOTS: Array[Vector3] = [
	Vector3(-1.2, 1.50, -3.0),     # 0: Babak 1 — atas Meja Kopi Ruang Tamu (y=1.0, panjat E langsung!)
	Vector3(-3.5, 1.45, -11.15),   # 1: Babak 1 — umpan squeaky tepat di atas Sofa Penelan (climbable E)
	Vector3(15.2, 1.48, -16.5),    # 2: Babak 2 — atas Laci Penjegal Lorong (panjat E saat laci terbuka)
	Vector3(25.9, 1.92, -18.0),    # 3: Babak 2 — Kamar Tidur Saku 1: atas nakas (y=1.4 via ottoman 0.52)
	Vector3(29.2, 2.52, -19.7),    # 4: Babak 2 — Kamar Tidur Saku 1: atas kasur king (y=2.0 via nakas 1.4)
	Vector3(9.4, 0.55, -28.8),     # 5: Babak 3 — Dapur: umpan squeaky di depan Pintu Kulkas
	Vector3(4.4, 2.90, -33.2),     # 6: Babak 3 — Dapur: atas meja makan (y=2.4 via tangga ottoman 0.52 -> bangku 1.35)
	Vector3(-1.5, 1.52, -45.2),    # 7: Babak 4 — Perpustakaan: atas Meja Kerja (y=1.0, panjat E)
	Vector3(6.3, 1.45, -39.2),     # 8: Babak 4 — Perpustakaan: umpan squeaky di atas Sofa Penelan Baca
	Vector3(20.8, 1.52, -56.5),    # 9: Babak 5 — Ruang Cuci: atas meja lipat cucian (y=1.0, panjat E)
	Vector3(27.8, 1.92, -67.5),    # 10: Babak 6 — Kamar Tamu Saku 2: atas nakas lampu (y=1.4, panjat E)
	Vector3(6.0, 1.52, -80.8),     # 11: Babak 7 — Arena Bos Roomba Raja: atas Meja Kopi (y=1.0, panjat E)
]
const SQUEAKY_FISH: Array[int] = [1, 5, 8]

## Catatan tempel / papan kayu kecil berbingkai di dinding interior & standee arena bos (7 Babak!)
## Format: [pos, rot_y_deg, text, with_stand]
const WALL_NOTES: Array = [
	[Vector3(6.77, 1.65, 3.2), -90.0, "ATURAN RUMAH #1\nKucing dilarang naik sofa!\n(Coba panjat meja kopi E)", false],
	[Vector3(-0.3, 1.65, -12.37), 0.0, "Kursi kantor baru diservis.\nRodanya agak hiperaktif.", false],
	[Vector3(20.07, 1.65, -13.0), -90.0, "Kamar kanan banyak ikan!\nNaik ottoman -> nakas -> kasur!", false],
	[Vector3(9.8, 1.65, -36.77), 0.0, "KULKAS SENSITIF!\nNgeong (F / Klik Kanan) ke\nToaster buat ganjal pintu!", false],
	[Vector3(-9.07, 1.65, -39.6), 90.0, "PERPUSTAKAAN TENANG\nAwas kursi kerja ngebut &\nsofa baca suka gigit!", false],
	[Vector3(12.2, 1.65, -45.63), 180.0, "RUANG CUCI & SERVIS\nPancing Kursi Kantor (F/RMB)\nbiar nabrak Roomba di ujung!", false],
	[Vector3(20.8, 1.65, -63.63), 180.0, "AULA PRASMANAN\nCek kamar tamu kanan\nsebelum hadapi Bos!", false],
	[Vector3(34.07, 1.65, -70.2), -90.0, "TIPS LAWAN BOS:\nRoomba Raja suka ngebut\nkalau dipancing Meong!", false],
	[Vector3(-2.6, 1.22, -79.4), -18.0, "ROOMBA RAJA PIKET!\nKardusmu dibawa lari!\nPancing (F/RMB) nabrak\ntembok 3x biar jatuh!", true],
]

var _preset: QualityPreset.Preset = QualityPreset.Preset.FALLBACK
var _walls: Array = [] # [pos, size, tint] tiap dinding, untuk detail arsitektur
var _furniture: Array = [] # akar node perabot, untuk bayangan kontak
var _fish_label: Label

@onready var directional_light: DirectionalLight3D = $DirectionalLight3D
@onready var wood_floor_mesh: MeshInstance3D = $FloorBody/WoodFloorMesh
@onready var player_cat: CharacterBody3D = $PlayerCat
@onready var spawn_point: Marker3D = $SpawnPoint
@onready var level_props: Node3D = $LevelProps
@onready var deaths_label: Label = $HUD/TopLeftBar/DeathsCard/DeathsLabel
@onready var btn_menu: Button = $HUD/TopLeftBar/BtnMenu


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	GameManager.current_scene_path = "res://scenes/zone_3_house.tscn"
	GameManager.initial_spawn_pos = spawn_point.global_position

	# Preset kualitas (HIGH = NVIDIA, selain itu FALLBACK) → Environment indoor per preset
	_preset = QualityPreset.detect()
	preload("res://scripts/visual/world_look.gd").apply_indoor($WorldEnvironment, directional_light, _preset)
	_add_cat_fill_light()

	# Lantai kayu PBR (oak_wood_planks); fallback shader prosedural wood_floor bila file tidak ada
	var floor_mat := LevelPropKit.get_interior_floor_material()
	wood_floor_mesh.material_override = floor_mat if floor_mat != null else LevelPropKit.get_wood_floor_material()
	_tune_indoor_lights()
	_build_zone_3_dollhouse()
	_spawn_fish_and_notes()
	_remap_saved_checkpoint()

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

	GameManager.deaths_changed.connect(_update_deaths_label)
	GameManager.stats_changed.connect(_update_stats_labels)
	_build_stats_hud()
	_begin_stats()
	_update_deaths_label(GameManager.deaths)
	btn_menu.pressed.connect(_return_to_main_menu)


## Cahaya pengisi khusus kucing (render layer 20, hanya mesh kucing): ruangan sore kini ber-ambient rendah,
## tanpa ini bulu hitam tenggelam di area teduh. Murni render (layers visual, bukan collision layer).
const CAT_FILL_LAYER: int = 1 << 19
const ZONE3_CAT_SCALE: float = 1.55
func _add_cat_fill_light() -> void:
	var visual := player_cat.get_node_or_null("VisualRoot")
	if visual == null:
		return
	# rumah raksasa: kucing dibuat lebih besar agar tidak tenggelam di ruangan (visual saja, collider tetap)
	if visual.has_method("set_gameplay_scale"):
		visual.call("set_gameplay_scale", ZONE3_CAT_SCALE)
	for g in visual.find_children("*", "VisualInstance3D", true, false):
		(g as VisualInstance3D).layers |= CAT_FILL_LAYER
	var fill := DirectionalLight3D.new()
	fill.name = "CahayaPengisiKucing"
	fill.light_color = Color(1.0, 0.80, 0.62)
	fill.light_energy = 1.5
	fill.light_specular = 0.5
	fill.shadow_enabled = false
	fill.light_cull_mask = CAT_FILL_LAYER
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	# Dari arah jendela (timur-depan), sedikit di atas: memberi rim hangat searah matahari
	fill.rotation_degrees = Vector3(-35.0, 70.0, 0.0)
	add_child(fill)


## Lampu ruangan di scene (OmniLight tanpa bayangan) dibuat lebih lembut dan meluruh lebih cepat,
## supaya bayangan matahari dari dinding terbaca dan ruangan tidak rata terang. Hanya visual.
func _tune_indoor_lights() -> void:
	for l in $IndoorLights.get_children():
		var omni := l as OmniLight3D
		if omni == null:
			continue
		# Tahap 1: turunkan ke bawah plafon 8 m (baseline y 8.5 tertutup plafon)
		omni.position.y = INDOOR_LIGHT_Y
		# Matahari kini terblokir plafon/atap: lampu dinaikkan & meluruh lebih landai agar
		# luminans kucing di spawn tetap ±15% dari baseline (sebelum: energi 1.35, atenuasi 1.6)
		omni.light_energy = INDOOR_LIGHT_ENERGY
		omni.omni_attenuation = INDOOR_LIGHT_ATTENUATION
		omni.omni_range = INDOOR_LIGHT_RANGE
		omni.light_color = INDOOR_LIGHT_COLOR
		omni.light_specular = 0.25
	# Ambient interior kini diatur per preset di WorldLook.get_indoor_environment()


func _build_zone_3_dollhouse() -> void:
	# Sesi cahaya sore: dinding/keramik sedikit lebih gelap & hangat (tidak tercuci putih),
	# mint/cyan digeser ke sage, kabinet ke hijau zaitun redup agar tidak bertabrakan dengan sinar oranye
	var wall_cream := Color(0.80, 0.70, 0.57)
	var wall_mint := Color(0.70, 0.70, 0.58)
	var wall_peach := Color(0.80, 0.66, 0.55)
	var tile_light := Color(0.78, 0.71, 0.60)
	var tile_pastel := Color(0.60, 0.60, 0.50)
	var counter_blue := Color(0.40, 0.45, 0.36)

	# --- 1. LANTAI KERAMIK DAPUR, RUANG CUCI & KARPET BERMOTIF (7 BABAK!) ---
	LevelPropKit.add_patterned_rug(level_props, Vector3(0.0, 0.0, -3.5), Vector2(7.6, 11.5), Color(0.30, 0.40, 0.34), Color(0.58, 0.49, 0.38))
	LevelPropKit.add_patterned_rug(level_props, Vector3(26.5, 0.0, -19.5), Vector2(8.5, 8.0), Color(0.46, 0.36, 0.40), Color(0.60, 0.51, 0.42))
	# Dapur (keramik papan catur hangat)
	LevelPropKit.add_box_mat(level_props, Vector3(2.5, 0.012, -31.0), Vector3(22.0, 0.025, 12.5), LevelPropKit.get_tile_material(tile_light), false, 0.0, false)
	for ix in range(-7, 13, 2):
		for iz in range(-36, -25, 2):
			if (((ix + iz) >> 1) & 1) == 0:
				LevelPropKit.add_box_mat(level_props, Vector3(float(ix), 0.02, float(iz)), Vector3(2.0, 0.02, 2.0), LevelPropKit.get_tile_material(tile_pastel), false, 0.0, false)
	# Babak 4: Karpet Perpustakaan (merah marun & emas hangat)
	LevelPropKit.add_patterned_rug(level_props, Vector3(-0.5, 0.0, -45.2), Vector2(13.2, 11.4), Color(0.48, 0.22, 0.20), Color(0.66, 0.52, 0.36))
	# Babak 5: Lantai Keramik Ruang Cuci (krem bersih & biru-sage lembut)
	var laundry_tile_a := Color(0.76, 0.78, 0.74)
	var laundry_tile_b := Color(0.56, 0.64, 0.62)
	LevelPropKit.add_box_mat(level_props, Vector3(16.5, 0.012, -54.2), Vector3(15.6, 0.025, 17.6), LevelPropKit.get_tile_material(laundry_tile_a), false, 0.0, false)
	for ix in range(10, 24, 2):
		for iz in range(-62, -46, 2):
			if (((ix + iz) >> 1) & 1) == 0:
				LevelPropKit.add_box_mat(level_props, Vector3(float(ix), 0.02, float(iz)), Vector3(2.0, 0.02, 2.0), LevelPropKit.get_tile_material(laundry_tile_b), false, 0.0, false)
	# Babak 6: Karpet Panjang Aula Prasmanan + Karpet Kamar Tamu Saku 2
	LevelPropKit.add_patterned_rug(level_props, Vector3(8.0, 0.0, -70.2), Vector2(28.0, 8.8), Color(0.54, 0.26, 0.24), Color(0.70, 0.56, 0.38))
	LevelPropKit.add_patterned_rug(level_props, Vector3(29.5, 0.0, -70.2), Vector2(7.6, 8.6), Color(0.34, 0.44, 0.46), Color(0.62, 0.54, 0.44))
	# Babak 7: Karpet Arena Bos Roomba Raja
	LevelPropKit.add_patterned_rug(level_props, Vector3(0.0, 0.0, -87.7), Vector2(15.0, 15.0), Color(0.66, 0.44, 0.26), Color(0.58, 0.48, 0.36))

	# --- 2. TEMBOK RUANGAN BERTEKSTUR PLESTER HALUS (7 BABAK, 10 RUANGAN RAPAT TANPA CELAH!) ---
	# Babak 1: Ruang Tamu
	_add_wall(Vector3(0.0, 1.6, 7.2), Vector3(15.1, 3.2, 0.7), wall_cream)
	LevelPropKit.add_box_mat(level_props, Vector3(0.0, DOOR_HEAD_Y * 0.5, 6.72), Vector3(4.2, DOOR_HEAD_Y, 0.25), LevelPropKit.get_wood_plank_material(Color(0.46, 0.29, 0.16)), false)
	_add_wall(Vector3(-7.2, 1.6, -2.8), Vector3(0.7, 3.2, 20.7), wall_cream)
	_add_wall(Vector3(7.2, 1.6, 1.05), Vector3(0.7, 3.2, 13.0), wall_cream)
	_add_wall(Vector3(2.9, 1.6, -12.8), Vector3(20.9, 3.2, 0.7), wall_cream)
	_add_wall(Vector3(13.85, 1.6, -5.4), Vector3(14.0, 3.2, 0.7), wall_cream)

	# Babak 2: Lorong Utara & Kamar Tidur Saku 1
	_add_wall(Vector3(13.0, 1.6, -18.9), Vector3(0.7, 3.2, 12.9), wall_mint)
	_add_wall(Vector3(20.5, 1.6, -10.5), Vector3(0.7, 3.2, 10.8), wall_mint)
	_add_wall(Vector3(20.5, 1.6, -30.45), Vector3(0.7, 3.2, 14.2), wall_mint)
	_add_wall(Vector3(16.75, 1.6, -37.2), Vector3(8.2, 3.2, 0.7), wall_mint)
	_add_wall(Vector3(26.5, 1.6, -14.2), Vector3(12.9, 3.2, 0.7), wall_peach)
	_add_wall(Vector3(26.5, 1.6, -25.2), Vector3(12.9, 3.2, 0.7), wall_peach)
	_add_wall(Vector3(32.6, 1.6, -19.7), Vector3(0.7, 3.2, 11.7), wall_peach)

	# Babak 3: Dapur (x = -9.5..13.0, z = -25.0..-37.2)
	_add_wall(Vector3(1.75, 1.6, -25.0), Vector3(23.2, 3.2, 0.7), wall_mint)
	_add_wall(Vector3(-9.5, 1.6, -31.1), Vector3(0.7, 3.2, 12.9), wall_mint)
	_add_wall(Vector3(5.4, 1.6, -37.2), Vector3(16.5, 3.2, 0.7), wall_mint)

	# Babak 4: Perpustakaan & Ruang Kerja (x = -9.5..8.5, z = -37.2..-53.2)
	_add_wall(Vector3(-9.5, 1.6, -45.2), Vector3(0.7, 3.2, 16.7), wall_peach)
	_add_wall(Vector3(-0.5, 1.6, -53.2), Vector3(18.7, 3.2, 0.7), wall_peach)
	_add_wall(Vector3(8.5, 1.6, -41.5), Vector3(0.7, 3.2, 8.6), wall_peach)
	_add_wall(Vector3(8.5, 1.6, -52.5), Vector3(0.7, 3.2, 1.4), wall_peach)

	# Babak 5: Ruang Cuci & Lorong Servis (x = 8.5..24.5, z = -45.2..-63.2)
	_add_wall(Vector3(16.5, 1.6, -45.2), Vector3(16.7, 3.2, 0.7), wall_mint)
	_add_wall(Vector3(8.5, 1.6, -58.2), Vector3(0.7, 3.2, 10.7), wall_mint)
	_add_wall(Vector3(24.5, 1.6, -54.2), Vector3(0.7, 3.2, 18.7), wall_mint)
	# Dinding pembatas selatan Aula & utara Ruang Cuci pada z = -63.2 (pintu x = 13.5..19.5)
	_add_wall(Vector3(2.325, 1.6, -63.2), Vector3(22.35, 3.2, 0.7), wall_cream)
	_add_wall(Vector3(22.175, 1.6, -63.2), Vector3(5.35, 3.2, 0.7), wall_cream)

	# Babak 6: Aula Prasmanan (x = -8.5..24.5, z = -63.2..-77.2) & Kamar Tamu Saku 2 (x = 24.5..34.5, z = -64.2..-76.2)
	_add_wall(Vector3(-8.5, 1.6, -70.2), Vector3(0.7, 3.2, 14.7), wall_cream)
	_add_wall(Vector3(24.5, 1.6, -65.1), Vector3(0.7, 3.2, 3.8), wall_cream)
	_add_wall(Vector3(24.5, 1.6, -75.3), Vector3(0.7, 3.2, 3.8), wall_cream)
	_add_wall(Vector3(29.5, 1.6, -64.2), Vector3(10.7, 3.2, 0.7), wall_peach)
	_add_wall(Vector3(29.5, 1.6, -76.2), Vector3(10.7, 3.2, 0.7), wall_peach)
	_add_wall(Vector3(34.5, 1.6, -70.2), Vector3(0.7, 3.2, 12.7), wall_peach)

	# Babak 7: Arena Bos Roomba Raja (x = -11.0..11.0, z = -77.2..-98.2, pintu x = -3.2..3.2)
	_add_wall(Vector3(-7.275, 1.6, -77.2), Vector3(8.15, 3.2, 0.7), wall_cream)
	_add_wall(Vector3(14.025, 1.6, -77.2), Vector3(21.65, 3.2, 0.7), wall_cream)
	_add_wall(Vector3(-11.0, 1.6, -87.7), Vector3(0.7, 3.2, 21.7), wall_cream)
	_add_wall(Vector3(11.0, 1.6, -87.7), Vector3(0.7, 3.2, 21.7), wall_cream)
	_add_wall(Vector3(0.0, 1.6, -98.2), Vector3(22.7, 3.2, 0.7), wall_peach)

	# Detail dinding interior: bingkai lukisan & jendela indoor bergorden
	LevelPropKit.add_wall_painting(level_props, Vector3(-6.8, 2.0, -3.0), 90.0, Color(0.36, 0.62, 0.78))
	LevelPropKit.add_wall_painting(level_props, Vector3(-2.2, 2.0, -12.4), 0.0, Color(0.86, 0.56, 0.36))
	LevelPropKit.add_wall_painting(level_props, Vector3(16.8, 2.0, -36.8), 0.0, Color(0.42, 0.68, 0.54))
	LevelPropKit.add_wall_painting(level_props, Vector3(-0.5, 2.1, -52.8), 0.0, Color(0.72, 0.42, 0.28))
	LevelPropKit.add_wall_painting(level_props, Vector3(8.0, 2.1, -76.8), 0.0, Color(0.56, 0.38, 0.62))
	LevelPropKit.add_wall_painting(level_props, Vector3(0.0, 2.1, -97.8), 0.0, Color(0.84, 0.52, 0.38))
	LevelPropKit.add_indoor_window(level_props, Vector3(-9.1, 1.9, -31.0), 90.0, Color(0.92, 0.88, 0.78))
	LevelPropKit.add_indoor_window(level_props, Vector3(-8.1, 1.9, -70.2), 90.0, Color(0.88, 0.82, 0.72))
	LevelPropKit.add_indoor_window(level_props, Vector3(-10.6, 1.9, -89.0), 90.0, Color(0.82, 0.76, 0.66))
	LevelPropKit.add_indoor_window(level_props, Vector3(10.6, 1.9, -89.0), -90.0, Color(0.82, 0.76, 0.66))

	# --- 3. PERABOTAN RAKSASA DETAIL & RANTAI PANJAT STRAY (E) ---
	var furniture_from := level_props.get_child_count()
	# Babak 1 — Ruang Tamu: Meja Kopi (y=1.0, climbable E) & Ottoman (y=0.52) mudah dipanjat!
	var sofa := LevelPropKit.add_sofa(level_props, Vector3(-5.55, 0.0, -3.0), Vector3(6.2, 2.5, 2.6), Color(0.84, 0.42, 0.34), 90.0)
	var tv_living := LevelPropKit.add_tv_stand(level_props, Vector3(6.05, 0.0, -2.5), -90.0)
	var coffee_living := LevelPropKit.add_coffee_table(level_props, Vector3(-1.2, 0.0, -3.0), Vector3(2.8, 1.0, 1.8))
	coffee_living.add_to_group("climbable")
	var ott_living := LevelPropKit.add_ottoman(level_props, Vector3(-3.3, 0.0, 2.7), Color(0.82, 0.62, 0.36))
	ott_living.add_to_group("climbable")
	var shelf_living := LevelPropKit.add_bookshelf(level_props, Vector3(2.8, 0.0, -11.75), 0.0)
	LevelPropKit.add_indoor_plant(level_props, Vector3(-6.1, 0.0, 0.8))
	LevelPropKit.add_floor_lamp(level_props, Vector3(-6.2, 0.0, 5.6))
	LevelPropKit.add_indoor_plant(level_props, Vector3(6.1, 0.0, 1.0))
	LevelPropKit.add_indoor_plant(level_props, Vector3(6.1, 0.0, 5.6))
	LevelPropKit.add_floor_lamp(level_props, Vector3(19.4, 0.0, -6.4))

	# Babak 2 — Kamar Tidur Saku 1: Tangga Panjat 1-2-3 (Ottoman 0.52 -> Nakas 1.40 -> Kasur 2.00)!
	var bed_trap := LevelPropKit.add_bed(level_props, Vector3(29.55, 0.0, -19.7), -90.0)
	bed_trap.add_to_group("climbable")
	var stand_trap := LevelPropKit.add_nightstand_with_lamp(level_props, Vector3(25.9, 0.0, -18.0), 0.0)
	stand_trap.add_to_group("climbable")
	var ott_bed1 := LevelPropKit.add_ottoman(level_props, Vector3(24.2, 0.0, -18.0), Color(0.78, 0.58, 0.38))
	ott_bed1.add_to_group("climbable")
	var shelf_trap := LevelPropKit.add_bookshelf(level_props, Vector3(24.0, 0.0, -24.15), 0.0)
	LevelPropKit.add_indoor_plant(level_props, Vector3(31.4, 0.0, -15.3))

	# Babak 3 — Dapur: Konter + Toaster + Pintu Kulkas + Tangga Meja Makan (Ottoman 0.52 -> Bangku 1.35 -> Meja 2.40)!
	var counter := LevelPropKit.add_kitchen_counter_with_sink(level_props, Vector3(1.6, 0.0, -25.9), 14.2, counter_blue)
	LevelPropKit.add_box_mat(level_props, Vector3(7.2, 0.08, -27.1), Vector3(1.4, 0.16, 1.3), LevelPropKit.get_wood_plank_material(), false, 0.0, false)
	LevelPropKit.add_box_mat(level_props, Vector3(-3.8, 0.08, -27.1), Vector3(1.4, 0.16, 1.3), LevelPropKit.get_wood_plank_material(), false, 0.0, false)
	var dining := LevelPropKit.add_dining_set(level_props, Vector3(4.4, 0.0, -33.2))
	dining.add_to_group("climbable")
	_add_climb_step_bench(Vector3(7.5, 0.0, -33.2), 1.35, Color(0.56, 0.38, 0.22))
	var ott_kitchen_e := LevelPropKit.add_ottoman(level_props, Vector3(9.1, 0.0, -33.2), Color(0.74, 0.56, 0.36))
	ott_kitchen_e.add_to_group("climbable")
	LevelPropKit.add_indoor_plant(level_props, Vector3(-8.4, 0.0, -26.2))

	# Babak 4 — Perpustakaan & Ruang Kerja (BARU!)
	var shelf_study_w1 := LevelPropKit.add_bookshelf(level_props, Vector3(-8.45, 0.0, -42.5), 90.0)
	var shelf_study_w2 := LevelPropKit.add_bookshelf(level_props, Vector3(-8.45, 0.0, -48.2), 90.0)
	var shelf_study_n1 := LevelPropKit.add_bookshelf(level_props, Vector3(-4.6, 0.0, -52.15), 0.0)
	var shelf_study_n2 := LevelPropKit.add_bookshelf(level_props, Vector3(3.4, 0.0, -52.15), 0.0)
	var desk_study := LevelPropKit.add_coffee_table(level_props, Vector3(-1.5, 0.0, -45.2), Vector3(3.2, 1.0, 2.0))
	desk_study.add_to_group("climbable")
	var ott_study := LevelPropKit.add_ottoman(level_props, Vector3(-1.5, 0.0, -42.2), Color(0.74, 0.44, 0.34))
	ott_study.add_to_group("climbable")
	LevelPropKit.add_floor_lamp(level_props, Vector3(7.4, 0.0, -43.0))
	LevelPropKit.add_indoor_plant(level_props, Vector3(-8.2, 0.0, -51.8))

	# Babak 5 — Ruang Cuci & Lorong Servis (BARU!)
	var laundry_counter := LevelPropKit.add_kitchen_counter_with_sink(level_props, Vector3(23.6, 0.0, -55.0), 8.2, Color(0.46, 0.56, 0.54))
	laundry_counter.rotation_degrees.y = 90.0
	var table_laundry := LevelPropKit.add_coffee_table(level_props, Vector3(20.8, 0.0, -56.5), Vector3(2.8, 1.0, 1.8))
	table_laundry.add_to_group("climbable")
	var ott_laundry := LevelPropKit.add_ottoman(level_props, Vector3(18.6, 0.0, -56.5), Color(0.58, 0.68, 0.66))
	ott_laundry.add_to_group("climbable")
	LevelPropKit.add_indoor_plant(level_props, Vector3(9.6, 0.0, -46.4))
	LevelPropKit.add_floor_lamp(level_props, Vector3(23.2, 0.0, -61.8))

	# Babak 6 — Aula Prasmanan & Kamar Tamu Saku 2 (BARU!)
	var buffet_table := LevelPropKit.add_dining_set(level_props, Vector3(8.0, 0.0, -73.0))
	buffet_table.add_to_group("climbable")
	_add_climb_step_bench(Vector3(11.1, 0.0, -73.0), 1.35, Color(0.52, 0.34, 0.20))
	var ott_ballroom := LevelPropKit.add_ottoman(level_props, Vector3(12.7, 0.0, -73.0), Color(0.76, 0.48, 0.36))
	ott_ballroom.add_to_group("climbable")
	# Tatakan toaster prasmanan di depan dinding utara Aula
	LevelPropKit.add_box_mat(level_props, Vector3(8.0, 0.08, -76.0), Vector3(1.4, 0.16, 1.3), LevelPropKit.get_wood_plank_material(), false, 0.0, false)
	var shelf_ball_w := LevelPropKit.add_bookshelf(level_props, Vector3(-4.8, 0.0, -64.2), 180.0)
	LevelPropKit.add_floor_lamp(level_props, Vector3(-7.4, 0.0, -64.4))
	LevelPropKit.add_indoor_plant(level_props, Vector3(23.2, 0.0, -64.6))
	LevelPropKit.add_indoor_plant(level_props, Vector3(23.2, 0.0, -75.6))

	# Kamar Tamu Saku 2 (x = 24.5..34.5, z = -64.2..-76.2): Tangga panjat Ottoman -> Nakas -> Kasur!
	var bed_guest := LevelPropKit.add_bed(level_props, Vector3(31.2, 0.0, -70.2), -90.0)
	bed_guest.add_to_group("climbable")
	var stand_guest := LevelPropKit.add_nightstand_with_lamp(level_props, Vector3(27.8, 0.0, -67.5), 0.0)
	stand_guest.add_to_group("climbable")
	var ott_guest := LevelPropKit.add_ottoman(level_props, Vector3(26.1, 0.0, -67.5), Color(0.66, 0.56, 0.46))
	ott_guest.add_to_group("climbable")
	var shelf_guest := LevelPropKit.add_bookshelf(level_props, Vector3(28.0, 0.0, -75.1), 0.0)
	LevelPropKit.add_indoor_plant(level_props, Vector3(33.2, 0.0, -65.4))

	# Babak 7 — Ruang Keluarga Utama (Arena Bos Roomba Raja: x = -11..11, z = -77.2..-98.2)
	var bed_final := LevelPropKit.add_bed(level_props, Vector3(-7.9, 0.0, -88.5), 90.0)
	bed_final.add_to_group("climbable")
	var stand_a := LevelPropKit.add_nightstand_with_lamp(level_props, Vector3(-9.8, 0.0, -84.6), 90.0)
	stand_a.add_to_group("climbable")
	var stand_b := LevelPropKit.add_nightstand_with_lamp(level_props, Vector3(-9.8, 0.0, -92.4), 90.0)
	stand_b.add_to_group("climbable")
	var tv_final := LevelPropKit.add_tv_stand(level_props, Vector3(9.8, 0.0, -88.5), -90.0)
	var coffee_final := LevelPropKit.add_coffee_table(level_props, Vector3(6.0, 0.0, -80.8), Vector3(2.8, 1.0, 2.0))
	coffee_final.add_to_group("climbable")
	var shelf_final_a := LevelPropKit.add_bookshelf(level_props, Vector3(-5.0, 0.0, -97.1), 0.0)
	var shelf_final_b := LevelPropKit.add_bookshelf(level_props, Vector3(5.0, 0.0, -97.1), 0.0)
	LevelPropKit.add_floor_lamp(level_props, Vector3(-9.8, 0.0, -96.8))
	LevelPropKit.add_indoor_plant(level_props, Vector3(9.7, 0.0, -96.8))
	# 2 Pijakan rendah aman (ottoman, climbable E) untuk menggocek Bos Roomba Raja!
	var ott_final_l := LevelPropKit.add_ottoman(level_props, Vector3(-3.9, 0.0, -86.5), Color(0.84, 0.64, 0.34))
	ott_final_l.add_to_group("climbable")
	var ott_final_r := LevelPropKit.add_ottoman(level_props, Vector3(4.2, 0.0, -90.4), Color(0.76, 0.48, 0.38))
	ott_final_r.add_to_group("climbable")

	_furniture = level_props.get_children().slice(furniture_from)
	# Tahap 3: ganti visual perabot besar dengan model CC0 (collider lama tetap).
	_swap_visual(sofa, "sofa_03", 2.5)
	for tv in [tv_living, tv_final]:
		_swap_visual(tv, "Television_01", 3.2, Vector3(0.0, TV_STAND_TOP, 0.0), _is_tv_screen_part)
	var shelf_i := 0
	for shelf in [shelf_living, shelf_trap, shelf_study_w1, shelf_study_w2, shelf_study_n1, shelf_study_n2, shelf_ball_w, shelf_guest, shelf_final_a, shelf_final_b]:
		_swap_visual(shelf, "wooden_bookshelf_worn", 3.0, Vector3(0.0, 0.0, -0.17), _is_shelf_frame)
		_dress_books(shelf, 11 + shelf_i * 7)
		shelf_i += 1
	for stand in [stand_a, stand_b, stand_trap, stand_guest]:
		_swap_visual(stand, "ClassicNightstand_01", 2.5, Vector3(0.0, -0.35, 0.0), _is_nightstand_cabinet)
	for table in [coffee_living, desk_study, table_laundry, coffee_final]:
		var ct := _swap_visual(table, "CoffeeTable_01", 1.82, Vector3(0.0, 0.045, 0.0), _is_coffee_table_body, 0.0, true)
		if ct != null:
			_warm_wood_finish(ct)
	_swap_dining_set(dining)
	_swap_dining_set(buffet_table)
	_swap_bed(bed_trap, Color(0.42, 0.56, 0.66))
	_swap_bed(bed_guest, Color(0.62, 0.44, 0.48))
	_swap_bed(bed_final, Color(0.56, 0.62, 0.5))
	_upgrade_counter(counter, 14.2, counter_blue)
	_upgrade_counter(laundry_counter, 8.2, Color(0.46, 0.56, 0.54))
	_add_counter_decor(counter)

	_build_ceiling_and_highwalls()
	_build_windows()
	_build_crown_and_baseboard()
	_build_contact_shadows()
	_place_ceiling_lights()
	_build_sun_beams()
	_place_reflection_probes()
	_tune_practical_lights([stand_a, stand_b, stand_trap, stand_guest])


## Tahap 1: header di atas tiap pintu (6.3–8 m) + kusen kayu, plafon per ruangan (y 8 m), dan atap
## shadow-only menutup seluruh denah. Semua tanpa collision; Dinding_Visual dibuat di add_trimmed_wall.
func _build_ceiling_and_highwalls() -> void:
	var wood := LevelPropKit.get_wood_plank_material(Color(0.42, 0.27, 0.16))
	var header_mat := LevelPropKit.get_interior_wall_material(Color(0.87, 0.81, 0.71))

	var head_h := WALL_VISUAL_TOP - DOOR_HEAD_Y
	var face := WALL_THICK * 0.5 + 0.04 # pusat kusen 0.08 m di depan muka dinding
	for d in DOORWAYS:
		var along_z: bool = d[0] == "z"
		var c: float = d[1]
		var a: float = d[2]
		var b: float = d[3]
		var mid := (a + b) * 0.5
		var gap := b - a
		# Header plester setebal dinding, pas selebar celah (tanpa tumpang-tindih → tanpa z-fighting)
		var hpos := Vector3(c, DOOR_HEAD_Y + head_h * 0.5, mid) if along_z else Vector3(mid, DOOR_HEAD_Y + head_h * 0.5, c)
		var hsize := Vector3(WALL_THICK, head_h, gap) if along_z else Vector3(gap, head_h, WALL_THICK)
		LevelPropKit.add_box_mat(level_props, hpos, hsize, header_mat, false, 0.0, true).name = "Header_Pintu"
		# Kusen kayu di kedua muka dinding: dua tiang di luar celah + ambang atas
		for side in [-1.0, 1.0]:
			var off: float = side * face
			for edge in [[a, -1.0], [b, 1.0]]:
				# Mundur 12 cm dari tepi celah: bila tepi dibentuk dinding melintang, tiang terbenam cukup
				# dalam di dinding itu (2 cm masih z-fighting dari jauh)
				var p: float = edge[0] + edge[1] * 0.27
				var ppos := Vector3(c + off, DOOR_HEAD_Y * 0.5, p) if along_z else Vector3(p, DOOR_HEAD_Y * 0.5, c + off)
				var psize := Vector3(0.08, DOOR_HEAD_Y, 0.3) if along_z else Vector3(0.3, DOOR_HEAD_Y, 0.08)
				LevelPropKit.add_box_mat(level_props, ppos, psize, wood, false, 0.0, false)
			var lpos := Vector3(c + off, DOOR_HEAD_Y + 0.15, mid) if along_z else Vector3(mid, DOOR_HEAD_Y + 0.15, c + off)
			var lsize := Vector3(0.08, 0.3, gap + 0.84) if along_z else Vector3(gap + 0.84, 0.3, 0.08)
			LevelPropKit.add_box_mat(level_props, lpos, lsize, wood, false, 0.0, false)

	# Kusen pintu teras (muka dalam dinding depan z = 6.85; daun pintu 4.2 x 6.3 m)
	for sx in [-1.0, 1.0]:
		LevelPropKit.add_box_mat(level_props, Vector3(sx * 2.25, DOOR_HEAD_Y * 0.5, 6.55), Vector3(0.3, DOOR_HEAD_Y, 0.12), wood, false, 0.0, false)
	LevelPropKit.add_box_mat(level_props, Vector3(0.0, DOOR_HEAD_Y + 0.15, 6.55), Vector3(4.8, 0.3, 0.12), wood, false, 0.0, false)
	LevelPropKit.add_sphere(level_props, Vector3(1.7, 3.0, 6.52), 0.11, 0.22, Color(0.78, 0.62, 0.3), 0.35, 0.0, false)

	# Plafon per ruangan: footprint sampai sumbu luar dinding (+0.35 m), bawah tepat di y 8 m
	var ceil_mat := LevelPropKit.get_interior_wall_material(Color(0.93, 0.9, 0.84))
	var ceil_y := WALL_VISUAL_TOP + CEILING_THICK * 0.5
	for r in ROOMS:
		var rc: Vector2 = r[0]
		var rs: Vector2 = r[1]
		LevelPropKit.add_box_mat(level_props, Vector3(rc.x, ceil_y, rc.y), Vector3(rs.x, CEILING_THICK, rs.y), ceil_mat, false, 0.0, true).name = "Plafon"

	# Atap shadow-only menutup seluruh denah: satu panel per ruangan, dilebihkan ROOF_MARGIN di tiap sisi
	# sehingga panel bertetangga saling tumpang (sambungan tidak bocor). Tahap 2: tidak lagi satu kotak
	# 68x90 m, karena kotak itu juga menaungi area luar jendela dan memblokir sinar matahari yang masuk.
	var roof_y := WALL_VISUAL_TOP + CEILING_THICK + 0.05 + ROOF_THICK * 0.5
	for r in ROOMS:
		var rc2: Vector2 = r[0]
		var rs2: Vector2 = r[1]
		var roof := MeshInstance3D.new()
		roof.name = "Atap_ShadowOnly"
		var roof_mesh := BoxMesh.new()
		roof_mesh.size = Vector3(rs2.x + ROOF_MARGIN * 2.0, ROOF_THICK, rs2.y + ROOF_MARGIN * 2.0)
		roof.mesh = roof_mesh
		roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		roof.position = Vector3(rc2.x, roof_y, rc2.y)
		level_props.add_child(roof)


## Dinding Zone 3: collider 3.2 m (tetap) + Dinding_Visual sampai 8 m dengan bukaan jendela dari WINDOWS,
## material plester PBR (fallback prosedural). Dicatat untuk wainscoting/skirting/crown.
func _add_wall(pos: Vector3, size: Vector3, tint: Color) -> void:
	var along_x := size.x >= size.z
	var line := pos.z if along_x else pos.x
	var center := pos.x if along_x else pos.z
	var half := (size.x if along_x else size.z) * 0.5
	var openings: Array = []
	for w in WINDOWS:
		if (w[0] == "x") == along_x and absf(float(w[1]) - line) < 0.01 and absf(float(w[2]) - center) < half:
			openings.append(Vector4(float(w[2]) - center, float(w[3]), WINDOW_Y0, WINDOW_Y1))
	LevelPropKit.add_trimmed_wall(level_props, pos, size, tint, 0.0, true, WALL_VISUAL_TOP, openings, LevelPropKit.get_interior_wall_material(tint))
	_walls.append([pos, size, tint])


## Titik dunia pada dinding: sepanjang sumbu dinding (a), tinggi (y), garis dinding + offset normal (n)
static func _wall_point(along_x: bool, a: float, y: float, n: float) -> Vector3:
	return Vector3(a, y, n) if along_x else Vector3(n, y, a)


static func _wall_size(along_x: bool, length: float, h: float, thick: float) -> Vector3:
	return Vector3(length, h, thick) if along_x else Vector3(thick, h, length)


## Kusen + kisi jendela (kisi di bidang tengah dinding, melempar bayangan → pola sinar di lantai)
## dan kotak backdrop di luar bukaan (panorama HDRI menurut arah pandang; fallback gradien sore).
func _build_windows() -> void:
	var frame := LevelPropKit.get_wood_plank_material(Color(0.9, 0.86, 0.78))
	var backdrop := ShaderMaterial.new()
	backdrop.shader = BACKDROP_SHADER
	if ResourceLoader.exists(BACKDROP_HDR):
		backdrop.set_shader_parameter("panorama", load(BACKDROP_HDR))
		backdrop.set_shader_parameter("use_panorama", true)
		backdrop.set_shader_parameter("exposure", 0.9)
		backdrop.set_shader_parameter("yaw_offset", -0.025)
	else:
		backdrop.set_shader_parameter("exposure", 0.85)
	var y0 := WINDOW_Y0
	var y1 := WINDOW_Y1
	var h := y1 - y0
	for w in WINDOWS:
		var ax: bool = w[0] == "x"
		var line: float = w[1]
		var c: float = w[2]
		var width: float = w[3]
		var out: float = w[4]
		var inner := line - out * (WALL_THICK * 0.5 + 0.04)
		# Kusen dalam: 2 tiang, ambang atas, ambang bawah (sill) menonjol
		for s in [-1.0, 1.0]:
			LevelPropKit.add_box_mat(level_props, _wall_point(ax, c + s * (width * 0.5 + 0.12), (y0 + y1) * 0.5, inner), _wall_size(ax, 0.3, h + 0.5, 0.08), frame, false, 0.0, false)
		LevelPropKit.add_box_mat(level_props, _wall_point(ax, c, y1 + 0.13, inner), _wall_size(ax, width + 0.54, 0.26, 0.08), frame, false, 0.0, false)
		LevelPropKit.add_box_mat(level_props, _wall_point(ax, c, y0 - 0.06, line - out * (WALL_THICK * 0.5 + 0.1)), _wall_size(ax, width + 0.7, 0.12, 0.34), frame, false, 0.0, false)
		# Kisi: 2 tegak + 1 datar (transom)
		for t in [-1.0 / 6.0, 1.0 / 6.0]:
			LevelPropKit.add_box_mat(level_props, _wall_point(ax, c + width * t * 2.0, (y0 + y1) * 0.5, line), _wall_size(ax, 0.12, h, 0.12), frame, false, 0.0, true)
		LevelPropKit.add_box_mat(level_props, _wall_point(ax, c, y0 + h * 0.66, line), _wall_size(ax, width, 0.12, 0.12), frame, false, 0.0, true)
		# Kotak backdrop (sisi dalam terlihat, tanpa bayangan agar sinar matahari lewat)
		var depth := 2.35
		var box := MeshInstance3D.new()
		box.name = "Backdrop_Jendela"
		var bm := BoxMesh.new()
		bm.size = _wall_size(ax, width + 2.0, h + 2.0, depth)
		bm.flip_faces = true
		box.mesh = bm
		box.material_override = backdrop
		box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		box.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		box.position = _wall_point(ax, c, (y0 + y1) * 0.5, line + out * depth * 0.5)
		level_props.add_child(box)


## Detail setinggi mata kucing (0–3.2 m): wainscoting cat di bawah chair rail, skirting ±0.35 m,
## outlet listrik di y 0.9 m, plus crown molding di y 8 m. Digabung jadi satu mesh per material.
func _build_crown_and_baseboard() -> void:
	var batches := {}
	var skirting := LevelPropKit.get_wood_plank_material(Color(0.42, 0.27, 0.16))
	var crown := LevelPropKit.get_mat(Color(0.95, 0.93, 0.88), 0.6, 0.0)
	var plate := LevelPropKit.get_mat(Color(0.94, 0.93, 0.9), 0.35, 0.0)
	var slot := LevelPropKit.get_mat(Color(0.12, 0.11, 0.1), 0.6, 0.0)
	var half_t := WALL_THICK * 0.5
	for wd in _walls:
		var pos: Vector3 = wd[0]
		var size: Vector3 = wd[1]
		var tint: Color = wd[2]
		var ax := size.x >= size.z
		var length := size.x if ax else size.z
		var line := pos.z if ax else pos.x
		var c := pos.x if ax else pos.z
		var paint := LevelPropKit.get_mat(tint.darkened(0.1), 0.5, 0.0)
		for side in [-1.0, 1.0]:
			var f: float = line + side * half_t
			# Panel dasar + rel atas/bawah + tiang panel tiap ±2.6 m (bingkai menonjol 5.5 cm)
			_batch_box(batches, paint, _wall_point(ax, c, 1.6, f + side * 0.015), _wall_size(ax, length, 3.2, 0.03))
			_batch_box(batches, paint, _wall_point(ax, c, 3.08, f + side * 0.035), _wall_size(ax, length, 0.24, 0.04))
			_batch_box(batches, paint, _wall_point(ax, c, 0.55, f + side * 0.035), _wall_size(ax, length, 0.2, 0.04))
			var n := maxi(1, roundi(length / 2.6))
			for i in range(n + 1):
				var a := clampf(c - length * 0.5 + length * float(i) / float(n), c - length * 0.5 + 0.09, c + length * 0.5 - 0.09)
				_batch_box(batches, paint, _wall_point(ax, a, 1.8, f + side * 0.035), _wall_size(ax, 0.18, 2.6, 0.04))
			# Skirting (muka depan 7.5 cm dari dinding, di belakang kusen pintu 8 cm → tanpa z-fighting)
			_batch_box(batches, skirting, _wall_point(ax, c, 0.175, f + side * 0.0525), _wall_size(ax, length, 0.35, 0.045))
			# Crown molding dua tingkat, puncak 1 cm di bawah plafon
			_batch_box(batches, crown, _wall_point(ax, c, 7.85, f + side * 0.07), _wall_size(ax, length, 0.28, 0.14))
			_batch_box(batches, crown, _wall_point(ax, c, 7.64, f + side * 0.035), _wall_size(ax, length, 0.14, 0.07))
			# Outlet listrik 0.24 x 0.36 m di y 0.9 m (dua per muka dinding panjang)
			if length > 6.0:
				for t in [-0.25, 0.25]:
					var oa: float = c + length * t
					_batch_box(batches, plate, _wall_point(ax, oa, 0.9, f + side * 0.067), _wall_size(ax, 0.24, 0.36, 0.024))
					for sy in [0.97, 0.83]:
						_batch_box(batches, slot, _wall_point(ax, oa, sy, f + side * 0.08), _wall_size(ax, 0.1, 0.05, 0.004))
	# Crown molding di atas header pintu (agar tidak terputus)
	for d in DOORWAYS:
		var dax: bool = d[0] == "x"
		var mid: float = (float(d[2]) + float(d[3])) * 0.5
		var gap: float = float(d[3]) - float(d[2])
		for side in [-1.0, 1.0]:
			var f2: float = float(d[1]) + side * half_t
			_batch_box(batches, crown, _wall_point(dax, mid, 7.85, f2 + side * 0.07), _wall_size(dax, gap, 0.28, 0.14))
			_batch_box(batches, crown, _wall_point(dax, mid, 7.64, f2 + side * 0.035), _wall_size(dax, gap, 0.14, 0.07))
	for mat in batches.keys():
		var mi := MeshInstance3D.new()
		mi.name = "Detail_Arsitektur"
		mi.mesh = (batches[mat] as SurfaceTool).commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level_props.add_child(mi)


static func _batch_box(batches: Dictionary, mat: Material, center: Vector3, size: Vector3) -> void:
	if not batches.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[mat] = st
	var bm := BoxMesh.new()
	bm.size = size
	(batches[mat] as SurfaceTool).append_from(bm, 0, Transform3D(Basis(), center))


## Tahap 3: pola "ganti visual". Collider perabot lama tidak disentuh; mesh visual lamanya disembunyikan
## (bukan dihapus) dan model CC0 dipasang sebagai node terpisah dengan transform yang sama.
## offset dalam ruang lokal perabot (sebelum rotasi); hide_filter(Node3D) -> bool memilih anak yang
## disembunyikan (kosong = semua anak visual). Bila file model tidak ada: tidak berubah (fallback prosedural).
## k2_exception: skala dipasang apa adanya (di luar batas 2.5–3.5x), hanya untuk perabot yang disetujui user.
func _swap_visual(body: Node3D, id: String, factor: float, offset: Vector3 = Vector3.ZERO, hide_filter: Callable = Callable(), extra_yaw: float = 0.0, k2_exception: bool = false) -> Node3D:
	var path := INTERIOR_MODEL_DIR + "%s/%s_1k.gltf" % [id, id]
	if not ResourceLoader.exists(path):
		return null
	var model := LevelPropKit.load_or_fallback(path, Callable())
	model.name = "Visual_" + id
	if k2_exception:
		model.scale = Vector3.ONE * factor # node visual murni (tanpa CollisionShape3D)
	else:
		LevelPropKit.apply_visual_scale(model, factor)
	model.position = body.position + body.basis * offset
	model.rotation_degrees.y = body.rotation_degrees.y + extra_yaw
	level_props.add_child(model)
	for c in body.get_children():
		if c is CollisionShape3D or not (c is Node3D):
			continue
		if not hide_filter.is_valid() or hide_filter.call(c):
			(c as Node3D).visible = false
	return model


## Bagian layar TV lama (dudukan, leher, layar, LED) di atas meja; vas & speaker di ujung tetap
static func _is_tv_screen_part(n: Node3D) -> bool:
	return n.position.y > TV_STAND_TOP - 0.01 and absf(n.position.x) < 2.0


## Rangka rak lama (sisi, belakang, papan); deretan buku lama (z lokal 0.12) diurus _dress_books
static func _is_shelf_frame(n: Node3D) -> bool:
	return absf(n.position.z - 0.12) > 0.01


const BOOK_ROW_Y: Array = [0.21, 1.19, 2.17, 3.15] # dasar tiap tingkat (papan rak add_bookshelf + 0.07)
const BOOK_CLEAR: float = 0.82 # tinggi bebas antar papan
const BOOK_COLORS: Array = [
	Color(0.36, 0.14, 0.12), Color(0.13, 0.18, 0.3), Color(0.16, 0.27, 0.18), Color(0.58, 0.43, 0.2),
	Color(0.5, 0.33, 0.2), Color(0.25, 0.15, 0.09), Color(0.76, 0.7, 0.58), Color(0.22, 0.33, 0.35),
	Color(0.15, 0.15, 0.16), Color(0.32, 0.2, 0.26), Color(0.45, 0.48, 0.38), Color(0.42, 0.24, 0.16),
]


## Ganti balok buku pelangi dengan buku realistis: tinggi/tebal/kedalaman acak, warna kain & kulit
## redup, sampul membulat, blok halaman krem terlihat dari atas, pita emas & label di punggung,
## buku miring bersandar, tumpukan buku rebah, dan celah alami. 4 MultiMesh per rak (murah).
func _dress_books(shelf: Node3D, rng_seed: int) -> void:
	for c in shelf.get_children():
		if c is Node3D and not (c is CollisionShape3D) and absf((c as Node3D).position.z - 0.12) < 0.01:
			(c as Node3D).visible = false
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var covers: Array = []
	var pages: Array = []
	var golds: Array = []
	var labels: Array = []
	var front := 0.48
	for row in BOOK_ROW_Y.size():
		var base: float = BOOK_ROW_Y[row]
		var x := -1.74 + rng.randf() * 0.12
		var lean_next := false
		while x < 1.62:
			var roll := rng.randf()
			if roll < 0.08 and x > -1.4:
				x += rng.randf_range(0.14, 0.34) # celah
				lean_next = true
				continue
			if roll < 0.18 and x < 1.0:
				# Tumpukan buku rebah
				var n := rng.randi_range(2, 4)
				var len_max := minf(rng.randf_range(0.5, 0.72), 1.7 - x)
				var y := base
				for k in n:
					var t := rng.randf_range(0.07, 0.12)
					var ln := len_max - rng.randf_range(0.0, 0.08)
					var d := rng.randf_range(0.46, 0.6)
					var b := Basis(Vector3.UP, rng.randf_range(-0.08, 0.08))
					var o := Vector3(x + len_max * 0.5, y + t * 0.5, front - d * 0.5 - rng.randf_range(0.0, 0.05))
					_add_book(covers, pages, golds, labels, rng, b, o, Vector3(ln, t, d), true)
					y += t
				x += len_max + rng.randf_range(0.03, 0.08)
				lean_next = false
				continue
			var w := rng.randf_range(0.07, 0.19)
			var h := minf(rng.randf_range(0.48, 0.8), BOOK_CLEAR - 0.04)
			var d := rng.randf_range(0.5, 0.66)
			var zc := front - d * 0.5 - rng.randf_range(0.0, 0.04)
			if lean_next:
				# Buku miring ke kanan, sudut kanan bawah jadi tumpuan
				var a := rng.randf_range(0.18, 0.32)
				var qx := x + w * cos(a)
				var bl := Basis(Vector3.BACK, -a)
				var o := Vector3(qx - w * 0.5 * cos(a) + h * 0.5 * sin(a), base + w * 0.5 * sin(a) + h * 0.5 * cos(a), zc)
				_add_book(covers, pages, golds, labels, rng, bl, o, Vector3(w, h, d), false)
				x = qx + h * sin(a) + 0.01
				lean_next = false
				continue
			_add_book(covers, pages, golds, labels, rng, Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)),
				Vector3(x + w * 0.5, base + h * 0.5, zc), Vector3(w, h, d), false)
			x += w + rng.randf_range(0.0, 0.012)
	var cover_mat := StandardMaterial3D.new()
	cover_mat.vertex_color_use_as_albedo = true
	cover_mat.roughness = 0.7
	var nor_path := "res://assets/interior/materials/rough_linen/rough_linen_nor_gl_2k.jpg"
	if ResourceLoader.exists(nor_path):
		cover_mat.normal_enabled = true
		cover_mat.normal_texture = load(nor_path)
		cover_mat.normal_scale = 0.6
		cover_mat.uv1_triplanar = true
		cover_mat.uv1_world_triplanar = true
		cover_mat.uv1_scale = Vector3.ONE / 0.5
	var gold_mat := StandardMaterial3D.new()
	gold_mat.vertex_color_use_as_albedo = true
	gold_mat.metallic = 0.6
	gold_mat.roughness = 0.35
	var label_mat := StandardMaterial3D.new()
	label_mat.vertex_color_use_as_albedo = true
	label_mat.roughness = 0.85
	_book_multimesh(shelf, "Buku_Sampul", SoftShapes.rounded_box(Vector3.ONE, 0.06), cover_mat, covers, true)
	_book_multimesh(shelf, "Buku_Halaman", _unit_box(), SoftShapes.plain(Color(0.84, 0.8, 0.68), 0.9), pages, false)
	_book_multimesh(shelf, "Buku_PitaEmas", _unit_box(), gold_mat, golds, false)
	_book_multimesh(shelf, "Buku_Label", _unit_box(), label_mat, labels, false)


func _add_book(covers: Array, pages: Array, golds: Array, labels: Array, rng: RandomNumberGenerator,
		rot: Basis, center: Vector3, size: Vector3, lying: bool) -> void:
	var col: Color = BOOK_COLORS[rng.randi() % BOOK_COLORS.size()]
	col = col * rng.randf_range(0.85, 1.12)
	col.a = 1.0
	covers.append([Transform3D(rot * Basis.from_scale(size), center), col])
	# Blok halaman: sedikit lebih tinggi dari sampul di atas & bawah, mundur dari punggung buku
	var pg := Vector3(size.x * 0.84, size.y + 0.006, size.z - 0.03)
	if lying:
		pg = Vector3(size.x + 0.006, size.y * 0.8, size.z - 0.03)
	pages.append([Transform3D(rot * Basis.from_scale(pg), center + rot * Vector3(0, 0, -0.02)), Color.WHITE])
	var spine_z := size.z * 0.5 + 0.003
	if lying:
		return
	if rng.randf() < 0.5:
		var gc := Color(0.72, 0.58, 0.32) if rng.randf() < 0.75 else Color(0.8, 0.76, 0.66)
		for fy in [-0.36, 0.38]:
			var bs := Vector3(size.x * 1.01, 0.018, 0.008)
			golds.append([Transform3D(rot * Basis.from_scale(bs), center + rot * Vector3(0, size.y * float(fy), spine_z)), gc])
	if rng.randf() < 0.3:
		var ls := Vector3(size.x * 0.7, size.y * 0.15, 0.008)
		labels.append([Transform3D(rot * Basis.from_scale(ls), center + rot * Vector3(0, size.y * 0.16, spine_z)), Color(0.86, 0.8, 0.66)])


static func _unit_box() -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3.ONE
	return b


func _book_multimesh(shelf: Node3D, n: String, mesh: Mesh, mat: Material, items: Array, shadow: bool) -> void:
	if items.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0])
		mm.set_instance_color(i, items[i][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.material_override = mat
	if not shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shelf.add_child(mmi)


## Ganti albedo hitam lacquer CoffeeTable_01 dengan serat oak hangat; normal & ORM model (ukiran) tetap.
## Bila tekstur oak tidak ada, cukup warna kayu hangat.
func _warm_wood_finish(model: Node3D) -> void:
	var diff_path := "res://assets/interior/materials/oak_wood_planks/oak_wood_planks_diff_2k.jpg"
	var diff: Texture2D = load(diff_path) if ResourceLoader.exists(diff_path) else null
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
			var m: BaseMaterial3D = src.duplicate() if src != null else StandardMaterial3D.new()
			m.albedo_texture = diff
			m.albedo_color = Color(0.86, 0.6, 0.38) if diff != null else Color(0.55, 0.36, 0.2)
			# Model asli metallic 1.0 (peta dari ARM): di dalam ruangan albedo jadi pantulan gelap
			m.metallic = 0.0
			m.metallic_texture = null
			m.metallic_specular = 0.4
			# Mesh membawa vertex color (COLOR_0) gelap yang ikut mengalikan albedo
			m.vertex_color_use_as_albedo = false
			mi.set_surface_override_material(s, m)


## Lepas metallic 1.0 & vertex color gelap bawaan model (penyebab bodi kayu/krem tampak hitam
## di dalam ruangan); kaca tetap. Tekstur, normal, dan roughness model dipertahankan.
func _unmetal_finish(model: Node3D) -> void:
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if src == null or String(src.resource_name).contains("glass"):
				continue
			var m := src.duplicate() as BaseMaterial3D
			m.metallic = 0.0
			m.metallic_texture = null
			m.metallic_specular = 0.45
			m.vertex_color_use_as_albedo = false
			m.albedo_color = Color(1.1, 1.06, 1.0)
			mi.set_surface_override_material(s, m)


## Meja kopi lama (daun meja, rak bawah, kaki); majalah & cangkir di atas (y >= 1.0) tetap
static func _is_coffee_table_body(n: Node3D) -> bool:
	return n.position.y < 0.99


## Set makan: dining_table + 4 dining_chair_02 (skala 1.9x, pengecualian K2) di dalam collider 4.8x3.6.
## Kursi berhadapan ke meja (model Poly Haven menghadap +Z). Bila file tidak ada: set prosedural lama.
func _swap_dining_set(body: Node3D) -> void:
	var chair_path := INTERIOR_MODEL_DIR + "dining_chair_02/dining_chair_02_1k.gltf"
	if not ResourceLoader.exists(chair_path):
		return
	var table := _swap_visual(body, "dining_table", 1.9, Vector3.ZERO, Callable(), 0.0, true)
	if table == null:
		return
	# Regang Y saja agar daun meja (0.877 m model) ≈ 2.35, dekat puncak collider 2.4 (kucing tidak melayang);
	# XZ tetap 1.9x di dalam collider. Pivot model di dasar, jadi kaki tetap di lantai.
	table.scale.y = 1.9 * DINING_Y_STRETCH
	for cx in [-1.05, 1.05]:
		for side in [-1.0, 1.0]:
			var chair := LevelPropKit.load_or_fallback(chair_path, Callable())
			chair.name = "Visual_dining_chair_02"
			chair.scale = Vector3(1.9, 1.9 * DINING_Y_STRETCH, 1.9) # regang Y sama dengan meja
			chair.position = body.position + Vector3(float(cx), 0.0, float(side) * 1.3)
			chair.rotation_degrees.y = 180.0 if float(side) > 0.0 else 0.0
			level_props.add_child(chair)


## Kasur king prosedural ber-PBR (rangka oak, kain linen) yang tepat mengisi collider 4.2x2.0x5.4,
## kepala ranjang di -Z lokal. Menggantikan add_bed() lama tanpa menyisakan ruang kosong ber-collider.
func _swap_bed(body: Node3D, duvet_col: Color) -> void:
	for c in body.get_children():
		if c is Node3D and not (c is CollisionShape3D):
			(c as Node3D).visible = false
	var root := Node3D.new()
	root.name = "Visual_KasurKing"
	root.transform = body.transform
	level_props.add_child(root)
	var wood := _wood_pbr(Color(0.62, 0.42, 0.28))
	var linen := _linen_pbr(Color(0.93, 0.9, 0.84))
	var duvet := _linen_pbr(duvet_col)
	var brass := LevelPropKit.get_mat(Color(0.78, 0.6, 0.3), 0.3, 0.85)
	# Tiang kepala & kaki ranjang (silinder bubut) + kenop kuningan
	for sx in [-1.98, 1.98]:
		for end in [[-2.56, 3.5], [2.56, 1.88]]:
			LevelPropKit.add_cylinder_mat(root, Vector3(sx, end[1] * 0.5, end[0]), 0.14, 0.16, end[1], wood, false)
			LevelPropKit.add_sphere(root, Vector3(sx, end[1] + 0.1, end[0]), 0.13, 0.24, Color(0.78, 0.6, 0.3), 0.3, 0.0, false)
	# Kepala ranjang: rel atas, panel tengah berbingkai, rel bawah
	LevelPropKit.add_box_mat(root, Vector3(0, 3.28, -2.56), Vector3(3.84, 0.26, 0.2), wood, false)
	LevelPropKit.add_box_mat(root, Vector3(0, 2.3, -2.6), Vector3(3.7, 1.7, 0.1), wood, false)
	LevelPropKit.add_box_mat(root, Vector3(0, 2.3, -2.52), Vector3(3.2, 1.3, 0.06), wood, false, 0.0, false)
	LevelPropKit.add_box_mat(root, Vector3(0, 1.36, -2.56), Vector3(3.84, 0.2, 0.2), wood, false)
	# Kaki ranjang (rendah, puncak 1.95 < collider 2.0) + rel samping
	LevelPropKit.add_box_mat(root, Vector3(0, 1.86, 2.56), Vector3(3.84, 0.18, 0.18), wood, false)
	LevelPropKit.add_box_mat(root, Vector3(0, 1.3, 2.6), Vector3(3.7, 0.95, 0.1), wood, false)
	for sx in [-1.98, 1.98]:
		LevelPropKit.add_box_mat(root, Vector3(sx, 0.78, 0.0), Vector3(0.16, 0.5, 4.96), wood, false)
	# Kasur, selimut tebal yang menjuntai di sisi & kaki, lipatan seprai, 2 bantal besar
	LevelPropKit.add_box_mat(root, Vector3(0, 1.35, 0.0), Vector3(3.84, 0.7, 4.94), linen, false)
	# Duvet empuk: gembung di tengah + kerut lembut; puncak ±1.94 tetap di bawah collider 2.0
	var phase := body.position.x * 0.37
	var duvet_top := SoftShapes.rounded_box(Vector3(4.04, 0.24, 3.66), 0.12, Vector3(0, 0.04, 0), 0.016, 3.2, 0.0, 6.0, phase)
	SoftShapes.mesh_instance(root, duvet_top, duvet, Vector3(0, 1.78, 0.62))
	# Jatuhan kain di sisi & kaki dengan lipatan tegak bergelombang
	for sx in [-2.02, 2.02]:
		var drape := SoftShapes.rounded_box(Vector3(0.07, 0.66, 3.6), 0.03, Vector3.ZERO, 0.0, 5.0, 0.03, 4.2, phase + sx)
		SoftShapes.mesh_instance(root, drape, duvet, Vector3(sx, 1.38, 0.64), Vector3.ZERO, false)
	var foot := SoftShapes.rounded_box(Vector3(4.0, 0.66, 0.07), 0.03, Vector3.ZERO, 0.0, 5.0, 0.03, 4.6, phase + 3.0)
	SoftShapes.mesh_instance(root, foot, duvet, Vector3(0, 1.38, 2.46), Vector3.ZERO, false)
	# Selimut rajut terlipat melintang di kaki kasur (warna oatmeal, kontras lembut)
	var throw_mat := _linen_pbr(Color(0.86, 0.78, 0.64))
	var throw_m := SoftShapes.rounded_box(Vector3(4.08, 0.07, 0.95), 0.035, Vector3(0, 0.012, 0), 0.02, 5.0, 0.0, 6.0, phase + 1.0)
	SoftShapes.mesh_instance(root, throw_m, throw_mat, Vector3(0, 1.93, 1.72))
	# Lipatan seprai atas yang membulat
	var sheet := SoftShapes.rounded_box(Vector3(3.96, 0.15, 0.4), 0.07, Vector3(0, 0.02, 0), 0.008, 6.0)
	SoftShapes.mesh_instance(root, sheet, linen, Vector3(0, 1.8, -1.13))
	# Dua bantal besar menggembung + guling
	for px in [-0.95, 0.95]:
		var pm := SoftShapes.rounded_box(Vector3(1.62, 0.34, 0.9), 0.15, Vector3(0, 0.07, 0.02), 0.008, 7.0, 0.0, 6.0, px)
		SoftShapes.mesh_instance(root, pm, linen, Vector3(px, 1.88, -1.95), Vector3(-14.0, px * 3.0, 0.0))
	var bolster_m := CapsuleMesh.new()
	bolster_m.radius = 0.17
	bolster_m.height = 1.5
	var bolster := SoftShapes.mesh_instance(root, bolster_m, duvet, Vector3(0, 1.9, -1.42), Vector3(0, 0, 90.0), false)
	bolster.name = "Guling"
	LevelPropKit.add_box_mat(root, Vector3(0, 3.28, -2.44), Vector3(0.5, 0.08, 0.04), brass, false, 0.0, false)


## Material kayu PBR (oak_wood_planks, triplanar lokal) dengan tint; fallback kayu prosedural
func _wood_pbr(tint: Color) -> Material:
	var d := "res://assets/interior/materials/oak_wood_planks/oak_wood_planks_"
	if not ResourceLoader.exists(d + "diff_2k.jpg"):
		return LevelPropKit.get_wood_plank_material(tint)
	var m := ORMMaterial3D.new()
	m.albedo_texture = load(d + "diff_2k.jpg")
	m.albedo_color = tint
	m.orm_texture = load(d + "arm_2k.jpg")
	m.normal_enabled = true
	m.normal_texture = load(d + "nor_gl_2k.jpg")
	m.normal_scale = 0.6
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / 2.4
	return m


## Material kain PBR (rough_linen normal + ARM, warna dari tint); fallback kain prosedural
func _linen_pbr(tint: Color) -> Material:
	var d := "res://assets/interior/materials/rough_linen/rough_linen_"
	if not ResourceLoader.exists(d + "nor_gl_2k.jpg"):
		return LevelPropKit.get_fabric_material(tint)
	var m := ORMMaterial3D.new()
	m.albedo_color = tint
	m.orm_texture = load(d + "arm_2k.jpg")
	m.normal_enabled = true
	m.normal_texture = load(d + "nor_gl_2k.jpg")
	m.normal_scale = 1.0
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / 1.6
	return m


## Material cat kayu (warna konter + serat oak lewat normal map); fallback warna polos
func _painted_wood_pbr(tint: Color) -> Material:
	var d := "res://assets/interior/materials/oak_wood_planks/oak_wood_planks_"
	if not ResourceLoader.exists(d + "nor_gl_2k.jpg"):
		return LevelPropKit.get_mat(tint, 0.55)
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.5
	m.normal_enabled = true
	m.normal_texture = load(d + "nor_gl_2k.jpg")
	m.normal_scale = 0.35
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 2.4
	return m


## Permukaan konter marmer (marble_01 Poly Haven CC0); fallback batu prosedural
func _marble_pbr() -> Material:
	var d := "res://assets/interior/materials/marble_01/marble_01_"
	if not ResourceLoader.exists(d + "diff_2k.jpg"):
		return LevelPropKit.get_stone_material(false)
	var m := ORMMaterial3D.new()
	m.albedo_texture = load(d + "diff_2k.jpg")
	m.orm_texture = load(d + "arm_2k.jpg")
	m.normal_enabled = true
	m.normal_texture = load(d + "nor_gl_2k.jpg")
	m.normal_scale = 0.5
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 3.0
	return m


## Konter dapur vintage: plint mundur, kabinet cat kayu, pintu berpanel timbul + laci atas,
## kenop & gagang kuningan, top marmer dengan bibir bulat, backsplash keramik. Bak cuci & kompor
## lama (y >= 2.5) tetap dipakai. Collider konter tidak disentuh. Konter menghadap -Z lokal.
func _upgrade_counter(body: Node3D, length: float, tint: Color) -> void:
	for c in body.get_children():
		if c is Node3D and not (c is CollisionShape3D) and (c as Node3D).position.y < 2.5:
			(c as Node3D).visible = false
	var root := Node3D.new()
	root.name = "Visual_KonterVintage"
	root.transform = body.transform
	level_props.add_child(root)
	var paint := _painted_wood_pbr(tint)
	var paint_dark := _painted_wood_pbr(tint.darkened(0.12))
	var plinth := _wood_pbr(Color(0.5, 0.36, 0.26))
	var marble := _marble_pbr()
	var brass := LevelPropKit.get_mat(Color(0.8, 0.62, 0.3), 0.28, 0.9)
	LevelPropKit.add_box_mat(root, Vector3(0, 0.12, 0.12), Vector3(length - 0.1, 0.24, 1.3), plinth, false, 0.0, false)
	LevelPropKit.add_box_mat(root, Vector3(0, 1.29, 0.05), Vector3(length, 2.1, 1.45), paint_dark, false)
	var door_count := maxi(3, int(round(length / 1.9)))
	var door_w := (length - 0.3) / float(door_count)
	for i in range(door_count):
		var dx := -length * 0.5 + 0.15 + door_w * (float(i) + 0.5)
		# Pintu: bingkai + panel timbul di tengah + kenop kuningan
		LevelPropKit.add_box_mat(root, Vector3(dx, 1.05, -0.7), Vector3(door_w - 0.1, 1.42, 0.06), paint, false)
		LevelPropKit.add_box_mat(root, Vector3(dx, 1.05, -0.74), Vector3(door_w - 0.5, 1.02, 0.04), paint, false, 0.0, false)
		var knob_x := dx + (door_w * 0.36 if i % 2 == 0 else -door_w * 0.36)
		LevelPropKit.add_sphere(root, Vector3(knob_x, 1.35, -0.8), 0.06, 0.12, Color(0.8, 0.62, 0.3), 0.28, 0.0, false)
		# Laci atas + gagang kuningan melintang
		LevelPropKit.add_box_mat(root, Vector3(dx, 2.08, -0.7), Vector3(door_w - 0.1, 0.36, 0.06), paint, false)
		LevelPropKit.add_box_mat(root, Vector3(dx, 2.08, -0.76), Vector3(0.5, 0.05, 0.05), brass, false, 0.0, false)
	# Top marmer + bibir depan membulat (permukaan atas tetap 2.53)
	LevelPropKit.add_box_mat(root, Vector3(0, 2.44, 0.0), Vector3(length + 0.2, 0.18, 1.7), marble, false)
	var nose := LevelPropKit.add_cylinder_mat(root, Vector3(0, 2.44, -0.85), 0.09, 0.09, length + 0.2, marble, false, false)
	nose.rotation_degrees.z = 90.0
	# Backsplash keramik setinggi 1.1 menempel dinding (muka dinding di z lokal +0.55)
	LevelPropKit.add_box_mat(root, Vector3(0, 3.08, 0.52), Vector3(length, 1.1, 0.05), LevelPropKit.get_tile_material(Color(0.9, 0.88, 0.82)), false, 0.0, false)


## Kulkas retro: bodi enamel krem-mint berbahu bulat (profil samping), dua pintu dengan celah,
## gagang tuas krom, lencana, kisi ventilasi bawah. Menghadap +Z lokal (rot 180 di dunia = ke dapur).
func _upgrade_fridge(body: Node3D) -> void:
	for c in body.get_children():
		if c is Node3D and not (c is CollisionShape3D):
			(c as Node3D).visible = false
	var root := Node3D.new()
	root.name = "Visual_KulkasRetro"
	root.transform = body.transform
	level_props.add_child(root)
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color(0.86, 0.9, 0.84)
	enamel.roughness = 0.28
	enamel.clearcoat_enabled = true
	enamel.clearcoat = 0.6
	enamel.clearcoat_roughness = 0.2
	var chrome := LevelPropKit.get_mat(Color(0.84, 0.86, 0.88), 0.16, 0.9)
	var dark := LevelPropKit.get_mat(Color(0.2, 0.21, 0.22), 0.5, 0.3)
	# Kaki/plint gelap
	LevelPropKit.add_box_mat(root, Vector3(0, 0.12, 0.0), Vector3(2.1, 0.24, 1.9), dark, false, 0.0, false)
	# Bodi berbahu bulat: dua kotak silang + 4 silinder memanjang X di sudut profil Y-Z
	var w := 2.3
	var h := 4.3
	var dz := 2.2
	var r := 0.38
	var cy := 0.24 + h * 0.5
	LevelPropKit.add_box_mat(root, Vector3(0, cy, 0), Vector3(w, h, dz - 2.0 * r), enamel, false)
	LevelPropKit.add_box_mat(root, Vector3(0, cy, 0), Vector3(w, h - 2.0 * r, dz), enamel, false)
	for yy in [cy - h * 0.5 + r, cy + h * 0.5 - r]:
		for zz in [-dz * 0.5 + r, dz * 0.5 - r]:
			var edge := LevelPropKit.add_cylinder_mat(root, Vector3(0, yy, zz), r, r, w, enamel, false)
			edge.rotation_degrees.z = 90.0
	# Celah pintu freezer/utama, gagang tuas krom, lencana, kisi bawah
	var front := dz * 0.5
	LevelPropKit.add_box_mat(root, Vector3(0, 3.2, front), Vector3(w + 0.01, 0.04, 0.04), dark, false, 0.0, false)
	for hy in [[3.75, 0.5], [2.3, 0.9]]:
		LevelPropKit.add_box_mat(root, Vector3(-0.8, hy[0], front + 0.13), Vector3(0.1, hy[1], 0.08), chrome, false, 0.0, false)
		for sy in [-0.5, 0.5]:
			LevelPropKit.add_box_mat(root, Vector3(-0.8, hy[0] + float(sy) * (hy[1] - 0.1), front + 0.06), Vector3(0.08, 0.06, 0.12), chrome, false, 0.0, false)
	LevelPropKit.add_box_mat(root, Vector3(0.35, 3.82, front + 0.02), Vector3(0.6, 0.12, 0.03), chrome, false, 0.0, false)
	for i in range(3):
		LevelPropKit.add_box_mat(root, Vector3(0, 0.42 + 0.09 * i, front + 0.01), Vector3(1.6, 0.035, 0.03), chrome, false, 0.0, false)


## Kabinet nakas lama (lampu meja di atasnya tetap dipakai)
static func _is_nightstand_cabinet(n: Node3D) -> bool:
	return n.position.y < 1.3


## Dekorasi konter dapur tanpa collider, di luar bak cuci (x lokal -1.8) dan kompor (x lokal 1.9).
## Konter menghadap -Z (ke tengah dapur). Bila file model tidak ada, konter prosedural apa adanya.
func _add_counter_decor(counter: Node3D) -> void:
	var top := 2.53 # permukaan atas konter (add_kitchen_counter_with_sink)
	# [id, skala, posisi lokal relatif pusat konter, yaw]
	var items := [
		# Mundur ke dinding: muka depan di z dunia -26.43, di belakang collider Toaster2 (z -26.41..-27.79,
		# puncak y 2.96); roti melesat mendatar ke -Z di y ±0.56, jauh di bawah konter

		# Microwave: skala 2.05 (di bawah batas 2.5 apply_visual_scale; node dekor murni tanpa collider)
		# agar setara ketel & panci, dan tidak lagi terbaca sebagai kotak hitam raksasa
		["vintage_microwave", 2.05, Vector3(-4.3, top, 0.45), 180.0],
		["vintage_electric_kettle", 3.0, Vector3(0.0, top, 0.15), 200.0],
		["brass_pan_01", 3.0, Vector3(2.4, top + 0.06, 0.05), 90.0],
	]
	for it in items:
		var id: String = it[0]
		var path := INTERIOR_MODEL_DIR + "%s/%s_1k.gltf" % [id, id]
		if not ResourceLoader.exists(path):
			continue
		var model := LevelPropKit.load_or_fallback(path, Callable())
		model.name = "Dekor_" + id
		if float(it[1]) < 2.5:
			model.scale = Vector3.ONE * float(it[1])
		else:
			LevelPropKit.apply_visual_scale(model, it[1])
		if id == "vintage_microwave":
			_unmetal_finish(model)
		model.position = counter.position + (it[2] as Vector3)
		model.rotation_degrees.y = it[3]
		level_props.add_child(model)


## AABB dunia dari semua mesh di bawah node (node harus sudah di tree)
static func _node_aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	var nodes: Array = [n] if n is MeshInstance3D else []
	nodes.append_array(n.find_children("*", "MeshInstance3D", true, false))
	for m in nodes:
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out


## Bayangan kontak lembut di bawah perabot (Decal gradien radial gelap), melengkapi SSAO
func _build_contact_shadows() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.36), Color(0, 0, 0, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	for f in _furniture:
		var bb := _node_aabb(f)
		if bb.size.x < 0.05 or bb.size.z < 0.05:
			continue
		# Tahap 4: FALLBACK hanya perabot besar (tapak >= 4 m², mis. sofa, kasur, rak, konter)
		if _preset != QualityPreset.Preset.HIGH and bb.size.x * bb.size.z < 4.0:
			continue
		var d := Decal.new()
		d.name = "Bayangan_Kontak"
		d.texture_albedo = tex
		d.size = Vector3(bb.size.x * 1.2 + 0.7, 1.0, bb.size.z * 1.2 + 0.7)
		d.position = Vector3(bb.get_center().x, 0.25, bb.get_center().z)
		d.upper_fade = 0.4
		d.lower_fade = 0.2
		level_props.add_child(d)


## Lampu gantung per ruangan (Chandelier_03 CC0, fallback prosedural), digantung dari plafon 8 m.
## OmniLight ruangan dipindah ke pusat lampu; kamar jebakan mendapat OmniLight baru (tanpa bayangan).
func _place_ceiling_lights() -> void:
	var template := $IndoorLights.get_node_or_null("LivingRoomLight") as OmniLight3D
	for spot in CHANDELIERS:
		var xz: Vector2 = spot[0]
		var lamp := LevelPropKit.load_or_fallback(CHANDELIER_PATH, _make_fallback_chandelier)
		lamp.name = "LampuGantung"
		level_props.add_child(lamp)
		if lamp.scene_file_path != "":
			LevelPropKit.apply_visual_scale(lamp, CHANDELIER_SCALE)
		lamp.position = Vector3(xz.x, 0.0, xz.y)
		var bb := _node_aabb(lamp)
		lamp.position.y = WALL_VISUAL_TOP - bb.end.y
		for g in lamp.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light_y := lamp.position.y + bb.position.y + bb.size.y * 0.35
		var light_name: String = spot[1]
		var omni: OmniLight3D = null
		if light_name != "":
			omni = $IndoorLights.get_node_or_null(light_name) as OmniLight3D
		if omni == null and template != null:
			omni = template.duplicate() as OmniLight3D
			omni.name = "BedroomLight"
			omni.light_energy = INDOOR_LIGHT_ENERGY * 0.8
			$IndoorLights.add_child(omni)
		if omni != null:
			omni.position = Vector3(xz.x, light_y, xz.y)


func _make_fallback_chandelier() -> Node3D:
	# Lampu gantung prosedural ±2.6 m (skala raksasa), puncak di y 0
	var root := Node3D.new()
	var brass := Color(0.78, 0.62, 0.3)
	LevelPropKit.add_cylinder(root, Vector3(0, -0.06, 0), 0.4, 0.4, 0.12, brass, false, 0.35, 0.8, false)
	LevelPropKit.add_cylinder(root, Vector3(0, -0.8, 0), 0.04, 0.04, 1.4, brass, false, 0.35, 0.8, false)
	LevelPropKit.add_sphere(root, Vector3(0, -1.7, 0), 0.3, 0.6, brass, 0.35, 0.0, false)
	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color(1.0, 0.92, 0.75)
	bulb.emission_enabled = true
	bulb.emission = Color(1.0, 0.85, 0.6)
	bulb.emission_energy_multiplier = 3.0
	for i in range(6):
		var ang := TAU * float(i) / 6.0
		var p := Vector3(cos(ang) * 0.9, -1.95, sin(ang) * 0.9)
		var arm := LevelPropKit.add_cylinder(root, p * Vector3(0.5, 1.0, 0.5) + Vector3(0, 0.1, 0), 0.03, 0.03, 0.95, brass, false, 0.35, 0.8, false)
		arm.rotation = Vector3(0.0, -ang, deg_to_rad(80.0))
		var b := LevelPropKit.add_sphere(root, p + Vector3(0, 0.22, 0), 0.13, 0.32, Color.WHITE, 0.3, 0.0, false)
		b.material_override = bulb
	return root


## Berkas sinar matahari lewat jendela. HIGH: FogVolume (volumetric fog + bayangan → god ray asli).
## FALLBACK: kotak additive (shader god_ray) + OmniLight hangat tanpa bayangan di kolam sinar (fake bounce).
## Debu melayang (GPUParticles3D) di kedua preset, lebih sedikit di FALLBACK.
func _build_sun_beams() -> void:
	var high := _preset == QualityPreset.Preset.HIGH
	var sun_dir := -directional_light.global_transform.basis.z.normalized()
	if sun_dir.y > -0.1:
		return
	var zb := -sun_dir
	var xb := Vector3.UP.cross(zb).normalized()
	var yb := zb.cross(xb)
	var basis := Basis(xb, yb, zb)
	var dust_mat := StandardMaterial3D.new()
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dust_mat.albedo_color = Color(1.0, 0.80, 0.52, 0.32)
	var dust_quad := QuadMesh.new()
	dust_quad.size = Vector2(0.022, 0.022)
	dust_quad.material = dust_mat
	for w in WINDOWS:
		var ax: bool = w[0] == "x"
		var line: float = w[1]
		var c: float = w[2]
		var width: float = w[3]
		var out: float = w[4]
		var wc := _wall_point(ax, c, (WINDOW_Y0 + WINDOW_Y1) * 0.5, line - out * WALL_THICK * 0.5)
		var to_floor := wc.y / -sun_dir.y
		var length := to_floor * 1.1
		var hs := Vector2(width * 0.5 * 0.85, (WINDOW_Y1 - WINDOW_Y0) * 0.5 * 0.8)
		var xf := Transform3D(basis, wc + sun_dir * length * 0.5)
		if high:
			var fog := FogVolume.new()
			fog.name = "Sinar_FogVolume"
			fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
			fog.size = Vector3(hs.x * 2.6, hs.y * 2.6, length)
			var fm := FogMaterial.new()
			fm.density = 0.014
			fm.albedo = Color(1.0, 0.78, 0.55)
			fm.edge_fade = 0.35
			fog.material = fm
			fog.transform = xf
			level_props.add_child(fog)
		else:
			var beam := MeshInstance3D.new()
			beam.name = "Sinar_Palsu"
			var bm := BoxMesh.new()
			bm.size = Vector3(hs.x * 2.0, hs.y * 2.0, length)
			beam.mesh = bm
			var sm := ShaderMaterial.new()
			sm.shader = GOD_RAY_SHADER
			sm.set_shader_parameter("half_size", hs)
			sm.set_shader_parameter("beam_length", length)
			sm.set_shader_parameter("tint", Color(1.0, 0.66, 0.36))
			sm.set_shader_parameter("intensity", 0.13)
			beam.material_override = sm
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			beam.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			beam.transform = xf
			level_props.add_child(beam)
			if w[5]:
				var bounce := OmniLight3D.new()
				bounce.name = "FakeBounce"
				bounce.light_color = Color(1.0, 0.62, 0.36)
				bounce.light_energy = 0.9
				bounce.omni_range = 7.0
				bounce.omni_attenuation = 1.4
				bounce.light_specular = 0.0
				bounce.shadow_enabled = false
				bounce.position = wc + sun_dir * to_floor + Vector3(0, 1.2, 0)
				level_props.add_child(bounce)
		# Debu melayang di dalam berkas
		var dust := GPUParticles3D.new()
		dust.name = "Debu"
		dust.amount = 160 if high else 12 # Tahap 4: FALLBACK 40 -> 12 (FPS Iris Xe)
		if not high:
			dust.visibility_range_end = 24.0
			dust.visibility_range_end_margin = 2.0
		dust.lifetime = 9.0
		dust.preprocess = 9.0
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(hs.x, hs.y, length * 0.4)
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 180.0
		pm.initial_velocity_min = 0.02
		pm.initial_velocity_max = 0.08
		pm.gravity = Vector3(0, -0.015, 0)
		pm.scale_min = 0.6
		pm.scale_max = 1.5
		dust.process_material = pm
		dust.draw_pass_1 = dust_quad
		dust.visibility_aabb = AABB(-Vector3(hs.x, hs.y, length * 0.5) - Vector3.ONE, Vector3(hs.x, hs.y, length * 0.5) * 2.0 + Vector3.ONE * 2.0)
		dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dust.transform = xf
		level_props.add_child(dust)


## Lampu lantai & lampu meja nakas jadi titik hangat tungsten. Lampu lantai: OmniLight bawaan add_floor_lamp
## diwarnai ulang; nakas: OmniLight kecil baru di kap lampu (node terpisah, tanpa bayangan, tanpa collider).
func _tune_practical_lights(stands: Array) -> void:
	for body in level_props.get_children():
		for l in body.get_children():
			var omni := l as OmniLight3D
			if omni == null:
				continue
			omni.light_color = PRACTICAL_COLOR
			omni.light_energy = 2.0
			omni.omni_range = 7.0
			omni.omni_attenuation = 1.6
			omni.light_specular = 0.2
	for stand in stands:
		var lamp := OmniLight3D.new()
		lamp.name = "LampuMeja"
		lamp.light_color = PRACTICAL_COLOR
		lamp.light_energy = 1.3
		lamp.omni_range = 4.5
		lamp.omni_attenuation = 1.5
		lamp.light_specular = 0.2
		lamp.shadow_enabled = false
		level_props.add_child(lamp)
		lamp.global_position = (stand as Node3D).to_global(Vector3(0.0, 1.9, 0.0))


## ReflectionProbe interior. HIGH: satu per ruangan (box projection, update sekali saat start).
func _place_reflection_probes() -> void:
	# FALLBACK: tanpa probe. Satu probe saja sudah mengalokasikan atlas refleksi bawaan Godot
	# (64 slot x 256 px HDR ≈ 545 MB VRAM, terukur di Iris Xe); ukuran atlas hanya bisa diubah lewat
	# [rendering] di project.godot (tidak disentuh, K5). Rencana §7 mengizinkan "1 probe atau off".
	if _preset == QualityPreset.Preset.HIGH:
		for r in ROOMS:
			var rc: Vector2 = r[0]
			var rs: Vector2 = r[1]
			var p := ReflectionProbe.new()
			p.name = "ProbeRuangan"
			p.size = Vector3(rs.x, WALL_VISUAL_TOP, rs.y)
			p.position = Vector3(rc.x, WALL_VISUAL_TOP * 0.5, rc.y)
			p.origin_offset = Vector3(0, 2.5 - WALL_VISUAL_TOP * 0.5, 0)
			p.interior = true
			p.box_projection = true
			p.update_mode = ReflectionProbe.UPDATE_ONCE
			# Redup: ruangan krem + jendela HDR membuat pantulan penuh memutihkan permukaan gelap mengilap
			# (roomba, bulu kucing) sehingga bahaya kurang terbaca
			p.intensity = 0.35
			p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
			level_props.add_child(p)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_main_menu()


func _update_deaths_label(new_deaths: int) -> void:
	deaths_label.text = "Deaths: %d" % new_deaths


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


## Pasang 10 Ikan (FishPickup) + catatan tempel/papan kayu lucu di dinding & standee arena Bos
func _spawn_fish_and_notes() -> void:
	var fish_root := Node3D.new()
	fish_root.name = "FishPickups"
	add_child(fish_root)
	for i in range(FISH_SPOTS.size()):
		FishPickup.spawn(fish_root, FISH_SPOTS[i], i in SQUEAKY_FISH)

	var frame_mat := LevelPropKit.get_wood_plank_material(Color(0.38, 0.24, 0.13))
	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.98, 0.94, 0.78)
	paper_mat.roughness = 0.85
	paper_mat.emission_enabled = true
	paper_mat.emission = Color(0.96, 0.90, 0.72)
	paper_mat.emission_energy_multiplier = 0.24
	var pin_mat := LevelPropKit.get_mat(Color(0.86, 0.22, 0.18), 0.35, 0.1)
	for nd in WALL_NOTES:
		var pos: Vector3 = nd[0]
		var rot_y: float = float(nd[1])
		var txt: String = str(nd[2])
		var with_stand: bool = bool(nd[3])
		var holder := Node3D.new()
		holder.name = "WallNote"
		holder.position = pos
		holder.rotation_degrees.y = rot_y
		level_props.add_child(holder)

		# Bingkai kayu kecil + kertas catatan krem hangat (terbaca jelas di lorong teduh) + pin merah
		LevelPropKit.add_box_mat(holder, Vector3(0.0, 0.0, -0.025), Vector3(1.96, 1.18, 0.05), frame_mat, false, 0.0, false)
		LevelPropKit.add_box_mat(holder, Vector3(0.0, 0.0, 0.008), Vector3(1.82, 1.04, 0.02), paper_mat, false, 0.0, false)
		LevelPropKit.add_sphere(holder, Vector3(0.0, 0.44, 0.03), 0.045, 0.09, Color(0.86, 0.22, 0.18), 0.35, 0.0, false).material_override = pin_mat

		if with_stand:
			# Papan standee kayu kokoh menapak lantai (y = 0) dengan collider tiang kecil
			var leg_h: float = pos.y - 0.54
			for sx in [-0.62, 0.62]:
				LevelPropKit.add_box_mat(holder, Vector3(sx, -0.54 - leg_h * 0.5, -0.02), Vector3(0.09, leg_h + 0.1, 0.09), frame_mat, false, 0.0, true)
			var sb := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(1.88, pos.y + 0.52, 0.22)
			cs.shape = sh
			cs.position = Vector3(0.0, -pos.y * 0.5 + 0.24, 0.0)
			sb.add_child(cs)
			holder.add_child(sb)

		var lbl := Label3D.new()
		lbl.text = txt
		lbl.font_size = 32
		lbl.outline_size = 2
		lbl.pixel_size = 0.0033
		lbl.modulate = Color(0.18, 0.10, 0.04)
		lbl.outline_modulate = Color(0.98, 0.95, 0.84)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.position = Vector3(0.0, -0.02, 0.03)
		holder.add_child(lbl)


## Validasi & remap checkpoint tersimpan dari user://savegame.cfg agar tidak pernah nyasar ke luar denah ROOMS
func _remap_saved_checkpoint() -> void:
	if not GameManager.has_checkpoint:
		return
	var saved := GameManager.current_checkpoint_pos
	var matched_id: String = ""
	for e in GameManager.unlocked_checkpoints:
		if str(e.get("scene_path", "")) != "res://scenes/zone_3_house.tscn":
			continue
		var ep: Vector3 = e.get("position", Vector3.ZERO)
		if Vector2(saved.x - ep.x, saved.z - ep.z).length() < 1.8:
			matched_id = str(e.get("id", ""))
			break
	var cp_by_id: Dictionary = {}
	for n in $Checkpoints.get_children():
		var c := n as Node3D
		if c == null:
			continue
		var cid: String = str(c.get("checkpoint_id"))
		cp_by_id[cid] = c.global_position
		for e in GameManager.unlocked_checkpoints:
			if str(e.get("id", "")) == cid:
				e["position"] = c.global_position
				e["label"] = str(c.get("checkpoint_label"))
	if matched_id != "" and cp_by_id.has(matched_id):
		GameManager.current_checkpoint_pos = cp_by_id[matched_id]
		return
	if not _point_in_rooms(saved):
		var best_pos := spawn_point.global_position
		var best_d := INF
		for cid in cp_by_id:
			var p: Vector3 = cp_by_id[cid]
			var d: float = Vector2(saved.x - p.x, saved.z - p.z).length()
			if d < best_d:
				best_d = d
				best_pos = p
		GameManager.current_checkpoint_pos = best_pos if best_d < 25.0 else spawn_point.global_position


func _point_in_rooms(p: Vector3) -> bool:
	for r in ROOMS:
		var rc: Vector2 = r[0]
		var rs: Vector2 = r[1]
		var hx := rs.x * 0.5 - 0.55
		var hz := rs.y * 0.5 - 0.55
		if absf(p.x - rc.x) <= hx and absf(p.z - rc.y) <= hz:
			return true
	return false


## Bangku kayu kokoh bertingkat (climbable E) sebagai pijakan tangga menuju meja makan / meja prasmanan (y=2.4 m)
func _add_climb_step_bench(pos: Vector3, height: float, tint: Color) -> StaticBody3D:
	var root := StaticBody3D.new()
	root.name = "ClimbStepBench"
	root.position = pos
	root.add_to_group("climbable")
	level_props.add_child(root)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.3, height, 1.5)
	cs.shape = sh
	cs.position = Vector3(0.0, height * 0.5, 0.0)
	root.add_child(cs)
	var wood := _wood_pbr(tint)
	var wood_dark := _wood_pbr(tint.darkened(0.22))
	SoftShapes.mesh_instance(root, SoftShapes.rounded_box(Vector3(1.32, 0.14, 1.52), 0.04), wood, Vector3(0.0, height - 0.07, 0.0))
	SoftShapes.mesh_instance(root, SoftShapes.rounded_box(Vector3(1.12, 0.09, 1.32), 0.03), wood_dark, Vector3(0.0, height * 0.48, 0.0))
	for sx in [-0.54, 0.54]:
		for sz in [-0.62, 0.62]:
			LevelPropKit.add_box_mat(root, Vector3(sx, (height - 0.1) * 0.5, sz), Vector3(0.14, height - 0.1, 0.14), wood_dark, false)
	return root


func _return_to_main_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
