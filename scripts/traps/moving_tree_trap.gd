extends Node3D

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")

enum State { IDLE, CHASE, HEADBUTT, RECOVER, RETURN }

@export var chase_mode: bool = true
@export var chase_speed: float = 3.6
@export var headbutt_range: float = 3.45
@export var headbutt_pitch_deg: float = -70.0
@export var headbutt_duration: float = 0.18
@export var standup_duration: float = 0.25
@export var recover_pause: float = 1.05
@export var max_chase_distance: float = 13.0
@export var return_speed: float = 4.8

var _state: State = State.IDLE
var _move_dir: Vector3 = Vector3.FORWARD
var _state_timer: float = 0.0
var _wobble_time: float = 0.0
var _target_player: Node3D = null
var _has_hit_during_headbutt: bool = false

@onready var trigger_zone: Area3D = $TriggerZone
@onready var tree_carrier: Node3D = $TreeCarrier
@onready var tree_visual: Node3D = $TreeCarrier/TreeVisual
@onready var hitbox: Area3D = $TreeCarrier/TreeVisual/Hitbox
@onready var dirt_trail: CPUParticles3D = $TreeCarrier/DirtTrailParticles
@onready var leaf_particles: CPUParticles3D = $TreeCarrier/LeafParticles


func _ready() -> void:
	LevelPropKit.apply_tree_textures(self)
	trigger_zone.body_entered.connect(_on_trigger_entered)
	hitbox.body_entered.connect(_on_hitbox_entered)
	hitbox.monitoring = false
	dirt_trail.emitting = false
	leaf_particles.emitting = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_state_timer += delta
	_wobble_time += delta

	match _state:
		State.CHASE:
			_process_chase(delta)
		State.HEADBUTT:
			_process_headbutt(delta)
		State.RECOVER:
			_process_recover(delta)
		State.RETURN:
			_process_return(delta)


func _process_chase(delta: float) -> void:
	if not _is_player_valid_in_leash():
		_enter_return()
		return

	var dist_from_start := Vector2(tree_carrier.position.x, tree_carrier.position.z).length()
	if dist_from_start >= max_chase_distance:
		_enter_return()
		return

	var to_p := _target_player.global_position - tree_carrier.global_position
	to_p.y = 0.0
	var dist_to_player := to_p.length()

	if dist_to_player <= headbutt_range:
		_enter_headbutt()
		return

	if dist_to_player > 0.05:
		_move_dir = _move_dir.lerp(to_p.normalized(), 5.5 * delta).normalized()

	var target_yaw := atan2(-_move_dir.x, -_move_dir.z)
	tree_carrier.rotation.y = lerp_angle(tree_carrier.rotation.y, target_yaw, 8.5 * delta)
	tree_carrier.global_position += _move_dir * chase_speed * delta

	# Meluncur pelan dengan goyangan halus + jejak gumpalan tanah di pangkal bawah
	tree_visual.position.y = absf(sin(_wobble_time * 9.5)) * 0.08
	tree_visual.rotation.x = lerpf(tree_visual.rotation.x, -0.06, 6.0 * delta)
	tree_visual.rotation.z = sin(_wobble_time * 9.5) * 0.06


func _process_headbutt(_delta: float) -> void:
	# Berhenti maju, lalu mencondongkan batang tajam ke depan (~70 deg dari pivot y=0) dalam ~0.18 detik
	var t := clampf(_state_timer / headbutt_duration, 0.0, 1.0)
	var ease_t := t * t
	tree_visual.rotation.x = lerpf(0.0, deg_to_rad(headbutt_pitch_deg), ease_t)
	tree_visual.rotation.z = 0.0
	tree_visual.position.y = 0.0

	if not _has_hit_during_headbutt:
		_check_player_hit()

	if _state_timer >= headbutt_duration:
		_enter_recover()


func _process_recover(delta: float) -> void:
	# Memantul tegak kembali dalam ~0.25 detik, lalu diam berhenti sejenak (1.05 detik)
	if _state_timer <= standup_duration:
		var t := clampf(_state_timer / standup_duration, 0.0, 1.0)
		var back_ease := 1.0 - pow(1.0 - t, 3.0)
		tree_visual.rotation.x = lerpf(deg_to_rad(headbutt_pitch_deg), 0.0, back_ease)
	else:
		tree_visual.rotation.x = lerpf(tree_visual.rotation.x, 0.0, 12.0 * delta)

	tree_visual.rotation.z = lerpf(tree_visual.rotation.z, 0.0, 10.0 * delta)
	tree_visual.position.y = lerpf(tree_visual.position.y, 0.0, 10.0 * delta)

	if _state_timer >= standup_duration + recover_pause:
		if _is_player_valid_in_leash():
			var dist_from_start := Vector2(tree_carrier.position.x, tree_carrier.position.z).length()
			if dist_from_start < max_chase_distance:
				_enter_chase()
				return
		_enter_return()


