extends CharacterBody3D

@export var move_speed: float = 5.4
@export var acceleration: float = 34.0
@export var friction: float = 30.0
@export var air_control: float = 0.7
@export var jump_velocity: float = 5.9
## Melepas lompat saat naik memotong kecepatan vertikal (lompat pendek/tinggi)
@export var jump_cut: float = 0.6
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.12
@export var rotation_speed: float = 18.0
@export var camera_follow_speed: float = 12.0
@export var pivot_height: float = 0.7
@export var spring_length: float = 4.2
@export var default_pitch_deg: float = -20.0
@export var mouse_sensitivity: float = 0.22
@export var key_turn_speed: float = 115.0
@export var pad_turn_speed: float = 150.0
## Kamera kembali ke belakang arah lari setelah jeda tanpa input kamera
@export var recenter_delay: float = 1.4
@export var recenter_rate: float = 1.3
## Terkam: dash pendek untuk menghindar/menyeberang (bukan serangan), tanpa i-frame, sekali di udara.
## Tahap A: 10 m/s × 0.16 dtk = 1.6 m; sisa laju sesudah dash dipangkas agar jarak tidak bertambah
@export var pounce_speed: float = 10.0
@export var pounce_time: float = 0.16
@export var pounce_cooldown: float = 2.75
## Meong Pancingan: memancing SATU trap (searah hadap kucing, lalu yang terdekat) dalam radius
@export var meow_radius: float = 5.0
@export var meow_cooldown: float = 8.0
## Kerucut "searah hadap" (derajat dari arah depan kucing)
@export var meow_facing_deg: float = 50.0
@export var respawn_grace_time: float = 1.0
@export var kill_cam_time: float = 0.75

const KILL_CAM_FOV: float = 46.0
const BASE_FOV: float = 58.0
const MAX_CHALK: int = 12
const IRIS_SHADER := """
shader_type canvas_item;
uniform float open_amount : hint_range(0.0, 1.0) = 1.0;
uniform float aspect = 1.7778;
void fragment() {
	vec2 p = UV - vec2(0.5);
	p.x *= aspect;
	// Pupil mata kucing: elips vertikal yang menyempit lalu menutup
	float rx = max(1.25 * open_amount * open_amount, 0.0005);
	float ry = mix(0.05, 1.25, sqrt(open_amount));
	float d = length(p / vec2(rx, ry));
	float edge = smoothstep(1.0, 1.0 + 0.03 / max(rx, 0.03), d);
	float rim = smoothstep(0.9, 1.0, d) * (1.0 - edge);
	vec3 col = mix(vec3(0.95, 0.68, 0.12), vec3(0.02, 0.01, 0.0), edge);
	COLOR = vec4(col, max(edge, rim * 0.9));
}
"""

var is_dead: bool = false
var controls_locked: bool = false
var anim_time: float = 0.0
var idle_time: float = 0.0
var is_pouncing: bool = false

var _base_body_y: float = 0.23
var _push_velocity: Vector3 = Vector3.ZERO
var _shake_time: float = 0.0
var _shake_duration: float = 0.35
var _shake_intensity: float = 0.0
var _respawn_grace: float = 0.0
var _falling_into_pit: bool = false
var _cam_yaw_deg: float = 0.0
var _cam_pitch_deg: float = -20.0

var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _jumping: bool = false
var _pounce_t: float = 0.0
var _pounce_cd: float = 0.0
var _air_pounce_ready: bool = true
var _cam_idle_t: float = 0.0
var _meow_cd: float = 0.0
var _hud_pounce: Label
var _hud_meow: Label
var _hud_pounce_sb: StyleBoxFlat
var _hud_meow_sb: StyleBoxFlat
var _hud_pounce_bar: ColorRect
var _hud_meow_bar: ColorRect

var _killer: Node3D
var _death_t: float = 0.0
var _respawning: bool = false
var _death_cam_pos: Vector3
var _saved_yaw: float = 0.0
var _saved_pitch: float = -20.0
var _gag_played: bool = false

