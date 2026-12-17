extends Node3D

enum State { HIDDEN, POPPING, EXPOSED, RETRACTING }

@export var popup_duration: float = 0.09
@export var stay_up_time: float = 2.2

var _state: State = State.HIDDEN

@onready var trigger_zone: Area3D = $TriggerZone
@onready var cucumber_pivot: Node3D = $CucumberPivot
@onready var hitbox: Area3D = $CucumberPivot/Hitbox
@onready var dirt_particles: CPUParticles3D = $DirtParticles


func _ready() -> void:
	cucumber_pivot.position.y = -1.35
	cucumber_pivot.visible = false
	hitbox.monitoring = false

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
	if _state == State.HIDDEN and _is_player(body):
		_pop_up()


func _on_hitbox_entered(body: Node3D) -> void:
	if (_state == State.POPPING or _state == State.EXPOSED) and _is_player(body):
		_hit_player(body)


func _pop_up() -> void:
	_state = State.POPPING
	set_physics_process(true)
	cucumber_pivot.visible = true
	cucumber_pivot.position.y = -1.2
	cucumber_pivot.scale = Vector3(0.85, 1.15, 0.85)
	hitbox.monitoring = true

	dirt_particles.restart()
	dirt_particles.emitting = true

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(cucumber_pivot, "position:y", 0.62, popup_duration)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(cucumber_pivot, "scale", Vector3.ONE, popup_duration + 0.08)\
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func() -> void:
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

	var tw := create_tween()
	tw.tween_property(cucumber_pivot, "position:y", -1.35, 0.28)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		cucumber_pivot.visible = false
		_state = State.HIDDEN
		for body in trigger_zone.get_overlapping_bodies():
			if _is_player(body):
				_pop_up()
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
