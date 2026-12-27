extends CharacterBody3D

@export var move_speed: float = 5.4
## Tahap A+: 0 → 5,4 m/s dalam ≤ 0,10 dtk, berhenti dalam ≤ 0,12 dtk, balik arah ≤ 0,11 dtk
@export var acceleration: float = 60.0
@export var friction: float = 46.0
@export var reverse_accel: float = 110.0
@export var air_control: float = 0.7
@export var jump_velocity: float = 5.9
## Melepas lompat saat naik memotong kecepatan vertikal (lompat pendek/tinggi)
@export var jump_cut: float = 0.6
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.12
@export var rotation_speed: float = 18.0
@export var camera_follow_speed: float = 12.0
@export var pivot_height: float = 0.45
@export var spring_length: float = 3.2
@export var default_pitch_deg: float = -14.0
@export var mouse_sensitivity: float = 0.22
@export var key_turn_speed: float = 115.0
@export var pad_turn_speed: float = 150.0
## Kamera kembali ke belakang arah lari (hanya saat bergerak) setelah jeda tanpa input kamera
@export var recenter_delay: float = 1.5
@export var recenter_max_deg: float = 25.0
## Lookahead searah gerak (0 saat diam)
@export var lookahead_dist: float = 0.6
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
## Polaroid kematian (total tampil ≤ 1,2 dtk termasuk animasi masuk/keluar)
@export var polaroid_time: float = 1.05

const BASE_FOV: float = 60.0
const RUN_FOV_ADD: float = 2.0
const RUN_FOV_SETTLE: float = 0.3
const POUNCE_FOV_ADD: float = 1.5
const POUNCE_FOV_TIME: float = 0.12
const LOOKAHEAD_SETTLE: float = 0.35
const VERT_SETTLE: float = 0.25
const VERT_FOLLOW: float = 0.6
const IDLE_CAM_LEN: float = 2.7
const IDLE_CAM_IN: float = 1.5
const IDLE_CAM_OUT: float = 0.15
const IDLE_ORBIT_DEG: float = 8.0
const SHAKE_COMMIT := Vector2(0.04, 0.1)
const SHAKE_DEATH := Vector2(0.08, 0.15)
const SPRING_MARGIN: float = 0.3
const OCCLUDER_ALPHA: float = 0.3
## Idle hidup (detik diam)
const IDLE_SIT_T: float = 3.0
const IDLE_LICK_T: float = 7.0
const IDLE_ACT_T: float = 12.0
const IDLE_ACT_EVERY: float = 6.0
const IDLE_LICK_DUR: float = 2.2
const IDLE_SCRATCH_DUR: float = 1.8
const IDLE_YAWN_DUR: float = 1.6
## Tell trap sedekat ini membatalkan idle & kamera idle
const NOTICE_RADIUS: float = 5.0
const LOOK_RADIUS: float = 10.0
enum IdlePose { NONE, SIT, LICK, SCRATCH, YAWN }
const DEATH_CAPTIONS := {
	"falling_tree_trap": "Pohonnya rebahan. Kamu di bawahnya.",
	"ground_popup_tree_trap": "Akar dulu, pohon kemudian, kucing terakhir.",
	"sky_drop_tree_trap": "Hujan pohon. Payung tidak membantu.",
	"wall_shoot_tree_trap": "Pohon jalur cepat. Tanpa rem.",
	"moving_tree_trap": "Disundul pohon. Tidak sopan.",
	"apple_tree_trap": "Satu apel sehari, kucing pergi.",
	"cucumber_trap": "TIMUN! Jantung kucing tidak siap.",
	"falling_pot": "Potnya jatuh cinta. Ke kepalamu.",
	"lawnmower_trap": "Rumput rapi. Kucing juga.",
	"manhole_trap": "Nyam. Glek! Got sedang lapar.",
	"rolling_trash_can": "STRIKE! Sepuluh pin, satu kucing.",
	"office_chair_trap": "Kursi kantor lembur. Kamu lemburan.",
	"roomba_trap": "Disedot. Dianggap debu.",
	"toaster_trap": "Roti panggang kelas berat.",
}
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

var _killer: Node3D
var _death_t: float = 0.0
var _respawning: bool = false
var _saved_yaw: float = 0.0
var _saved_pitch: float = -20.0
var _gag_played: bool = false

var _iris_rect: ColorRect
var _iris_mat: ShaderMaterial
var _chalks: Array[Node3D] = []
static var _chalk_tex: ImageTexture
static var _paw_tex: ImageTexture

