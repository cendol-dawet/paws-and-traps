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
	_build_visual()


# --- Visual Tahap 4 (SolidBody, TopHazardZone, roti BoxMesh terbang, dan timing tidak disentuh) ---
# Jendela telegraph = sisa _timer sebelum tembakan (sudah ada); visual hanya membacanya.
const TELEGRAPH: float = 0.45
var _body_new: Node3D
var _peek_toast: MeshInstance3D
var _heat_mat: StandardMaterial3D
var _pulse_phase: float = 0.0
var _bounce_t: float = 0.0


func _build_visual() -> void:
	for n in ["BodyMesh", "BaseTrim", "SideLever", "FrontSlot"]:
		(toaster_visual.get_node(n) as Node3D).visible = false
	var chrome := SoftShapes.chrome()
	var bakelite := DangerLook.body_material(Color(0.13, 0.1, 0.08), 0.35, 0.0, 0.5)
	var cream := SoftShapes.ceramic(Color(0.9, 0.86, 0.76))
	_body_new = Node3D.new()
	_body_new.name = "BodyRetro"
	toaster_visual.add_child(_body_new)
	# Bodi krom roti-tawar: kotak membulat besar (puncak lebih bulat lewat gembung atas)
	var size := Vector3(0.68, 0.58, 0.96)
	var cy := 0.15 + size.y * 0.5
	var body_m := SoftShapes.rounded_box(size, 0.15, Vector3(0.012, 0.03, 0.0))
	SoftShapes.mesh_instance(_body_new, body_m, chrome, Vector3(0, cy, 0))
	# Sabuk krem melingkar di pinggang bodi (memecah siluet krom & memberi skala)
	var belt_m := SoftShapes.rounded_box(Vector3(size.x + 0.02, 0.09, size.z + 0.02), 0.15)
	SoftShapes.mesh_instance(_body_new, belt_m, cream, Vector3(0, 0.27, 0))
	# Dua celah roti di atas (gelap) dengan bara merah samar di dalam
	_heat_mat = DangerLook.make_material(0.6)
	for sx in [-0.13, 0.13]:
		SoftShapes.mesh_instance(_body_new, SoftShapes.rounded_box(Vector3(0.11, 0.04, 0.64), 0.018), bakelite, Vector3(sx, cy + size.y * 0.5 + 0.01, 0))
		_box(_body_new, Vector3(sx, cy + size.y * 0.5 + 0.022, 0), Vector3(0.05, 0.01, 0.56), _heat_mat)
	# Alas bakelit membulat + 4 kaki bulat
	SoftShapes.mesh_instance(_body_new, SoftShapes.rounded_box(Vector3(0.76, 0.1, 1.04), 0.05), bakelite, Vector3(0, 0.1, 0))
	for fx in [-0.3, 0.3]:
		for fz in [-0.42, 0.42]:
			_cyl(_body_new, Vector3(fx, 0.035, fz), 0.05, 0.035, bakelite)
	# Tuas tekan di ujung +Z (alur + kenop) dan kenop pengatur gosong
	_box(_body_new, Vector3(0, 0.42, 0.485), Vector3(0.05, 0.3, 0.012), bakelite)
	SoftShapes.mesh_instance(_body_new, SoftShapes.rounded_box(Vector3(0.18, 0.07, 0.14), 0.03), bakelite, Vector3(0, 0.54, 0.54))
	var knob := _cyl(_body_new, Vector3(0.0, 0.33, 0.5), 0.065, 0.05, bakelite)
	knob.rotation.x = PI * 0.5
	# Muka tembak (+X): bingkai krom gelap + elemen pemanas merah membara (bahaya)
	SoftShapes.mesh_instance(_body_new, SoftShapes.rounded_box(Vector3(0.04, 0.42, 0.74), 0.03), bakelite, Vector3(0.335, 0.43, 0))
	_box(_body_new, Vector3(0.356, 0.43, 0), Vector3(0.012, 0.34, 0.64), _heat_mat)
	for gz in [-0.2, 0.0, 0.2]:
		_box(_body_new, Vector3(0.366, 0.43, gz), Vector3(0.012, 0.36, 0.025), chrome)
	# Roti visual yang menyembul dari celah saat telegraph (bukan roti hitbox)
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.72, 0.5, 0.28)
	tm.roughness = 0.9
	_peek_toast = _box(_body_new, Vector3(0.18, 0.4, 0), Vector3(0.14, 0.44, 0.46), tm)
	_peek_toast.visible = false


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, pos: Vector3, radius: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = h
	cm.radial_segments = 16
	cm.rings = 1
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _process(delta: float) -> void:
	var tele := 0.0
	if _player_in_range and _timer < TELEGRAPH:
		tele = 1.0 - clampf(_timer / TELEGRAPH, 0.0, 1.0)
	var urgency := 0.25 + 0.75 * tele if _player_in_range else 0.1
	_pulse_phase = DangerLook.pulse(_heat_mat, _pulse_phase, delta, urgency)
	# Roti menyembul makin jauh + bodi memantul selama telegraph
	_peek_toast.visible = tele > 0.0
	_peek_toast.position.x = lerpf(0.22, 0.42, tele) + sin(tele * 40.0) * 0.012 * tele
	if tele > 0.0:
		_bounce_t += delta
		_body_new.scale = Vector3(1.0, 1.0 + absf(sin(_bounce_t * 28.0)) * 0.06 * tele, 1.0)
	else:
		_bounce_t = 0.0
		_body_new.scale = Vector3.ONE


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
