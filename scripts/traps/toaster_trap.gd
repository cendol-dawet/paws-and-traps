extends Node3D

@export var toast_speed: float = 16.0
@export var fire_interval: float = 1.35
@export var toast_lifetime: float = 1.35

var _timer: float = 0.9
var _active_toasts: Array[Dictionary] = []
var _player_in_range: bool = false

var _toast_mesh: BoxMesh
var _toast_shape: BoxShape3D

@onready var trigger_zone: Area3D = $TriggerZone
@onready var top_hazard_zone: Area3D = $TopHazardZone
@onready var toaster_visual: Node3D = $ToasterVisual
@onready var launch_point: Marker3D = $LaunchPoint


func _ready() -> void:
	var toast_mat := StandardMaterial3D.new()
	toast_mat.albedo_color = Color(0.24, 0.14, 0.08, 1.0)
	toast_mat.roughness = 0.85

	_toast_mesh = BoxMesh.new()
	_toast_mesh.size = Vector3(0.46, 0.44, 0.14)
	_toast_mesh.material = toast_mat

	_toast_shape = BoxShape3D.new()
	_toast_shape.size = Vector3(0.56, 0.54, 0.34)

	trigger_zone.body_entered.connect(_on_trigger_entered)
	trigger_zone.body_exited.connect(_on_trigger_exited)
	top_hazard_zone.body_entered.connect(_on_top_hazard_entered)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _player_in_range:
		_timer -= delta
		if _timer <= 0.0:
			_fire_toast()
			_timer = fire_interval

	for i in range(_active_toasts.size() - 1, -1, -1):
		var data := _active_toasts[i]
		var area: Area3D = data["area"]
		if not is_instance_valid(area):
			_active_toasts.remove_at(i)
			continue

		var vel: Vector3 = data["velocity"]
		area.global_position += vel * delta
		area.rotation.z -= 9.5 * delta
		data["life"] = float(data["life"]) - delta

		var hit := false
		for body in area.get_overlapping_bodies():
			if _is_player(body):
				if body.has_method("hit_by_trap"):
					body.call("hit_by_trap", vel.normalized())
				hit = true
				break
			elif body is StaticBody3D and body != $SolidBody:
				# Hancurkan roti gosong jika menabrak tembok/perabotan agar tidak menembus ruangan
				hit = true
				break

		if hit or float(data["life"]) <= 0.0:
			area.queue_free()
			_active_toasts.remove_at(i)

	if not _player_in_range and _active_toasts.is_empty():
		set_physics_process(false)


func _on_trigger_entered(body: Node3D) -> void:
	if _is_player(body):
		_player_in_range = true
		set_physics_process(true)
		if _timer > 0.35:
			_fire_toast()
			_timer = fire_interval


func _on_trigger_exited(body: Node3D) -> void:
	if _is_player(body):
		_player_in_range = false


func _on_top_hazard_entered(body: Node3D) -> void:
	if _is_player(body) and body.has_method("hit_by_trap"):
		body.call("hit_by_trap", Vector3.UP)


func _fire_toast() -> void:
	# Efek pantulan kecil pada bodi toaster saat melontarkan roti
	toaster_visual.scale = Vector3(1.15, 0.86, 1.15)
	var tw := create_tween()
	tw.tween_property(toaster_visual, "scale", Vector3.ONE, 0.18)\
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	var toast_area := Area3D.new()
	toast_area.monitorable = false

	var col := CollisionShape3D.new()
	col.shape = _toast_shape
	toast_area.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = _toast_mesh
	toast_area.add_child(mesh_inst)

	get_tree().current_scene.add_child(toast_area)
	toast_area.global_position = launch_point.global_position

	var dir := global_transform.basis.x.normalized()
	_active_toasts.append({
		"area": toast_area,
		"velocity": dir * toast_speed,
		"life": toast_lifetime,
	})


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
