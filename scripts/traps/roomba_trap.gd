extends TrapRhythm
## Robot Vacuum Cleaner (Roomba) — Upgrade Tahap C (TrapRhythm + Tell >= 0.7 dtk + Meong +
## Sebab-Akibat 2 tabrakan dengan Kursi Kantor + reset respawn + freeze saat menang).
## Mempertahankan seluruh visual piringan hitam-merah, sikat samping, LED, dan zona deteksi Tahap 4.

@export var patrol_range: float = 4.2
@export var patrol_speed: float = 2.6
@export var chase_speed: float = 4.1
@export var max_leash_radius: float = 9.5
@export var turn_smoothing: float = 3.8
@export var chase_duration: float = 2.8

var _patrol_dir: float = 1.0
var _chase_dir: Vector3 = Vector3.FORWARD
var _led_time: float = 0.0
var _led_mat: StandardMaterial3D
var _stun_timer: float = 0.0
var _stars_pivot: Node3D

@onready var detect_zone: Area3D = $DetectZone
@onready var body_carrier: Node3D = $BodyCarrier
@onready var visual_disc: Node3D = $BodyCarrier/VisualDisc
@onready var led_mesh: MeshInstance3D = $BodyCarrier/VisualDisc/LedLight
@onready var hitbox: Area3D = $BodyCarrier/Hitbox

const LED_PATROL := Color(0.2, 1.0, 0.45)
const LED_WINDUP := Color(1.0, 0.55, 0.08)
const LED_CHASE := Color(1.0, 0.1, 0.08)
const LED_PAUSE := Color(1.0, 0.68, 0.12)
const LED_STUN := Color(0.35, 0.65, 1.0)
var _bumper_mat: StandardMaterial3D
var _pulse_phase: float = 0.0
var _side_brush: Node3D
var _zone_root: Node3D
var _zone_mats: Array[StandardMaterial3D] = []
var _zone_alpha: float = 0.0


func _build() -> void:
	windup_time = maxf(windup_time, 0.72)
	recovery_time = maxf(recovery_time, 1.15)
	cooldown_time = maxf(cooldown_time, 0.45)
	say_height = 1.65
	if death_caption == "":
		death_caption = "Diseruduk Robot Vacuum! Lantai memang harus steril dari kucing."
	if punchline == "":
		punchline = "BIP-BIP! Objek berbulu terdeteksi!"

	add_to_group("roomba_traps")

	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = LED_PATROL
	_led_mat.emission_enabled = true
	_led_mat.emission = LED_PATROL
	_led_mat.emission_energy_multiplier = 1.2
	led_mesh.material_override = _led_mat

	if detect_zone != null:
		detect_zone.body_entered.connect(_on_trigger_body_entered)
		detect_zone.body_exited.connect(_on_trigger_body_exited)
		_triggers.append(detect_zone)
	if hitbox != null:
		hitbox.monitoring = false
		_hazards.append(hitbox)

	_build_visual()
	_build_stun_stars()


func _build_stun_stars() -> void:
	_stars_pivot = Node3D.new()
	_stars_pivot.name = "StunStars"
	_stars_pivot.position = Vector3(0.0, 1.15, 0.0)
	_stars_pivot.visible = false
	body_carrier.add_child(_stars_pivot)
	var star_mat := StandardMaterial3D.new()
	star_mat.albedo_color = Color(1.0, 0.88, 0.2)
	star_mat.emission_enabled = true
	star_mat.emission = Color(1.0, 0.82, 0.15)
	star_mat.emission_energy_multiplier = 2.0
	for i in range(4):
		var a: float = TAU * float(i) / 4.0
		TrapMesh.sphere(_stars_pivot, Vector3(cos(a) * 0.46, 0.0, sin(a) * 0.46), 0.08, star_mat, Vector3.ONE, 8)


func _build_visual() -> void:
	var shell := DangerLook.body_material(Color(0.09, 0.1, 0.12), 0.28, 0.1, 0.6)
	var trim := DangerLook.body_material(Color(0.32, 0.34, 0.38), 0.3, 0.5)
	(visual_disc.get_node("RedAccent") as MeshInstance3D).material_override = trim
	(visual_disc.get_node("BaseDisc") as MeshInstance3D).material_override = shell
	(visual_disc.get_node("CenterCap") as MeshInstance3D).material_override = shell
	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.5
	rm.outer_radius = 0.61
	rm.material = shell
	rim.mesh = rm
	rim.position.y = 0.19
	rim.scale = Vector3(1.0, 0.55, 1.0)
	visual_disc.add_child(rim)
	_bumper_mat = DangerLook.make_material(0.4)
	var bumper := MeshInstance3D.new()
	var bm := TorusMesh.new()
	bm.inner_radius = 0.58
	bm.outer_radius = 0.67
	bm.material = _bumper_mat
	bumper.mesh = bm
	bumper.position.y = 0.1
	bumper.scale = Vector3(1.0, 1.4, 1.0)
	visual_disc.add_child(bumper)
	var bezel := MeshInstance3D.new()
	var bzm := CylinderMesh.new()
	bzm.top_radius = 0.13
	bzm.bottom_radius = 0.14
	bzm.height = 0.03
	bzm.material = DangerLook.body_material(Color(0.9, 0.91, 0.93), 0.3)
	bezel.mesh = bzm
	bezel.position = led_mesh.position + Vector3(0, -0.05, 0)
	visual_disc.add_child(bezel)
	led_mesh.scale = Vector3.ONE * 1.25
	_side_brush = Node3D.new()
	_side_brush.position = Vector3(-0.4, 0.025, -0.42)
	visual_disc.add_child(_side_brush)
	var bristle := DangerLook.body_material(Color(0.86, 0.84, 0.78), 0.8)
	for i in range(3):
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.3, 0.015, 0.03)
		am.material = bristle
		arm.mesh = am
		arm.rotation.y = TAU * float(i) / 3.0
		arm.position = Vector3(cos(-arm.rotation.y), 0.0, sin(-arm.rotation.y)) * 0.13
		_side_brush.add_child(arm)
	_build_detect_zone_visual()


