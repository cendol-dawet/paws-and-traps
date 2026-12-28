extends Node3D

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")
const WorldLook = preload("res://scripts/visual/world_look.gd")
const NatureScatter = preload("res://scripts/visual/nature_scatter.gd")
const NatureKit = preload("res://scripts/visual/nature_kit.gd")
const MAIN_MENU_SCENE: String = "res://scenes/main_menu.tscn"
const ZONE_3_SCENE: String = "res://scenes/zone_3_house.tscn"

var _zone_completed: bool = false

@onready var directional_light: DirectionalLight3D = $DirectionalLight3D
@onready var grass_mesh: MeshInstance3D = $GroundBody/GrassMesh
@onready var mansion_wall_mesh: MeshInstance3D = $GiantMansionFacade/MainWallBody/WallMesh
@onready var porch_mesh: MeshInstance3D = $GiantMansionFacade/PorchDeck/MeshInstance3D
@onready var step1_mesh: MeshInstance3D = $GiantMansionFacade/PorchStep1/MeshInstance3D
@onready var step2_mesh: MeshInstance3D = $GiantMansionFacade/PorchStep2/MeshInstance3D
@onready var door_mesh: MeshInstance3D = $GiantMansionFacade/GiantFrontDoor
@onready var player_cat: CharacterBody3D = $PlayerCat
@onready var spawn_point: Marker3D = $SpawnPoint
@onready var zone_exit: Area3D = $GiantMansionFacade/ZoneExit
@onready var level_props: Node3D = $LevelProps
@onready var deaths_label: Label = $HUD/TopLeftBar/DeathsCard/DeathsLabel
@onready var btn_menu: Button = $HUD/TopLeftBar/BtnMenu


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	GameManager.current_scene_path = "res://scenes/zone_2_garden.tscn"
	GameManager.initial_spawn_pos = spawn_point.global_position

	# Pencahayaan & atmosfer sore terpadu (visual saja)
	WorldLook.apply_outdoor($WorldEnvironment, directional_light)

	# Terapkan tekstur lembut & upgrade fasad GiantMansionFacade agar realistis
	grass_mesh.material_override = LevelPropKit.get_grass_material()
	mansion_wall_mesh.material_override = LevelPropKit.get_wall_plaster_material(Color(0.87, 0.82, 0.73))
	($GiantMansionFacade/MansionRoof as MeshInstance3D).material_override = LevelPropKit.get_roof_tile_material(Color(0.76, 0.34, 0.23))
	var stone_mat := LevelPropKit.get_stone_material(false)
	porch_mesh.material_override = stone_mat
	step1_mesh.material_override = stone_mat
	step2_mesh.material_override = stone_mat
	door_mesh.material_override = LevelPropKit.get_wood_plank_material(Color(0.47, 0.28, 0.15))
	_upgrade_mansion_facade()

	_build_zone_2_environment()
	_build_zone_2_nature()
	_build_menu_language()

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
	zone_exit.body_entered.connect(_on_zone_exit_entered)


