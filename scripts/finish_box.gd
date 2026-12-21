extends Node3D

const ZONE_1_SCENE: String = "res://scenes/zone_1_street.tscn"
const MAIN_MENU_SCENE: String = "res://scenes/main_menu.tscn"
# Tekstur kardus ambientCG Paper005 (CC0); bila tidak ada, material lama di scene dipakai
const PAPER_DIR: String = "res://assets/interior/materials/Paper005/Paper005_2K-JPG_"
const MARKER_COLOR := Color(0.24, 0.15, 0.09) # spidol cokelat tua (bukan merah: merah = bahaya trap)

@export var troll_offset: Vector3 = Vector3(4.2, 0.0, -1.8)
@export var second_troll_offset: Vector3 = Vector3(-4.2, 0.0, 3.8)
@export var max_trolls: int = 2

var troll_count: int = 0
var _is_trolling: bool = false
var _has_won: bool = false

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
	# Selimut terlipat + bola benang di atas bantal (tanpa collider)
	var blanket_mat := StandardMaterial3D.new()
	blanket_mat.albedo_color = Color(0.46, 0.6, 0.58)
	blanket_mat.roughness = 0.95
	for i in range(2):
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.95, 0.06, 0.62 - 0.16 * i)
		bm.material = blanket_mat
		b.mesh = bm
		b.position = Vector3(0.12, 0.25 + 0.06 * i, -0.22 + 0.05 * i)
		b.rotation_degrees = Vector3(0.0, 14.0, 2.0)
		b.name = "Selimut"
		box_visual.add_child(b)
	var yarn := MeshInstance3D.new()
	var ym := SphereMesh.new()
	ym.radius = 0.13
	ym.height = 0.26
	var yarn_mat := StandardMaterial3D.new()
	yarn_mat.albedo_color = Color(0.86, 0.68, 0.3)
	yarn_mat.roughness = 0.9
	ym.material = yarn_mat
	yarn.mesh = ym
	yarn.name = "BolaBenang"
	yarn.position = Vector3(-0.36, 0.35, 0.3)
	box_visual.add_child(yarn)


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
	inner.light_color = Color(1.0, 0.78, 0.5)
	inner.light_energy = 0.8
	inner.omni_range = 1.5
	inner.shadow_enabled = false
	inner.position = Vector3(0.0, 0.55, 0.0)
	box_visual.add_child(inner)
	# Key light lebar dari arah jendela timur ruang akhir: kardus jadi titik paling terang
	var key := SpotLight3D.new()
	key.name = "KeyLightKardus"
	key.light_color = Color(1.0, 0.84, 0.62)
	key.light_energy = 6.0
	key.spot_range = 13.0
	key.spot_angle = 12.0
	key.spot_angle_attenuation = 1.6
	key.spot_attenuation = 0.6
	key.light_specular = 0.3
	key.shadow_enabled = QualityPreset.detect() == QualityPreset.Preset.HIGH
	var from := Vector3(6.5, 5.6, 1.6)
	key.transform = Transform3D(Basis.looking_at(Vector3(0.0, 0.35, 0.0) - from, Vector3.UP), from)
	add_child(key)


func _on_troll_zone_entered(body: Node3D) -> void:
	if troll_count >= max_trolls or _is_trolling or _has_won:
		return
	if _is_player(body) and body.get("is_dead") != true:
		_trigger_final_troll()


func _on_goal_zone_entered(body: Node3D) -> void:
	if troll_count < max_trolls or _is_trolling or _has_won:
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