func _build_detect_zone_visual() -> void:
	var cs := detect_zone.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if cs == null or not (cs.shape is CylinderShape3D):
		return
	var r := (cs.shape as CylinderShape3D).radius
	_zone_root = Node3D.new()
	_zone_root.name = "ZonaDeteksi"
	_zone_root.position = Vector3(detect_zone.position.x, 0.05, detect_zone.position.z)
	_zone_root.visible = false
	add_child(_zone_root)
	for part in [[r - 0.12, r, 0.55], [0.0, r, 0.035]]:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(DangerLook.DANGER_COLOR, 0.0)
		mat.set_meta("max_a", part[2])
		_zone_mats.append(mat)
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if float(part[0]) > 0.0:
			var tm := TorusMesh.new()
			tm.inner_radius = part[0]
			tm.outer_radius = part[1]
			tm.rings = 96
			tm.material = mat
			mi.mesh = tm
			mi.scale = Vector3(1.0, 0.08, 1.0)
		else:
			var dm := CylinderMesh.new()
			dm.top_radius = part[1]
			dm.bottom_radius = part[1]
			dm.height = 0.005
			dm.radial_segments = 64
			dm.rings = 1
			dm.material = mat
			mi.mesh = dm
		_zone_root.add_child(mi)


func _process(delta: float) -> void:
	if _bumper_mat == null or _led_mat == null:
		return
	var stunned := _stun_timer > 0.0
	var chasing := phase == Phase.COMMIT and not stunned
	var windup := phase == Phase.WINDUP and not stunned
	var pausing := phase == Phase.RECOVERY and not stunned
	var urgency := 1.0 if chasing else (0.85 if windup else (0.5 if pausing else 0.15))
	_pulse_phase = DangerLook.pulse(_bumper_mat, _pulse_phase, delta, urgency)
	var led_col := LED_STUN if stunned else (LED_CHASE if chasing else (LED_WINDUP if windup else (LED_PAUSE if pausing else LED_PATROL)))
	_led_mat.albedo_color = led_col
	_led_mat.emission = led_col
	_led_time += delta * (14.0 if windup else (10.0 if chasing else 3.2))
	_led_mat.emission_energy_multiplier = 0.9 + absf(sin(_led_time)) * (2.6 if (windup or chasing) else 0.8)
	if _side_brush != null and not stunned:
		_side_brush.rotation.y += (24.0 if chasing else (18.0 if windup else 11.0)) * delta
	if _stars_pivot != null and _stars_pivot.visible:
		_stars_pivot.rotation.y += delta * 5.6
	if _zone_root != null:
		var show_zone := (phase == Phase.WINDUP or phase == Phase.COMMIT) and not stunned
		_zone_alpha = move_toward(_zone_alpha, 1.0 if show_zone else 0.0, delta * 2.5)
		_zone_root.visible = _zone_alpha > 0.001
		for m in _zone_mats:
			m.albedo_color.a = _zone_alpha * float(m.get_meta("max_a")) * (0.75 + 0.25 * sin(_pulse_phase))


func stun_from_collision(duration: float = 3.5) -> void:
	_stun_timer = maxf(_stun_timer, duration)
	set_hazard(hitbox, false)
	if _stars_pivot != null:
		_stars_pivot.visible = true
	AudioManager.play_roomba_bonk(body_carrier.global_position)
	float_text(body_carrier, Vector3(0.0, 1.45, 0.0), "KORSLET! Roomba pusing!", Color(0.55, 0.85, 1.0), 1.9)
	if phase == Phase.WINDUP or phase == Phase.COMMIT:
		end_tell(self)
		_enter(Phase.RECOVERY)


func _should_trigger() -> bool:
	if _stun_timer > 0.0:
		return false
	if not player_in_trigger():
		return false
	var p := get_player()
	if p == null:
		return false
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
	return d <= max_leash_radius