func _upgrade_mansion_facade() -> void:
	var facade: Node3D = $GiantMansionFacade
	var stone_dark := LevelPropKit.get_stone_material(true)
	var stone_light := LevelPropKit.get_stone_material(false)
	var wood_trim := LevelPropKit.get_wood_plank_material(Color(0.64, 0.46, 0.29))
	var wood_dark := LevelPropKit.get_wood_plank_material(Color(0.40, 0.24, 0.13))
	var warm_glass := LevelPropKit.get_mat(Color(1.0, 0.87, 0.54), 0.08, 0.22, 0.65)

	# Pondasi batu bawah & corner trim di ujung kiri-kanan fasad mansion
	LevelPropKit.add_box_mat(facade, Vector3(0, 0.55, -4.5), Vector3(28.5, 1.1, 4.4), stone_dark, false)
	for cx in [-14.0, 14.0]:
		LevelPropKit.add_box_mat(facade, Vector3(float(cx), 6.0, -2.5), Vector3(0.55, 12.0, 0.55), stone_light, false)

	# Overhang lisplang atap + talang + cerobong asap bata
	LevelPropKit.add_box_mat(facade, Vector3(0, 11.9, -4.4), Vector3(30.4, 0.42, 6.2), wood_trim, false)
	LevelPropKit.add_box_mat(facade, Vector3(8.5, 15.2, -5.2), Vector3(1.7, 4.2, 1.7), LevelPropKit.get_wall_plaster_material(Color(0.64, 0.33, 0.22)), false)
	LevelPropKit.add_box_mat(facade, Vector3(8.5, 17.4, -5.2), Vector3(2.0, 0.26, 2.0), stone_dark, false)

	# Alas & kepala pilar untuk 4 kolom teras + railing tangga teras kiri-kanan
	for px in [-6.8, -3.5, 3.5, 6.8]:
		var pxf: float = float(px)
		LevelPropKit.add_box_mat(facade, Vector3(pxf, 0.62, 2.2), Vector3(1.22, 0.42, 1.22), stone_light, false)
		LevelPropKit.add_box_mat(facade, Vector3(pxf, 6.62, 2.2), Vector3(1.25, 0.34, 1.25), stone_light, false)
	for rx in [-5.1, 5.1]:
		LevelPropKit.add_box_mat(facade, Vector3(float(rx), 0.72, 4.5), Vector3(0.22, 0.95, 3.4), wood_trim, false)

	# Kusen pintu tebal, panel kayu timbul pada GiantFrontDoor, & 2 lampu dinding teras hangat
	LevelPropKit.add_box_mat(facade, Vector3(0, 3.48, -2.42), Vector3(5.2, 6.3, 0.32), wood_trim, false)
	for dx in [-1.05, 1.05]:
		LevelPropKit.add_box_mat(facade, Vector3(float(dx), 4.6, -2.2), Vector3(1.55, 1.85, 0.08), wood_trim, false, 0.0, false)
		LevelPropKit.add_box_mat(facade, Vector3(float(dx), 2.1, -2.2), Vector3(1.55, 2.05, 0.08), wood_trim, false, 0.0, false)
	for lx in [-3.2, 3.2]:
		LevelPropKit.add_box(facade, Vector3(float(lx), 4.5, -2.35), Vector3(0.26, 0.46, 0.26), Color(0.18, 0.19, 0.22), false, 0.0, 0.4, 0.5, false)
		LevelPropKit.add_sphere(facade, Vector3(float(lx), 4.35, -2.2), 0.18, 0.28, Color(1.0, 0.9, 0.55), 0.2, 1.2, false)

	# Upgrade jendela kiri & kanan (bingkai kayu, mullions, ambang batu, shutters, kaca reflektif hangat)
	($GiantMansionFacade/WindowLeft as MeshInstance3D).material_override = warm_glass
	($GiantMansionFacade/WindowRight as MeshInstance3D).material_override = warm_glass
	for wx in [-8.5, 8.5]:
		var wxf: float = float(wx)
		LevelPropKit.add_box_mat(facade, Vector3(wxf, 4.4, -2.46), Vector3(3.9, 3.65, 0.2), wood_trim, false, 0.0, false)
		LevelPropKit.add_box_mat(facade, Vector3(wxf, 4.4, -2.28), Vector3(3.55, 0.14, 0.1), wood_dark, false, 0.0, false)
		LevelPropKit.add_box_mat(facade, Vector3(wxf, 4.4, -2.28), Vector3(0.14, 3.3, 0.1), wood_dark, false, 0.0, false)
		LevelPropKit.add_box_mat(facade, Vector3(wxf, 2.52, -2.2), Vector3(4.2, 0.28, 0.48), stone_light, false, 0.0, false)
		LevelPropKit.add_box(facade, Vector3(wxf - 2.25, 4.4, -2.36), Vector3(0.55, 3.45, 0.12), Color(0.42, 0.24, 0.16), false, 0.0, 0.75, 0.0, false)
		LevelPropKit.add_box(facade, Vector3(wxf + 2.25, 4.4, -2.36), Vector3(0.55, 3.45, 0.12), Color(0.42, 0.24, 0.16), false, 0.0, 0.75, 0.0, false)


