extends TrapRhythm
## Kursi Kantor Beroda — Upgrade Tahap C (TrapRhythm + Tell >= 0.7 dtk + Meong + Sebab-Akibat 2 tabrak Roomba).
## Mempertahankan seluruh visual kulit cognac & caster merah Tahap 4.

@export var slide_speed: float = 14.5
@export var slide_distance: float = 11.2
@export var spin_speed: float = 15.0

var _traveled: float = 0.0
var _stun_timer: float = 0.0
var _stars_pivot: Node3D
var _solid_body: StaticBody3D

@onready var trigger_zone: Area3D = $TriggerZone
@onready var chair_carrier: Node3D = $ChairCarrier
@onready var chair_spin: Node3D = $ChairCarrier/ChairSpin
@onready var hitbox: Area3D = $ChairCarrier/Hitbox

const CASTER_RADIUS: float = 0.075
var _wheels: Array[Node3D] = []
var _danger_mat: StandardMaterial3D
var _pulse_phase: float = 0.0
var _idle_t: float = 0.0


func _build() -> void:
	windup_time = maxf(windup_time, 0.75)
	recovery_time = maxf(recovery_time, 0.9)
	cooldown_time = maxf(cooldown_time, 0.6)
	say_height = 2.0
	if death_caption == "":
		death_caption = "Kursi kantor beroda itu ada sopir hantunya!"
	if punchline == "":
		punchline = "Wiuuu~ Rapat darurat!"

	# Daftarkan area scene yang sudah ada ke TrapRhythm
	if trigger_zone != null:
		trigger_zone.body_entered.connect(_on_trigger_body_entered)
		trigger_zone.body_exited.connect(_on_trigger_body_exited)
		_triggers.append(trigger_zone)
	if hitbox != null:
		hitbox.monitoring = false
		_hazards.append(hitbox)

	_build_visual()
	_build_solid_blocker()
	_build_stun_stars()


func _build_solid_blocker() -> void:
	# Collider solid pas bodi kursi agar kucing tidak bisa berjalan menembus saat diam
	_solid_body = StaticBody3D.new()
	_solid_body.name = "ChairSolid"
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.44
	sh.height = 1.65
	cs.shape = sh
	cs.position = Vector3(0.0, 0.85, 0.0)
	_solid_body.add_child(cs)
	chair_carrier.add_child(_solid_body)


func _build_stun_stars() -> void:
	_stars_pivot = Node3D.new()
	_stars_pivot.name = "StunStars"
	_stars_pivot.position = Vector3(0.0, 2.05, 0.0)
	_stars_pivot.visible = false
	chair_carrier.add_child(_stars_pivot)
	var star_mat := StandardMaterial3D.new()
	star_mat.albedo_color = Color(1.0, 0.88, 0.2)
	star_mat.emission_enabled = true
	star_mat.emission = Color(1.0, 0.82, 0.15)
	star_mat.emission_energy_multiplier = 2.0
	for i in range(4):
		var a: float = TAU * float(i) / 4.0
		TrapMesh.sphere(_stars_pivot, Vector3(cos(a) * 0.45, 0.0, sin(a) * 0.45), 0.085, star_mat, Vector3.ONE, 8)


