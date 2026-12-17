extends CharacterBody3D

@export var move_speed: float = 5.4
@export var acceleration: float = 22.0
@export var friction: float = 20.0
@export var jump_velocity: float = 5.6
@export var rotation_speed: float = 14.0
@export var camera_follow_speed: float = 12.0
@export var pivot_height: float = 0.7
@export var spring_length: float = 3.9
@export var default_pitch_deg: float = -16.0
@export var mouse_sensitivity: float = 0.22
@export var key_turn_speed: float = 115.0

var is_dead: bool = false
var controls_locked: bool = false
var anim_time: float = 0.0
var idle_time: float = 0.0

var _base_body_y: float = 0.23
var _push_velocity: Vector3 = Vector3.ZERO
var _shake_time: float = 0.0
var _shake_duration: float = 0.35
var _shake_intensity: float = 0.0
var _respawn_grace: float = 0.0
var _falling_into_pit: bool = false
var _cam_yaw_deg: float = 0.0
var _cam_pitch_deg: float = -16.0

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visual_root: Node3D = $VisualRoot
@onready var body_pivot: Node3D = $VisualRoot/BodyPivot
@onready var head_pivot: Node3D = $VisualRoot/BodyPivot/HeadPivot
@onready var tail_pivot: Node3D = $VisualRoot/BodyPivot/TailPivot
@onready var leg_fl: Node3D = $VisualRoot/LegFL
@onready var leg_fr: Node3D = $VisualRoot/LegFR
@onready var leg_bl: Node3D = $VisualRoot/LegBL
@onready var leg_br: Node3D = $VisualRoot/LegBR
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera_3d: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var hit_particles: CPUParticles3D = $HitParticles
@onready var run_dust_particles: CPUParticles3D = $RunDustParticles
@onready var jump_dust_particles: CPUParticles3D = $JumpDustParticles


func _ready() -> void:
	add_to_group("player")
	_base_body_y = body_pivot.position.y
	_cam_pitch_deg = default_pitch_deg
	camera_pivot.top_level = true
	spring_arm.spring_length = spring_length
	spring_arm.add_excluded_object(get_rid())
	camera_3d.fov = 58.0
	camera_3d.current = true
	camera_3d.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	snap_camera()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if controls_locked:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		_cam_yaw_deg -= mm.relative.x * mouse_sensitivity
		_cam_pitch_deg = clampf(_cam_pitch_deg - mm.relative.y * mouse_sensitivity, -44.0, 6.0)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func snap_camera() -> void:
	if is_instance_valid(camera_pivot):
		camera_pivot.global_position = global_position + Vector3(0.0, pivot_height, 0.0)
		camera_pivot.rotation_degrees = Vector3(0.0, _cam_yaw_deg, 0.0)
	if is_instance_valid(spring_arm):
		spring_arm.spring_length = spring_length
		spring_arm.rotation_degrees = Vector3(_cam_pitch_deg, 0.0, 0.0)
	if is_instance_valid(camera_3d):
		camera_3d.fov = 58.0
		camera_3d.position = Vector3.ZERO
		camera_3d.rotation = Vector3.ZERO
		camera_3d.h_offset = 0.0
		camera_3d.v_offset = 0.0


func hit_by_trap(knockback_dir: Vector3 = Vector3.UP) -> void:
	if is_dead or _respawn_grace > 0.0:
		return

	is_dead = true
	_push_velocity = Vector3.ZERO
	run_dust_particles.emitting = false
	trigger_camera_shake(0.42, 0.38)
	AudioManager.play_hit()

	if is_instance_valid(hit_particles):
		hit_particles.restart()
		hit_particles.emitting = true

	# Jika jebakan menjatuhkan kucing ke bawah (mis. lubang got Vector3.DOWN)
	if knockback_dir.y < -0.5 and Vector2(knockback_dir.x, knockback_dir.z).length() < 0.3:
		_falling_into_pit = true
		collision_shape.set_deferred("disabled", true)
		velocity = Vector3(0.0, -7.2, 0.0)
	else:
		_falling_into_pit = false
		var horiz := Vector3(knockback_dir.x, 0.0, knockback_dir.z)
		if horiz.length_squared() < 0.01:
			var back_vec := visual_root.global_transform.basis.z
			horiz = Vector3(back_vec.x, 0.0, back_vec.z)
			if horiz.length_squared() < 0.01:
				horiz = Vector3(0.0, 0.0, 1.0)
		horiz = horiz.normalized()
		velocity = horiz * 6.4 + Vector3(0.0, 7.6, 0.0)

	_run_death_sequence()


