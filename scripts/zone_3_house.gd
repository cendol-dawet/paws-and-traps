extends Node3D

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")
const MAIN_MENU_SCENE: String = "res://scenes/main_menu.tscn"

# Tahap 1 "tutup langit" (docs/RENCANA_ZONE_3.md K3): semuanya visual, collider dinding tetap 3.2 m.
const WALL_VISUAL_TOP: float = 8.0 # puncak Dinding_Visual (y dunia)
const DOOR_HEAD_Y: float = 6.3 # kusen pintu raksasa (2.1 m nyata x 3)
const CEILING_THICK: float = 0.45
const ROOF_THICK: float = 0.6
const WALL_THICK: float = 0.7
const INDOOR_LIGHT_Y: float = 7.2 # di bawah plafon 8 m
const INDOOR_LIGHT_ENERGY: float = 3.6
const INDOOR_LIGHT_ATTENUATION: float = 1.0
const INDOOR_AMBIENT_ENERGY: float = 1.0 # baseline WorldLook indoor 0.48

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

	# Suhu warna & tonemap diselaraskan dengan sore di luar (perabot belum diganti di fase ini)
	preload("res://scripts/visual/world_look.gd").apply_indoor($WorldEnvironment, directional_light)

	# Lantai kayu bergaris (wood planks) bertekstur NoiseTexture2D + bump normal
	wood_floor_mesh.material_override = LevelPropKit.get_wood_floor_material()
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
		# luminans kucing di spawn tetap Ãƒâ€šÃ‚Â±15% dari baseline (sebelum: energi 1.35, atenuasi 1.6)
		omni.light_energy = INDOOR_LIGHT_ENERGY
		omni.omni_attenuation = INDOOR_LIGHT_ATTENUATION
		omni.light_specular = 0.25
	# Ambient warna interior sedikit dinaikkan (Environment indoor hanya dipakai Zone 3; nilai absolut, idempoten)
	var env: Environment = $WorldEnvironment.environment
	if env != null:
		env.ambient_light_energy = INDOOR_AMBIENT_ENERGY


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
	LevelPropKit.add_trimmed_wall(level_props, Vector3(0.0, 1.6, 7.2), Vector3(15.1, 3.2, 0.7), wall_cream, 0.0, true, WALL_VISUAL_TOP)
	# Daun pintu teras (visual) setinggi kusen pintu raksasa 6.3 m
	LevelPropKit.add_box_mat(level_props, Vector3(0.0, DOOR_HEAD_Y * 0.5, 6.72), Vector3(4.2, DOOR_HEAD_Y, 0.25), LevelPropKit.get_wood_plank_material(Color(0.46, 0.29, 0.16)), false)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(-7.2, 1.6, -2.8), Vector3(0.7, 3.2, 20.7), wall_cream, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(7.2, 1.6, 1.05), Vector3(0.7, 3.2, 13.0), wall_cream, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(2.9, 1.6, -12.8), Vector3(20.9, 3.2, 0.7), wall_cream, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(13.85, 1.6, -5.4), Vector3(14.0, 3.2, 0.7), wall_cream, 0.0, true, WALL_VISUAL_TOP)

	# Lorong Utara menuju Percabangan 2 Pintu
	LevelPropKit.add_trimmed_wall(level_props, Vector3(13.0, 1.6, -18.9), Vector3(0.7, 3.2, 12.9), wall_mint, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(20.5, 1.6, -10.5), Vector3(0.7, 3.2, 10.8), wall_mint, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(20.5, 1.6, -30.45), Vector3(0.7, 3.2, 14.2), wall_mint, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(16.75, 1.6, -37.2), Vector3(8.2, 3.2, 0.7), wall_mint, 0.0, true, WALL_VISUAL_TOP)

	# Kamar Tidur Jebakan Buntu (Pintu Kanan)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(26.5, 1.6, -14.2), Vector3(12.9, 3.2, 0.7), wall_peach, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(26.5, 1.6, -25.2), Vector3(12.9, 3.2, 0.7), wall_peach, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(32.6, 1.6, -19.7), Vector3(0.7, 3.2, 11.7), wall_peach, 0.0, true, WALL_VISUAL_TOP)

	# Dapur (Pintu Kiri: x = -9.5 .. +13.0, z = -25.0 .. -37.2)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(1.75, 1.6, -25.0), Vector3(23.2, 3.2, 0.7), wall_mint, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(-9.5, 1.6, -31.1), Vector3(0.7, 3.2, 12.9), wall_mint, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(5.4, 1.6, -37.2), Vector3(16.5, 3.2, 0.7), wall_mint, 0.0, true, WALL_VISUAL_TOP)

	# Koridor pendek ke Ruang Keluarga (tersambung rapat di kedua sudut!)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(-9.5, 1.6, -40.35), Vector3(0.7, 3.2, 7.0), wall_cream, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(-10.0, 1.6, -43.5), Vector3(1.7, 3.2, 0.7), wall_cream, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(-2.2, 1.6, -40.35), Vector3(0.7, 3.2, 7.0), wall_cream, 0.0, true, WALL_VISUAL_TOP)

	# Ruang Keluarga Akhir
	LevelPropKit.add_trimmed_wall(level_props, Vector3(4.35, 1.6, -43.5), Vector3(13.0, 3.2, 0.7), wall_cream, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(-10.5, 1.6, -53.55), Vector3(0.7, 3.2, 20.8), wall_cream, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(10.5, 1.6, -53.55), Vector3(0.7, 3.2, 20.8), wall_cream, 0.0, true, WALL_VISUAL_TOP)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(0.0, 1.6, -63.6), Vector3(21.7, 3.2, 0.7), wall_peach, 0.0, true, WALL_VISUAL_TOP)

	# Detail dinding interior: bingkai lukisan & jendela indoor bergorden
	LevelPropKit.add_wall_painting(level_props, Vector3(-6.8, 2.0, -3.0), 90.0, Color(0.36, 0.62, 0.78))
	LevelPropKit.add_wall_painting(level_props, Vector3(-2.2, 2.0, -12.4), 0.0, Color(0.86, 0.56, 0.36))
	LevelPropKit.add_wall_painting(level_props, Vector3(16.8, 2.0, -36.8), 0.0, Color(0.42, 0.68, 0.54))
	LevelPropKit.add_wall_painting(level_props, Vector3(0.0, 2.1, -63.2), 0.0, Color(0.84, 0.52, 0.38))
	LevelPropKit.add_indoor_window(level_props, Vector3(-9.1, 1.9, -31.0), 90.0, Color(0.92, 0.88, 0.78))
	LevelPropKit.add_indoor_window(level_props, Vector3(-10.1, 1.9, -55.0), 90.0, Color(0.82, 0.76, 0.66))
	LevelPropKit.add_indoor_window(level_props, Vector3(10.1, 1.9, -55.0), -90.0, Color(0.82, 0.76, 0.66))

	# --- 3. PERABOTAN RAKSASA DETAIL (RAPAT MENEMPEL DINDING TANPA CELAH ANTI-CHEAT!) ---
	# Ruang Tamu: Sofa & TV menempel rapat ke dinding kiri/kanan + pot penutup celah samping
	LevelPropKit.add_sofa(level_props, Vector3(-5.55, 0.0, -3.0), Vector3(6.2, 2.5, 2.6), Color(0.84, 0.42, 0.34), 90.0)
	LevelPropKit.add_tv_stand(level_props, Vector3(6.05, 0.0, -2.5), -90.0)
	LevelPropKit.add_coffee_table(level_props, Vector3(-1.2, 0.0, -3.0), Vector3(2.8, 1.0, 1.8))
	LevelPropKit.add_bookshelf(level_props, Vector3(2.8, 0.0, -11.75), 0.0)
	LevelPropKit.add_indoor_plant(level_props, Vector3(-6.1, 0.0, 0.8))
	LevelPropKit.add_floor_lamp(level_props, Vector3(-6.2, 0.0, 5.6))
	LevelPropKit.add_indoor_plant(level_props, Vector3(6.1, 0.0, 1.0))
	LevelPropKit.add_indoor_plant(level_props, Vector3(6.1, 0.0, 5.6))
	LevelPropKit.add_floor_lamp(level_props, Vector3(19.4, 0.0, -6.4))

	# Kamar Tidur Jebakan Buntu (kasur & rak buku rapat ke dinding)
	LevelPropKit.add_bed(level_props, Vector3(29.55, 0.0, -19.7), -90.0)
	LevelPropKit.add_bookshelf(level_props, Vector3(24.0, 0.0, -24.15), 0.0)
	LevelPropKit.add_indoor_plant(level_props, Vector3(31.4, 0.0, -15.3))

	# Dapur: Konter & kulkas MENEMPEL RAPAT 100% ke dinding belakang (-25.35) & Toaster rapat ke depan lemari!
	LevelPropKit.add_kitchen_counter_with_sink(level_props, Vector3(1.6, 0.0, -25.9), 14.2, counter_blue)
	# Tatakan rendah terbuka menempel langsung di depan lemari dapur (-26.65) untuk Toaster1 & Toaster2
	LevelPropKit.add_box_mat(level_props, Vector3(7.2, 0.08, -27.1), Vector3(1.4, 0.16, 1.3), LevelPropKit.get_wood_plank_material(), false, 0.0, false)
	LevelPropKit.add_box_mat(level_props, Vector3(-3.8, 0.08, -27.1), Vector3(1.4, 0.16, 1.3), LevelPropKit.get_wood_plank_material(), false, 0.0, false)

	LevelPropKit.add_fridge(level_props, Vector3(10.6, 0.0, -26.15), 180.0)
	# Meja makan lebih dekat ke tengah dapur untuk mempersempit jalur di depan Toaster!
	LevelPropKit.add_dining_set(level_props, Vector3(4.4, 0.0, -33.2))
	LevelPropKit.add_indoor_plant(level_props, Vector3(-8.4, 0.0, -26.2))

	# Ruang Keluarga & Sudut Kamar Tidur Akhir (ganti sofa biru dengan tempat tidur + 2 nakas berlampu rapat dinding!)
	LevelPropKit.add_bed(level_props, Vector3(-7.45, 0.0, -54.5), 90.0)
	LevelPropKit.add_nightstand_with_lamp(level_props, Vector3(-9.4, 0.0, -50.6), 90.0)
	LevelPropKit.add_nightstand_with_lamp(level_props, Vector3(-9.4, 0.0, -58.4), 90.0)
	LevelPropKit.add_tv_stand(level_props, Vector3(9.35, 0.0, -54.5), -90.0)
	LevelPropKit.add_coffee_table(level_props, Vector3(5.6, 0.0, -46.8), Vector3(2.8, 1.0, 2.0))
	LevelPropKit.add_bookshelf(level_props, Vector3(-4.8, 0.0, -62.55), 0.0)
	LevelPropKit.add_bookshelf(level_props, Vector3(4.8, 0.0, -62.55), 0.0)
	LevelPropKit.add_floor_lamp(level_props, Vector3(-9.4, 0.0, -62.2))
	LevelPropKit.add_indoor_plant(level_props, Vector3(9.3, 0.0, -62.2))
	# 2 Pijakan rendah aman (ottoman) di sisi karpet untuk memancing/menggocek Roomba!
	LevelPropKit.add_ottoman(level_props, Vector3(-4.2, 0.0, -52.5), Color(0.84, 0.64, 0.34))
	LevelPropKit.add_ottoman(level_props, Vector3(4.2, 0.0, -56.4), Color(0.76, 0.48, 0.38))

	_build_ceiling_and_highwalls()