func _build_visual() -> void:
	for n in ["BaseLeg1", "BaseLeg2", "SeatCushion", "Backrest"]:
		var old := chair_spin.get_node_or_null(n) as Node3D
		if old != null:
			old.visible = false
	_danger_mat = DangerLook.make_material(0.4)
	var plastic := DangerLook.body_material(Color(0.13, 0.14, 0.16), 0.32, 0.0, 0.4)
	var fabric := SoftShapes.leather(Color(0.42, 0.22, 0.11))
	var chrome := SoftShapes.chrome()
	_add_cyl(chair_spin, Vector3(0, 0.15, 0), 0.11, 0.13, 0.1, plastic)
	for i in range(5):
		var ang := TAU * float(i) / 5.0
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.44, 0.06, 0.09)
		lm.material = plastic
		leg.mesh = lm
		leg.position = dir * 0.26 + Vector3(0, 0.15, 0)
		leg.rotation = Vector3(0.0, -ang, deg_to_rad(-6.0))
		chair_spin.add_child(leg)
		var tip := dir * 0.47
		_add_cyl(chair_spin, tip + Vector3(0, 0.13, 0), 0.03, 0.03, 0.06, chrome)
		var fork := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.1, 0.06, 0.08)
		fm.material = plastic
		fork.mesh = fm
		fork.position = tip + Vector3(0, CASTER_RADIUS + 0.04, 0)
		fork.rotation.y = -ang
		chair_spin.add_child(fork)
		var wheel_pivot := Node3D.new()
		wheel_pivot.position = tip + Vector3(0, CASTER_RADIUS, 0)
		wheel_pivot.rotation.y = -ang
		chair_spin.add_child(wheel_pivot)
		var wheel := Node3D.new()
		wheel_pivot.add_child(wheel)
		var w := _add_cyl(wheel, Vector3.ZERO, CASTER_RADIUS, CASTER_RADIUS, 0.06, _danger_mat)
		w.rotation.x = PI * 0.5
		_wheels.append(wheel)
	_add_cyl(chair_spin, Vector3(0, 0.4, 0), 0.045, 0.045, 0.46, chrome)
	_add_cyl(chair_spin, Vector3(0, 0.29, 0), 0.07, 0.08, 0.16, plastic)
	_add_cyl(chair_spin, Vector3(0, 0.63, 0), 0.36, 0.3, 0.08, plastic)
	var seat_m := SoftShapes.rounded_box(Vector3(0.92, 0.19, 0.86), 0.085, Vector3(0, 0.045, 0), 0.004, 9.0)
	SoftShapes.mesh_instance(chair_spin, seat_m, fabric, Vector3(0, 0.76, -0.02))
	var lip := _add_cyl(chair_spin, Vector3(0, 0.735, -0.42), 0.085, 0.085, 0.84, fabric)
	lip.rotation.z = PI * 0.5
	var back_root := Node3D.new()
	back_root.position = Vector3(0, 1.3, 0.4)
	back_root.rotation_degrees.x = 9.0
	chair_spin.add_child(back_root)
	var back_leather := SoftShapes.leather(Color(0.3, 0.16, 0.08))
	var shell_m := SoftShapes.rounded_box(Vector3(0.84, 0.82, 0.12), 0.055, Vector3(0, 0, 0.025))
	SoftShapes.mesh_instance(back_root, shell_m, back_leather, Vector3(0, 0, 0.04))
	var pad_m := SoftShapes.rounded_box(Vector3(0.78, 0.76, 0.15), 0.07, Vector3(0, 0, 0.05), 0.003, 9.0)
	SoftShapes.mesh_instance(back_root, pad_m, fabric, Vector3(0, 0, -0.04))
	var lumbar_m := SoftShapes.rounded_box(Vector3(0.7, 0.26, 0.08), 0.04, Vector3(0, 0, 0.025))
	SoftShapes.mesh_instance(back_root, lumbar_m, fabric, Vector3(0, -0.2, -0.13))
	var spine := MeshInstance3D.new()
	var spm := SoftShapes.rounded_box(Vector3(0.1, 0.5, 0.05), 0.02)
	spine.mesh = spm
	spine.material_override = chrome
	spine.position = Vector3(0, 0.9, 0.46)
	chair_spin.add_child(spine)
	for sx in [-0.49, 0.49]:
		_add_cyl(chair_spin, Vector3(sx, 0.86, 0.02), 0.03, 0.035, 0.22, plastic)
		SoftShapes.mesh_instance(chair_spin, SoftShapes.rounded_box(Vector3(0.1, 0.06, 0.42), 0.028), plastic, Vector3(sx, 0.99, 0.02))


func _add_cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 20
	cm.rings = 1
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _process(delta: float) -> void:
	if _danger_mat == null:
		return
	var urgency := 0.15
	if phase == Phase.WINDUP:
		urgency = 0.85
	elif phase == Phase.COMMIT:
		urgency = 1.0
	_pulse_phase = DangerLook.pulse(_danger_mat, _pulse_phase, delta, urgency)
	if _stars_pivot != null and _stars_pivot.visible:
		_stars_pivot.rotation.y += delta * 5.2


func _should_trigger() -> bool:
	if _stun_timer > 0.0:
		return false
	return player_in_trigger()


func _idle_process(delta: float, near: bool) -> void:
	if _stun_timer > 0.0:
		_stun_timer = maxf(_stun_timer - delta, 0.0)
		chair_spin.rotation.z = sin(_stun_timer * 14.0) * 0.16
		if _stars_pivot != null:
			_stars_pivot.visible = _stun_timer > 0.0
		if _stun_timer <= 0.0:
			chair_spin.rotation.z = 0.0
			_return_chair_home()
		return
	_idle_t += delta
	if near:
		# Tell halus saat kucing dekat: roda sedikit berderit gugup
		var k := sin(_idle_t * 6.0)
		chair_spin.rotation.y = lerpf(chair_spin.rotation.y, k * 0.08, delta * 8.0)
	else:
		chair_spin.rotation.y = lerp_angle(chair_spin.rotation.y, 0.0, delta * 5.0)
	chair_spin.position = Vector3.ZERO


