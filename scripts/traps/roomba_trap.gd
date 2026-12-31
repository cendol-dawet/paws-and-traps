extends Node3D

@export var patrol_range: float = 4.2
@export var patrol_speed: float = 2.8
@export var chase_speed: float = 4.4
@export var max_leash_radius: float = 10.5
@export var turn_smoothing: float = 3.8
@export var pause_duration: float = 0.85

var _patrol_dir: float = 1.0
var _chase_dir: Vector3 = Vector3.FORWARD
var _tracked_player: Node3D = null
var _was_chasing: bool = false
var _pause_timer: float = 0.0
var _led_time: float = 0.0
var _led_mat: StandardMaterial3D

@onready var detect_zone: Area3D = $DetectZone
@onready var body_carrier: Node3D = $BodyCarrier
@onready var visual_disc: Node3D = $BodyCarrier/VisualDisc
@onready var led_mesh: MeshInstance3D = $BodyCarrier/VisualDisc/LedLight
@onready var hitbox: Area3D = $BodyCarrier/Hitbox


func _ready() -> void:
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(1.0, 0.14, 0.14, 1.0)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(1.0, 0.12, 0.12, 1.0)
	_led_mat.emission_energy_multiplier = 1.2
	led_mesh.material_override = _led_mat

	detect_zone.body_entered.connect(_on_detect_entered)
	detect_zone.body_exited.connect(_on_detect_exited)
	hitbox.body_entered.connect(_on_hitbox_entered)
	_build_visual()


# --- Visual Tahap 4 (Hitbox, DetectZone, dan logika gerak tidak disentuh) ---
const LED_PATROL := Color(0.2, 1.0, 0.45)
const LED_CHASE := Color(1.0, 0.1, 0.08)
const LED_PAUSE := Color(1.0, 0.68, 0.12)
var _bumper_mat: StandardMaterial3D
var _pulse_phase: float = 0.0
var _side_brush: Node3D
var _zone_root: Node3D
var _zone_mats: Array[StandardMaterial3D] = []
var _zone_alpha: float = 0.0


func _build_visual() -> void:
	var shell := DangerLook.body_material(Color(0.09, 0.1, 0.12), 0.28, 0.1, 0.6)
	var trim := DangerLook.body_material(Color(0.32, 0.34, 0.38), 0.3, 0.5)
	# Cincin atas merah lama -> panel gelap mengilap; merah khusus bumper (bahaya)
	(visual_disc.get_node("RedAccent") as MeshInstance3D).material_override = trim
	(visual_disc.get_node("BaseDisc") as MeshInstance3D).material_override = shell
	(visual_disc.get_node("CenterCap") as MeshInstance3D).material_override = shell
	# Bibir atas membulat (bevel)
	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.5
	rm.outer_radius = 0.61
	rm.material = shell
	rim.mesh = rm
	rim.position.y = 0.19
	rim.scale = Vector3(1.0, 0.55, 1.0)
	visual_disc.add_child(rim)
	# Bumper keliling merah berdenyut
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
	# Bingkai terang di sekitar LED supaya status kontras dengan bodi hitam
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
	# Sikat samping di depan-kiri bawah, berputar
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


## Zona deteksi transparan di lantai: radius dibaca dari CylinderShape3D DetectZone saat runtime.
## Muncul (memudar masuk) hanya saat kucing terdeteksi, agar tidak mengotori ruangan.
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
	var tracking := is_instance_valid(_tracked_player)
	var pausing := _pause_timer > 0.0
	var urgency := 1.0 if _was_chasing else (0.6 if pausing else 0.15)
	_pulse_phase = DangerLook.pulse(_bumper_mat, _pulse_phase, delta, urgency)
	var led_col := LED_CHASE if _was_chasing else (LED_PAUSE if pausing else LED_PATROL)
	_led_mat.albedo_color = led_col
	_led_mat.emission = led_col
	if _side_brush != null:
		_side_brush.rotation.y += (22.0 if _was_chasing else 12.0) * delta
	if _zone_root != null:
		_zone_alpha = move_toward(_zone_alpha, 1.0 if tracking else 0.0, delta * 2.5)
		_zone_root.visible = _zone_alpha > 0.001
		for m in _zone_mats:
			m.albedo_color.a = _zone_alpha * float(m.get_meta("max_a")) * (0.75 + 0.25 * sin(_pulse_phase))