# ---- Tahap A+: rasa gerak, idle, perhatian, kamera, polaroid, lonceng
var idle_pose: IdlePose = IdlePose.NONE
var idle_pose_t: float = 0.0
## Kepala menoleh netral ke sumber bahaya/umpan (dibaca cat_rig.gd)
var look_yaw: float = 0.0
var look_pitch: float = 0.0
var look_w: float = 0.0
## Lean badan (dibaca cat_rig.gd): roll = condong ke dalam tikungan, pitch = condong saat akselerasi
var lean_roll: float = 0.0
var lean_pitch: float = 0.0
## Kaget (anjing pagar): 1 → 0, visual saja
var startle_amt: float = 0.0
var _still_t: float = 0.0
var _idle_alt: int = 0
var _idle_next_act: float = IDLE_ACT_T
var _idle_lick_done: bool = false
var _look_pos: Vector3 = Vector3.ZERO
var _look_hold: float = 0.0
var _fish_scan_t: float = 0.0
var _fish_target: Node3D
var _prev_yaw: float = 0.0
var _prev_hspeed: float = 0.0
var _tail_lag: float = 0.0
var _turn_boost: bool = false
var _last_move_dir: Vector3 = Vector3.FORWARD
var _lookahead: Vector3 = Vector3.ZERO
var _cam_y: float = 0.0
var _cam_focus: Vector3 = Vector3.ZERO
var _ground_y: float = 0.0
var _run_fov: float = 0.0
var _pounce_fov_t: float = 0.0
var _idle_cam_k: float = 0.0
var _idle_orbit_t: float = 0.0
var _step_phase: float = 0.0
var _bell_player: AudioStreamPlayer
var _bell_pitch_i: int = 0
var _faded: Dictionary = {}
var _fade_scan_t: float = 0.0
var _polaroid_layer: CanvasLayer
var _polaroid_card: Control
var _polaroid_photo: TextureRect
var _polaroid_flash: ColorRect
var _polaroid_caption: Label
var _polaroid_dim: ColorRect
var _polaroid_shown: bool = false
var _death_caption: String = ""
var _hud_rings: Array = []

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
	spring_arm.margin = SPRING_MARGIN
	spring_arm.add_excluded_object(get_rid())
	camera_3d.fov = BASE_FOV
	camera_3d.current = true
	camera_3d.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_build_iris()
	_build_skill_hud()
	_build_polaroid()
	_get_chalk_texture()  # dibuat sekali di awal agar tidak tersendat saat mati pertama
	_get_paw_texture()
	# Lonceng kalung punya pemutar sendiri: tidak pernah memotong suara tell trap di pool AudioManager
	_bell_player = AudioStreamPlayer.new()
	_bell_player.name = "BellAudio"
	_bell_player.bus = "Master"
	_bell_player.stream = AudioManager.get_stream("jingle") if AudioManager.has_method("get_stream") else null
	add_child(_bell_player)
	_prev_yaw = visual_root.rotation.y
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
	_lookahead = Vector3.ZERO
	_cam_y = global_position.y
	_cam_focus = global_position
	_ground_y = global_position.y
	_idle_cam_k = 0.0
	_run_fov = 0.0
	_pounce_fov_t = 0.0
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
		camera_3d.v_offset = 0.22


## Trap memberi tahu siapa pembunuhnya sebelum hit_by_trap (untuk kill cam)
func set_killer(n: Node3D) -> void:
	_killer = n


func hit_by_trap(knockback_dir: Vector3 = Vector3.UP) -> void:
	# Kucing yang sudah menang (kontrol terkunci) tidak bisa mati lagi
	if is_dead or _respawn_grace > 0.0 or controls_locked:
		_killer = null
		return

	if _killer == null:
		_killer = _guess_killer()
	_death_caption = _caption_for(_killer)
	is_dead = true
	is_pouncing = false
	_pounce_t = 0.0
	_death_t = 0.0
	_respawning = false
	_gag_played = false
	_polaroid_shown = false
	_wake()
	_saved_yaw = _cam_yaw_deg
	_saved_pitch = _cam_pitch_deg
	_push_velocity = Vector3.ZERO
	run_dust_particles.emitting = false
	_shake(SHAKE_DEATH.x, SHAKE_DEATH.y)
	AudioManager.play_hit()
	_ring_bell(-9.0, 0.82, "bell")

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