func _build_zone_2_environment() -> void:
	var dark_stone_mat := LevelPropKit.get_stone_material(true)

	# --- 1. JALAN SETAPAK BATU COBBLESTONE / FLAGSTONE TAK BERATURAN DENGAN CELAH TANAH ---
	LevelPropKit.add_cobble_path_batch(level_props, [
		Vector3(0, 0.02, 4.5), Vector3(0, 0.02, 1.8), Vector3(0, 0.02, -1.0),
		Vector3(0, 0.02, -3.8), Vector3(0, 0.02, -6.6), Vector3(-1.8, 0.02, -9.2),
		Vector3(-4.8, 0.02, -9.8), Vector3(-8.0, 0.02, -9.8), Vector3(-11.2, 0.02, -9.8),
		Vector3(-14.2, 0.02, -10.5), Vector3(-16.0, 0.02, -12.5), Vector3(-16.0, 0.02, -15.4),
		# Keluar Air Mancur ke Kanan menuju Checkpoint 2 (-6, -32.5)
		Vector3(-12.5, 0.02, -32.5), Vector3(-9.2, 0.02, -32.5), Vector3(-6.0, 0.02, -32.5),
		# Jalur Tipuan Utara + kelanjutan batu pijakan terbuka di balik gerbang hitam menuju pekarangan mansion!
		Vector3(-8.6, 0.02, -36.0), Vector3(-3.8, 0.02, -36.0),
		Vector3(-6.2, 0.02, -39.5), Vector3(-6.2, 0.02, -43.0), Vector3(-6.2, 0.02, -46.5),
		Vector3(-6.2, 0.02, -49.2), Vector3(-6.2, 0.02, -52.5), Vector3(-6.2, 0.02, -55.8), Vector3(-5.2, 0.02, -59.0),
		# Jalur Memutar Benar (Ke Kanan +X -> Utara -> Ke Kiri ke Teras Rumah z=-70)
		Vector3(-2.5, 0.02, -32.5), Vector3(1.2, 0.02, -32.5), Vector3(4.8, 0.02, -32.5),
		Vector3(8.5, 0.02, -32.5), Vector3(11.8, 0.02, -32.5),
		Vector3(12.0, 0.02, -36.0), Vector3(12.0, 0.02, -39.5), Vector3(12.0, 0.02, -43.0),
		Vector3(12.0, 0.02, -46.5), Vector3(12.0, 0.02, -50.0), Vector3(11.5, 0.02, -53.5),
		Vector3(9.0, 0.02, -56.0), Vector3(5.5, 0.02, -56.0), Vector3(2.0, 0.02, -56.0),
		Vector3(-0.5, 0.02, -58.5), Vector3(0.0, 0.02, -61.5), Vector3(0.0, 0.02, -64.2)
	], 1.32)

	# Plaza Air Mancur di (-16, -24.5)
	LevelPropKit.add_cylinder_mat(level_props, Vector3(-16.0, 0.015, -24.5), 6.4, 6.5, 0.05, dark_stone_mat, false)
	LevelPropKit.add_fountain(level_props, Vector3(-16.0, 0.02, -24.5))

	# --- 2. PAGAR SEMAK TINGGI BERTEKSTUR ANTI-CHEAT (DIPERSEMPIT ~4.2-4.6 UNIT & TERTUTUP RAPAT 100%) ---
	# Koridor Awal dari Gerbang Besi (lebar ~4.8 unit: x = -2.4..+2.4)
	LevelPropKit.add_hedge(level_props, Vector3(-3.2, 1.1, 1.0), Vector3(1.6, 2.2, 16.4))
	LevelPropKit.add_hedge(level_props, Vector3(3.2, 1.1, -2.0), Vector3(1.6, 2.2, 22.4))

	# Belokan Kiri menuju Plaza Air Mancur (lorong sempit ~4.4 unit: z = -12.0..-7.6)
	LevelPropKit.add_hedge(level_props, Vector3(-13.55, 1.1, -6.8), Vector3(22.3, 2.2, 1.6))
	LevelPropKit.add_hedge(level_props, Vector3(-2.7, 1.1, -12.8), Vector3(13.4, 2.2, 1.6))
	LevelPropKit.add_hedge(level_props, Vector3(-23.8, 1.1, -21.85), Vector3(1.8, 2.2, 31.7))
	LevelPropKit.add_hedge(level_props, Vector3(-17.65, 1.1, -36.8), Vector3(14.1, 2.2, 1.8))
	# Tembok semak tinggi sisi kanan air mancur diganti PAGAR KAYU + PEMBATAS TAK TERLIHAT TINGGI (4.5m, 0 celah!)
	LevelPropKit.add_wood_fence(level_props, Vector3(-8.5, 0.0, -20.65), 16.0, 90.0)
	var lake_blocker := StaticBody3D.new()
	lake_blocker.position = Vector3(-8.5, 2.25, -20.65)
	var lake_col := CollisionShape3D.new()
	var lake_box := BoxShape3D.new()
	lake_box.size = Vector3(1.2, 4.5, 17.6)
	lake_col.shape = lake_box
	lake_blocker.add_child(lake_col)
	level_props.add_child(lake_blocker)
	LevelPropKit.add_hedge(level_props, Vector3(3.25, 1.1, -28.4), Vector3(25.3, 2.2, 1.8))

	# Percabangan & Taman Kolam Tengah (tembok semak di balik gerbang hitam Jalur Tipuan DIHAPUS agar terlihat tembus!)
	LevelPropKit.add_hedge(level_props, Vector3(-11.4, 1.1, -43.2), Vector3(1.6, 2.2, 14.6))
	LevelPropKit.add_hedge(level_props, Vector3(-1.45, 1.1, -44.0), Vector3(1.5, 2.2, 16.0), true)
	LevelPropKit.add_hedge(level_props, Vector3(8.8, 1.1, -44.0), Vector3(1.6, 2.2, 16.0), true)
	LevelPropKit.add_hedge(level_props, Vector3(3.7, 1.1, -36.75), Vector3(11.8, 2.2, 1.5), true)
	LevelPropKit.add_hedge(level_props, Vector3(3.7, 1.1, -52.0), Vector3(11.8, 2.2, 1.8))

	# Dinding Timur Jalur Memutar Benar (lorong sempit ~4.5 unit: x = 9.6..14.1) & Halaman Teras Rumah
	LevelPropKit.add_hedge(level_props, Vector3(15.0, 1.1, -44.4), Vector3(1.8, 2.2, 33.8))
	LevelPropKit.add_hedge(level_props, Vector3(11.7, 1.1, -60.4), Vector3(8.4, 2.2, 1.8))
	LevelPropKit.add_hedge(level_props, Vector3(-8.4, 1.1, -62.2), Vector3(1.8, 2.2, 22.2))
	LevelPropKit.add_hedge(level_props, Vector3(8.4, 1.1, -66.4), Vector3(1.8, 2.2, 13.8))

	# --- 3. DEKORASI JALAN TIPUAN MEYAKINKAN (TANPA PAPAN PANAH), KOLAM AIR REALISTIS, & ANTI-CHEAT CELAH POHON ---
	LevelPropKit.add_street_lamp(level_props, Vector3(-9.8, 0.02, -38.5))
	LevelPropKit.add_street_lamp(level_props, Vector3(-2.9, 0.02, -43.0))
	LevelPropKit.add_decoy_gate(level_props, Vector3(-6.4, 0.02, -49.8), 0.0, 9.8)

	# Tutup celah samping pohon & batu pijakan dengan batu taman solid ber-collider agar tidak bisa di-cheat
	for bp in [
		Vector3(-2.1, 0.0, -7.8), Vector3(2.1, 0.0, -7.8),
		Vector3(-22.2, 0.0, -24.0), Vector3(-9.8, 0.0, -25.0),
		Vector3(13.8, 0.0, -47.0), Vector3(10.0, 0.0, -39.5)
	]:
		# collider silinder identik (r 0.72, t 0.9); visual kini batu taman alami
		LevelPropKit.add_garden_boulder(level_props, bp + Vector3(0, 0.45, 0), 0.72, 0.9)

	# Danau Taman Luas di sebelah kanan pagar kayu (terlihat terbuka indah dari plaza air mancur!)
	LevelPropKit.add_garden_lake(level_props, Vector3(1.2, 0.0, -20.6), Vector2(16.5, 12.2))
	LevelPropKit.add_pond(level_props, Vector3(3.6, 0.0, -44.0), 2.3)
	# Pepohonan puffy di seberang timur danau & rumput tepi danau
	for ltp in [Vector3(11.8, 0, -16.0), Vector3(12.2, 0, -22.5), Vector3(10.8, 0, -26.8)]:
		LevelPropKit.add_tree(level_props, ltp, 1.05)
	LevelPropKit.add_grass_tufts_batch(level_props, [
		Vector3(-7.4, 0.02, -16.0), Vector3(-7.4, 0.02, -19.5), Vector3(-7.4, 0.02, -23.5),
		Vector3(-7.4, 0.02, -26.5), Vector3(8.5, 0.02, -15.5), Vector3(9.2, 0.02, -24.5)
	], 1.15)

	LevelPropKit.add_bench(level_props, Vector3(-21.6, 0.02, -17.5), 90.0)
	LevelPropKit.add_bench(level_props, Vector3(-6.2, 0.02, -57.5), 90.0)
	LevelPropKit.add_bench(level_props, Vector3(6.2, 0.02, -62.5), -90.0)

	for sp in [
		Vector3(1.7, 0.18, 4.2), Vector3(-1.7, 0.18, -4.5), Vector3(-20.2, 0.18, -19.5),
		Vector3(13.2, 0.18, -44.5), Vector3(-4.5, 0.18, -49.0), Vector3(5.6, 0.18, -60.0)
	]:
		# batu hias (visual saja, sama seperti bola batu lama)
		var rock := NatureKit.make_model("kay_Rock_2_B", 1.35, sp.x * 0.7 + sp.z, true)
		rock.scale = Vector3(1.45, 0.85, 1.35)
		rock.position = sp - Vector3(0, 0.2, 0)
		level_props.add_child(rock)

	LevelPropKit.add_flowers_batch(level_props, [
		Vector3(-1.8, 0.02, 5.2), Vector3(1.8, 0.02, -1.5), Vector3(-10.5, 0.02, -8.2),
		Vector3(-21.2, 0.02, -28.0), Vector3(-10.8, 0.02, -30.2), Vector3(-9.4, 0.02, -40.5),
		Vector3(-3.2, 0.02, -39.5), Vector3(-9.4, 0.02, -47.2), Vector3(-3.2, 0.02, -47.2),
		Vector3(13.4, 0.02, -37.5), Vector3(13.4, 0.02, -51.5), Vector3(-6.0, 0.02, -63.0),
		Vector3(5.8, 0.02, -58.2)
	])

	# Kelompok helai rumput 3D bergoyang angin (MultiMeshInstance3D hemat draw calls)
	LevelPropKit.add_grass_tufts_batch(level_props, [
		Vector3(-1.9, 0.02, 1.0), Vector3(1.9, 0.02, 1.5), Vector3(1.9, 0.02, -6.5),
		Vector3(-6.5, 0.02, -8.2), Vector3(-13.5, 0.02, -8.2), Vector3(-18.8, 0.02, -14.5),
		Vector3(-21.8, 0.02, -21.5), Vector3(-10.6, 0.02, -19.5), Vector3(-13.5, 0.02, -34.8),
		Vector3(-9.6, 0.02, -44.5), Vector3(-3.2, 0.02, -43.5), Vector3(3.0, 0.02, -30.2),
		Vector3(9.5, 0.02, -30.2), Vector3(10.2, 0.02, -36.5), Vector3(13.4, 0.02, -41.5),
		Vector3(10.2, 0.02, -49.5), Vector3(13.4, 0.02, -55.0), Vector3(6.2, 0.02, -58.5),
		Vector3(-6.2, 0.02, -54.5), Vector3(-6.2, 0.02, -60.5), Vector3(6.0, 0.02, -64.5),
		Vector3(-1.9, 0.02, 4.2), Vector3(1.9, 0.02, -3.5), Vector3(-19.5, 0.02, -26.5),
		Vector3(-9.8, 0.02, -36.5), Vector3(-2.8, 0.02, -46.5), Vector3(-6.4, 0.02, -64.0)
	], 1.12)

	# Pohon cemara berlapis dekorasi di luar batas pagar semak
	for tp in [
		Vector3(-7.5, 0, 1.0), Vector3(7.5, 0, -2.0), Vector3(-27.8, 0, -14.0),
		Vector3(-27.8, 0, -29.0), Vector3(-15.5, 0, -44.0), Vector3(19.2, 0, -35.0),
		Vector3(19.2, 0, -51.0), Vector3(-12.2, 0, -63.0), Vector3(12.2, 0, -65.0)
	]:
		LevelPropKit.add_tree(level_props, tp, 1.0)


