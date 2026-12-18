extends Node3D

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")
const MAIN_MENU_SCENE: String = "res://scenes/main_menu.tscn"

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
		omni.light_energy = 1.35
		omni.omni_attenuation = 1.6
		omni.light_specular = 0.25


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
	LevelPropKit.add_trimmed_wall(level_props, Vector3(0.0, 1.6, 7.2), Vector3(15.1, 3.2, 0.7), wall_cream, 0.0, true)
	LevelPropKit.add_box_mat(level_props, Vector3(0.0, 1.8, 6.72), Vector3(4.2, 3.4, 0.25), LevelPropKit.get_wood_plank_material(Color(0.46, 0.29, 0.16)), false)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(-7.2, 1.6, -2.8), Vector3(0.7, 3.2, 20.7), wall_cream, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(7.2, 1.6, 1.05), Vector3(0.7, 3.2, 13.0), wall_cream, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(2.9, 1.6, -12.8), Vector3(20.9, 3.2, 0.7), wall_cream, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(13.85, 1.6, -5.4), Vector3(14.0, 3.2, 0.7), wall_cream, 0.0, true)

	# Lorong Utara menuju Percabangan 2 Pintu
	LevelPropKit.add_trimmed_wall(level_props, Vector3(13.0, 1.6, -18.9), Vector3(0.7, 3.2, 12.9), wall_mint, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(20.5, 1.6, -10.5), Vector3(0.7, 3.2, 10.8), wall_mint, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(20.5, 1.6, -30.45), Vector3(0.7, 3.2, 14.2), wall_mint, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(16.75, 1.6, -37.2), Vector3(8.2, 3.2, 0.7), wall_mint, 0.0, true)

	# Kamar Tidur Jebakan Buntu (Pintu Kanan)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(26.5, 1.6, -14.2), Vector3(12.9, 3.2, 0.7), wall_peach, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(26.5, 1.6, -25.2), Vector3(12.9, 3.2, 0.7), wall_peach, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(32.6, 1.6, -19.7), Vector3(0.7, 3.2, 11.7), wall_peach, 0.0, true)

	# Dapur (Pintu Kiri: x = -9.5 .. +13.0, z = -25.0 .. -37.2)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(1.75, 1.6, -25.0), Vector3(23.2, 3.2, 0.7), wall_mint, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(-9.5, 1.6, -31.1), Vector3(0.7, 3.2, 12.9), wall_mint, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(5.4, 1.6, -37.2), Vector3(16.5, 3.2, 0.7), wall_mint, 0.0, true)

	# Koridor pendek ke Ruang Keluarga (tersambung rapat di kedua sudut!)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(-9.5, 1.6, -40.35), Vector3(0.7, 3.2, 7.0), wall_cream, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(-10.0, 1.6, -43.5), Vector3(1.7, 3.2, 0.7), wall_cream, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(-2.2, 1.6, -40.35), Vector3(0.7, 3.2, 7.0), wall_cream, 0.0, true)

	# Ruang Keluarga Akhir
	LevelPropKit.add_trimmed_wall(level_props, Vector3(4.35, 1.6, -43.5), Vector3(13.0, 3.2, 0.7), wall_cream, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(-10.5, 1.6, -53.55), Vector3(0.7, 3.2, 20.8), wall_cream, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(10.5, 1.6, -53.55), Vector3(0.7, 3.2, 20.8), wall_cream, 0.0, true)
	LevelPropKit.add_trimmed_wall(level_props, Vector3(0.0, 1.6, -63.6), Vector3(21.7, 3.2, 0.7), wall_peach, 0.0, true)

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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_main_menu()


func _update_deaths_label(new_deaths: int) -> void:
	deaths_label.text = "Deaths: %d" % new_deaths


func _return_to_main_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