func _process_return(delta: float) -> void:
	tree_visual.rotation.x = lerpf(tree_visual.rotation.x, 0.0, 8.0 * delta)
	tree_visual.rotation.z = lerpf(tree_visual.rotation.z, sin(_wobble_time * 8.0) * 0.04, 8.0 * delta)
	tree_visual.position.y = absf(sin(_wobble_time * 8.0)) * 0.05

	var to_home := -tree_carrier.position
	to_home.y = 0.0
	var dist := to_home.length()
	if dist <= 0.12:
		tree_carrier.position = Vector3.ZERO
		tree_carrier.rotation = Vector3.ZERO
		tree_visual.position = Vector3.ZERO
		tree_visual.rotation = Vector3.ZERO
		dirt_trail.emitting = false
		leaf_particles.emitting = false
		_state = State.IDLE
		set_physics_process(false)
		for body in trigger_zone.get_overlapping_bodies():
			if _is_player(body) and body.get("is_dead") != true:
				_target_player = body
				_enter_chase()
				break
		return

	var step := minf(return_speed * delta, dist)
	var home_dir := to_home / dist
	tree_carrier.position += home_dir * step
	var home_yaw := atan2(-home_dir.x, -home_dir.z)
	tree_carrier.rotation.y = lerp_angle(tree_carrier.rotation.y, home_yaw, 8.0 * delta)


func _enter_chase() -> void:
	_state = State.CHASE
	_state_timer = 0.0
	hitbox.monitoring = false
	dirt_trail.emitting = true
	leaf_particles.emitting = false
	set_physics_process(true)


func _enter_headbutt() -> void:
	_state = State.HEADBUTT
	_state_timer = 0.0
	_has_hit_during_headbutt = false
	# Kunci arah tepat ke posisi kucing saat mulai menyundul
	if is_instance_valid(_target_player):
		var to_p := _target_player.global_position - tree_carrier.global_position
		to_p.y = 0.0
		if to_p.length_squared() > 0.01:
			_move_dir = to_p.normalized()
			tree_carrier.rotation.y = atan2(-_move_dir.x, -_move_dir.z)
	hitbox.monitoring = true
	dirt_trail.restart()
	dirt_trail.emitting = true
	leaf_particles.restart()
	leaf_particles.emitting = true
	AudioManager.play_tree_fall()


func _enter_recover() -> void:
	_state = State.RECOVER
	_state_timer = 0.0
	hitbox.monitoring = false
	dirt_trail.emitting = false
	leaf_particles.emitting = false


func _enter_return() -> void:
	_state = State.RETURN
	_state_timer = 0.0
	hitbox.monitoring = false
	dirt_trail.emitting = true
	leaf_particles.emitting = false
	_target_player = null


func _is_player_valid_in_leash() -> bool:
	if not is_instance_valid(_target_player) or _target_player.get("is_dead") == true:
		return false
	var player_dist_from_start := Vector2(
		_target_player.global_position.x - global_position.x,
		_target_player.global_position.z - global_position.z
	).length()
	return player_dist_from_start <= max_chase_distance + 2.0


func _check_player_hit() -> void:
	for body in hitbox.get_overlapping_bodies():
		if _is_player(body):
			_hit_player(body)
			break


func _on_trigger_entered(body: Node3D) -> void:
	if _state == State.IDLE and _is_player(body) and body.get("is_dead") != true:
		_target_player = body
		var to_p := body.global_position - tree_carrier.global_position
		to_p.y = 0.0
		_move_dir = to_p.normalized() if to_p.length_squared() > 0.01 else Vector3.FORWARD
		_enter_chase()


func _on_hitbox_entered(body: Node3D) -> void:
	if _state == State.HEADBUTT and not _has_hit_during_headbutt and _is_player(body):
		_hit_player(body)


func _hit_player(player: Node3D) -> void:
	_has_hit_during_headbutt = true
	if player.has_method("hit_by_trap"):
		player.call("hit_by_trap", _move_dir.normalized())


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
