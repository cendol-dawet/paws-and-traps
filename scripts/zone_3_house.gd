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
const INDOOR_LIGHT_ENERGY: float = 3.0
const INDOOR_LIGHT_ATTENUATION: float = 1.0
const ROOF_MARGIN: float = 0.6

# Footprint plafon per ruangan [pusat xz, ukuran xz], sampai muka luar dinding
const ROOMS: Array = [
	[Vector2(0.0, -2.8), Vector2(15.1, 20.7)], # ruang tamu
	[Vector2(13.85, -9.1), Vector2(14.0, 8.1)], # lorong (kaki L timur-barat)
	[Vector2(16.75, -25.35), Vector2(8.2, 24.4)], # lorong utara
	[Vector2(26.55, -19.7), Vector2(12.8, 11.7)], # kamar jebakan
	[Vector2(1.75, -31.1), Vector2(23.2, 12.9)], # dapur
	[Vector2(-5.85, -40.35), Vector2(8.0, 7.0)], # koridor
	[Vector2(0.0, -53.55), Vector2(21.7, 20.8)], # ruang akhir
]

# Tahap 2: jendela besar di lapis Dinding_Visual (di atas collider 3.2 m), menghadap matahari (+X/+Z).
# [sumbu dinding ("z" = membujur sepanjang Z, garis x = c; "x" = melintang, garis z = c), garis, pusat, lebar,
#  arah luar (±1), fake bounce FALLBACK]
const WINDOW_Y0: float = 3.6
const WINDOW_Y1: float = 6.6
const WINDOWS: Array = [
	["z", 7.2, 1.0, 6.0, 1.0, true], # ruang tamu, dinding timur
	["x", 7.2, 4.85, 3.5, 1.0, false], # ruang tamu, dinding depan di samping pintu teras: kolam sinar jatuh di spawn (0, 4)
	["z", 20.5, -7.5, 3.6, 1.0, false], # lorong, dinding timur
	["z", 32.6, -19.7, 5.0, 1.0, false], # kamar jebakan, dinding timur
	["x", -25.0, 0.0, 6.0, 1.0, true], # dapur, dinding utara (menghadap +Z)
	["z", 10.5, -53.5, 6.0, 1.0, true], # ruang akhir, dinding timur
]
# Celah pintu dari tata letak dinding: [sumbu dinding, koordinat garis dinding, ujung celah a, ujung celah b]
const DOORWAYS: Array = [
	["z", 7.2, -12.45, -5.45], # ruang tamu -> lorong
	["z", 20.5, -23.35, -15.9], # lorong -> kamar jebakan (pintu kanan)
	["z", 13.0, -36.85, -25.35], # lorong -> dapur (pintu kiri)
	["x", -37.2, -9.15, -2.85], # dapur -> koridor
	["x", -43.5, -9.15, -2.15], # koridor -> ruang akhir
]
const BACKDROP_HDR := "res://assets/interior/backdrop/rosendal_park_sunset_2k.hdr"
const BACKDROP_SHADER = preload("res://shaders/interior/window_backdrop.gdshader")
const GOD_RAY_SHADER = preload("res://shaders/interior/god_ray.gdshader")
const CHANDELIER_PATH := "res://assets/interior/models/Chandelier_03/Chandelier_03_1k.gltf"
const INTERIOR_MODEL_DIR := "res://assets/interior/models/"
const TV_STAND_TOP: float = 1.26 # permukaan atas meja TV (add_tv_stand)
const CHANDELIER_SCALE: float = 2.8 # 1.04 m nyata → ±2.9 m; titik terendah ±5.1 m
# Lampu gantung [posisi xz, nama OmniLight di IndoorLights yang dipindah ke lampu ("" = buat baru)]
const CHANDELIERS: Array = [
	[Vector2(0.0, -4.0), "LivingRoomLight"],
	[Vector2(2.0, -31.0), "KitchenLight"],
	[Vector2(0.0, -54.0), "FinalRoomLight"],
	[Vector2(26.5, -19.7), ""],
]