## Selesai polaroid (atau dilewati): polaroid keluar + iris cepat, lalu respawn
func _begin_respawn() -> void:
	if _respawning:
		return
	_respawning = true
	_hide_polaroid()
	_iris_rect.visible = true
	var tw := create_tween()
	tw.tween_method(_set_iris, 1.0, 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_respawn_now)
	tw.tween_interval(0.03)
	tw.tween_method(_set_iris, 0.0, 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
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


## Kompatibilitas: pemanggil luar hanya boleh shake seukuran commit trap (0,04 m / 0,1 dtk)
func trigger_camera_shake(intensity: float = 0.04, duration: float = 0.1) -> void:
	_shake(minf(intensity, SHAKE_COMMIT.x), minf(duration, SHAKE_COMMIT.y))


## Shake commit trap: kecil dan hanya bila kucing dekat (rasa benturan, bukan informasi)
func shake_commit(from: Vector3) -> void:
	if is_dead or global_position.distance_to(from) > 8.0:
		return
	_shake(SHAKE_COMMIT.x, SHAKE_COMMIT.y)


func _shake(intensity: float, duration: float) -> void:
	# Shake yang sedang berjalan lebih besar tidak ditimpa yang kecil
	if _shake_time > 0.0 and _shake_intensity * (_shake_time / _shake_duration) > intensity:
		return
	_shake_intensity = intensity
	_shake_duration = maxf(duration, 0.05)
	_shake_time = _shake_duration


## Dipanggil trap saat tell (nyata, tipuan, atau umpan; sama saja): kepala menoleh, idle batal bila dekat
func notice_danger(pos: Vector3) -> void:
	if is_dead:
		return
	var d := global_position.distance_to(pos)
	if d > LOOK_RADIUS:
		return
	_look_pos = pos
	_look_hold = 1.3
	if d < NOTICE_RADIUS:
		_wake()


## Anjing pagar menggonggong: lompat kaget kecil (≤ 0,3 m), tanpa mengunci input. Non-fatal.
func startle() -> void:
	if is_dead or controls_locked:
		return
	startle_amt = 1.0
	_wake()
	if is_on_floor() and _pounce_t <= 0.0:
		var g := (ProjectSettings.get_setting("physics/3d/default_gravity", 9.8) as float) * 1.45
		velocity.y = maxf(velocity.y, sqrt(2.0 * g * 0.26))
		_jumping = false
		_coyote = 0.0
	_ring_bell(-14.0, 1.15)


## Bangun dari idle (visual memudar ≤ 0,1 dtk di cat_rig; input tidak pernah ditahan)
func _wake() -> void:
	_still_t = 0.0
	idle_pose = IdlePose.NONE
	idle_pose_t = 0.0
	_idle_lick_done = false
	_idle_next_act = IDLE_ACT_T


func _ring_bell(db: float, pitch: float, sfx: String = "jingle") -> void:
	if _bell_player == null:
		return
	if sfx != "jingle":
		AudioManager.play(sfx, db, pitch)
		return
	if _bell_player.stream == null:
		return
	_bell_player.volume_db = db
	_bell_player.pitch_scale = pitch
	_bell_player.play()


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
		# Polaroid: potret frame saat kena (layar sudah memuat momen benturan)
		if not _polaroid_shown and _death_t >= 0.06:
			_polaroid_shown = true
			_show_polaroid()
		# Lompat/Terkam melewati polaroid
		var skip := _death_t > 0.2 and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("pounce"))
		if (skip or _death_t >= 0.06 + polaroid_time) and not _respawning:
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
		_wake()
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
		_wake()
		_start_pounce(move_dir)
	if Input.is_action_just_pressed("meow") and _meow_cd <= 0.0:
		_wake()
		_meow()

	var desired_vel := Vector3.ZERO
	if move_dir.length_squared() > 0.001:
		var dir_norm := move_dir.normalized()
		desired_vel = dir_norm * move_speed * move_dir.length()

		# Rotasi halus menghadap arah lari (-Z adalah depan visual_root)
		if _pounce_t <= 0.0:
			var target_yaw := atan2(-dir_norm.x, -dir_norm.z)
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(rotation_speed * delta, 0.0, 1.0))

		_last_move_dir = dir_norm
		# Recenter: hanya saat bergerak, ≤ 45°/dtk, mulai 1,0 dtk setelah input kamera terakhir
		# (input kamera me-nol-kan _cam_idle_t = batal seketika). Tidak saat berjalan mundur.
		if _cam_idle_t > recenter_delay and input_vec.y < 0.35:
			var cam_target := rad_to_deg(atan2(-dir_norm.x, -dir_norm.z))
			var diff := angle_difference(deg_to_rad(_cam_yaw_deg), deg_to_rad(cam_target))
			var step := deg_to_rad(recenter_max_deg) * delta * absf(input_vec.x)
			_cam_yaw_deg += rad_to_deg(clampf(diff, -step, step))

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
		var hv := Vector2(velocity.x, velocity.z)
		var th := Vector2(target_horiz.x, target_horiz.z)
		var accel_rate := acceleration if has_input else friction
		# Balik arah tajam: rem + akselerasi sekaligus (seluruh manuver ≤ ±0,1 dtk)
		if has_input and hv.length_squared() > 0.25 and hv.dot(th) < 0.0:
			_turn_boost = true
		if not has_input or hv.distance_to(th) < 0.05:
			_turn_boost = false
		if _turn_boost:
			accel_rate = reverse_accel
		if not is_on_floor():
			accel_rate *= air_control
		hv = hv.move_toward(th, accel_rate * delta)
		velocity.x = hv.x
		velocity.z = hv.y

	# Redam gaya dorong eksternal secara halus setelah keluar dari area pendorong
	_push_velocity = _push_velocity.move_toward(Vector3.ZERO, 24.0 * delta)

	var was_floor := is_on_floor()
	var vy_before := velocity.y
	move_and_slide()
	if is_on_floor() and not was_floor and vy_before < -2.5:
		_ring_bell(-20.0, 1.05)

	# Respawn pengaman bila jatuh keluar map
	if global_position.y < -6.0:
		hit_by_trap(Vector3.DOWN)

	_update_idle(delta, move_dir.length() > 0.05)
	_update_attention(delta)
	_update_bell(delta)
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
	_pounce_fov_t = POUNCE_FOV_TIME
	is_pouncing = true
	_ring_bell(-16.0, 1.1)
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
	box.offset_left = 18.0
	box.offset_top = -104.0
	box.offset_bottom = -10.0
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)
	for k in [SkillRing.Kind.POUNCE, SkillRing.Kind.MEOW]:
		var r := SkillRing.new()
		r.kind = k
		r.key_text = "Shift" if k == SkillRing.Kind.POUNCE else "F"
		box.add_child(r)
		_hud_rings.append(r)