func _physics_process(delta: float) -> void:
	if _pause_timer > 0.0:
		_pause_timer = maxf(0.0, _pause_timer - delta)
		_led_time += delta * 2.5
		_led_mat.emission_energy_multiplier = 0.5 + absf(sin(_led_time)) * 0.6
		_check_hit()
		return

	var is_chasing := false
	if is_instance_valid(_tracked_player) and _tracked_player.get("is_dead") != true:
		var dist_from_home := Vector2(
			_tracked_player.global_position.x - global_position.x,
			_tracked_player.global_position.z - global_position.z
		).length()
		var self_dist_from_home := Vector2(body_carrier.position.x, body_carrier.position.z).length()
		if dist_from_home <= max_leash_radius and self_dist_from_home <= max_leash_radius:
			is_chasing = true
		elif _was_chasing:
			# Mencapai batas jarak -> jeda berhenti singkat agar pemain punya jendela waktu melintas
			_was_chasing = false
			_pause_timer = pause_duration
			return

	_led_time += delta * (10.0 if is_chasing else 3.2)
	_led_mat.emission_energy_multiplier = 0.8 + absf(sin(_led_time)) * (2.2 if is_chasing else 0.9)

	if is_chasing:
		var to_player := _tracked_player.global_position - body_carrier.global_position
		to_player.y = 0.0
		if to_player.length_squared() > 0.04:
			var desired := to_player.normalized()
			if not _was_chasing:
				_chase_dir = desired
			else:
				# Perlambatan belok (turn smoothing) agar bisa digocek dengan adil
				_chase_dir = _chase_dir.lerp(desired, clampf(turn_smoothing * delta, 0.0, 1.0)).normalized()
			body_carrier.global_position += _chase_dir * chase_speed * delta
			var target_yaw := atan2(-_chase_dir.x, -_chase_dir.z)
			visual_disc.rotation.y = lerp_angle(visual_disc.rotation.y, target_yaw, 8.0 * delta)
		_was_chasing = true
	else:
		if _was_chasing:
			_was_chasing = false
			_pause_timer = pause_duration
			return
		# Kembali halus ke garis patroli lokal (z = 0) lalu patroli bolak-balik pada sumbu X lokal
		body_carrier.position.z = move_toward(body_carrier.position.z, 0.0, patrol_speed * delta)
		body_carrier.position.x += _patrol_dir * patrol_speed * delta
		if body_carrier.position.x >= patrol_range:
			body_carrier.position.x = patrol_range
			_patrol_dir = -1.0
		elif body_carrier.position.x <= -patrol_range:
			body_carrier.position.x = -patrol_range
			_patrol_dir = 1.0
		visual_disc.rotation.y += 2.0 * delta

	_check_hit()


func _check_hit() -> void:
	for body in hitbox.get_overlapping_bodies():
		if _is_player(body):
			# Jika kucing melompat cukup tinggi di atas pijakan aman (ottoman), jangan kena
			if body.global_position.y - body_carrier.global_position.y < 0.42:
				_hit_player(body)
				break


func _on_detect_entered(body: Node3D) -> void:
	if _is_player(body):
		_tracked_player = body


func _on_detect_exited(body: Node3D) -> void:
	if body == _tracked_player:
		_tracked_player = null


func _on_hitbox_entered(body: Node3D) -> void:
	if _is_player(body) and body.global_position.y - body_carrier.global_position.y < 0.42:
		_hit_player(body)


func _hit_player(player: Node3D) -> void:
	if player.has_method("hit_by_trap"):
		var away := player.global_position - body_carrier.global_position
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = Vector3(0.0, 0.0, 1.0)
		player.call("hit_by_trap", away.normalized())


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