var _iris_rect: ColorRect
var _iris_mat: ShaderMaterial
var _chalks: Array[Node3D] = []
static var _chalk_tex: ImageTexture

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
	# Layer 2 = batas pemain tak terlihat (di atas pagar semak); kamera tidak ikut menabraknya
	collision_mask |= 2
	_base_body_y = body_pivot.position.y
	_cam_pitch_deg = default_pitch_deg
	camera_pivot.top_level = true
	spring_arm.spring_length = spring_length
	spring_arm.add_excluded_object(get_rid())
	camera_3d.fov = BASE_FOV
	camera_3d.current = true
	camera_3d.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_build_iris()
	_build_skill_hud()
	_get_chalk_texture()  # dibuat sekali di awal agar tidak tersendat saat mati pertama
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
		if mm.relative.length_squared() > 1.0:
			_cam_idle_t = 0.0
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()


func snap_camera() -> void:
	if is_instance_valid(camera_pivot):
		camera_pivot.global_position = global_position + Vector3(0.0, pivot_height, 0.0)
		camera_pivot.rotation_degrees = Vector3(0.0, _cam_yaw_deg, 0.0)
	if is_instance_valid(spring_arm):
		spring_arm.spring_length = spring_length
		spring_arm.rotation_degrees = Vector3(_cam_pitch_deg, 0.0, 0.0)
	if is_instance_valid(camera_3d):
		camera_3d.fov = BASE_FOV
		camera_3d.position = Vector3.ZERO
		camera_3d.rotation = Vector3.ZERO
		camera_3d.h_offset = 0.0
		camera_3d.v_offset = 0.0


## Trap memberi tahu siapa pembunuhnya sebelum hit_by_trap (untuk kill cam)
func set_killer(n: Node3D) -> void:
	_killer = n


func hit_by_trap(knockback_dir: Vector3 = Vector3.UP) -> void:
	# Kucing yang sudah menang (kontrol terkunci) tidak bisa mati lagi
	if is_dead or _respawn_grace > 0.0 or controls_locked:
		_killer = null
		return

	is_dead = true
	is_pouncing = false
	_pounce_t = 0.0
	_death_t = 0.0
	_respawning = false
	_gag_played = false
	_saved_yaw = _cam_yaw_deg
	_saved_pitch = _cam_pitch_deg
	_death_cam_pos = global_position + Vector3(0.0, pivot_height, 0.0)
	_death_cam_pos.y = maxf(_death_cam_pos.y, pivot_height)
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

	_spawn_chalk(global_position)


## Selesai kill cam (atau dilewati): tutup iris lalu respawn
func _begin_respawn() -> void:
	if _respawning:
		return
	_respawning = true
	_iris_rect.visible = true
	var tw := create_tween()
	tw.tween_method(_set_iris, 1.0, 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_respawn_now)
	tw.tween_interval(0.05)
	tw.tween_method(_set_iris, 0.0, 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: _iris_rect.visible = false)


func _respawn_now() -> void:
	if not is_inside_tree():
		return
	_falling_into_pit = false
	collision_shape.disabled = false
	velocity = Vector3.ZERO
	_push_velocity = Vector3.ZERO
	_killer = null

	# Reset rotasi & pose model kucing kembali normal
	visual_root.rotation = Vector3.ZERO
	body_pivot.rotation = Vector3.ZERO
	body_pivot.position.y = _base_body_y
	leg_fl.rotation = Vector3.ZERO
	leg_fr.rotation = Vector3.ZERO
	leg_bl.rotation = Vector3.ZERO
	leg_br.rotation = Vector3.ZERO

	_cam_yaw_deg = _saved_yaw
	_cam_pitch_deg = _saved_pitch
	_respawn_grace = respawn_grace_time
	is_dead = false
	GameManager.respawn_player(self)
	snap_camera()