var _preset: QualityPreset.Preset = QualityPreset.Preset.FALLBACK
var _walls: Array = [] # [pos, size, tint] tiap dinding, untuk detail arsitektur
var _furniture: Array = [] # akar node perabot, untuk bayangan kontak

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

	# Lantai kayu PBR (oak_wood_planks); fallback shader prosedural wood_floor bila file tidak ada
	var floor_mat := LevelPropKit.get_interior_floor_material()
	wood_floor_mesh.material_override = floor_mat if floor_mat != null else LevelPropKit.get_wood_floor_material()
	_tune_indoor_lights()
	_build_zone_3_dollhouse()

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

	_update_deaths_label(GameManager.deaths)
	GameManager.deaths_changed.connect(_update_deaths_label)
	btn_menu.pressed.connect(_return_to_main_menu)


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
		omni.light_specular = 0.25
	# Ambient interior kini diatur per preset di WorldLook.get_indoor_environment()


func _build_zone_3_dollhouse() -> void:
	var wall_cream := Color(0.87, 0.81, 0.71)
	var wall_mint := Color(0.76, 0.83, 0.77)
	var wall_peach := Color(0.87, 0.78, 0.71)
	var tile_light := Color(0.86, 0.83, 0.76)
	var tile_pastel := Color(0.71, 0.79, 0.76)
	var counter_blue := Color(0.42, 0.58, 0.66)

	# --- 1. LANTAI KERAMIK DAPUR & KARPET BERMOTIF ---
	LevelPropKit.add_patterned_rug(level_props, Vector3(0.0, 0.0, -3.5), Vector2(7.6, 11.5), Color(0.28, 0.6, 0.62), Color(0.92, 0.87, 0.77))
	LevelPropKit.add_patterned_rug(level_props, Vector3(26.5, 0.0, -19.5), Vector2(8.5, 8.0), Color(0.66, 0.52, 0.76), Color(0.93, 0.89, 0.82))
	LevelPropKit.add_box_mat(level_props, Vector3(2.5, 0.012, -31.0), Vector3(22.0, 0.025, 12.5), LevelPropKit.get_tile_material(tile_light), false, 0.0, false)
	for ix in range(-7, 13, 2):
		for iz in range(-36, -25, 2):
			if (((ix + iz) >> 1) & 1) == 0:
				LevelPropKit.add_box_mat(level_props, Vector3(float(ix), 0.02, float(iz)), Vector3(2.0, 0.02, 2.0), LevelPropKit.get_tile_material(tile_pastel), false, 0.0, false)
	LevelPropKit.add_patterned_rug(level_props, Vector3(0.0, 0.0, -53.5), Vector2(14.0, 14.5), Color(0.86, 0.49, 0.38), Color(0.94, 0.88, 0.76))

	# --- 2. TEMBOK RUANGAN BERTEKSTUR PLESTER HALUS + BASEBOARD KAYU + LUKISAN & JENDELA BERGORDEN ---
	_add_wall(Vector3(0.0, 1.6, 7.2), Vector3(15.1, 3.2, 0.7), wall_cream)
	# Daun pintu teras (visual) setinggi kusen pintu raksasa 6.3 m
	LevelPropKit.add_box_mat(level_props, Vector3(0.0, DOOR_HEAD_Y * 0.5, 6.72), Vector3(4.2, DOOR_HEAD_Y, 0.25), LevelPropKit.get_wood_plank_material(Color(0.46, 0.29, 0.16)), false)
	_add_wall(Vector3(-7.2, 1.6, -2.8), Vector3(0.7, 3.2, 20.7), wall_cream)
	_add_wall(Vector3(7.2, 1.6, 1.05), Vector3(0.7, 3.2, 13.0), wall_cream)
	_add_wall(Vector3(2.9, 1.6, -12.8), Vector3(20.9, 3.2, 0.7), wall_cream)
	_add_wall(Vector3(13.85, 1.6, -5.4), Vector3(14.0, 3.2, 0.7), wall_cream)

	# Lorong Utara menuju Percabangan 2 Pintu
	_add_wall(Vector3(13.0, 1.6, -18.9), Vector3(0.7, 3.2, 12.9), wall_mint)
	_add_wall(Vector3(20.5, 1.6, -10.5), Vector3(0.7, 3.2, 10.8), wall_mint)
	_add_wall(Vector3(20.5, 1.6, -30.45), Vector3(0.7, 3.2, 14.2), wall_mint)
	_add_wall(Vector3(16.75, 1.6, -37.2), Vector3(8.2, 3.2, 0.7), wall_mint)

	# Kamar Tidur Jebakan Buntu (Pintu Kanan)
	_add_wall(Vector3(26.5, 1.6, -14.2), Vector3(12.9, 3.2, 0.7), wall_peach)
	_add_wall(Vector3(26.5, 1.6, -25.2), Vector3(12.9, 3.2, 0.7), wall_peach)
	_add_wall(Vector3(32.6, 1.6, -19.7), Vector3(0.7, 3.2, 11.7), wall_peach)

	# Dapur (Pintu Kiri: x = -9.5 .. +13.0, z = -25.0 .. -37.2)
	_add_wall(Vector3(1.75, 1.6, -25.0), Vector3(23.2, 3.2, 0.7), wall_mint)
	_add_wall(Vector3(-9.5, 1.6, -31.1), Vector3(0.7, 3.2, 12.9), wall_mint)
	_add_wall(Vector3(5.4, 1.6, -37.2), Vector3(16.5, 3.2, 0.7), wall_mint)

	# Koridor pendek ke Ruang Keluarga (tersambung rapat di kedua sudut!)
	_add_wall(Vector3(-9.5, 1.6, -40.35), Vector3(0.7, 3.2, 7.0), wall_cream)
	_add_wall(Vector3(-10.0, 1.6, -43.5), Vector3(1.7, 3.2, 0.7), wall_cream)
	_add_wall(Vector3(-2.2, 1.6, -40.35), Vector3(0.7, 3.2, 7.0), wall_cream)

	# Ruang Keluarga Akhir
	_add_wall(Vector3(4.35, 1.6, -43.5), Vector3(13.0, 3.2, 0.7), wall_cream)
	_add_wall(Vector3(-10.5, 1.6, -53.55), Vector3(0.7, 3.2, 20.8), wall_cream)
	_add_wall(Vector3(10.5, 1.6, -53.55), Vector3(0.7, 3.2, 20.8), wall_cream)
	_add_wall(Vector3(0.0, 1.6, -63.6), Vector3(21.7, 3.2, 0.7), wall_peach)

	# Detail dinding interior: bingkai lukisan & jendela indoor bergorden
	LevelPropKit.add_wall_painting(level_props, Vector3(-6.8, 2.0, -3.0), 90.0, Color(0.36, 0.62, 0.78))
	LevelPropKit.add_wall_painting(level_props, Vector3(-2.2, 2.0, -12.4), 0.0, Color(0.86, 0.56, 0.36))
	LevelPropKit.add_wall_painting(level_props, Vector3(16.8, 2.0, -36.8), 0.0, Color(0.42, 0.68, 0.54))
	LevelPropKit.add_wall_painting(level_props, Vector3(0.0, 2.1, -63.2), 0.0, Color(0.84, 0.52, 0.38))
	LevelPropKit.add_indoor_window(level_props, Vector3(-9.1, 1.9, -31.0), 90.0, Color(0.92, 0.88, 0.78))
	LevelPropKit.add_indoor_window(level_props, Vector3(-10.1, 1.9, -55.0), 90.0, Color(0.82, 0.76, 0.66))
	LevelPropKit.add_indoor_window(level_props, Vector3(10.1, 1.9, -55.0), -90.0, Color(0.82, 0.76, 0.66))

	# --- 3. PERABOTAN RAKSASA DETAIL (RAPAT MENEMPEL DINDING TANPA CELAH ANTI-CHEAT!) ---
	var furniture_from := level_props.get_child_count() # untuk bayangan kontak (Tahap 2)
	# Ruang Tamu: Sofa & TV menempel rapat ke dinding kiri/kanan + pot penutup celah samping
	var sofa := LevelPropKit.add_sofa(level_props, Vector3(-5.55, 0.0, -3.0), Vector3(6.2, 2.5, 2.6), Color(0.84, 0.42, 0.34), 90.0)
	var tv_living := LevelPropKit.add_tv_stand(level_props, Vector3(6.05, 0.0, -2.5), -90.0)
	LevelPropKit.add_coffee_table(level_props, Vector3(-1.2, 0.0, -3.0), Vector3(2.8, 1.0, 1.8))
	var shelf_living := LevelPropKit.add_bookshelf(level_props, Vector3(2.8, 0.0, -11.75), 0.0)
	LevelPropKit.add_indoor_plant(level_props, Vector3(-6.1, 0.0, 0.8))
	LevelPropKit.add_floor_lamp(level_props, Vector3(-6.2, 0.0, 5.6))
	LevelPropKit.add_indoor_plant(level_props, Vector3(6.1, 0.0, 1.0))
	LevelPropKit.add_indoor_plant(level_props, Vector3(6.1, 0.0, 5.6))
	LevelPropKit.add_floor_lamp(level_props, Vector3(19.4, 0.0, -6.4))

	# Kamar Tidur Jebakan Buntu (kasur & rak buku rapat ke dinding)
	LevelPropKit.add_bed(level_props, Vector3(29.55, 0.0, -19.7), -90.0)
	var shelf_trap := LevelPropKit.add_bookshelf(level_props, Vector3(24.0, 0.0, -24.15), 0.0)
	LevelPropKit.add_indoor_plant(level_props, Vector3(31.4, 0.0, -15.3))

	# Dapur: Konter & kulkas MENEMPEL RAPAT 100% ke dinding belakang (-25.35) & Toaster rapat ke depan lemari!
	var counter := LevelPropKit.add_kitchen_counter_with_sink(level_props, Vector3(1.6, 0.0, -25.9), 14.2, counter_blue)
	# Tatakan rendah terbuka menempel langsung di depan lemari dapur (-26.65) untuk Toaster1 & Toaster2
	LevelPropKit.add_box_mat(level_props, Vector3(7.2, 0.08, -27.1), Vector3(1.4, 0.16, 1.3), LevelPropKit.get_wood_plank_material(), false, 0.0, false)
	LevelPropKit.add_box_mat(level_props, Vector3(-3.8, 0.08, -27.1), Vector3(1.4, 0.16, 1.3), LevelPropKit.get_wood_plank_material(), false, 0.0, false)

	LevelPropKit.add_fridge(level_props, Vector3(10.6, 0.0, -26.15), 180.0)
	# Meja makan lebih dekat ke tengah dapur untuk mempersempit jalur di depan Toaster!
	LevelPropKit.add_dining_set(level_props, Vector3(4.4, 0.0, -33.2))
	LevelPropKit.add_indoor_plant(level_props, Vector3(-8.4, 0.0, -26.2))

	# Ruang Keluarga & Sudut Kamar Tidur Akhir (ganti sofa biru dengan tempat tidur + 2 nakas berlampu rapat dinding!)
	LevelPropKit.add_bed(level_props, Vector3(-7.45, 0.0, -54.5), 90.0)
	var stand_a := LevelPropKit.add_nightstand_with_lamp(level_props, Vector3(-9.4, 0.0, -50.6), 90.0)
	var stand_b := LevelPropKit.add_nightstand_with_lamp(level_props, Vector3(-9.4, 0.0, -58.4), 90.0)
	var tv_final := LevelPropKit.add_tv_stand(level_props, Vector3(9.35, 0.0, -54.5), -90.0)
	LevelPropKit.add_coffee_table(level_props, Vector3(5.6, 0.0, -46.8), Vector3(2.8, 1.0, 2.0))
	var shelf_final_a := LevelPropKit.add_bookshelf(level_props, Vector3(-4.8, 0.0, -62.55), 0.0)
	var shelf_final_b := LevelPropKit.add_bookshelf(level_props, Vector3(4.8, 0.0, -62.55), 0.0)
	LevelPropKit.add_floor_lamp(level_props, Vector3(-9.4, 0.0, -62.2))
	LevelPropKit.add_indoor_plant(level_props, Vector3(9.3, 0.0, -62.2))
	# 2 Pijakan rendah aman (ottoman) di sisi karpet untuk memancing/menggocek Roomba!
	LevelPropKit.add_ottoman(level_props, Vector3(-4.2, 0.0, -52.5), Color(0.84, 0.64, 0.34))
	LevelPropKit.add_ottoman(level_props, Vector3(4.2, 0.0, -56.4), Color(0.76, 0.48, 0.38))
	_furniture = level_props.get_children().slice(furniture_from)
	# Tahap 3: ganti visual perabot besar dengan model CC0 (collider lama tetap). Dibuat setelah
	# _furniture agar bayangan kontak tetap mengikuti footprint perabot lama.
	_swap_visual(sofa, "sofa_03", 2.5)
	for tv in [tv_living, tv_final]:
		_swap_visual(tv, "Television_01", 3.2, Vector3(0.0, TV_STAND_TOP, 0.0), _is_tv_screen_part)
	for shelf in [shelf_living, shelf_trap, shelf_final_a, shelf_final_b]:
		_swap_visual(shelf, "wooden_bookshelf_worn", 3.0, Vector3(0.0, 0.0, -0.17), _is_shelf_frame)
	for stand in [stand_a, stand_b]:
		# Model diturunkan 0.35 agar puncak nakas = puncak collider 1.4 (kucing tidak tenggelam)
		_swap_visual(stand, "ClassicNightstand_01", 2.5, Vector3(0.0, -0.35, 0.0), _is_nightstand_cabinet)
	_add_counter_decor(counter)

	_build_ceiling_and_highwalls()
	# Tahap 2: arsitektur & cahaya (semuanya visual, tanpa collider)
	_build_windows()
	_build_crown_and_baseboard()
	_build_contact_shadows()
	_place_ceiling_lights()
	_build_sun_beams()
	_place_reflection_probes()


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
func _swap_visual(body: Node3D, id: String, factor: float, offset: Vector3 = Vector3.ZERO, hide_filter: Callable = Callable(), extra_yaw: float = 0.0) -> Node3D:
	var path := INTERIOR_MODEL_DIR + "%s/%s_1k.gltf" % [id, id]
	if not ResourceLoader.exists(path):
		return null
	var model := LevelPropKit.load_or_fallback(path, Callable())
	model.name = "Visual_" + id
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


