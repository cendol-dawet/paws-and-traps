extends Node3D

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")

enum State { HIDDEN, SHOOTING, COOLDOWN }

@export var shoot_speed: float = 23.0
@export var shoot_distance: float = 11.0
@export var reset_delay: float = 2.4

var _state: State = State.HIDDEN
var _traveled: float = 0.0

@onready var trigger_zone: Area3D = $TriggerZone
@onready var rocket_carrier: Node3D = $RocketCarrier
@onready var hitbox: Area3D = $RocketCarrier/Hitbox
@onready var trail_particles: CPUParticles3D = $RocketCarrier/TrailParticles


func _ready() -> void:
	LevelPropKit.apply_tree_textures(self)
	rocket_carrier.visible = false
	rocket_carrier.position = Vector3(-1.8, 0.9, 0.0)
	hitbox.monitoring = false
	trail_particles.emitting = false

	trigger_zone.body_entered.connect(_on_trigger_entered)
	hitbox.body_entered.connect(_on_hitbox_entered)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _state != State.SHOOTING:
		return

	var step := shoot_speed * delta
	rocket_carrier.position.x += step
	_traveled += step

	for body in hitbox.get_overlapping_bodies():
		if _is_player(body):
			_hit_player(body)
			break

	if _traveled >= shoot_distance:
		_enter_cooldown()


func _on_trigger_entered(body: Node3D) -> void:
	if _state == State.HIDDEN and _is_player(body) and body.get("is_dead") != true:
		_launch_tree()


func _on_hitbox_entered(body: Node3D) -> void:
	if _state == State.SHOOTING and _is_player(body):
		_hit_player(body)


func _launch_tree() -> void:
	_state = State.SHOOTING
	set_physics_process(true)
	_traveled = 0.0
	rocket_carrier.position = Vector3(-1.8, 0.9, 0.0)
	rocket_carrier.visible = true
	hitbox.monitoring = true
	trail_particles.emitting = true
	AudioManager.play_tree_fall()


func _enter_cooldown() -> void:
	_state = State.COOLDOWN
	set_physics_process(false)
	trail_particles.emitting = false
	hitbox.monitoring = false
	rocket_carrier.visible = false

	await get_tree().create_timer(reset_delay).timeout
	if not is_inside_tree():
		return

	_state = State.HIDDEN
	for body in trigger_zone.get_overlapping_bodies():
		if _is_player(body) and body.get("is_dead") != true:
			_launch_tree()
			break


func _hit_player(player: Node3D) -> void:
	if player.has_method("hit_by_trap"):
		var world_dir := global_transform.basis.x.normalized()
		player.call("hit_by_trap", world_dir)


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