## Kompatibilitas lama (dipanggil skrip lain bila ada)
func _run_death_sequence() -> void:
	_begin_respawn()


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
		# Kedip selama masa aman setelah respawn
		visual_root.visible = _respawn_grace <= 0.0 or fmod(_respawn_grace, 0.16) > 0.07
	elif not visual_root.visible:
		visual_root.visible = true

	_pounce_cd = maxf(_pounce_cd - delta, 0.0)
	_meow_cd = maxf(_meow_cd - delta, 0.0)
	_update_skill_hud()

	var grav := ProjectSettings.get_setting("physics/3d/default_gravity", 9.8) as float

	if is_dead:
		_death_t += delta
		velocity.y -= grav * 1.5 * delta
		# Putar model kucing dengan cepat saat terpental / jatuh
		visual_root.rotation.x += 15.5 * delta
		visual_root.rotation.y += 13.0 * delta
		visual_root.rotation.z += 11.5 * delta

		if _falling_into_pit:
			global_position += velocity * delta
		else:
			move_and_slide()

		if not _gag_played and _death_t > 0.12:
			_gag_played = true
			if is_instance_valid(_killer) and _killer.has_method("kill_gag"):
				_killer.call("kill_gag")
		# Lompat/Terkam melewati kill cam
		var skip := _death_t > 0.2 and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("pounce"))
		if (skip or _death_t >= kill_cam_time) and not _respawning:
			_begin_respawn()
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

	# Coyote time & jump buffer agar lompat terasa responsif
	if is_on_floor():
		_coyote = coyote_time
		_air_pounce_ready = true
		if velocity.y <= 0.0:
			_jumping = false
	else:
		_coyote -= delta
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = jump_buffer_time
	else:
		_jump_buffer -= delta
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0
		_jumping = true
		AudioManager.play_jump()
		if is_instance_valid(jump_dust_particles):
			jump_dust_particles.restart()
			jump_dust_particles.emitting = true
	if _jumping and not Input.is_action_pressed("jump") and velocity.y > 0.0:
		velocity.y *= jump_cut
		_jumping = false

	# Putar kamera horizontal alternatif dengan tombol Q / E dan stik kanan
	var turn := 0.0
	if Input.is_physical_key_pressed(KEY_Q):
		turn += key_turn_speed
	if Input.is_physical_key_pressed(KEY_E):
		turn -= key_turn_speed
	var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(rx) > 0.2:
		turn -= rx * pad_turn_speed
	if absf(ry) > 0.2:
		_cam_pitch_deg = clampf(_cam_pitch_deg - ry * 90.0 * delta, -44.0, 6.0)
	if absf(turn) > 0.0 or absf(ry) > 0.2:
		_cam_idle_t = 0.0
	_cam_yaw_deg += turn * delta
	_cam_idle_t += delta
	camera_pivot.rotation_degrees = Vector3(0.0, _cam_yaw_deg, 0.0)

	# Gerakan 8 arah relatif terhadap arah hadap kamera Third-Person
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_basis := camera_pivot.global_transform.basis
	var right_dir := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
	var back_dir := Vector3(cam_basis.z.x, 0.0, cam_basis.z.z).normalized()
	var move_dir := (right_dir * input_vec.x + back_dir * input_vec.y)
	if move_dir.length_squared() > 1.0:
		move_dir = move_dir.normalized()

	# Terkam (dash) & Meong Pancingan, masing-masing dengan cooldown
	if Input.is_action_just_pressed("pounce") and _pounce_cd <= 0.0 and _pounce_t <= 0.0 \
			and (is_on_floor() or _air_pounce_ready):
		_start_pounce(move_dir)
	if Input.is_action_just_pressed("meow") and _meow_cd <= 0.0:
		_meow()

	var desired_vel := Vector3.ZERO
	if move_dir.length_squared() > 0.001:
		var dir_norm := move_dir.normalized()
		desired_vel = dir_norm * move_speed * move_dir.length()

		# Rotasi halus menghadap arah lari (-Z adalah depan visual_root)
		if _pounce_t <= 0.0:
			var target_yaw := atan2(-dir_norm.x, -dir_norm.z)
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(rotation_speed * delta, 0.0, 1.0))

		# Kamera perlahan kembali ke belakang arah lari (tidak saat berjalan mundur)
		if _cam_idle_t > recenter_delay and input_vec.y < 0.35:
			var cam_target := rad_to_deg(atan2(-dir_norm.x, -dir_norm.z))
			_cam_yaw_deg = rad_to_deg(lerp_angle(deg_to_rad(_cam_yaw_deg), deg_to_rad(cam_target), clampf(recenter_rate * delta * absf(input_vec.x), 0.0, 1.0)))

	if _pounce_t > 0.0:
		_pounce_t -= delta
		if _pounce_t <= 0.0:
			is_pouncing = false
			# Rem setelah dash: laju dipangkas ke laju lari (atau hampir berhenti tanpa input)
			# agar Terkam tetap ±1.6 m, bukan meluncur lebih jauh
			var hv := Vector2(velocity.x, velocity.z)
			var cap := move_speed * move_dir.length() if move_dir.length_squared() > 0.001 else 1.2
			if hv.length() > cap:
				hv = hv.normalized() * cap
			velocity.x = hv.x
			velocity.z = hv.y
	else:
		var target_horiz := desired_vel + _push_velocity
		var has_input := move_dir.length_squared() > 0.001 or _push_velocity.length_squared() > 0.01
		var accel_rate := acceleration if has_input else friction
		if not is_on_floor():
			accel_rate *= air_control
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