## Tahap 1: header di atas tiap pintu (6.3ÃƒÂ¢Ã¢â€šÂ¬Ã¢â‚¬Å“8 m) + kusen kayu, plafon per ruangan (y 8 m), dan atap
## shadow-only menutup seluruh denah. Semua tanpa collision; Dinding_Visual dibuat di add_trimmed_wall.
func _build_ceiling_and_highwalls() -> void:
	var wood := LevelPropKit.get_wood_plank_material(Color(0.42, 0.27, 0.16))
	var header_mat := LevelPropKit.get_wall_plaster_material(Color(0.87, 0.81, 0.71))

	# Celah pintu dari tata letak dinding: [sumbu dinding, koordinat garis dinding, ujung celah a, ujung celah b]
	# "z" = dinding membujur sepanjang Z (garis x = c); "x" = dinding melintang sepanjang X (garis z = c)
	var doorways: Array = [
		["z", 7.2, -12.45, -5.45], # ruang tamu -> lorong
		["z", 20.5, -23.35, -15.9], # lorong -> kamar jebakan (pintu kanan)
		["z", 13.0, -36.85, -25.35], # lorong -> dapur (pintu kiri)
		["x", -37.2, -9.15, -2.85], # dapur -> koridor
		["x", -43.5, -9.15, -2.15], # koridor -> ruang akhir
	]
	var head_h := WALL_VISUAL_TOP - DOOR_HEAD_Y
	var face := WALL_THICK * 0.5 + 0.04 # pusat kusen 0.08 m di depan muka dinding
	for d in doorways:
		var along_z: bool = d[0] == "z"
		var c: float = d[1]
		var a: float = d[2]
		var b: float = d[3]
		var mid := (a + b) * 0.5
		var gap := b - a
		# Header plester setebal dinding, pas selebar celah (tanpa tumpang-tindih ÃƒÂ¢Ã¢â‚¬Â Ã¢â‚¬â„¢ tanpa z-fighting)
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
	LevelPropKit.add_sphere(level_props, Vector3(1.7, 3.0, 6.52), 0.11, 0.22, Color(0.78, 0.62, 0.3), 0.35, 0.8, false)

	# Plafon per ruangan: footprint sampai sumbu luar dinding (+0.35 m), bawah tepat di y 8 m
	var ceil_mat := LevelPropKit.get_wall_plaster_material(Color(0.93, 0.9, 0.84))
	var ceil_y := WALL_VISUAL_TOP + CEILING_THICK * 0.5
	var rooms: Array = [
		[Vector2(0.0, -2.8), Vector2(15.1, 20.7)], # ruang tamu
		[Vector2(13.85, -9.1), Vector2(14.0, 8.1)], # lorong (kaki L timur-barat)
		[Vector2(16.75, -25.35), Vector2(8.2, 24.4)], # lorong utara
		[Vector2(26.55, -19.7), Vector2(12.8, 11.7)], # kamar jebakan
		[Vector2(1.75, -31.1), Vector2(23.2, 12.9)], # dapur
		[Vector2(-5.85, -40.35), Vector2(8.0, 7.0)], # koridor
		[Vector2(0.0, -53.55), Vector2(21.7, 20.8)], # ruang akhir
	]
	for r in rooms:
		var rc: Vector2 = r[0]
		var rs: Vector2 = r[1]
		LevelPropKit.add_box_mat(level_props, Vector3(rc.x, ceil_y, rc.y), Vector3(rs.x, CEILING_THICK, rs.y), ceil_mat, false, 0.0, true).name = "Plafon"

	# Atap shadow-only seluas lantai (68 x 90, pusat FloorBody) agar sambungan panel tidak membocorkan matahari
	var roof := MeshInstance3D.new()
	roof.name = "Atap_ShadowOnly"
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(68.0, ROOF_THICK, 90.0)
	roof.mesh = roof_mesh
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	roof.position = Vector3(10.0, WALL_VISUAL_TOP + CEILING_THICK + 0.05 + ROOF_THICK * 0.5, -28.0)
	level_props.add_child(roof)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_main_menu()


func _update_deaths_label(new_deaths: int) -> void:
	deaths_label.text = "Deaths: %d" % new_deaths


func _return_to_main_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