func _update_skill_hud() -> void:
	if _hud_rings.size() < 2:
		return
	(_hud_rings[0] as SkillRing).set_cooldown(_pounce_cd / maxf(pounce_cooldown, 0.01))
	(_hud_rings[1] as SkillRing).set_cooldown(_meow_cd / maxf(meow_cooldown, 0.01))


# ---------------------------------------------------------------- polaroid kematian
func _build_polaroid() -> void:
	_polaroid_layer = CanvasLayer.new()
	_polaroid_layer.name = "PolaroidLayer"
	_polaroid_layer.layer = 30
	add_child(_polaroid_layer)
	_polaroid_dim = ColorRect.new()
	_polaroid_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_polaroid_dim.color = Color(0.05, 0.03, 0.02, 0.0)
	_polaroid_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_polaroid_layer.add_child(_polaroid_dim)
	var card := Panel.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.97, 0.95, 0.9)
	sb.set_corner_radius_all(3)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(4, 7)
	card.add_theme_stylebox_override("panel", sb)
	card.size = Vector2(380, 392)
	card.pivot_offset = card.size * 0.5
	_polaroid_layer.add_child(card)
	_polaroid_card = card
	var photo_bg := ColorRect.new()
	photo_bg.color = Color(0.1, 0.08, 0.07)
	photo_bg.position = Vector2(20, 20)
	photo_bg.size = Vector2(340, 268)
	photo_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(photo_bg)
	_polaroid_photo = TextureRect.new()
	_polaroid_photo.position = photo_bg.position
	_polaroid_photo.size = photo_bg.size
	_polaroid_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_polaroid_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_polaroid_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Sedikit hangat & pudar seperti foto instan
	_polaroid_photo.modulate = Color(1.06, 0.98, 0.86)
	card.add_child(_polaroid_photo)
	_polaroid_flash = ColorRect.new()
	_polaroid_flash.position = photo_bg.position
	_polaroid_flash.size = photo_bg.size
	_polaroid_flash.color = Color(1, 1, 1, 0)
	_polaroid_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(_polaroid_flash)
	_polaroid_caption = Label.new()
	_polaroid_caption.position = Vector2(16, 296)
	_polaroid_caption.size = Vector2(348, 84)
	_polaroid_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_polaroid_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_polaroid_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_polaroid_caption.add_theme_font_size_override("font_size", 25)
	_polaroid_caption.add_theme_color_override("font_color", Color(0.16, 0.12, 0.22))
	_polaroid_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(_polaroid_caption)
	var tape := ColorRect.new()
	tape.color = Color(0.95, 0.9, 0.72, 0.72)
	tape.size = Vector2(110, 28)
	tape.position = Vector2(135, -12)
	tape.rotation = deg_to_rad(-3.0)
	tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(tape)
	_polaroid_layer.visible = false