# ---------------------------------------------------------------- Terkam
func _start_pounce(move_dir: Vector3) -> void:
	var dir := move_dir
	if dir.length_squared() < 0.01:
		var f := -visual_root.global_transform.basis.z
		dir = Vector3(f.x, 0.0, f.z)
	dir = dir.normalized()
	visual_root.rotation.y = atan2(-dir.x, -dir.z)
	velocity.x = dir.x * pounce_speed
	velocity.z = dir.z * pounce_speed
	if is_on_floor():
		velocity.y = 2.6
	else:
		_air_pounce_ready = false
		velocity.y = maxf(velocity.y, 1.4)
	_jumping = false
	_pounce_t = pounce_time
	_pounce_cd = pounce_cooldown
	is_pouncing = true
	AudioManager.play("pounce", -6.0, randf_range(0.95, 1.1))


## Meong Pancingan: kucing mengeong; trap dalam jangkauan bisa terpancing, pura-pura tuli, atau telat.
func _meow() -> void:
	_meow_cd = meow_cooldown
	AudioManager.play("meow", -2.0, randf_range(0.95, 1.08))
	# Gelembung suara si kucing sendiri + gelombang suara di tanah (menunjukkan jangkauan)
	var l := Label3D.new()
	l.text = "Meong~"
	l.font_size = 52
	l.outline_size = 12
	l.pixel_size = 0.005
	l.modulate = Color(1.0, 0.97, 0.9)
	l.outline_modulate = Color(0.15, 0.08, 0.03)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0.0, 0.9, 0.0)
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", 1.35, 0.9)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.4)
	tw.tween_callback(l.queue_free)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.92
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 4
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.95, 0.8, 0.45)
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(ring)
	ring.global_position = global_position + Vector3(0.0, 0.06, 0.0)
	ring.scale = Vector3(0.3, 0.05, 0.3)
	var rt := ring.create_tween()
	rt.tween_property(ring, "scale", Vector3(meow_radius, 0.05, meow_radius), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rt.parallel().tween_property(m, "albedo_color:a", 0.0, 0.45)
	rt.tween_callback(ring.queue_free)
	head_pivot.rotation.x = -0.35  # mendongak saat mengeong
	var target := pick_meow_target()
	if target != null:
		_sound_ripple(target)
		target.call("hear_meow", global_position)


## Pilih satu trap untuk Meong: yang searah hadap kucing (kerucut meow_facing_deg) dan terdekat;
## bila tidak ada yang searah, yang terdekat dalam radius. Trap beku/dekorasi tidak dihitung.
func pick_meow_target() -> Node3D:
	var fwd3 := -visual_root.global_transform.basis.z
	var fwd := Vector2(fwd3.x, fwd3.z).normalized()
	var cos_lim := cos(deg_to_rad(meow_facing_deg))
	var best_face: Node3D = null
	var best_face_d := INF
	var best_any: Node3D = null
	var best_any_d := INF
	for t in get_tree().get_nodes_in_group("traps"):
		var n := t as Node3D
		if n == null or not n.has_method("hear_meow"):
			continue
		if n.get("phase") != null and int(n.get("phase")) == TrapRhythm.Phase.FROZEN:
			continue
		var mp: Vector3 = n.call("get_meow_point") if n.has_method("get_meow_point") else n.global_position
		var rel := Vector2(mp.x - global_position.x, mp.z - global_position.z)
		var d := rel.length()
		if d > meow_radius or absf(mp.y - global_position.y) > 3.0:
			continue
		if d < best_any_d:
			best_any_d = d
			best_any = n
		if d < 0.6 or rel.normalized().dot(fwd) >= cos_lim:
			if d < best_face_d:
				best_face_d = d
				best_face = n
	return best_face if best_face != null else best_any


## Riak suara kecil di kaki trap yang mendengar meong (umpan balik skill, bukan tanda bahaya trap)
func _sound_ripple(target: Node3D) -> void:
	var mp: Vector3 = target.call("get_meow_point") if target.has_method("get_meow_point") else target.global_position
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 4
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.95, 0.8, 0.0)
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(ring)
	ring.global_position = Vector3(mp.x, global_position.y - 0.25 + 0.08, mp.z)
	ring.scale = Vector3(0.2, 0.05, 0.2)
	var rt := ring.create_tween()
	rt.tween_interval(0.25)  # suara butuh waktu sampai
	rt.tween_property(m, "albedo_color:a", 0.5, 0.01)
	rt.tween_property(ring, "scale", Vector3(1.1, 0.05, 1.1), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rt.parallel().tween_property(m, "albedo_color:a", 0.0, 0.35)
	rt.tween_callback(ring.queue_free)


func _build_skill_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SkillHUD"
	layer.layer = 9
	add_child(layer)
	var box := HBoxContainer.new()
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = 22.0
	box.offset_top = -66.0
	box.offset_bottom = -18.0
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)
	var pc := _skill_card(box)
	_hud_pounce = pc[0]
	_hud_pounce_sb = pc[1]
	_hud_pounce_bar = pc[2]
	var mc := _skill_card(box)
	_hud_meow = mc[0]
	_hud_meow_sb = mc[1]
	_hud_meow_bar = mc[2]


