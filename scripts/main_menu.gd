extends Node3D

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")
const WorldLook = preload("res://scripts/visual/world_look.gd")
const NatureKit = preload("res://scripts/visual/nature_kit.gd")
const NatureScatter = preload("res://scripts/visual/nature_scatter.gd")
const DecorTree = preload("res://scripts/visual/decor_tree.gd")
const PlayerCatScene = preload("res://scenes/player_cat.tscn")

@onready var btn_new_game: Button = $UILayer/LeftMenuColumn/SignButtons/Slot1/BtnNewGame
@onready var btn_continue: Button = $UILayer/LeftMenuColumn/SignButtons/Slot2/BtnContinue
@onready var btn_select_cp: Button = $UILayer/LeftMenuColumn/SignButtons/Slot3/BtnSelectCheckpoint
@onready var btn_settings: Button = $UILayer/LeftMenuColumn/SignButtons/Slot4/BtnSettings
@onready var btn_quit: Button = $UILayer/LeftMenuColumn/SignButtons/Slot5/BtnQuit

@onready var settings_panel: PanelContainer = $UILayer/SettingsPanel
@onready var volume_slider: HSlider = $UILayer/SettingsPanel/MarginContainer/VBoxContainer/VolumeSlider
@onready var volume_value_label: Label = $UILayer/SettingsPanel/MarginContainer/VBoxContainer/VolumeRow/VolumeValueLabel
@onready var btn_back_settings: Button = $UILayer/SettingsPanel/MarginContainer/VBoxContainer/BtnBackSettings

@onready var checkpoint_panel: PanelContainer = $UILayer/CheckpointPanel
@onready var checkpoint_list: VBoxContainer = $UILayer/CheckpointPanel/MarginContainer/VBoxContainer/ScrollContainer/CheckpointList
@onready var btn_back_cp: Button = $UILayer/CheckpointPanel/MarginContainer/VBoxContainer/BtnBackCP

@onready var directional_light: DirectionalLight3D = $DirectionalLight3D
@onready var menu_camera: Camera3D = $MenuCamera
@onready var trees_root: Node3D = $Environment3D/Trees

var _breeze_time: float = 0.0
var _cam_base_pos := Vector3(0.15, 1.85, 5.4)
var _cam_look_target := Vector3(0.1, 1.25, -4.5)
var _idle_cat_visual: Node3D = null
var _idle_cat_tail: Node3D = null
var _idle_cat_head: Node3D = null
var _idle_cat_body: Node3D = null
var _sign_base_x: Dictionary = {}
var _sign_base_rot: Dictionary = {}


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	settings_panel.visible = false
	checkpoint_panel.visible = false

	WorldLook.apply_outdoor($WorldEnvironment, directional_light)
	menu_camera.global_position = _cam_base_pos
	menu_camera.look_at(_cam_look_target, Vector3.UP)
	menu_camera.current = true
	menu_camera.make_current()

	_upgrade_menu_visuals()
	_spawn_idle_menu_cat()

	var has_save := GameManager.has_save_file()
	if has_save:
		GameManager.load_progress()

	btn_continue.disabled = not has_save
	btn_select_cp.disabled = GameManager.unlocked_checkpoints.is_empty()

	volume_slider.value = GameManager.master_volume
	_update_volume_label(GameManager.master_volume)

	btn_new_game.pressed.connect(_on_new_game_pressed)
	btn_continue.pressed.connect(_on_continue_pressed)
	btn_select_cp.pressed.connect(_on_select_checkpoint_pressed)
	btn_settings.pressed.connect(_on_settings_pressed)
	btn_quit.pressed.connect(_on_quit_pressed)
	volume_slider.value_changed.connect(_on_volume_changed)
	btn_back_settings.pressed.connect(_on_back_settings_pressed)
	btn_back_cp.pressed.connect(_on_back_cp_pressed)

	# Pasang kemiringan bergantian ala papan petunjuk kayu & animasi hover interaktif
	var sign_configs := [
		[btn_new_game, -2.0],
		[btn_continue, 1.7],
		[btn_select_cp, -1.5],
		[btn_settings, 1.9],
		[btn_quit, -1.6],
	]
	for cfg in sign_configs:
		_setup_wooden_sign_button(cfg[0], cfg[1])

	btn_new_game.grab_focus()