func _on_windup_start() -> void:
	AudioManager.play_at(chair_carrier.global_position, "squeak", -4.0, 0.9, 16.0)


func _windup_process(delta: float, progress: float) -> void:
	# Tell diegetik >= 0.7 dtk: kursi mundur sedikit ancang-ancang, bergetar, dan roda caster berputar kencang di tempat
	var shake := sin(progress * 52.0) * 0.045 * progress
	chair_spin.position = Vector3(-0.18 * progress, 0.0, shake)
	chair_spin.rotation.z = deg_to_rad(10.0 * progress)
	chair_spin.rotation.y = sin(progress * 28.0) * 0.14
	for w in _wheels:
		w.rotation.z -= (12.0 + 18.0 * progress) * delta


func _on_commit_start() -> void:
	_traveled = 0.0
	chair_spin.position = Vector3.ZERO
	chair_spin.rotation.z = 0.0
	if _solid_body != null:
		_solid_body.set_deferred("collision_layer", 0)
	set_hazard(hitbox, true)
	AudioManager.play_at(chair_carrier.global_position, "whoosh", -3.0, 1.05, 18.0)


func _commit_process(delta: float, _t: float) -> bool:
	var step := slide_speed * delta
	chair_carrier.position.x += step
	_traveled += step
	chair_spin.rotation.y += spin_speed * delta
	for w in _wheels:
		w.rotation.z -= (slide_speed / CASTER_RADIUS) * delta

	# Sebab-Akibat 2 (Lorong): bila kursi kantor menabrak Roomba, keduanya saling bentur & pingsan 3.5 detik!
	for rb in get_tree().get_nodes_in_group("roomba_traps"):
		if not is_instance_valid(rb) or rb == self:
			continue
		var rb_carrier := rb.get_node_or_null("BodyCarrier") as Node3D
		var rb_pos: Vector3 = rb_carrier.global_position if rb_carrier != null else (rb as Node3D).global_position
		var dist := Vector2(chair_carrier.global_position.x - rb_pos.x, chair_carrier.global_position.z - rb_pos.z).length()
		if dist < 1.55:
			if rb.has_method("stun_from_collision"):
				rb.call("stun_from_collision", 3.5)
			stun_from_collision(3.5)
			float_text(chair_carrier, Vector3(0.0, 2.2, 0.0), "DUAR! Tabrakan kantor!", Color(1.0, 0.9, 0.35), 2.0)
			return true

	return _traveled >= slide_distance


func stun_from_collision(duration: float = 3.5) -> void:
	_stun_timer = maxf(_stun_timer, duration)
	set_hazard(hitbox, false)
	if _stars_pivot != null:
		_stars_pivot.visible = true
	AudioManager.play_roomba_bonk(chair_carrier.global_position)


func _on_recovery_start() -> void:
	if _solid_body != null:
		_solid_body.set_deferred("collision_layer", 1)


func _recovery_process(delta: float, _t: float) -> void:
	if _stun_timer > 0.0:
		_stun_timer = maxf(_stun_timer - delta, 0.0)
		chair_spin.rotation.z = sin(_stun_timer * 14.0) * 0.16
		return
	# Berguling pelan kembali ke pangkal saat recovery selesai
	chair_spin.rotation.y = lerp_angle(chair_spin.rotation.y, 0.0, delta * 5.0)


func _return_chair_home() -> void:
	var tw := create_tween()
	tw.tween_property(chair_carrier, "position", Vector3.ZERO, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(chair_spin, "rotation", Vector3.ZERO, 0.36)


func _on_reset() -> void:
	if _stun_timer > 0.0:
		return
	chair_carrier.position = Vector3.ZERO
	chair_spin.position = Vector3.ZERO
	chair_spin.rotation = Vector3.ZERO
	if _solid_body != null:
		_solid_body.set_deferred("collision_layer", 1)
	if _stars_pivot != null:
		_stars_pivot.visible = false


func _on_ignore_meow() -> void:
	var tw := create_tween()
	tw.tween_property(chair_spin, "rotation:y", deg_to_rad(50.0), 0.18).set_trans(Tween.TRANS_SINE)
	tw.tween_property(chair_spin, "rotation:y", 0.0, 0.25)


func _knock_dir(player: Node3D) -> Vector3:
	var world_dir := global_transform.basis.x.normalized()
	var away := player.global_position - chair_carrier.global_position
	away.y = 0.0
	return (world_dir * 1.2 + away).normalized()


func get_kill_focus() -> Vector3:
	return chair_carrier.global_position + Vector3(0.0, 1.0, 0.0)


func get_meow_point() -> Vector3:
	return chair_carrier.global_position