## Kartu skill: label + strip sisa cooldown di bawah. Kembalikan [Label, StyleBoxFlat, ColorRect]
func _skill_card(parent: Control) -> Array:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.42, 0.26, 0.13, 0.9)
	sb.border_color = Color(0.25, 0.14, 0.06)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.04))
	l.add_theme_constant_override("outline_size", 4)
	l.custom_minimum_size.x = 150.0
	v.add_child(l)
	var track := ColorRect.new()
	track.color = Color(0.0, 0.0, 0.0, 0.25)
	track.custom_minimum_size = Vector2(150.0, 4.0)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(track)
	var bar := ColorRect.new()
	bar.color = Color(1.0, 0.94, 0.72)
	bar.size = Vector2(150.0, 4.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(bar)
	return [l, sb, bar]


func _update_skill_hud() -> void:
	if _hud_pounce == null:
		return
	_hud_pounce.text = "[Shift] Terkam" + ("  %.1f" % _pounce_cd if _pounce_cd > 0.0 else "")
	_hud_meow.text = "[F] Meong" + ("  %.1f" % _meow_cd if _meow_cd > 0.0 else "")
	_style_skill(_hud_pounce, _hud_pounce_sb, _hud_pounce_bar, _pounce_cd, pounce_cooldown)
	_style_skill(_hud_meow, _hud_meow_sb, _hud_meow_bar, _meow_cd, meow_cooldown)


## Saat cooldown kartu jadi abu-abu + sisa detik; strip mengisi kembali sampai siap
func _style_skill(l: Label, sb: StyleBoxFlat, bar: ColorRect, cd: float, total: float) -> void:
	var cooling := cd > 0.0
	l.add_theme_color_override("font_color", Color(0.7, 0.7, 0.68) if cooling else Color(1.0, 0.94, 0.72))
	sb.bg_color = Color(0.3, 0.3, 0.3, 0.88) if cooling else Color(0.42, 0.26, 0.13, 0.9)
	sb.border_color = Color(0.18, 0.18, 0.18) if cooling else Color(0.25, 0.14, 0.06)
	var k := 1.0 - clampf(cd / maxf(total, 0.01), 0.0, 1.0)
	bar.size.x = 150.0 * k
	bar.color = Color(0.62, 0.62, 0.6) if cooling else Color(1.0, 0.94, 0.72)


func _build_iris() -> void:
	var layer := CanvasLayer.new()
	layer.name = "IrisLayer"
	layer.layer = 40
	add_child(layer)
	_iris_rect = ColorRect.new()
	_iris_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_iris_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = IRIS_SHADER
	_iris_mat = ShaderMaterial.new()
	_iris_mat.shader = sh
	_iris_rect.material = _iris_mat
	_iris_rect.visible = false
	layer.add_child(_iris_rect)


func _set_iris(v: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	_iris_mat.set_shader_parameter("aspect", vs.x / maxf(vs.y, 1.0))
	_iris_mat.set_shader_parameter("open_amount", v)


# ---------------------------------------------------------------- siluet kapur
func _spawn_chalk(at: Vector3) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var ground := at
	# Cari lantai statis (abaikan trap bergerak seperti mobil yang sedang menabrak)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 0.4, 0.0), at + Vector3(0.0, -3.0, 0.0))
	var excl: Array[RID] = [get_rid()]
	q.collide_with_areas = false
	for attempt in 4:
		q.exclude = excl
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			break
		if hit["collider"] is StaticBody3D and not (hit["collider"] is AnimatableBody3D):
			ground = hit["position"]
			break
		excl.append(hit["rid"])
	# Tumpuk bila mati di tempat yang sama: tampilkan "×N"
	for c in _chalks:
		if is_instance_valid(c) and c.global_position.distance_to(ground) < 0.8:
			var n := int(c.get_meta("count", 1)) + 1
			c.set_meta("count", n)
			var lbl := c.get_node_or_null("Count") as Label3D
			if lbl != null:
				lbl.text = "×%d" % n
				lbl.visible = true
			return
	var root := Node3D.new()
	root.name = "ChalkOutline"
	scene.add_child(root)
	root.global_position = ground
	root.rotation.y = randf_range(-PI, PI)
	root.set_meta("count", 1)
	var d := Decal.new()
	d.size = Vector3(1.15, 0.3, 1.15)
	d.texture_albedo = _get_chalk_texture()
	d.modulate = Color(1.0, 1.0, 1.0, 0.92)
	d.albedo_mix = 1.0
	d.normal_fade = 0.5
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.position = Vector3(0.0, 0.06, 0.0)
	root.add_child(d)
	var lbl := Label3D.new()
	lbl.name = "Count"
	lbl.text = "×1"
	lbl.font_size = 48
	lbl.outline_size = 10
	lbl.pixel_size = 0.005
	lbl.modulate = Color(0.96, 0.96, 0.92)
	lbl.outline_modulate = Color(0.1, 0.1, 0.1)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 0.35, 0.0)
	lbl.visible = false
	root.add_child(lbl)
	_chalks.append(root)
	while _chalks.size() > MAX_CHALK:
		var old: Node3D = _chalks.pop_front()
		if is_instance_valid(old):
			old.queue_free()


## Siluet kapur kucing "terkapar" (kepala, telinga, badan, 4 kaki, ekor, mata X), dibuat sekali.
static func _get_chalk_texture() -> ImageTexture:
	if _chalk_tex != null:
		return _chalk_tex
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(sz):
		for x in range(sz):
			var p := Vector2(x, y) / float(sz) * 2.0 - Vector2.ONE  # -1..1
			var d := _cat_sdf(p)
			var a := clampf(1.0 - absf(d) / 0.022, 0.0, 1.0)
			# Mata X di kepala
			var e := minf(_x_mark(p, Vector2(-0.1, -0.52)), _x_mark(p, Vector2(0.1, -0.52)))
			a = maxf(a, clampf(1.0 - e / 0.018, 0.0, 1.0))
			if a > 0.0:
				var grain := 0.75 + 0.25 * fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * grain))
	_chalk_tex = ImageTexture.create_from_image(img)
	return _chalk_tex


