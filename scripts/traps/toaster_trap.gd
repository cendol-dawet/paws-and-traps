extends TrapRhythm
## Toaster Pelontar Roti — Upgrade Tahap C (TrapRhythm + Tell >= 0.7 dtk + predict_player_pos +
## Meong F/RMB + SFX DING! + Sebab-Akibat 1: roti gosong mengganjal Pintu Kulkas 3.5 dtk).
## Mempertahankan visual toaster krom retro Tahap 4 dan SolidBody anti-lompat.

@export var toast_speed: float = 15.5
@export var toast_lifetime: float = 1.45
## Target opsional untuk Sebab-Akibat 1 (Dapur): jika di-set atau ada fridge_traps di jalur, roti mengganjal kulkas
@export var cause_effect_fridge_path: NodePath = NodePath("")

var _active_toasts: Array[Dictionary] = []
var _toast_mesh: BoxMesh
var _toast_shape: BoxShape3D

@onready var trigger_zone: Area3D = $TriggerZone
@onready var top_hazard_zone: Area3D = $TopHazardZone
@onready var toaster_visual: Node3D = $ToasterVisual
@onready var launch_point: Marker3D = $LaunchPoint

var _body_new: Node3D
var _peek_toast: MeshInstance3D
var _lever_knob: Node3D
var _heat_mat: StandardMaterial3D
var _pulse_phase: float = 0.0
var _bounce_t: float = 0.0


func _build() -> void:
	windup_time = maxf(windup_time, 0.75)
	recovery_time = maxf(recovery_time, 0.85)
	cooldown_time = maxf(cooldown_time, 0.55)
	say_height = 1.6
	if death_caption == "":
		death_caption = "Kena roti gosong hangat langsung dari pemanggang!"
	if punchline == "":
		punchline = "DING! Sarapan siap, Pus!"

	var toast_mat := StandardMaterial3D.new()
	toast_mat.albedo_color = Color(0.24, 0.14, 0.08, 1.0)
	toast_mat.roughness = 0.85

	_toast_mesh = BoxMesh.new()
	_toast_mesh.size = Vector3(0.46, 0.44, 0.14)
	_toast_mesh.material = toast_mat

	_toast_shape = BoxShape3D.new()
	_toast_shape.size = Vector3(0.48, 0.46, 0.24)

	if trigger_zone != null:
		trigger_zone.body_entered.connect(_on_trigger_body_entered)
		trigger_zone.body_exited.connect(_on_trigger_body_exited)
		_triggers.append(trigger_zone)
	if top_hazard_zone != null:
		top_hazard_zone.body_entered.connect(_on_top_hazard_entered)

	_build_visual()


func _build_visual() -> void:
	for n in ["BodyMesh", "BaseTrim", "SideLever", "FrontSlot"]:
		var old := toaster_visual.get_node_or_null(n) as Node3D
		if old != null:
			old.visible = false
	var chrome := SoftShapes.chrome()
	var bakelite := DangerLook.body_material(Color(0.13, 0.1, 0.08), 0.35, 0.0, 0.5)
	var cream := SoftShapes.ceramic(Color(0.9, 0.86, 0.76))
	_body_new = Node3D.new()
	_body_new.name = "BodyRetro"
	toaster_visual.add_child(_body_new)
	var size := Vector3(0.68, 0.58, 0.96)
	var cy := 0.15 + size.y * 0.5
	var body_m := SoftShapes.rounded_box(size, 0.15, Vector3(0.012, 0.03, 0.0))
	SoftShapes.mesh_instance(_body_new, body_m, chrome, Vector3(0, cy, 0))
	var belt_m := SoftShapes.rounded_box(Vector3(size.x + 0.02, 0.09, size.z + 0.02), 0.15)
	SoftShapes.mesh_instance(_body_new, belt_m, cream, Vector3(0, 0.27, 0))
	_heat_mat = DangerLook.make_material(0.6)
	for sx in [-0.13, 0.13]:
		SoftShapes.mesh_instance(_body_new, SoftShapes.rounded_box(Vector3(0.11, 0.04, 0.64), 0.018), bakelite, Vector3(sx, cy + size.y * 0.5 + 0.01, 0))
		_box(_body_new, Vector3(sx, cy + size.y * 0.5 + 0.022, 0), Vector3(0.05, 0.01, 0.56), _heat_mat)
	SoftShapes.mesh_instance(_body_new, SoftShapes.rounded_box(Vector3(0.76, 0.1, 1.04), 0.05), bakelite, Vector3(0, 0.1, 0))
	for fx in [-0.3, 0.3]:
		for fz in [-0.42, 0.42]:
			_cyl(_body_new, Vector3(fx, 0.035, fz), 0.05, 0.035, bakelite)
	_box(_body_new, Vector3(0, 0.42, 0.485), Vector3(0.05, 0.3, 0.012), bakelite)
	_lever_knob = SoftShapes.mesh_instance(_body_new, SoftShapes.rounded_box(Vector3(0.18, 0.07, 0.14), 0.03), bakelite, Vector3(0, 0.54, 0.54))
	var knob := _cyl(_body_new, Vector3(0.0, 0.33, 0.5), 0.065, 0.05, bakelite)
	knob.rotation.x = PI * 0.5
	SoftShapes.mesh_instance(_body_new, SoftShapes.rounded_box(Vector3(0.04, 0.42, 0.74), 0.03), bakelite, Vector3(0.335, 0.43, 0))
	_box(_body_new, Vector3(0.356, 0.43, 0), Vector3(0.012, 0.34, 0.64), _heat_mat)
	for gz in [-0.2, 0.0, 0.2]:
		_box(_body_new, Vector3(0.366, 0.43, gz), Vector3(0.012, 0.36, 0.025), chrome)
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
	if _heat_mat == null:
		return
	var tele := clampf(phase_time / windup_time, 0.0, 1.0) if phase == Phase.WINDUP else 0.0
	var urgency := 0.2 + 0.8 * tele if phase == Phase.WINDUP else (0.9 if phase == Phase.COMMIT else 0.12)
	_pulse_phase = DangerLook.pulse(_heat_mat, _pulse_phase, delta, urgency)
	_peek_toast.visible = tele > 0.05
	if tele > 0.05:
		_peek_toast.position.x = lerpf(0.22, 0.43, tele) + sin(tele * 44.0) * 0.015 * tele
		if _lever_knob != null:
			_lever_knob.position.y = lerpf(0.54, 0.34, minf(tele * 2.2, 1.0))
		_bounce_t += delta
		_body_new.scale = Vector3(1.0, 1.0 + absf(sin(_bounce_t * 30.0)) * 0.07 * tele, 1.0)
	else:
		_bounce_t = 0.0
		_body_new.scale = Vector3.ONE
		if _lever_knob != null:
			_lever_knob.position.y = 0.54


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_step_projectiles(delta)


