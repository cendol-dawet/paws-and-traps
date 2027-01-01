extends Node3D

const ZONE_1_SCENE: String = "res://scenes/zone_1_street.tscn"
const MAIN_MENU_SCENE: String = "res://scenes/main_menu.tscn"
# Tekstur kardus ambientCG Paper005 (CC0); bila tidak ada, material lama di scene dipakai
const PAPER_DIR: String = "res://assets/interior/materials/Paper005/Paper005_2K-JPG_"
const MARKER_COLOR := Color(0.24, 0.15, 0.09) # spidol cokelat tua (bukan merah: merah = bahaya trap)

@export var troll_offset: Vector3 = Vector3(4.2, 0.0, -1.8)
@export var second_troll_offset: Vector3 = Vector3(-4.2, 0.0, 3.8)
@export var max_trolls: int = 1
@export var start_hidden_for_boss: bool = false

var troll_count: int = 0
var _is_trolling: bool = false
var _has_won: bool = false
var _locked_by_boss: bool = false

@onready var box_visual: Node3D = $BoxVisual
@onready var troll_zone: Area3D = $TrollApproachZone
@onready var goal_zone: Area3D = $GoalTouchZone
@onready var confetti_particles: CPUParticles3D = $ConfettiParticles
@onready var confetti_pink: CPUParticles3D = $ConfettiPink
@onready var confetti_cyan: CPUParticles3D = $ConfettiCyan

@onready var troll_toast_layer: CanvasLayer = $TrollToastLayer
@onready var troll_toast_panel: PanelContainer = $TrollToastLayer/CenterContainer/ToastPanel

@onready var victory_layer: CanvasLayer = $VictoryLayer
@onready var victory_card: PanelContainer = $VictoryLayer/DimOverlay/CenterContainer/VictoryCard
@onready var deaths_summary_label: Label = $VictoryLayer/DimOverlay/CenterContainer/VictoryCard/MarginContainer/VBoxContainer/DeathsSummaryLabel
@onready var btn_play_again: Button = $VictoryLayer/DimOverlay/CenterContainer/VictoryCard/MarginContainer/VBoxContainer/ButtonRow/BtnPlayAgain
@onready var btn_main_menu: Button = $VictoryLayer/DimOverlay/CenterContainer/VictoryCard/MarginContainer/VBoxContainer/ButtonRow/BtnMainMenu


func _ready() -> void:
	troll_toast_layer.visible = false
	victory_layer.visible = false
	confetti_particles.emitting = false
	confetti_pink.emitting = false
	confetti_cyan.emitting = false
	_dress_box()

	troll_zone.body_entered.connect(_on_troll_zone_entered)
	goal_zone.body_entered.connect(_on_goal_zone_entered)
	btn_play_again.pressed.connect(_on_play_again_pressed)
	btn_main_menu.pressed.connect(_on_main_menu_pressed)

	if start_hidden_for_boss:
		_locked_by_boss = true
		visible = false
		troll_zone.set_deferred("monitoring", false)
		goal_zone.set_deferred("monitoring", false)