static func _ellipse(p: Vector2, c: Vector2, r: Vector2) -> float:
	var q := (p - c) / r
	return (q.length() - 1.0) * minf(r.x, r.y)


static func _cat_sdf(p: Vector2) -> float:
	var d := _ellipse(p, Vector2(0.0, 0.05), Vector2(0.24, 0.42))      # badan
	d = minf(d, _ellipse(p, Vector2(0.0, -0.5), Vector2(0.2, 0.17)))  # kepala
	d = minf(d, _ellipse(p, Vector2(-0.14, -0.66), Vector2(0.06, 0.09)))  # telinga
	d = minf(d, _ellipse(p, Vector2(0.14, -0.66), Vector2(0.06, 0.09)))
	d = minf(d, _ellipse(p, Vector2(-0.34, -0.18), Vector2(0.16, 0.05)))  # kaki depan terentang
	d = minf(d, _ellipse(p, Vector2(0.34, -0.18), Vector2(0.16, 0.05)))
	d = minf(d, _ellipse(p, Vector2(-0.3, 0.38), Vector2(0.15, 0.05)))   # kaki belakang
	d = minf(d, _ellipse(p, Vector2(0.3, 0.38), Vector2(0.15, 0.05)))
	for i in range(6):  # ekor melengkung
		var t := float(i) / 5.0
		var c := Vector2(0.08 + 0.3 * sin(t * 2.2), 0.45 + 0.42 * t)
		d = minf(d, _ellipse(p, c, Vector2(0.05, 0.05)))
	return d


