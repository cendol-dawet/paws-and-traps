extends Node3D

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")

enum State { HIDDEN, WARNING, POPPING, EXPOSED, RETRACTING }

@export var warning_time: float = 0.12
@export var popup_duration: float = 0.12
@export var stay_up_time: float = 2.5

var _state: State = State.HIDDEN

@onready var trigger_zone: Area3D = $TriggerZone
@onready var tree_carrier: Node3D = $TreeCarrier
@onready var hitbox: Area3D = $TreeCarrier/Hitbox
@onready var dirt_particles: CPUParticles3D = $DirtParticles


func _ready() -> void:
	LevelPropKit.apply_tree_textures(self)
	tree_carrier.position.y = -4.8
	tree_carrier.visible = false
	hitbox.monitoring = false
	dirt_particles.emitting = false

	trigger_zone.body_entered.connect(_on_trigger_entered)
	hitbox.body_entered.connect(_on_hitbox_entered)
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	if _state == State.POPPING or _state == State.EXPOSED:
		for body in hitbox.get_overlapping_bodies():
			if _is_player(body):
				_hit_player(body)
				break


func _on_trigger_entered(body: Node3D) -> void:
	if _state == State.HIDDEN and _is_player(body) and body.get("is_dead") != true:
		_start_warning_and_popup()


func _on_hitbox_entered(body: Node3D) -> void:
	if (_state == State.POPPING or _state == State.EXPOSED) and _is_player(body):
		_hit_player(body)


func _start_warning_and_popup() -> void:
	_state = State.WARNING
	dirt_particles.restart()
	dirt_particles.emitting = true

	await get_tree().create_timer(warning_time).timeout
	if not is_inside_tree():
		return

	_state = State.POPPING
	set_physics_process(true)
	tree_carrier.position.y = -3.4
	tree_carrier.visible = true
	hitbox.monitoring = true
	AudioManager.play_tree_fall()

	var tw := create_tween()
	tw.tween_property(tree_carrier, "position:y", 0.0, popup_duration)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_state = State.EXPOSED
	)

	await get_tree().create_timer(popup_duration + stay_up_time).timeout
	if not is_inside_tree():
		return

	_retract()


func _retract() -> void:
	_state = State.RETRACTING
	set_physics_process(false)
	hitbox.monitoring = false
	dirt_particles.emitting = false

	var tw := create_tween()
	tw.tween_property(tree_carrier, "position:y", -4.8, 0.35)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		tree_carrier.visible = false
		_state = State.HIDDEN
		for body in trigger_zone.get_overlapping_bodies():
			if _is_player(body) and body.get("is_dead") != true:
				_start_warning_and_popup()
				break
	)


func _hit_player(player: Node3D) -> void:
	if player.has_method("hit_by_trap"):
		var away := player.global_position - global_position
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = Vector3(0.0, 0.0, 1.0)
		player.call("hit_by_trap", away.normalized())


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