func _build_zone_2_nature() -> void:
	# Zona alam utama: taman paling rimbun. Semua dekorasi tanpa collision; jalur batu,
	# area trap & checkpoint otomatis dikosongkan supaya jalur & tanda bahaya tetap jelas.
	NatureScatter.scatter(self, level_props, {
		"seed": 202,
		"bounds": Rect2(Vector2(-32.0, -76.0), Vector2(56.0, 88.0)),
		"spawn": spawn_point.global_position,
		"lawn_density": 0.34,
		"lawn_far_density": 0.12,
		"lawn_band": 36,
		"lawn_open_height": Vector2(0.09, 0.16),
		"lawn_edge_height": Vector2(0.22, 0.4),
		"verge_density": 0.075,
		"verge_max": 0.75,
		"rock_density": 0.004,
		"litter_per_tree": 22,
		"far_tree_count": 40,
		"far_tree_min_band": 8,
		"far_tree_max_band": 60,
		"falling_leaf_emitters": 12,
		"trap_clear_radius": 2.0,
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
		GameManager.advance_to_zone(ZONE_3_SCENE)


func _return_to_main_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


## Bahasa visual menu (visual saja, tanpa collider; gameplay Zone 2 tidak berubah): papan kayu sambutan di awal,
## papan + keset + kotak bunga di teras sebagai tujuan akhir yang terbaca menuju Zone 3.
func _build_menu_language() -> void:
	_menu_board(self, Vector3(-3.0, 1.45, 3.2), 25.0, "TAMAN MANSION\nRumput dipangkas, tanaman pendendam.\nJalan di batu, jangan di air.", true)
	var facade: Node3D = $GiantMansionFacade
	_menu_board(facade, Vector3(3.05, 1.7, -2.18), 0.0, "RUMAH RAKSASA\nPerabot di dalam sedang iri.\nLap kaki dulu, Pus.", false)
	# keset kayu di depan pintu + kotak bunga di kiri-kanan tangga teras
	LevelPropKit.add_box_mat(facade, Vector3(0, 0.435, 0.6), Vector3(2.0, 0.03, 0.9), LevelPropKit.get_fabric_material(Color(0.55, 0.36, 0.2)), false, 0.0, false)
	var wood := LevelPropKit.get_wood_plank_material(Color(0.58, 0.38, 0.22))
	var cols := [Color(0.95, 0.35, 0.45), Color(0.98, 0.85, 0.3), Color(0.95, 0.95, 0.9)]
	for sx in [-1.0, 1.0]:
		var c := Vector3(5.75 * sx, 0.0, 6.3)
		LevelPropKit.add_box_mat(facade, c + Vector3(0, 0.22, 0), Vector3(0.7, 0.44, 1.6), wood, false)
		for i in 6:
			var fp := c + Vector3(-0.15 + 0.3 * float(i % 2), 0.52, -0.6 + 0.24 * float(i))
			LevelPropKit.add_sphere(facade, fp, 0.11, 0.18, cols[i % 3], 0.7, 0.0, false)
			LevelPropKit.add_sphere(facade, fp + Vector3(0, -0.06, 0.08), 0.13, 0.16, Color(0.24, 0.42, 0.16), 0.85, 0.0, false)


func _menu_board(parent: Node3D, pos: Vector3, yaw: float, text: String, post: bool) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = pos
	root.rotation_degrees.y = yaw
	var wood := LevelPropKit.get_wood_plank_material(Color(0.62, 0.42, 0.24))
	var frame := LevelPropKit.get_wood_plank_material(Color(0.36, 0.22, 0.12))
	LevelPropKit.add_box_mat(root, Vector3.ZERO, Vector3(1.32, 0.62, 0.04), frame, false)
	LevelPropKit.add_box_mat(root, Vector3(0, 0, 0.02), Vector3(1.2, 0.5, 0.03), wood, false)
	if post:
		LevelPropKit.add_box_mat(root, Vector3(0, -0.85, -0.03), Vector3(0.09, 1.2, 0.09), frame, false)
	var l := Label3D.new()
	l.text = text
	l.font_size = 30
	l.pixel_size = 0.0034
	l.modulate = Color(0.98, 0.93, 0.8)
	l.outline_modulate = Color(0.3, 0.16, 0.06)
	l.outline_size = 8
	l.width = 340.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = Vector3(0, 0, 0.04)
	root.add_child(l)
