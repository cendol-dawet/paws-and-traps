extends Node3D

enum State { IDLE, SLIDING, COOLDOWN }

@export var slide_speed: float = 15.2
@export var slide_distance: float = 11.2
@export var spin_speed: float = 15.0
@export var reset_delay: float = 2.2

var _state: State = State.IDLE
var _traveled: float = 0.0

@onready var trigger_zone: Area3D = $TriggerZone
@onready var chair_carrier: Node3D = $ChairCarrier
@onready var chair_spin: Node3D = $ChairCarrier/ChairSpin
@onready var hitbox: Area3D = $ChairCarrier/Hitbox


func _ready() -> void:
	trigger_zone.body_entered.connect(_on_trigger_entered)
	hitbox.body_entered.connect(_on_hitbox_entered)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _state != State.SLIDING:
		return

	var step := slide_speed * delta
	chair_carrier.position.x += step
	_traveled += step
	chair_spin.rotation.y += spin_speed * delta

	for body in hitbox.get_overlapping_bodies():
		if _is_player(body):
			_hit_player(body)
			break

	if _traveled >= slide_distance:
		_enter_cooldown()


func _on_trigger_entered(body: Node3D) -> void:
	if _state == State.IDLE and _is_player(body):
		_start_sliding()


func _on_hitbox_entered(body: Node3D) -> void:
	if _state == State.SLIDING and _is_player(body):
		_hit_player(body)


func _start_sliding() -> void:
	_state = State.SLIDING
	_traveled = 0.0
	set_physics_process(true)


func _hit_player(player: Node3D) -> void:
	if player.has_method("hit_by_trap"):
		var world_dir := global_transform.basis.x.normalized()
		var away := player.global_position - chair_carrier.global_position
		away.y = 0.0
		player.call("hit_by_trap", (world_dir * 1.2 + away).normalized())


func _enter_cooldown() -> void:
	_state = State.COOLDOWN
	set_physics_process(false)
	chair_carrier.visible = false
	hitbox.monitoring = false

	await get_tree().create_timer(reset_delay).timeout
	if not is_inside_tree():
		return

	chair_carrier.position = Vector3.ZERO
	chair_spin.rotation = Vector3.ZERO
	chair_carrier.visible = true
	hitbox.monitoring = true

	chair_carrier.scale = Vector3(0.75, 1.15, 0.75)
	var tw := create_tween()
	tw.tween_property(chair_carrier, "scale", Vector3.ONE, 0.22)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_state = State.IDLE

	for body in trigger_zone.get_overlapping_bodies():
		if _is_player(body):
			_start_sliding()
			break


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