func _step_projectiles(delta: float) -> void:
	if _active_toasts.is_empty():
		return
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
		# Cek Sebab-Akibat 1: roti mengenai Pintu Kulkas di dapur -> mengganjal kulkas 3.5 detik!
		for fr in get_tree().get_nodes_in_group("fridge_traps"):
			if not is_instance_valid(fr):
				continue
			var fp := (fr as Node3D).global_position
			var d := Vector2(area.global_position.x - fp.x, area.global_position.z - fp.z).length()
			if d < 2.25 and bool(data.get("can_jam_fridge", false)):
				if fr.has_method("jam_with_toast"):
					fr.call("jam_with_toast", 3.5)
				hit = true
				break

		if not hit:
			for body in area.get_overlapping_bodies():
				if _is_player(body):
					kill_player(body, vel.normalized())
					hit = true
					break
				elif body is StaticBody3D and body != $SolidBody:
					hit = true
					break

		if hit or float(data["life"]) <= 0.0:
			area.queue_free()
			_active_toasts.remove_at(i)


func _on_windup_start() -> void:
	AudioManager.play_at(global_position, "door_click", -3.0, 1.35, 16.0)


func _on_commit_start() -> void:
	_fire_toast()


func _commit_process(_delta: float, t: float) -> bool:
	return t >= 0.22


func _on_top_hazard_entered(body: Node3D) -> void:
	if decor_only or phase == Phase.FROZEN:
		return
	if _is_player(body):
		kill_player(body, Vector3.UP)


func _fire_toast() -> void:
	AudioManager.play_toaster_ding(global_position)
	toaster_visual.scale = Vector3(1.16, 0.85, 1.16)
	var tw := create_tween()
	tw.tween_property(toaster_visual, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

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

	var base_dir := global_transform.basis.x.normalized()
	var dir := base_dir
	var can_jam := false

	# Jika dipancing Meong (F / RMB), dan ada kulkas dekat di Dapur -> arahkan roti ke Pintu Kulkas (Sebab-Akibat 1)!
	if lured:
		var fridge_target: Node3D = null
		if cause_effect_fridge_path != NodePath("") and has_node(cause_effect_fridge_path):
			fridge_target = get_node(cause_effect_fridge_path) as Node3D
		if fridge_target == null:
			var best_d := 12.0
			for fr in get_tree().get_nodes_in_group("fridge_traps"):
				if is_instance_valid(fr):
					var dd := (fr as Node3D).global_position.distance_to(global_position)
					if dd < best_d:
						best_d = dd
						fridge_target = fr as Node3D
		if fridge_target != null:
			var to_fr := fridge_target.global_position + Vector3(0.0, 0.5, -1.2) - launch_point.global_position
			to_fr.y = 0.0
			if to_fr.length_squared() > 0.1:
				dir = to_fr.normalized()
				can_jam = true
	else:
		# Prediksi posisi kucing dengan predict_player_pos (dibatasi kerucut ±24 derajat agar tetap alami)
		var p := get_player()
		if p != null and p.get("is_dead") != true:
			var pred := predict_player_pos(0.28)
			var to_p := pred - launch_point.global_position
			to_p.y = 0.0
			if to_p.length_squared() > 0.2:
				var want := to_p.normalized()
				var ang := base_dir.signed_angle_to(want, Vector3.UP)
				var clamped := clampf(ang, deg_to_rad(-24.0), deg_to_rad(24.0))
				dir = base_dir.rotated(Vector3.UP, clamped).normalized()

	_active_toasts.append({
		"area": toast_area,
		"velocity": dir * toast_speed,
		"life": toast_lifetime,
		"can_jam_fridge": can_jam,
	})


func _clear_toasts() -> void:
	for data in _active_toasts:
		var a: Area3D = data["area"]
		if is_instance_valid(a):
			a.queue_free()
	_active_toasts.clear()


func _on_reset() -> void:
	_clear_toasts()


func freeze_trap() -> void:
	super.freeze_trap()
	_clear_toasts()


func _on_ignore_meow() -> void:
	toaster_visual.scale = Vector3(1.06, 0.94, 1.06)
	var tw := create_tween()
	tw.tween_property(toaster_visual, "scale", Vector3.ONE, 0.18)