func _setup_wooden_sign_button(btn: Button, tilt_deg: float) -> void:
	await get_tree().process_frame
	if not is_instance_valid(btn):
		return
	btn.pivot_offset = btn.size * 0.5
	btn.rotation_degrees = tilt_deg
	_sign_base_x[btn] = btn.position.x
	_sign_base_rot[btn] = tilt_deg

	var on_enter := func() -> void:
		if btn.disabled:
			return
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(btn, "scale", Vector2(1.06, 1.06), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "position:x", float(_sign_base_x[btn]) + 12.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "rotation_degrees", 0.0, 0.14)

	var on_exit := func() -> void:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "position:x", float(_sign_base_x[btn]), 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "rotation_degrees", float(_sign_base_rot[btn]), 0.16)

	btn.mouse_entered.connect(on_enter)
	btn.mouse_exited.connect(on_exit)
	btn.focus_entered.connect(on_enter)
	btn.focus_exited.connect(on_exit)


func _process(delta: float) -> void:
	_breeze_time += delta

	# Goyangan pohon halus tertiup angin sore
	if is_instance_valid(trees_root):
		var idx := 0
		for tree in trees_root.get_children():
			if tree is Node3D:
				(tree as Node3D).rotation.z = sin(_breeze_time * 1.5 + float(idx) * 1.1) * 0.02
				idx += 1

	# Animasi kamera melayang pelan (subtle camera sway)
	var sway_x := sin(_breeze_time * 0.42) * 0.14
	var sway_y := cos(_breeze_time * 0.34) * 0.05
	var sway_z := sin(_breeze_time * 0.28) * 0.08
	menu_camera.global_position = _cam_base_pos + Vector3(sway_x, sway_y, sway_z)
	menu_camera.look_at(_cam_look_target + Vector3(sway_x * 0.2, 0.0, 0.0), Vector3.UP)

	# Animasi idle kucing duduk manis di depan jalan setapak batu
	if is_instance_valid(_idle_cat_visual):
		if is_instance_valid(_idle_cat_tail):
			_idle_cat_tail.rotation.y = sin(_breeze_time * 3.2) * 0.38
		if is_instance_valid(_idle_cat_head):
			_idle_cat_head.rotation.y = sin(_breeze_time * 0.9) * 0.22
			_idle_cat_head.rotation.x = sin(_breeze_time * 1.5) * 0.05
		if is_instance_valid(_idle_cat_body):
			_idle_cat_body.position.y = 0.21 + sin(_breeze_time * 2.8) * 0.008


