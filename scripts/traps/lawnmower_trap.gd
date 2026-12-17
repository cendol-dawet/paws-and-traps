extends Node3D

enum State { IDLE, REVVING, CHARGING, COOLDOWN }

@export var rev_duration: float = 0.14
@export var charge_speed: float = 17.6
@export var charge_distance: float = 12.5
@export var reset_delay: float = 2.6

var _state: State = State.IDLE
var _charge_dir: Vector3 = Vector3.FORWARD
var _traveled: float = 0.0
var _rev_timer: float = 0.0

@onready var trigger_zone: Area3D = $TriggerZone
@onready var mower_carrier: Node3D = $MowerCarrier
@onready var mower_visual: Node3D = $MowerCarrier/MowerVisual
@onready var hitbox: Area3D = $MowerCarrier/Hitbox
@onready var grass_particles: CPUParticles3D = $MowerCarrier/GrassParticles


func _ready() -> void:
	trigger_zone.body_entered.connect(_on_trigger_entered)
	hitbox.body_entered.connect(_on_hitbox_entered)
	grass_particles.emitting = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _state == State.REVVING:
		_rev_timer += delta
		mower_visual.position = Vector3(
			randf_range(-0.07, 0.07),
			absf(sin(_rev_timer * 55.0)) * 0.04,
			randf_range(-0.07, 0.07)
		)
		return

	if _state != State.CHARGING:
		return

	var step := charge_speed * delta
	mower_carrier.global_position += _charge_dir * step
	_traveled += step

	# Efek mesin menderu sedikit memantul saat meluncur ngebut
	mower_visual.position.y = absf(sin(_traveled * 6.0)) * 0.03

	for body in hitbox.get_overlapping_bodies():
		if _is_player(body):
			_hit_player(body)
			break

	if _traveled >= charge_distance:
		_enter_cooldown()


func _on_trigger_entered(body: Node3D) -> void:
	if _state == State.IDLE and _is_player(body):
		_start_rev_and_charge(body)


func _on_hitbox_entered(body: Node3D) -> void:
	if _state == State.CHARGING and _is_player(body):
		_hit_player(body)


func _start_rev_and_charge(target: Node3D) -> void:
	_state = State.REVVING
	set_physics_process(true)
	_rev_timer = 0.0
	_traveled = 0.0

	var to_target := target.global_position - mower_carrier.global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.01:
		_charge_dir = -global_transform.basis.z.normalized()
	else:
		_charge_dir = to_target.normalized()

	# Arahkan bagian depan (-Z) mesin pemotong rumput tepat ke arah kucing
	var target_yaw := atan2(-_charge_dir.x, -_charge_dir.z)
	mower_carrier.global_rotation = Vector3(0.0, target_yaw, 0.0)
	grass_particles.emitting = true

	await get_tree().create_timer(rev_duration).timeout
	if not is_inside_tree():
		return

	mower_visual.position = Vector3.ZERO
	_state = State.CHARGING


func _hit_player(player: Node3D) -> void:
	if player.has_method("hit_by_trap"):
		player.call("hit_by_trap", _charge_dir)


func _enter_cooldown() -> void:
	_state = State.COOLDOWN
	set_physics_process(false)
	grass_particles.emitting = false
	mower_carrier.visible = false
	hitbox.monitoring = false

	await get_tree().create_timer(reset_delay).timeout
	if not is_inside_tree():
		return

	mower_carrier.position = Vector3.ZERO
	mower_carrier.rotation = Vector3.ZERO
	mower_visual.position = Vector3.ZERO
	mower_carrier.visible = true
	hitbox.monitoring = true

	mower_carrier.scale = Vector3(0.75, 1.15, 0.75)
	var tw := create_tween()
	tw.tween_property(mower_carrier, "scale", Vector3.ONE, 0.22)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_state = State.IDLE

	for body in trigger_zone.get_overlapping_bodies():
		if _is_player(body):
			_start_rev_and_charge(body)
			break


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