func _idle_process(delta: float, _near: bool) -> void:
	if _stun_timer > 0.0:
		_stun_timer = maxf(_stun_timer - delta, 0.0)
		visual_disc.rotation.y += delta * 6.0
		visual_disc.rotation.z = sin(_stun_timer * 15.0) * 0.12
		if _stars_pivot != null:
			_stars_pivot.visible = _stun_timer > 0.0
		if _stun_timer <= 0.0:
			visual_disc.rotation.z = 0.0
		return
	body_carrier.position.z = move_toward(body_carrier.position.z, 0.0, patrol_speed * delta)
	body_carrier.position.x += _patrol_dir * patrol_speed * delta
	if body_carrier.position.x >= patrol_range:
		body_carrier.position.x = patrol_range
		_patrol_dir = -1.0
	elif body_carrier.position.x <= -patrol_range:
		body_carrier.position.x = -patrol_range
		_patrol_dir = 1.0
	visual_disc.rotation.y += 2.2 * delta


func _on_windup_start() -> void:
	AudioManager.play_at(body_carrier.global_position, "beep", -3.5, 1.1, 18.0)


func _windup_process(delta: float, progress: float) -> void:
	# Tell diegetik >= 0.7 dtk: berhenti, putar menghadap kucing/meong, bodi sedikit bergetar & LED berkedip cepat
	var target := lure_pos if lured else (get_player().global_position if get_player() != null else global_position)
	var to_t := target - body_carrier.global_position
	to_t.y = 0.0
	if to_t.length_squared() > 0.04:
		_chase_dir = to_t.normalized()
		var yaw := atan2(-_chase_dir.x, -_chase_dir.z)
		visual_disc.rotation.y = lerp_angle(visual_disc.rotation.y, yaw, delta * 9.0)
	visual_disc.position.x = sin(progress * 55.0) * 0.03 * progress


func _on_commit_start() -> void:
	visual_disc.position = Vector3.ZERO
	set_hazard(hitbox, true)
	AudioManager.play_at(body_carrier.global_position, "car_rev", -6.0, 1.6, 16.0)


func _commit_process(delta: float, t: float) -> bool:
	if _stun_timer > 0.0:
		return true
	var p := get_player()
	var target_pos := lure_pos
	if not lured and p != null and p.get("is_dead") != true:
		target_pos = p.global_position
	var to_target := target_pos - body_carrier.global_position
	to_target.y = 0.0
	if to_target.length_squared() > 0.05:
		var desired := to_target.normalized()
		_chase_dir = _chase_dir.lerp(desired, clampf(turn_smoothing * delta, 0.0, 1.0)).normalized()
		var next_pos := body_carrier.global_position + _chase_dir * chase_speed * delta
		var off := Vector2(next_pos.x - global_position.x, next_pos.z - global_position.z)
		if off.length() <= max_leash_radius:
			body_carrier.global_position = next_pos
		else:
			return true
		var yaw := atan2(-_chase_dir.x, -_chase_dir.z)
		visual_disc.rotation.y = lerp_angle(visual_disc.rotation.y, yaw, 8.0 * delta)
	elif lured:
		return true
	return t >= chase_duration


func _check_hazards() -> void:
	# Kucing yang sedang berdiri di atas pijakan (ottoman/perabot) tidak kena Roomba lantai
	if _stun_timer > 0.0 or not hitbox.monitoring:
		return
	for body in hitbox.get_overlapping_bodies():
		if _is_player(body):
			if body.global_position.y - body_carrier.global_position.y < 0.42:
				kill_player(body)
				return


func _recovery_process(delta: float, _t: float) -> void:
	if _stun_timer > 0.0:
		_stun_timer = maxf(_stun_timer - delta, 0.0)
		visual_disc.rotation.y += delta * 6.0
		visual_disc.rotation.z = sin(_stun_timer * 15.0) * 0.12
		if _stars_pivot != null:
			_stars_pivot.visible = _stun_timer > 0.0
		if _stun_timer <= 0.0:
			visual_disc.rotation.z = 0.0
		return
	# Bergeser sedikit kembali mendekati garis patroli setelah jeda
	if phase_time > recovery_time * 0.5:
		body_carrier.position.z = move_toward(body_carrier.position.z, 0.0, patrol_speed * 0.6 * delta)


func _on_reset() -> void:
	if _stun_timer > 0.0:
		return
	body_carrier.position = Vector3.ZERO
	visual_disc.position = Vector3.ZERO
	visual_disc.rotation = Vector3.ZERO
	if _stars_pivot != null:
		_stars_pivot.visible = false


func _on_ignore_meow() -> void:
	visual_disc.rotation.y += 0.45


func _knock_dir(player: Node3D) -> Vector3:
	var away := player.global_position - body_carrier.global_position
	away.y = 0.0
	return away.normalized() if away.length_squared() > 0.01 else Vector3.BACK


func get_kill_focus() -> Vector3:
	return body_carrier.global_position + Vector3(0.0, 0.6, 0.0)


func get_meow_point() -> Vector3:
	return body_carrier.global_position