## Dipanggil Bos Roomba Raja saat K.O. (tabrakan ke-3): kardus terlempar mendarat rapi ke lantai!
func activate_from_boss(from_world_pos: Vector3, land_world_pos: Vector3) -> void:
	_locked_by_boss = false
	troll_count = 0
	_is_trolling = true
	visible = true
	global_position = from_world_pos
	box_visual.position = Vector3.ZERO
	troll_zone.set_deferred("monitoring", false)
	goal_zone.set_deferred("monitoring", false)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "global_position:x", land_world_pos.x, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position:z", land_world_pos.z, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position:y", land_world_pos.y, 0.52)
	tw.tween_property(box_visual, "position:y", 2.4, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(box_visual, "rotation:y", deg_to_rad(360.0), 0.52)
	tw.chain().tween_property(box_visual, "position:y", 0.0, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func() -> void:
		box_visual.rotation.y = 0.0
		_is_trolling = false
		troll_zone.set_deferred("monitoring", true)
		goal_zone.set_deferred("monitoring", true)
	)


## Tahap 3 Zone 3: dandanan kardus finish. Semua visual (tanpa collider), anak BoxVisual ikut
## melompat saat troll; key light anak FinishBox ikut pindah. Transform/zona/troll_offset tidak disentuh.
func _dress_box() -> void:
	_apply_cardboard_texture()
	_add_box_decor()
	_add_box_lights()


func _load_tex(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _apply_cardboard_texture() -> void:
	var albedo := _load_tex(PAPER_DIR + "Color.jpg")
	if albedo == null:
		return # fallback: material lama dari finish_box.tscn
	var mats := {}
	for tint_key in ["main", "dark"]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = albedo
		m.albedo_color = Color.WHITE if tint_key == "main" else Color(0.82, 0.76, 0.7)
		m.roughness_texture = _load_tex(PAPER_DIR + "Roughness.jpg")
		m.roughness = 1.0
		var nor := _load_tex(PAPER_DIR + "NormalGL.jpg")
		if nor != null:
			m.normal_enabled = true
			m.normal_texture = nor
			m.normal_scale = 0.7
		# Triplanar lokal: tekstur ikut kardus saat melompat
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.9
		mats[tint_key] = m
	for n in ["WallNorth", "WallSouth", "WallWest", "WallEast"]:
		(box_visual.get_node(n) as MeshInstance3D).material_override = mats["main"]
	for n in ["Floor", "FlapNorth", "FlapSouth", "FlapWest", "FlapEast"]:
		(box_visual.get_node(n) as MeshInstance3D).material_override = mats["dark"]


func _add_box_decor() -> void:
	# Tulisan tangan spidol di sisi selatan (menghadap pemain yang datang dari koridor)
	var label := Label3D.new()
	label.name = "TulisanTangan"
	label.text = "RUMAH\nMEONG"
	label.font_size = 40
	label.pixel_size = 0.0042
	label.modulate = MARKER_COLOR
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	label.line_spacing = -6.0
	label.position = Vector3(-0.12, 0.44, 0.745)
	label.rotation_degrees.z = 5.0
	box_visual.add_child(label)
	# Jejak kaki kucing kecil berjalan menyamping di bawah tulisan
	var ink := StandardMaterial3D.new()
	ink.albedo_color = MARKER_COLOR
	ink.roughness = 0.9
	var prints := [Vector2(-0.5, 0.13), Vector2(-0.22, 0.2), Vector2(0.36, 0.14), Vector2(0.58, 0.22)]
	for p in prints:
		var pv: Vector2 = p
		_add_paw(ink, Vector3(pv.x, pv.y, 0.743))
	# Selimut rajut tebal menggunung di dalam lalu menjuntai keluar di bibir barat (terlihat dari
	# luar kardus), plus bola benang besar di bibir & satu lagi menggelinding di lantai. Tanpa collider.
	var blanket_mat := SoftShapes.fabric(Color(0.9, 0.62, 0.5), 0.35)
	var mound := SoftShapes.rounded_box(Vector3(1.2, 0.3, 1.16), 0.13, Vector3(0, 0.1, 0), 0.03, 7.0, 0.0, 6.0, 1.7)
	var b := SoftShapes.mesh_instance(box_visual, mound, blanket_mat, Vector3(0.0, 0.42, -0.04), Vector3(0, 8.0, 0))
	b.name = "Selimut"
	# Bagian yang tersampir di atas dinding barat (x -0.7, puncak dinding 0.65)
	var over := SoftShapes.rounded_box(Vector3(0.24, 0.1, 0.78), 0.05, Vector3(0, 0.02, 0), 0.01, 8.0)
	SoftShapes.mesh_instance(box_visual, over, blanket_mat, Vector3(-0.68, 0.68, -0.12), Vector3(0, 0, -8.0))
	var hang := SoftShapes.rounded_box(Vector3(0.05, 0.42, 0.74), 0.024, Vector3.ZERO, 0.0, 5.0, 0.025, 9.0, 0.6)
	SoftShapes.mesh_instance(box_visual, hang, blanket_mat, Vector3(-0.79, 0.47, -0.12), Vector3(0, 0, -4.0))
	# Rumbai di ujung bawah selimut
	var fringe := SoftShapes.plain(Color(0.86, 0.82, 0.72), 0.95)
	for i in 7:
		var f := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = 0.012
		fm.bottom_radius = 0.006
		fm.height = 0.09
		fm.radial_segments = 6
		fm.rings = 1
		f.mesh = fm
		f.material_override = fringe
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.position = Vector3(-0.79, 0.22, -0.44 + 0.105 * i)
		box_visual.add_child(f)
	_add_yarn(Vector3(0.42, 0.66, 0.42), 0.17, Color(0.92, 0.66, 0.26)).name = "BolaBenang"
	_add_yarn(Vector3(1.05, 0.12, 0.85), 0.12, Color(0.78, 0.82, 0.9))


## Bola benang: bola inti + lilitan torus tipis berorientasi acak + ekor benang terurai
func _add_yarn(pos: Vector3, radius: float, col: Color) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	box_visual.add_child(root)
	var core_mat := SoftShapes.fabric(col.darkened(0.08), 0.12)
	var wrap_mat := SoftShapes.plain(col.lightened(0.06), 0.9)
	var core := SphereMesh.new()
	core.radius = radius * 0.94
	core.height = radius * 1.88
	SoftShapes.mesh_instance(root, core, core_mat, Vector3.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(radius * 1000.0)
	for i in 9:
		var tm := TorusMesh.new()
		tm.inner_radius = radius * 0.93
		tm.outer_radius = radius * 1.0
		tm.rings = 28
		tm.ring_segments = 5
		var rot := Vector3(rng.randf_range(0, 180), rng.randf_range(0, 180), rng.randf_range(0, 180))
		SoftShapes.mesh_instance(root, tm, wrap_mat, Vector3.ZERO, rot, false)
	# Ekor benang melengkung di lantai/bibir kardus
	for k in 4:
		var seg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.008
		cm.bottom_radius = 0.008
		cm.height = 0.14
		cm.radial_segments = 5
		cm.rings = 1
		seg.mesh = cm
		seg.material_override = wrap_mat
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg.position = Vector3(-radius - 0.06 - 0.12 * k, -radius + 0.01, 0.03 * sin(k * 1.7))
		seg.rotation_degrees = Vector3(0, k * 22.0, 90.0)
		root.add_child(seg)
	return root


## Satu tapak (bantalan + 4 jari) dari silinder pipih yang menempel di dinding sisi +Z
func _add_paw(mat: Material, center: Vector3) -> void:
	var parts := [[Vector2(0.0, 0.0), 0.04], [Vector2(-0.05, 0.05), 0.016], [Vector2(-0.018, 0.068), 0.016],
		[Vector2(0.018, 0.068), 0.016], [Vector2(0.05, 0.05), 0.016]]
	for part in parts:
		var off: Vector2 = part[0]
		var r: float = part[1]
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.004
		cm.radial_segments = 12
		cm.rings = 1
		cm.material = mat
		mi.mesh = cm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.rotation_degrees.x = 90.0
		mi.position = center + Vector3(off.x, off.y, 0.0)
		box_visual.add_child(mi)


func _add_box_lights() -> void:
	# Cahaya hangat kecil di dalam kardus (tanpa bayangan), ikut melompat bersama BoxVisual
	var inner := OmniLight3D.new()
	inner.name = "CahayaDalam"
	inner.light_color = Color(1.0, 0.68, 0.38)
	inner.light_energy = 2.2
	inner.omni_range = 2.2
	inner.shadow_enabled = false
	inner.position = Vector3(0.0, 0.9, 0.2)
	box_visual.add_child(inner)
	# Key light lebar dari arah jendela timur ruang akhir: kardus jadi titik paling terang
	var key := SpotLight3D.new()
	key.name = "KeyLightKardus"
	key.light_color = Color(1.0, 0.70, 0.42) # sesi cahaya sore: senada matahari rendah
	key.light_energy = 13.0
	key.spot_range = 13.0
	key.spot_angle = 15.0
	key.spot_angle_attenuation = 1.6
	key.spot_attenuation = 0.6
	key.light_specular = 0.3
	key.shadow_enabled = QualityPreset.detect() == QualityPreset.Preset.HIGH
	var from := Vector3(6.5, 5.6, 1.6)
	key.transform = Transform3D(Basis.looking_at(Vector3(0.0, 0.35, 0.0) - from, Vector3.UP), from)
	add_child(key)


func _on_troll_zone_entered(body: Node3D) -> void:
	if _locked_by_boss or troll_count >= max_trolls or _is_trolling or _has_won:
		return
	if _is_player(body) and body.get("is_dead") != true:
		_trigger_final_troll()


func _on_goal_zone_entered(body: Node3D) -> void:
	if _locked_by_boss or troll_count < max_trolls or _is_trolling or _has_won:
		return
	if _is_player(body) and body.get("is_dead") != true:
		_trigger_victory(body)


func _trigger_final_troll() -> void:
	var offset_to_use := troll_offset if troll_count == 0 else second_troll_offset
	troll_count += 1
	_is_trolling = true
	AudioManager.play_troll()
	var toast_lbl := troll_toast_panel.get_node_or_null("Label") as Label
	if toast_lbl != null:
		toast_lbl.text = "EITS! Hampir aja!" if troll_count == 1 else "EITS! Kena tipu lagi!"
	_show_troll_toast()

	var start_pos := global_position
	var end_pos := start_pos + offset_to_use

	# Lompat & geser cepat sejauh ~5.0 unit menggunakan Tween
	var move_tw := create_tween()
	move_tw.set_parallel(true)
	move_tw.tween_property(self, "global_position:x", end_pos.x, 0.36)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move_tw.tween_property(self, "global_position:z", end_pos.z, 0.36)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move_tw.tween_property(box_visual, "position:y", 1.55, 0.17)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	move_tw.tween_property(box_visual, "rotation:y", deg_to_rad(360.0), 0.36)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	move_tw.chain().tween_property(box_visual, "position:y", 0.0, 0.19)\
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	move_tw.chain().tween_callback(func() -> void:
		box_visual.rotation.y = 0.0
		_is_trolling = false
		if troll_count >= max_trolls:
			for b in goal_zone.get_overlapping_bodies():
				if _is_player(b) and b.get("is_dead") != true:
					_trigger_victory(b)
					break
	)


func _show_troll_toast() -> void:
	troll_toast_layer.visible = true
	troll_toast_panel.pivot_offset = troll_toast_panel.size * 0.5
	troll_toast_panel.scale = Vector2(0.7, 0.7)
	troll_toast_panel.modulate = Color(1, 1, 1, 0)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(troll_toast_panel, "modulate:a", 1.0, 0.16)
	tw.tween_property(troll_toast_panel, "scale", Vector2.ONE, 0.24)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(1.3)
	tw.chain().tween_property(troll_toast_panel, "modulate:a", 0.0, 0.28)
	tw.chain().tween_callback(func() -> void: troll_toast_layer.visible = false)


func _trigger_victory(player: Node3D) -> void:
	_has_won = true
	troll_toast_layer.visible = false
	# Bug lama: Final_Roomba masih jalan & "membunuh" kucing di kardus. Bekukan semua trap dulu.
	GameManager.freeze_all_traps()

	# Kunci kontrol pemain dan dudukkan kucing dengan nyaman di dalam kardus
	if "controls_locked" in player:
		player.set("controls_locked", true)
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	player.global_position = global_position + Vector3(0.0, 0.22, 0.0)

	AudioManager.play_victory()
	confetti_particles.restart()
	confetti_particles.emitting = true
	confetti_pink.restart()
	confetti_pink.emitting = true
	confetti_cyan.restart()
	confetti_cyan.emitting = true

	if GameManager.fish_total > 0:
		deaths_summary_label.text = "Total Deaths: %d   |   Total Ikan: %d/%d" % [GameManager.deaths, GameManager.fish_collected, GameManager.fish_total]
	else:
		deaths_summary_label.text = "Total Deaths: %d" % GameManager.deaths
	victory_layer.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	victory_card.pivot_offset = victory_card.size * 0.5
	victory_card.scale = Vector2(0.75, 0.75)
	victory_card.modulate = Color(1, 1, 1, 0)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(victory_card, "modulate:a", 1.0, 0.28)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(victory_card, "scale", Vector2.ONE, 0.36)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	btn_play_again.grab_focus()


func _on_play_again_pressed() -> void:
	GameManager.reset_progress()
	get_tree().change_scene_to_file(ZONE_1_SCENE)


func _on_main_menu_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
