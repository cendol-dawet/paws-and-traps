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