func _show_polaroid() -> void:
	var vp := get_viewport()
	var img: Image = null
	if DisplayServer.get_name() != "headless":
		img = vp.get_texture().get_image()
	if img != null and not img.is_empty():
		# Potong bagian tengah (sekitar kucing) 4:3, buang HUD di pojok
		var w := img.get_width()
		var h := img.get_height()
		var cw := int(w * 0.56)
		var ch := int(cw * 0.75)
		var cx := clampi(int(w * 0.5) - cw / 2, 0, w - cw)
		var cy := clampi(int(h * 0.56) - ch / 2, 0, h - ch)
		var crop := img.get_region(Rect2i(cx, cy, cw, ch))
		_polaroid_photo.texture = ImageTexture.create_from_image(crop)
	_polaroid_caption.text = _death_caption
	var vs := vp.get_visible_rect().size
	var k := clampf(vs.y / 720.0, 0.7, 1.6)
	_polaroid_card.scale = Vector2.ONE * k * 1.12
	var final_pos := Vector2(vs.x * 0.5, vs.y * 0.47) - _polaroid_card.size * 0.5
	_polaroid_card.position = final_pos + Vector2(0, -vs.y * 0.18)
	_polaroid_card.rotation = deg_to_rad(-9.0)
	_polaroid_card.modulate.a = 1.0
	_polaroid_flash.color.a = 0.95
	_polaroid_dim.color.a = 0.0
	_polaroid_layer.visible = true
	AudioManager.play("shutter", -6.0)
	var tw := _polaroid_card.create_tween()
	tw.set_parallel(true)
	tw.tween_property(_polaroid_card, "position", final_pos, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_polaroid_card, "rotation", deg_to_rad(-3.5), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_polaroid_card, "scale", Vector2.ONE * k, 0.16)
	tw.tween_property(_polaroid_flash, "color:a", 0.0, 0.22)
	tw.tween_property(_polaroid_dim, "color:a", 0.28, 0.16)


func _hide_polaroid() -> void:
	if _polaroid_layer == null or not _polaroid_layer.visible:
		return
	var tw := _polaroid_card.create_tween()
	tw.set_parallel(true)
	tw.tween_property(_polaroid_card, "modulate:a", 0.0, 0.12)
	tw.tween_property(_polaroid_card, "position:y", _polaroid_card.position.y + 40.0, 0.12)
	tw.tween_property(_polaroid_dim, "color:a", 0.0, 0.12)
	tw.chain().tween_callback(func() -> void: _polaroid_layer.visible = false)


## Trap lama (Z2/Z3) belum memanggil set_killer: cari trap terdekat untuk caption
func _guess_killer() -> Node3D:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var traps := scene.get_node_or_null("Traps")
	if traps == null:
		return null
	var best: Node3D = null
	var bd := 6.0
	for c in traps.get_children():
		var n := c as Node3D
		if n == null:
			continue
		var d := n.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = n
	return best


func _caption_for(k: Node3D) -> String:
	if k == null:
		return "Gravitasi menang lagi."
	if k.has_method("get_death_caption"):
		var c := str(k.call("get_death_caption"))
		if c != "":
			return c
	var key := k.scene_file_path.get_file().get_basename()
	return DEATH_CAPTIONS.get(key, "Ups. Benda itu ternyata tidak ramah.")


# ---------------------------------------------------------------- idle hidup
func _update_idle(delta: float, has_input: bool) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var still := is_on_floor() and not has_input and hspeed < 0.25 and _pounce_t <= 0.0 \
		and _push_velocity.length_squared() < 0.04
	if not still:
		if _still_t > 0.0:
			_wake()
		return
	_still_t += delta
	idle_pose_t += delta
	match idle_pose:
		IdlePose.LICK:
			if idle_pose_t >= IDLE_LICK_DUR:
				_set_idle(IdlePose.SIT)
		IdlePose.SCRATCH:
			if idle_pose_t >= IDLE_SCRATCH_DUR:
				_set_idle(IdlePose.SIT)
		IdlePose.YAWN:
			if idle_pose_t >= IDLE_YAWN_DUR:
				_set_idle(IdlePose.SIT)
		_:
			if _still_t >= IDLE_ACT_T and _still_t >= _idle_next_act:
				# Garuk telinga / menguap bergantian (urutan tetap)
				_set_idle(IdlePose.SCRATCH if _idle_alt % 2 == 0 else IdlePose.YAWN)
				_idle_alt += 1
				_idle_next_act += IDLE_ACT_EVERY
			elif _still_t >= IDLE_LICK_T and not _idle_lick_done:
				_idle_lick_done = true
				_set_idle(IdlePose.LICK)
			elif _still_t >= IDLE_SIT_T and idle_pose == IdlePose.NONE:
				_set_idle(IdlePose.SIT)


func _set_idle(p: IdlePose) -> void:
	idle_pose = p
	idle_pose_t = 0.0