func _run_death_sequence() -> void:
	await get_tree().create_timer(0.6).timeout
	if not is_inside_tree():
		return

	_falling_into_pit = false
	collision_shape.disabled = false
	velocity = Vector3.ZERO
	_push_velocity = Vector3.ZERO

	# Reset rotasi & pose model kucing kembali normal
	visual_root.rotation = Vector3.ZERO
	body_pivot.rotation = Vector3.ZERO
	body_pivot.position.y = _base_body_y
	leg_fl.rotation = Vector3.ZERO
	leg_fr.rotation = Vector3.ZERO
	leg_bl.rotation = Vector3.ZERO
	leg_br.rotation = Vector3.ZERO

	GameManager.respawn_player(self)
	snap_camera()

	is_dead = false
	_respawn_grace = 0.25


func apply_push(force: Vector3) -> void:
	if is_dead:
		return
	_push_velocity.x = force.x
	_push_velocity.z = force.z
	if force.y > 0.0 and is_on_floor():
		velocity.y = maxf(velocity.y, force.y)


func trigger_camera_shake(intensity: float = 0.35, duration: float = 0.32) -> void:
	_shake_intensity = intensity
	_shake_duration = maxf(duration, 0.05)
	_shake_time = _shake_duration


func _physics_process(delta: float) -> void:
	if _respawn_grace > 0.0:
		_respawn_grace = maxf(0.0, _respawn_grace - delta)

	var grav := ProjectSettings.get_setting("physics/3d/default_gravity", 9.8) as float

	if is_dead:
		velocity.y -= grav * 1.5 * delta
		# Putar model kucing dengan cepat saat terpental / jatuh
		visual_root.rotation.x += 15.5 * delta
		visual_root.rotation.y += 13.0 * delta
		visual_root.rotation.z += 11.5 * delta

		if _falling_into_pit:
			global_position += velocity * delta
		else:
			move_and_slide()

		_update_camera(delta)
		return

	# Gravity normal
	if not is_on_floor():
		velocity.y -= grav * 1.45 * delta

	if controls_locked:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, friction * delta)
		move_and_slide()
		_update_procedural_animation(delta)
		_update_camera(delta)
		return

	# Jump ringan
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity
		AudioManager.play_jump()
		if is_instance_valid(jump_dust_particles):
			jump_dust_particles.restart()
			jump_dust_particles.emitting = true

	# Putar kamera horizontal alternatif dengan tombol Q / E
	if Input.is_physical_key_pressed(KEY_Q):
		_cam_yaw_deg += key_turn_speed * delta
	if Input.is_physical_key_pressed(KEY_E):
		_cam_yaw_deg -= key_turn_speed * delta
	camera_pivot.rotation_degrees = Vector3(0.0, _cam_yaw_deg, 0.0)

	# Gerakan 8 arah relatif terhadap arah hadap kamera Third-Person
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_basis := camera_pivot.global_transform.basis
	var right_dir := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
	var back_dir := Vector3(cam_basis.z.x, 0.0, cam_basis.z.z).normalized()
	var move_dir := (right_dir * input_vec.x + back_dir * input_vec.y)
	if move_dir.length_squared() > 1.0:
		move_dir = move_dir.normalized()

	var desired_vel := Vector3.ZERO
	if move_dir.length_squared() > 0.001:
		var dir_norm := move_dir.normalized()
		desired_vel = dir_norm * move_speed

		# Rotasi halus menghadap arah lari (-Z adalah depan visual_root)
		var target_yaw := atan2(-dir_norm.x, -dir_norm.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(rotation_speed * delta, 0.0, 1.0))

	var target_horiz := desired_vel + _push_velocity
	var accel_rate := acceleration if (move_dir.length_squared() > 0.001 or _push_velocity.length_squared() > 0.01) else friction
	velocity.x = move_toward(velocity.x, target_horiz.x, accel_rate * delta)
	velocity.z = move_toward(velocity.z, target_horiz.z, accel_rate * delta)

	# Redam gaya dorong eksternal secara halus setelah keluar dari area pendorong
	_push_velocity = _push_velocity.move_toward(Vector3.ZERO, 24.0 * delta)

	move_and_slide()

	# Respawn pengaman bila jatuh keluar map
	if global_position.y < -6.0:
		hit_by_trap(Vector3.DOWN)

	_update_procedural_animation(delta)
	_update_camera(delta)