func _clear_node_owners(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_clear_node_owners(child)


func _spawn_idle_menu_cat() -> void:
	var temp_cat := PlayerCatScene.instantiate()
	var vis := temp_cat.get_node_or_null("VisualRoot") as Node3D
	if vis != null:
		temp_cat.remove_child(vis)
		_clear_node_owners(vis)
		$Environment3D.add_child(vis)
		# Duduk manis & menonjol di jalan setapak batu kanan-depan menghadap kamera (ala Panel 01)
		vis.position = Vector3(1.42, 0.05, 1.75)
		vis.rotation_degrees = Vector3(0.0, 170.0, 0.0)
		vis.scale = Vector3.ONE * 1.45
		_idle_cat_visual = vis
		_idle_cat_body = vis.get_node_or_null("BodyPivot") as Node3D
		_idle_cat_head = vis.get_node_or_null("BodyPivot/HeadPivot") as Node3D
		_idle_cat_tail = vis.get_node_or_null("BodyPivot/TailPivot") as Node3D
		_add_cat_rim_light(vis)
	temp_cat.free()


## Rim light oranye dari belakang-kanan kucing (matahari rendah di balik kucing) + fill lembut depan.
## Pakai render layer 20 + light_cull_mask: hanya mesh kucing yang terkena, latar tidak berubah.
const CAT_LIGHT_LAYER: int = 1 << 19
func _add_cat_rim_light(vis: Node3D) -> void:
	for g in vis.find_children("*", "VisualInstance3D", true, false):
		(g as VisualInstance3D).layers |= CAT_LIGHT_LAYER
	var rim := DirectionalLight3D.new()
	rim.name = "RimKucing"
	rim.light_color = Color(1.0, 0.66, 0.36)
	rim.light_energy = 5.0
	rim.light_specular = 1.0
	rim.shadow_enabled = false
	rim.light_cull_mask = CAT_LIGHT_LAYER
	rim.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	# Menghadap kamera (+Z) dari atas-kanan-belakang kucing
	rim.rotation_degrees = Vector3(-25.0, 125.0, 0.0)
	add_child(rim)
	var fill := DirectionalLight3D.new()
	fill.name = "FillKucing"
	fill.light_color = Color(1.0, 0.86, 0.72)
	fill.light_energy = 0.5
	fill.light_specular = 0.3
	fill.shadow_enabled = false
	fill.light_cull_mask = CAT_LIGHT_LAYER
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill.rotation_degrees = Vector3(-15.0, -10.0, 0.0)
	add_child(fill)


func _upgrade_menu_visuals() -> void:
	var env_root: Node3D = $Environment3D
	($Environment3D/GrassGround as MeshInstance3D).material_override = LevelPropKit.get_grass_material()
	($Environment3D/GrassGround as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Sembunyikan jalan aspal, trotoar, & pagar beton lama agar latar bersih seperti halaman taman hangat Panel 01
	for hide_name in [
		"FrontRoad", "SidewalkNear", "SidewalkFar", "FenceLeft", "FenceRight",
		"GatePillarLeft", "GatePillarRight", "MailboxPost", "MailboxTop",
		"StonePath", "Bush1", "Bush2", "Bush3"
	]:
		var n := env_root.get_node_or_null(hide_name)
		if n is Node3D:
			(n as Node3D).visible = false
	for node in env_root.get_children():
		if node is MeshInstance3D and (node.name.begins_with("LawnStripe") or node.name.begins_with("RoadDash")):
			(node as MeshInstance3D).visible = false

	var stone_mat := LevelPropKit.get_stone_material(false)
	var stone_dark := LevelPropKit.get_stone_material(true)
	var wood_dark := LevelPropKit.get_wood_plank_material(Color(0.46, 0.28, 0.15))
	var wood_trim := LevelPropKit.get_wood_plank_material(Color(0.88, 0.84, 0.76))
	var roof_mat := LevelPropKit.get_roof_tile_material(Color(0.56, 0.34, 0.22))

	# --- 1. JALAN SETAPAK BATU MELENGKUNG (COBBLESTONE) DARI DEPAN MENUJU TERAS RUMAH ---
	LevelPropKit.add_cobble_path_batch(env_root, [
		Vector3(0.45, 0.02, 4.4), Vector3(0.95, 0.02, 3.2), Vector3(1.38, 0.02, 2.0),
		Vector3(1.52, 0.02, 0.8), Vector3(1.22, 0.02, -0.4), Vector3(0.65, 0.02, -1.55),
		Vector3(0.08, 0.02, -2.65), Vector3(-0.3, 0.02, -3.7)
	], 1.28)

	# --- 2. RUMAH COZY TENGAH-BELAKANG DENGAN TERAS BERATAP, PILAR KREM, & JENDELA BERCAHAYA HANGAT ---
	var house: Node3D = $Environment3D/SuburbanHouse
	($Environment3D/SuburbanHouse/HouseBody as MeshInstance3D).material_override = LevelPropKit.get_wall_plaster_material(Color(0.91, 0.85, 0.74))
	($Environment3D/SuburbanHouse/HouseRoof as MeshInstance3D).material_override = roof_mat
	($Environment3D/SuburbanHouse/FrontDoor as MeshInstance3D).material_override = wood_dark

	# Pondasi batu bawah & corner trim di 4 sudut rumah
	LevelPropKit.add_box_mat(house, Vector3(0, 0.3, 0), Vector3(8.75, 0.6, 6.45), stone_dark, false)
	for cx in [-4.25, 4.25]:
		for cz in [-3.1, 3.1]:
			LevelPropKit.add_box_mat(house, Vector3(float(cx), 2.1, float(cz)), Vector3(0.28, 4.2, 0.28), wood_trim, false)

	# Teras beratap depan (dek teras, 2 anak tangga batu, 2 pilar krem, railing samping, & atap teras)
	LevelPropKit.add_box_mat(house, Vector3(0, 0.22, 4.1), Vector3(3.4, 0.44, 2.0), stone_mat, false)
	LevelPropKit.add_box_mat(house, Vector3(0, 0.08, 5.25), Vector3(2.5, 0.16, 0.65), stone_mat, false)
	LevelPropKit.add_box_mat(house, Vector3(0, 3.12, 4.15), Vector3(3.8, 0.22, 2.25), wood_trim, false)
	LevelPropKit.add_box_mat(house, Vector3(0, 3.42, 4.15), Vector3(3.9, 0.42, 2.35), roof_mat, false)
	for px in [-1.52, 1.52]:
		var pxf: float = float(px)
		LevelPropKit.add_box_mat(house, Vector3(pxf, 1.72, 4.9), Vector3(0.22, 2.65, 0.22), wood_trim, false)
		LevelPropKit.add_box_mat(house, Vector3(pxf, 0.85, 4.0), Vector3(0.12, 0.12, 1.8), wood_trim, false)
		LevelPropKit.add_box_mat(house, Vector3(pxf, 0.62, 4.0), Vector3(0.1, 0.45, 1.7), wood_trim, false)

	# Kusen pintu tebal, panel kayu timbul, gagang kuningan, & lampu lentera teras hangat
	LevelPropKit.add_box_mat(house, Vector3(0, 1.48, 3.1), Vector3(1.64, 2.52, 0.16), wood_trim, false)
	($Environment3D/SuburbanHouse/FrontDoor as MeshInstance3D).position = Vector3(0, 1.4, 3.12)
	LevelPropKit.add_box_mat(house, Vector3(0, 1.92, 3.22), Vector3(0.92, 0.72, 0.04), wood_trim, false, 0.0, false)
	LevelPropKit.add_box_mat(house, Vector3(0, 0.96, 3.22), Vector3(0.92, 0.78, 0.04), wood_trim, false, 0.0, false)
	LevelPropKit.add_sphere(house, Vector3(0.45, 1.35, 3.25), 0.07, 0.14, Color(1.0, 0.84, 0.25), 0.22, 0.2, false)
	# Lampu dinding teras kanan pintu
	LevelPropKit.add_box(house, Vector3(1.12, 2.15, 3.16), Vector3(0.16, 0.28, 0.16), Color(0.2, 0.18, 0.16), false, 0.0, 0.4, 0.5, false)
	LevelPropKit.add_sphere(house, Vector3(1.12, 2.08, 3.24), 0.12, 0.2, Color(1.0, 0.9, 0.5), 0.18, 1.4, false)

	# Overhang lisplang atap & cerobong asap bata
	LevelPropKit.add_box_mat(house, Vector3(0, 4.18, 0), Vector3(9.4, 0.26, 7.0), wood_trim, false)
	LevelPropKit.add_box_mat(house, Vector3(2.6, 6.1, -0.8), Vector3(0.98, 2.2, 0.98), LevelPropKit.get_wall_plaster_material(Color(0.68, 0.34, 0.24)), false)
	LevelPropKit.add_box_mat(house, Vector3(2.6, 7.26, -0.8), Vector3(1.18, 0.16, 1.18), stone_dark, false)

	# Jendela lantai bawah + jendela loteng atas bercahaya kuning hangat
	var warm_glass := LevelPropKit.get_mat(Color(1.0, 0.86, 0.46), 0.1, 0.2, 0.92)
	for wx in [-2.65, 2.65]:
		var wxf: float = float(wx)
		LevelPropKit.add_box_mat(house, Vector3(wxf, 2.15, 3.1), Vector3(1.85, 1.6, 0.14), wood_trim, false, 0.0, false)
		LevelPropKit.add_box_mat(house, Vector3(wxf, 2.15, 3.16), Vector3(1.56, 1.32, 0.06), warm_glass, false, 0.0, false)
		LevelPropKit.add_box_mat(house, Vector3(wxf, 2.15, 3.2), Vector3(1.58, 0.08, 0.06), wood_dark, false, 0.0, false)
		LevelPropKit.add_box_mat(house, Vector3(wxf, 2.15, 3.2), Vector3(0.08, 1.34, 0.06), wood_dark, false, 0.0, false)
		LevelPropKit.add_box_mat(house, Vector3(wxf, 1.32, 3.24), Vector3(2.04, 0.14, 0.26), stone_mat, false, 0.0, false)
	# Jendela loteng kecil di atas atap depan
	LevelPropKit.add_box_mat(house, Vector3(0.0, 5.15, 2.2), Vector3(1.15, 1.05, 0.16), wood_trim, false, 0.0, false)
	LevelPropKit.add_box_mat(house, Vector3(0.0, 5.15, 2.26), Vector3(0.88, 0.8, 0.08), warm_glass, false, 0.0, false)

	# Pot bunga terakota cantik di kiri-kanan tangga teras & tepi kiri depan
	LevelPropKit.add_planter_pot(env_root, Vector3(-2.1, 0.02, -2.5))
	LevelPropKit.add_planter_pot(env_root, Vector3(1.6, 0.02, -2.4))
	LevelPropKit.add_planter_pot(env_root, Vector3(-2.4, 0.02, 1.6))

	# --- 3. PAGAR KAYU HANGAT, SEMAK RINDANG, & POHON PINUS BERLAPIS MEMBINGKAI KIRI-KANAN ---
	LevelPropKit.add_wood_fence(env_root, Vector3(6.8, 0.0, -4.8), 11.0, 0.0)
	LevelPropKit.add_wood_fence(env_root, Vector3(-7.6, 0.0, -4.8), 9.0, 0.0)
	LevelPropKit.add_hedge(env_root, Vector3(0.0, 0.9, -15.5), Vector3(36.0, 1.8, 2.0))

	# Semak bulat rimbun KayKit di tepi pagar kanan & kiri (+ semak berbunga Quaternius)
	var bush_models := ["kay_Bush_1_E", "kay_Bush_1_D", "kay_Bush_1_C", "kay_Bush_1_F", "quat_Bush_Common_Flowers"]
	var bush_spots := [
		[Vector3(3.8, 0.0, -3.8), 1.15], [Vector3(4.9, 0.0, -1.8), 1.0], [Vector3(3.4, 0.0, -0.2), 0.95],
		[Vector3(-3.8, 0.0, -3.5), 1.1], [Vector3(-4.2, 0.0, -0.5), 0.42]
	]
	for i in range(bush_spots.size()):
		var bm: String = bush_models[i % bush_models.size()]
		var bush := NatureKit.make_model(bm, float(bush_spots[i][1]), float(i) * 1.9, true)
		bush.position = bush_spots[i][0]
		env_root.add_child(bush)

	# Pohon pinus berlapis menonjol di sisi kanan & kiri (membingkai rumah & langit senja)
	var tree_transforms: Array[Array] = [
		[Vector3(4.3, 0, -0.8), 1.32],
		[Vector3(6.8, 0, -6.2), 1.25],
		[Vector3(3.4, 0, -7.8), 1.12],
		[Vector3(-4.6, 0, -1.6), 1.25],
		[Vector3(-6.8, 0, -7.5), 1.3],
		[Vector3(-10.2, 0, -10.5), 1.4],
		[Vector3(10.5, 0, -9.5), 1.4],
		[Vector3(-1.5, 0, -14.2), 1.35],
		[Vector3(5.2, 0, -14.0), 1.38],
	]
	for old_t in trees_root.get_children():
		old_t.queue_free()
	# Pohon dekor prosedural (sama dengan Zone 1: batang, cabang, gugus daun bercelah), posisi tetap
	for i in range(tree_transforms.size()):
		var td: Array = tree_transforms[i]
		DecorTree.build(trees_root, td[0], 5.6 * float(td[1]), i * 5 + 3)

	# Helai rumput 3D bergoyang angin & bunga di sekitar jalan batu & sudut bawah
	LevelPropKit.add_grass_tufts_batch(env_root, [
		Vector3(2.8, 0.02, 2.6), Vector3(3.3, 0.02, 1.2), Vector3(2.6, 0.02, -0.3),
		Vector3(2.2, 0.02, -1.8), Vector3(-0.3, 0.02, 2.4), Vector3(-1.2, 0.02, 0.9),
		Vector3(-1.8, 0.02, -0.8), Vector3(-2.6, 0.02, 2.8), Vector3(0.1, 0.02, 0.2),
		Vector3(3.6, 0.02, -2.5), Vector3(-3.0, 0.02, -2.0), Vector3(2.9, 0.02, 3.6)
	], 1.15)
	LevelPropKit.add_flowers_batch(env_root, [
		Vector3(2.6, 0.02, 0.4), Vector3(-1.5, 0.02, 0.1), Vector3(2.2, 0.02, -2.8),
		Vector3(-2.5, 0.02, -1.4)
	])

	# Rumput halaman, bunga tepi pagar, batu kecil, daun gugur & pohon latar (sama dengan zona main)
	NatureScatter.scatter(self, env_root, {
		"seed": 7,
		"bounds": Rect2(Vector2(-22.0, -22.0), Vector2(44.0, 30.0)),
		"spawn": Vector3(1.0, 0.0, 2.6),
		"lawn_density": 0.42,
		"lawn_far_density": 0.2,
		"lawn_band": 60,
		"lawn_open_height": Vector2(0.10, 0.18),
		"verge_density": 0.09,
		"rock_density": 0.006,
		"far_tree_count": 10,
		"far_tree_builder": func(p: Vector3, _yaw: float, sc: float) -> void:
			DecorTree.build(env_root, p, 5.8 * sc, absi(int(p.x * 13.0) + int(p.z * 7.0) * 3), true),
		"far_tree_min_band": 6,
		"falling_leaf_emitters": 6,
		"extra_clear_circles": [Vector3(1.42, 0.7, 1.75), Vector3(0.15, 1.6, 5.0)],
	})


func _on_new_game_pressed() -> void:
	GameManager.reset_progress()
	get_tree().change_scene_to_file(GameManager.DEFAULT_SCENE_PATH)


func _on_continue_pressed() -> void:
	if not GameManager.load_progress():
		return
	if not GameManager.unlocked_checkpoints.is_empty():
		_open_checkpoint_panel()
	else:
		var target_scene := GameManager.current_scene_path
		if not ResourceLoader.exists(target_scene):
			target_scene = GameManager.DEFAULT_SCENE_PATH
		get_tree().change_scene_to_file(target_scene)


func _on_select_checkpoint_pressed() -> void:
	GameManager.load_progress()
	_open_checkpoint_panel()


func _open_checkpoint_panel() -> void:
	settings_panel.visible = false
	checkpoint_panel.visible = true
	_populate_checkpoint_list()


func _populate_checkpoint_list() -> void:
	for child in checkpoint_list.get_children():
		child.queue_free()

	var latest_btn := _create_cp_button("Lanjutkan Posisi Terakhir")
	latest_btn.pressed.connect(func() -> void:
		var target_scene := GameManager.current_scene_path
		if not ResourceLoader.exists(target_scene):
			target_scene = GameManager.DEFAULT_SCENE_PATH
		get_tree().change_scene_to_file(target_scene)
	)
	checkpoint_list.add_child(latest_btn)

	for cp in GameManager.unlocked_checkpoints:
		var cp_id := str(cp.get("id", ""))
		var cp_label := str(cp.get("label", cp_id))
		var b := _create_cp_button(cp_label)
		b.pressed.connect(func() -> void:
			var scene_path := GameManager.select_checkpoint_by_id(cp_id)
			if not ResourceLoader.exists(scene_path):
				scene_path = GameManager.DEFAULT_SCENE_PATH
			get_tree().change_scene_to_file(scene_path)
		)
		checkpoint_list.add_child(b)


func _create_cp_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 17)
	btn.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84, 1))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.72, 1))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.96, 0.72, 1))
	btn.add_theme_stylebox_override("normal", btn_new_game.get_theme_stylebox("normal"))
	btn.add_theme_stylebox_override("hover", btn_new_game.get_theme_stylebox("hover"))
	btn.add_theme_stylebox_override("pressed", btn_new_game.get_theme_stylebox("pressed"))
	btn.add_theme_stylebox_override("focus", btn_new_game.get_theme_stylebox("focus"))
	return btn


func _on_back_cp_pressed() -> void:
	checkpoint_panel.visible = false
	btn_continue.grab_focus()


func _on_settings_pressed() -> void:
	checkpoint_panel.visible = false
	settings_panel.visible = not settings_panel.visible
	if settings_panel.visible:
		volume_slider.grab_focus()


func _on_back_settings_pressed() -> void:
	settings_panel.visible = false
	btn_settings.grab_focus()


func _on_volume_changed(value: float) -> void:
	GameManager.set_master_volume(value)
	_update_volume_label(value)


func _update_volume_label(value: float) -> void:
	volume_value_label.text = "%d%%" % int(round(value * 100.0))


func _on_quit_pressed() -> void:
	get_tree().quit()