static func _x_mark(p: Vector2, c: Vector2) -> float:
	var q := p - c
	if absf(q.x) > 0.05 or absf(q.y) > 0.05:
		return 1.0
	return minf(absf(q.x - q.y), absf(q.x + q.y)) * 0.7071


# ---------------------------------------------------------------- animasi
func _update_procedural_animation(delta: float) -> void:
	idle_time += delta
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var speed_ratio := clampf(horiz_speed / move_speed, 0.0, 1.0)

	if is_instance_valid(run_dust_particles):
		run_dust_particles.emitting = is_on_floor() and speed_ratio > 0.28 and not is_dead and not controls_locked

	var alert := false

	if _pounce_t > 0.0:
		body_pivot.rotation.x = lerpf(body_pivot.rotation.x, -0.32, 20.0 * delta)
		leg_fl.rotation.x = lerpf(leg_fl.rotation.x, -1.1, 22.0 * delta)
		leg_fr.rotation.x = lerpf(leg_fr.rotation.x, -1.1, 22.0 * delta)
		leg_bl.rotation.x = lerpf(leg_bl.rotation.x, 1.0, 22.0 * delta)
		leg_br.rotation.x = lerpf(leg_br.rotation.x, 1.0, 22.0 * delta)
		tail_pivot.rotation.x = lerpf(tail_pivot.rotation.x, -0.1, 12.0 * delta)
		return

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

		tail_pivot.rotation.y = sin(anim_time * 1.15) * (0.1 if alert else 0.48)
		tail_pivot.rotation.x = (0.9 if alert else 0.25 + absf(cos(anim_time)) * 0.15)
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

		tail_pivot.rotation.y = sin(idle_time * 3.6) * (0.08 if alert else 0.32)
		tail_pivot.rotation.x = lerpf(tail_pivot.rotation.x, 0.9 if alert else 0.35, 8.0 * delta)


func _update_camera(delta: float) -> void:
	var target_pos: Vector3
	if not is_dead:
		target_pos = global_position + Vector3(0.0, pivot_height, 0.0)
		camera_pivot.global_position = camera_pivot.global_position.lerp(
			target_pos,
			clampf(camera_follow_speed * delta, 0.0, 1.0)
		)
		camera_3d.fov = lerpf(camera_3d.fov, BASE_FOV, clampf(8.0 * delta, 0.0, 1.0))
	elif is_instance_valid(_killer) and not _respawning:
		# Kill cam: kamera diam di titik mati, menoleh ke trap yang puas, sedikit zoom
		camera_pivot.global_position = camera_pivot.global_position.lerp(_death_cam_pos, clampf(6.0 * delta, 0.0, 1.0))
		var focus: Vector3 = _killer.call("get_kill_focus") if _killer.has_method("get_kill_focus") else _killer.global_position
		var to := focus - _death_cam_pos
		if Vector2(to.x, to.z).length() > 0.3:
			var yaw := rad_to_deg(atan2(-to.x, -to.z))
			_cam_yaw_deg = rad_to_deg(lerp_angle(deg_to_rad(_cam_yaw_deg), deg_to_rad(yaw), clampf(7.0 * delta, 0.0, 1.0)))
		_cam_pitch_deg = lerpf(_cam_pitch_deg, -12.0, clampf(5.0 * delta, 0.0, 1.0))
		camera_3d.fov = lerpf(camera_3d.fov, KILL_CAM_FOV, clampf(6.0 * delta, 0.0, 1.0))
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
