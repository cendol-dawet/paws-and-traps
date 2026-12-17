extends Node3D

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")

@export var apple_speed: float = 14.8
@export var shots_per_burst: int = 2
@export var burst_interval: float = 0.18
@export var shoot_cooldown: float = 1.55

var _cooldown_timer: float = 0.0
var _is_shooting: bool = false
var _tracked_player: Node3D = null
var _active_apples: Array[Dictionary] = []

var _apple_mesh: SphereMesh
var _apple_shape: SphereShape3D

@onready var detect_zone: Area3D = $DetectZone
@onready var crown_pivot: Node3D = $CrownPivot
@onready var launch_point: Marker3D = $CrownPivot/LaunchPoint


func _ready() -> void:
	LevelPropKit.apply_tree_textures(self)
	var apple_mat := StandardMaterial3D.new()
	apple_mat.albedo_color = Color(0.92, 0.14, 0.16, 1.0)
	apple_mat.roughness = 0.28
	apple_mat.emission_enabled = true
	apple_mat.emission = Color(0.65, 0.08, 0.08, 1.0)
	apple_mat.emission_energy_multiplier = 0.18

	_apple_mesh = SphereMesh.new()
	_apple_mesh.radius = 0.28
	_apple_mesh.height = 0.54
	_apple_mesh.material = apple_mat

	_apple_shape = SphereShape3D.new()
	_apple_shape.radius = 0.36

	detect_zone.body_entered.connect(_on_detect_entered)
	detect_zone.body_exited.connect(_on_detect_exited)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(0.0, _cooldown_timer - delta)

	if not _is_shooting and _cooldown_timer <= 0.0 and is_instance_valid(_tracked_player):
		if _tracked_player.get("is_dead") != true:
			_fire_burst(_tracked_player)

	# Gerakkan seluruh proyektil apel aktif & cek tabrakan dengan pemain
	for i in range(_active_apples.size() - 1, -1, -1):
		var data := _active_apples[i]
		var area: Area3D = data["area"]
		if not is_instance_valid(area):
			_active_apples.remove_at(i)
			continue

		var vel: Vector3 = data["velocity"]
		area.global_position += vel * delta
		area.rotation.x += 10.0 * delta
		area.rotation.z += 8.0 * delta
		data["life"] = float(data["life"]) - delta

		# Pastikan apel tetap sejajar tinggi kucing setelah mencapai permukaan tanah
		if area.global_position.y < 0.34:
			area.global_position.y = 0.34
			vel.y = 0.0
			data["velocity"] = vel

		var hit := false
		for body in area.get_overlapping_bodies():
			if _is_player(body):
				if body.has_method("hit_by_trap"):
					var knock := Vector3(vel.x, 0.0, vel.z).normalized()
					body.call("hit_by_trap", knock)
				hit = true
				break
			elif body is StaticBody3D and body != $TrunkBody:
				hit = true
				break

		if hit or float(data["life"]) <= 0.0:
			area.queue_free()
			_active_apples.remove_at(i)

	if not _is_shooting and _cooldown_timer <= 0.0 and _tracked_player == null and _active_apples.is_empty():
		set_physics_process(false)


func _on_detect_entered(body: Node3D) -> void:
	if _is_player(body):
		_tracked_player = body
		set_physics_process(true)


func _on_detect_exited(body: Node3D) -> void:
	if body == _tracked_player:
		_tracked_player = null


func _fire_burst(target: Node3D) -> void:
	_is_shooting = true

	# Animasi tajuk pohon bergoyang sebelum melontarkan apel
	var tw := create_tween()
	tw.tween_property(crown_pivot, "scale", Vector3(1.12, 0.9, 1.12), 0.1)
	tw.tween_property(crown_pivot, "scale", Vector3.ONE, 0.22)\
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	for s in range(shots_per_burst):
		if not is_inside_tree() or not is_instance_valid(target):
			break
		_spawn_apple_projectile(target)
		if s < shots_per_burst - 1:
			await get_tree().create_timer(burst_interval).timeout

	_cooldown_timer = shoot_cooldown
	_is_shooting = false


func _spawn_apple_projectile(target: Node3D) -> void:
	var apple_area := Area3D.new()
	apple_area.monitorable = false

	var col := CollisionShape3D.new()
	col.shape = _apple_shape
	apple_area.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = _apple_mesh
	apple_area.add_child(mesh_inst)

	get_tree().current_scene.add_child(apple_area)
	var origin := launch_point.global_position
	apple_area.global_position = origin

	var aim_pos := target.global_position + Vector3(0.0, 0.32, 0.0)
	var dir := (aim_pos - origin).normalized()
	_active_apples.append({
		"area": apple_area,
		"velocity": dir * apple_speed,
		"life": 1.65,
	})


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