# ---------------------------------------------------------------- perhatian (kepala menoleh)
func _update_attention(delta: float) -> void:
	_look_hold = maxf(_look_hold - delta, 0.0)
	_fish_scan_t -= delta
	if _fish_scan_t <= 0.0:
		_fish_scan_t = 0.25
		_fish_target = null
		var bd := 3.2
		for f in get_tree().get_nodes_in_group("fish"):
			var n := f as Area3D
			if n == null or not n.is_inside_tree() or not n.monitoring:
				continue
			var d := n.global_position.distance_to(global_position)
			if d < bd:
				bd = d
				_fish_target = n
	var target := Vector3.INF
	if _look_hold > 0.0:
		target = _look_pos
	elif is_instance_valid(_fish_target):
		target = _fish_target.global_position
	var want_w := 0.0
	if target != Vector3.INF:
		var local := visual_root.global_transform.basis.inverse() * (target - (global_position + Vector3(0, 0.35, 0)))
		var yaw := atan2(-local.x, -local.z)
		# Di belakang punggung: cukup lirik maksimal ±1,1 rad, tidak memutar badan
		var y_clamped := clampf(yaw, -1.1, 1.1)
		var flat := Vector2(local.x, local.z).length()
		var pitch := clampf(atan2(local.y, maxf(flat, 0.1)), -0.35, 0.4)
		look_yaw = lerp_angle(look_yaw, y_clamped, clampf(delta * 10.0, 0.0, 1.0))
		look_pitch = lerpf(look_pitch, pitch, clampf(delta * 10.0, 0.0, 1.0))
		want_w = 1.0
	look_w = move_toward(look_w, want_w, delta * (6.0 if want_w > look_w else 3.0))
	startle_amt = maxf(startle_amt - delta * 2.0, 0.0)


# ---------------------------------------------------------------- lonceng (kosmetik, tanpa info gameplay)
func _update_bell(delta: float) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var ratio := clampf(hspeed / move_speed, 0.0, 1.0)
	if not is_on_floor() or ratio < 0.15:
		_step_phase = 0.0
		return
	# Gemerincing tiap dua langkah, makin cepat & sedikit makin keras saat berlari
	_step_phase += delta * lerpf(1.6, 3.2, ratio)
	if _step_phase >= 1.0:
		_step_phase -= 1.0
		var pitches := [1.0, 1.06, 0.96, 1.03]
		_bell_pitch_i = (_bell_pitch_i + 1) % pitches.size()
		_ring_bell(lerpf(-27.0, -19.0, ratio), pitches[_bell_pitch_i])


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
	_add_paw_prints(root, ground)
	_chalks.append(root)
	while _chalks.size() > MAX_CHALK:
		var old: Node3D = _chalks.pop_front()
		if is_instance_valid(old):
			old.queue_free()


## Cap kaki kapur menuju siluet (dari arah datang kucing): menetap untuk percobaan berikutnya
func _add_paw_prints(root: Node3D, ground: Vector3) -> void:
	var back := -Vector3(_last_move_dir.x, 0.0, _last_move_dir.z)
	if back.length_squared() < 0.01:
		back = Vector3.BACK
	back = back.normalized()
	var side := back.cross(Vector3.UP).normalized()
	var yaw := atan2(-back.x, -back.z) + PI
	for i in range(4):
		var p := ground + back * (0.75 + 0.3 * float(i)) + side * (0.07 if i % 2 == 0 else -0.07)
		var d := Decal.new()
		d.size = Vector3(0.16, 0.3, 0.16)
		d.texture_albedo = _get_paw_texture()
		d.modulate = Color(1.0, 1.0, 1.0, 0.85 - 0.15 * float(i))
		d.albedo_mix = 1.0
		d.normal_fade = 0.5
		root.add_child(d)
		d.global_position = p + Vector3(0.0, 0.06, 0.0)
		d.global_rotation = Vector3(0.0, yaw, 0.0)


