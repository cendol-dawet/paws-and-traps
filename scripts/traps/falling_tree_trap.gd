extends Node3D

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")

enum State { IDLE, SHAKING, FALLING, FALLEN, RISING }

@export var shake_duration: float = 0.12
@export var fall_duration: float = 0.18
@export var linger_hazard_time: float = 1.2
@export var reset_delay: float = 2.8

var _state: State = State.IDLE
var _shake_timer: float = 0.0

@onready var trigger_zone: Area3D = $TriggerZone
@onready var fall_pivot: Node3D = $FallPivot
@onready var fall_hitbox: Area3D = $FallPivot/FallHitbox
@onready var fallen_blocker_col: CollisionShape3D = $FallPivot/FallenBlocker/CollisionShape3D
@onready var impact_particles: CPUParticles3D = $ImpactParticles


func _ready() -> void:
	LevelPropKit.apply_tree_textures(self)
	fall_hitbox.monitoring = false
	impact_particles.emitting = false
	trigger_zone.body_entered.connect(_on_trigger_entered)
	fall_hitbox.body_entered.connect(_on_hitbox_entered)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _state == State.SHAKING:
		_shake_timer += delta
		fall_pivot.rotation.z = sin(_shake_timer * 65.0) * 0.10
		return

	if _state == State.FALLING or (_state == State.FALLEN and fall_hitbox.monitoring):
		for body in fall_hitbox.get_overlapping_bodies():
			if _is_player(body):
				_hit_player(body)
				break


func _on_trigger_entered(body: Node3D) -> void:
	if _state == State.IDLE and _is_player(body) and body.get("is_dead") != true:
		_start_fall_sequence()


func _on_hitbox_entered(body: Node3D) -> void:
	if _state == State.FALLING and _is_player(body):
		_hit_player(body)


func _start_fall_sequence() -> void:
	_state = State.SHAKING
	_shake_timer = 0.0
	set_physics_process(true)

	await get_tree().create_timer(shake_duration).timeout
	if not is_inside_tree():
		return

	_state = State.FALLING
	fall_hitbox.monitoring = true

	var tw := create_tween()
	tw.tween_property(fall_pivot, "rotation:z", -PI * 0.5, fall_duration)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_on_tree_impact)


func _on_tree_impact() -> void:
	if not is_inside_tree():
		return

	# Cek benturan tepat saat pohon menghantam tanah
	for body in fall_hitbox.get_overlapping_bodies():
		if _is_player(body):
			_hit_player(body)
			break

	AudioManager.play_tree_fall()
	impact_particles.restart()
	impact_particles.emitting = true

	_state = State.FALLEN
	# Aktifkan penghalang solid & pertahankan hitbox mematikan sejenak saat tergeletak di jalan
	if is_instance_valid(fallen_blocker_col):
		fallen_blocker_col.disabled = false
	await get_tree().create_timer(linger_hazard_time).timeout
	if not is_inside_tree():
		return
	set_physics_process(false)
	fall_hitbox.monitoring = false

	await get_tree().create_timer(maxf(0.4, reset_delay - linger_hazard_time)).timeout
	if not is_inside_tree():
		return

	if is_instance_valid(fallen_blocker_col):
		fallen_blocker_col.disabled = true
	_state = State.RISING
	var tw := create_tween()
	tw.tween_property(fall_pivot, "rotation:z", 0.0, 0.48)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_state = State.IDLE
		for body in trigger_zone.get_overlapping_bodies():
			if _is_player(body) and body.get("is_dead") != true:
				_start_fall_sequence()
				break
	)


func _hit_player(player: Node3D) -> void:
	if player.has_method("hit_by_trap"):
		var fall_world_dir := global_transform.basis.x.normalized()
		player.call("hit_by_trap", fall_world_dir)


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