func _update_procedural_animation(delta: float) -> void:
	idle_time += delta
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var speed_ratio := clampf(horiz_speed / move_speed, 0.0, 1.0)

	if is_instance_valid(run_dust_particles):
		run_dust_particles.emitting = is_on_floor() and speed_ratio > 0.28 and not is_dead and not controls_locked

	if not is_on_floor():
		var air_pitch := clampf(velocity.y * 0.06, -0.25, 0.28)
		body_pivot.position.y = lerpf(body_pivot.position.y, _base_body_y + 0.03, 12.0 * delta)
		body_pivot.rotation.x = lerpf(body_pivot.rotation.x, air_pitch, 10.0 * delta)
		leg_fl.rotation.x = lerpf(leg_fl.rotation.x, -0.45, 12.0 * delta)
		leg_fr.rotation.x = lerpf(leg_fr.rotation.x, -0.45, 12.0 * delta)
		leg_bl.rotation.x = lerpf(leg_bl.rotation.x, 0.45, 12.0 * delta)
		leg_br.rotation.x = lerpf(leg_br.rotation.x, 0.45, 12.0 * delta)
		tail_pivot.rotation.y = sin(idle_time * 9.0) * 0.35
		tail_pivot.rotation.x = lerpf(tail_pivot.rotation.x, -0.25, 8.0 * delta)
		return

	if speed_ratio > 0.08:
		anim_time += delta * (11.0 + 7.0 * speed_ratio)
		var bounce := absf(sin(anim_time)) * 0.048 * speed_ratio
		body_pivot.position.y = _base_body_y + bounce
		body_pivot.rotation.x = sin(anim_time * 2.0) * 0.08 * speed_ratio
		body_pivot.rotation.z = cos(anim_time) * 0.05 * speed_ratio
		head_pivot.rotation.x = -sin(anim_time * 2.0) * 0.06 * speed_ratio

		var swing := sin(anim_time) * 0.65 * speed_ratio
		leg_fl.rotation.x = swing
		leg_br.rotation.x = swing
		leg_fr.rotation.x = -swing
		leg_bl.rotation.x = -swing

		tail_pivot.rotation.y = sin(anim_time * 1.15) * 0.48
		tail_pivot.rotation.x = 0.25 + absf(cos(anim_time)) * 0.15
	else:
		var breathe := sin(idle_time * 3.2) * 0.008
		body_pivot.position.y = lerpf(body_pivot.position.y, _base_body_y + breathe, 10.0 * delta)
		body_pivot.rotation.x = lerpf(body_pivot.rotation.x, 0.0, 10.0 * delta)
		body_pivot.rotation.z = lerpf(body_pivot.rotation.z, 0.0, 10.0 * delta)
		head_pivot.rotation.x = lerpf(head_pivot.rotation.x, sin(idle_time * 1.8) * 0.03, 6.0 * delta)

		leg_fl.rotation.x = lerpf(leg_fl.rotation.x, 0.0, 12.0 * delta)
		leg_fr.rotation.x = lerpf(leg_fr.rotation.x, 0.0, 12.0 * delta)
		leg_bl.rotation.x = lerpf(leg_bl.rotation.x, 0.0, 12.0 * delta)
		leg_br.rotation.x = lerpf(leg_br.rotation.x, 0.0, 12.0 * delta)

		tail_pivot.rotation.y = sin(idle_time * 3.6) * 0.32
		tail_pivot.rotation.x = lerpf(tail_pivot.rotation.x, 0.35, 8.0 * delta)


func _update_camera(delta: float) -> void:
	var target_pos: Vector3
	if not is_dead:
		target_pos = global_position + Vector3(0.0, pivot_height, 0.0)
		camera_pivot.global_position = camera_pivot.global_position.lerp(
			target_pos,
			clampf(camera_follow_speed * delta, 0.0, 1.0)
		)
	else:
		# Saat terpental, kamera tetap mengikuti dengan lembut tanpa terperosok ke lubang
		target_pos = Vector3(global_position.x, maxf(global_position.y, 0.0) + pivot_height, global_position.z)
		camera_pivot.global_position = camera_pivot.global_position.lerp(
			target_pos,
			clampf(5.5 * delta, 0.0, 1.0)
		)

	camera_pivot.rotation_degrees = Vector3(0.0, _cam_yaw_deg, 0.0)
	spring_arm.rotation_degrees = Vector3(_cam_pitch_deg, 0.0, 0.0)

	# Efek camera shake
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		var decay := _shake_time / _shake_duration
		var amp := _shake_intensity * decay
		camera_3d.h_offset = randf_range(-amp, amp)
		camera_3d.v_offset = randf_range(-amp, amp)
	else:
		camera_3d.h_offset = 0.0
		camera_3d.v_offset = 0.0