## Rangka rak lama (sisi, belakang, papan); deretan buku warna-warni (z lokal 0.12) tetap tampil
static func _is_shelf_frame(n: Node3D) -> bool:
	return absf(n.position.z - 0.12) > 0.01


## Kabinet nakas lama (lampu meja di atasnya tetap dipakai)
static func _is_nightstand_cabinet(n: Node3D) -> bool:
	return n.position.y < 1.3


## Dekorasi konter dapur tanpa collider, di luar bak cuci (x lokal -1.8) dan kompor (x lokal 1.9).
## Konter menghadap -Z (ke tengah dapur). Bila file model tidak ada, konter prosedural apa adanya.
func _add_counter_decor(counter: Node3D) -> void:
	var top := 2.53 # permukaan atas konter (add_kitchen_counter_with_sink)
	# [id, skala, posisi lokal relatif pusat konter, yaw]
	var items := [
		["vintage_microwave", 2.5, Vector3(-4.1, top, -0.1), 180.0],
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
		LevelPropKit.apply_visual_scale(model, it[1])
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
			omni.light_energy = INDOOR_LIGHT_ENERGY * 0.7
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
	dust_mat.albedo_color = Color(1.0, 0.93, 0.78, 0.28)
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
			fm.density = 0.018
			fm.albedo = Color(1.0, 0.94, 0.84)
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
			beam.material_override = sm
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			beam.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			beam.transform = xf
			level_props.add_child(beam)
			if w[5]:
				var bounce := OmniLight3D.new()
				bounce.name = "FakeBounce"
				bounce.light_color = Color(1.0, 0.84, 0.62)
				bounce.light_energy = 0.7
				bounce.omni_range = 7.0
				bounce.omni_attenuation = 1.4
				bounce.light_specular = 0.0
				bounce.shadow_enabled = false
				bounce.position = wc + sun_dir * to_floor + Vector3(0, 1.2, 0)
				level_props.add_child(bounce)
		# Debu melayang di dalam berkas
		var dust := GPUParticles3D.new()
		dust.name = "Debu"
		dust.amount = 160 if high else 40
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


func _return_to_main_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
