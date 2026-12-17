extends Node3D

const ZONE_1_SCENE: String = "res://scenes/zone_1_street.tscn"
const MAIN_MENU_SCENE: String = "res://scenes/main_menu.tscn"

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

	troll_zone.body_entered.connect(_on_troll_zone_entered)
	goal_zone.body_entered.connect(_on_goal_zone_entered)
	btn_play_again.pressed.connect(_on_play_again_pressed)
	btn_main_menu.pressed.connect(_on_main_menu_pressed)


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