static func _get_paw_texture() -> ImageTexture:
	if _paw_tex != null:
		return _paw_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(sz):
		for x in range(sz):
			var p := Vector2(x, y) / float(sz) * 2.0 - Vector2.ONE
			var d := _ellipse(p, Vector2(0.0, 0.25), Vector2(0.36, 0.3))
			d = minf(d, _ellipse(p, Vector2(-0.42, -0.2), Vector2(0.13, 0.17)))
			d = minf(d, _ellipse(p, Vector2(-0.14, -0.46), Vector2(0.13, 0.17)))
			d = minf(d, _ellipse(p, Vector2(0.14, -0.46), Vector2(0.13, 0.17)))
			d = minf(d, _ellipse(p, Vector2(0.42, -0.2), Vector2(0.13, 0.17)))
			var a := clampf(-d / 0.03, 0.0, 1.0)
			if a > 0.0:
				var grain := 0.7 + 0.3 * fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * grain))
	_paw_tex = ImageTexture.create_from_image(img)
	return _paw_tex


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

	# Lean (visual): condong ke dalam tikungan sebanding laju putar, ke depan saat akselerasi.
	# Ekor tertinggal berlawanan arah putar. Tidak menyentuh collider/hitbox.
	var yaw_now := visual_root.rotation.y
	var yaw_rate := angle_difference(_prev_yaw, yaw_now) / maxf(delta, 0.001)
	_prev_yaw = yaw_now
	var accel_fwd := (horiz_speed - _prev_hspeed) / maxf(delta, 0.001)
	_prev_hspeed = horiz_speed
	var on_f := is_on_floor() and not is_dead
	var roll_t := clampf(yaw_rate * 0.03 * speed_ratio, -0.2, 0.2) if on_f else 0.0
	var pitch_t := clampf(-accel_fwd * 0.0022, -0.09, 0.07) if on_f else 0.0
	lean_roll = lerpf(lean_roll, roll_t, clampf(delta * 12.0, 0.0, 1.0))
	lean_pitch = lerpf(lean_pitch, pitch_t, clampf(delta * 10.0, 0.0, 1.0))
	_tail_lag = lerpf(_tail_lag, clampf(-yaw_rate * 0.06, -0.6, 0.6), clampf(delta * 6.0, 0.0, 1.0))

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
		body_pivot.rotation.z = cos(anim_time) * 0.05 * speed_ratio + lean_roll
		head_pivot.rotation.x = -sin(anim_time * 2.0) * 0.06 * speed_ratio

		var swing := sin(anim_time) * 0.65 * speed_ratio
		leg_fl.rotation.x = swing
		leg_br.rotation.x = swing
		leg_fr.rotation.x = -swing
		leg_bl.rotation.x = -swing

		tail_pivot.rotation.y = sin(anim_time * 1.15) * (0.1 if alert else 0.48) * (1.0 - absf(_tail_lag)) + _tail_lag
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

		tail_pivot.rotation.y = sin(idle_time * 3.6) * (0.08 if alert else 0.32) + _tail_lag
		tail_pivot.rotation.x = lerpf(tail_pivot.rotation.x, 0.9 if alert else 0.35, 8.0 * delta)


## Faktor smoothing eksponensial: mencapai ±95% target dalam `settle` detik
static func _settle_k(settle: float, delta: float) -> float:
	return 1.0 - exp(-3.0 * delta / maxf(settle, 0.001))


## Kamera Tahap A+: kenyamanan saja, tanpa informasi gameplay (tidak pernah membidik trap).
func _update_camera(delta: float) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if not is_dead:
		# Lookahead searah gerak (0 saat diam), halus 0,35 dtk
		var la_target := Vector3.ZERO
		if hspeed > 0.4 and not controls_locked:
			la_target = Vector3(velocity.x, 0.0, velocity.z).normalized() * lookahead_dist * clampf(hspeed / move_speed, 0.0, 1.0)
		_lookahead = _lookahead.lerp(la_target, _settle_k(LOOKAHEAD_SETTLE, delta))
		# Vertikal: di lantai ikut penuh; di udara naik hanya 60% dari tinggi lompat (cakrawala tenang,
		# kucing tetap terlihat naik-turun untuk menilai pendaratan); turun di bawah lantai ikut penuh.
		if is_on_floor():
			_ground_y = global_position.y
		var y := global_position.y
		var ty := y if (is_on_floor() or y < _ground_y) else _ground_y + (y - _ground_y) * VERT_FOLLOW
		_cam_y = lerpf(_cam_y, ty, _settle_k(VERT_SETTLE, delta))
		# Zona mati gaya Stray: gerak kecil tidak menggerakkan kamera, fokus hanya mengejar
		# kelebihan jarak di luar 0,35 m lalu diperedam halus.
		var flat_delta := Vector3(global_position.x - _cam_focus.x, 0.0, global_position.z - _cam_focus.z)
		if flat_delta.length() > 0.35:
			_cam_focus += flat_delta.normalized() * (flat_delta.length() - 0.35)
		_cam_focus.y = _cam_y
		var cam_target := _cam_focus + Vector3(0.0, pivot_height, 0.0) + _lookahead
		camera_pivot.global_position = camera_pivot.global_position.lerp(cam_target, _settle_k(0.25, delta))
	else:
		# Mati: tanpa kamera khusus. Ikuti pelan tanpa terperosok ke lubang (polaroid yang bercerita).
		var target_pos := Vector3(global_position.x, maxf(global_position.y, _ground_y) + pivot_height, global_position.z)
		camera_pivot.global_position = camera_pivot.global_position.lerp(target_pos, clampf(5.5 * delta, 0.0, 1.0))
		_lookahead = Vector3.ZERO

	# FOV: lari +4 (kembali 0,3 dtk), Terkam +3 selama 0,12 dtk (tanpa translasi)
	var running := is_on_floor() and hspeed > move_speed * 0.85 and not is_dead
	_run_fov = lerpf(_run_fov, RUN_FOV_ADD if running else 0.0, _settle_k(RUN_FOV_SETTLE, delta))
	var pf := 0.0
	if _pounce_fov_t > 0.0:
		_pounce_fov_t = maxf(_pounce_fov_t - delta, 0.0)
		pf = POUNCE_FOV_ADD * sin(PI * (1.0 - _pounce_fov_t / POUNCE_FOV_TIME))
	camera_3d.fov = BASE_FOV + _run_fov + pf

	# Kamera idle: setelah kucing duduk (diam ≥ 3 dtk) mendekat ke 3,5 m dalam 1,5 dtk + orbit ≤ 8°.
	# Kembali ≤ 0,15 dtk saat bergerak / tell dalam 5 m / input kamera. Yaw pivot (arah input) tidak disentuh.
	var idle_cam := not is_dead and not controls_locked and _still_t >= IDLE_SIT_T and _cam_idle_t > 1.0
	if idle_cam:
		_idle_cam_k = minf(_idle_cam_k + delta / IDLE_CAM_IN, 1.0)
		_idle_orbit_t += delta
	else:
		_idle_cam_k = maxf(_idle_cam_k - delta / IDLE_CAM_OUT, 0.0)
		if _idle_cam_k <= 0.0:
			_idle_orbit_t = 0.0
	var ek := _idle_cam_k * _idle_cam_k * (3.0 - 2.0 * _idle_cam_k)
	spring_arm.spring_length = lerpf(spring_length, IDLE_CAM_LEN, ek)
	var orbit := IDLE_ORBIT_DEG * sin(_idle_orbit_t * 0.35) * ek

	camera_pivot.rotation_degrees = Vector3(0.0, _cam_yaw_deg, 0.0)
	spring_arm.rotation_degrees = Vector3(_cam_pitch_deg, orbit, 0.0)

	# Shake: hanya commit trap (0,04 m / 0,1 dtk) dan kematian (0,08 m / 0,15 dtk)
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		var decay := _shake_time / _shake_duration
		var amp := _shake_intensity * decay
		camera_3d.h_offset = randf_range(-amp, amp)
		camera_3d.v_offset = 0.22 + randf_range(-amp, amp)
	else:
		camera_3d.h_offset = 0.0
		camera_3d.v_offset = 0.22
	# Offset bahu dibuang: kamera di tengah menjaga presisi lompat ke atap/kap mobil sempit.

	_update_occluders(delta)


## Benda ber-collider di antara kamera dan kucing memudar ke 30% alfa (visual saja, collider tetap).
## Benda tanpa collider (semak dekorasi) ditangani fresnel rim light tembus pada kucing (cat_rig.gd).
func _update_occluders(delta: float) -> void:
	_fade_scan_t -= delta
	if _fade_scan_t <= 0.0:
		_fade_scan_t = 0.05
		var hit_ids := {}
		if not is_dead:
			var space := get_world_3d().direct_space_state
			var from := camera_3d.global_position
			var side := camera_3d.global_transform.basis.x * 0.22
			for off in [Vector3.ZERO, side, -side]:
				var to: Vector3 = global_position + Vector3(0.0, 0.3, 0.0) + off
				var q := PhysicsRayQueryParameters3D.create(from, to)
				q.collision_mask = 1
				q.collide_with_areas = false
				var excl: Array[RID] = [get_rid()]
				for i in 3:
					q.exclude = excl
					var hit := space.intersect_ray(q)
					if hit.is_empty():
						break
					var col := hit["collider"] as Node3D
					excl.append(hit["rid"])
					if col == null or (hit["normal"] as Vector3).y > 0.75:
						continue
					hit_ids[col.get_instance_id()] = col
		for id in hit_ids.keys():
			if not _faded.has(id):
				var geos := _fade_targets(hit_ids[id])
				if geos.is_empty():
					continue
				_faded[id] = {"geos": geos, "a": 0.0, "on": true}
			else:
				_faded[id]["on"] = true
		for id in _faded.keys():
			if not hit_ids.has(id):
				_faded[id]["on"] = false
	var max_t := 1.0 - OCCLUDER_ALPHA
	for id in _faded.keys():
		var e: Dictionary = _faded[id]
		var tgt := max_t if e["on"] else 0.0
		e["a"] = move_toward(float(e["a"]), tgt, delta / 0.15 * max_t)
		var alive := false
		for g in e["geos"]:
			if is_instance_valid(g):
				(g as GeometryInstance3D).transparency = e["a"]
				alive = true
		if not alive or (not e["on"] and float(e["a"]) <= 0.0):
			_faded.erase(id)


func _fade_targets(col: Node3D) -> Array:
	var out: Array = []
	for g in col.find_children("*", "GeometryInstance3D", true, false):
		if g is GPUParticles3D or g is CPUParticles3D or g is Label3D:
			continue
		out.append(g)
		if out.size() > 24:
			return []
	return out
