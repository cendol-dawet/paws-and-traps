extends TrapRhythm
## Botol Semprotan Air — Upgrade Tahap C (TrapRhythm + Tell >= 0.7 dtk + Meong + SFX PSSH!).
## Pendorong non-fatal yang menyemprot kucing mundur atau menuju jebakan di seberangnya.
## Mempertahankan model multi_cleaner_bottle CC0, kabut GPU, dan bekas basah Tahap 4.

@export var spray_duration: float = 1.25
@export var push_strength: float = 12.6

@onready var trigger_zone: Area3D = $TriggerZone
@onready var spray_area: Area3D = $SprayArea
@onready var bottle_pivot: Node3D = $BottlePivot
@onready var mist_pivot: Node3D = $MistPivot
@onready var mist_particles: CPUParticles3D = $MistParticles

const BOTTLE_PATH := "res://assets/interior/models/multi_cleaner_bottle/multi_cleaner_bottle_1k.gltf"
const BOTTLE_SCALE: float = 3.5
const NOZZLE := Vector3(0.38, 0.87, 0.0)
var _gpu_mist: GPUParticles3D
var _wet: Decal
var _wet_tw: Tween
var _danger_mat: StandardMaterial3D
var _lever_node: Node3D
var _lever_base_rot_z: float = -0.24
var _pulse_phase: float = 0.0


func _build() -> void:
	windup_time = maxf(windup_time, 0.72)
	recovery_time = maxf(recovery_time, 1.0)
	cooldown_time = maxf(cooldown_time, 0.55)
	say_height = 1.65
	commit_shake = false
	if death_caption == "":
		death_caption = "Basah kuyup! Kucing paling benci disemprot!"
	if punchline == "":
		punchline = "PSSH! Hus, turun dari situ!"

	mist_pivot.visible = false
	mist_pivot.scale = Vector3(0.02, 1.0, 1.0)
	mist_particles.emitting = false

	if trigger_zone != null:
		trigger_zone.body_entered.connect(_on_trigger_body_entered)
		trigger_zone.body_exited.connect(_on_trigger_body_exited)
		_triggers.append(trigger_zone)

	_build_visual()
	_build_solid_body()


func _build_solid_body() -> void:
	# Collider solid bodi botol agar kucing tidak bisa berjalan menembus botol
	var sb := StaticBody3D.new()
	sb.name = "BottleSolid"
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.68, 1.25, 0.68)
	cs.shape = sh
	cs.position = Vector3(0.0, 0.62, 0.0)
	sb.add_child(cs)
	add_child(sb)


func _build_visual() -> void:
	if ResourceLoader.exists(BOTTLE_PATH):
		var model := (load(BOTTLE_PATH) as PackedScene).instantiate() as Node3D
		if model != null:
			model.name = "BottleModel"
			model.scale = Vector3.ONE * BOTTLE_SCALE
			bottle_pivot.add_child(model)
			for n in ["BottleBody", "BottleNeck"]:
				(bottle_pivot.get_node(n) as Node3D).visible = false
			_tint_bottle(model)
			var head := bottle_pivot.get_node("NozzleHead") as MeshInstance3D
			head.position = Vector3(0.1, 0.87, 0.0)
			head.mesh = SoftShapes.rounded_box(Vector3(0.44, 0.17, 0.2), 0.07, Vector3(0, 0.015, 0.01))
			head.material_override = SoftShapes.ceramic(Color(0.1, 0.2, 0.38))
			var collar := MeshInstance3D.new()
			collar.mesh = SoftShapes.rounded_box(Vector3(0.2, 0.1, 0.2), 0.05)
			collar.material_override = head.material_override
			collar.position = Vector3(0.0, 0.8, 0.0)
			bottle_pivot.add_child(collar)
			var barrel := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.045
			bm.bottom_radius = 0.055
			bm.height = 0.12
			barrel.mesh = bm
			barrel.material_override = SoftShapes.plain(Color(0.92, 0.92, 0.9), 0.35)
			barrel.rotation.z = -PI * 0.5
			barrel.position = Vector3(0.3, 0.87, 0.0)
			bottle_pivot.add_child(barrel)
			var lever := bottle_pivot.get_node("TriggerLever") as MeshInstance3D
			lever.position = Vector3(0.25, 0.72, 0.0)
			lever.rotation_degrees.z = -14.0
			lever.mesh = SoftShapes.rounded_box(Vector3(0.09, 0.27, 0.11), 0.04, Vector3(0.02, 0, 0))
	_danger_mat = DangerLook.make_material(0.35)
	_lever_node = bottle_pivot.get_node("TriggerLever") as Node3D
	_lever_base_rot_z = _lever_node.rotation.z
	(_lever_node as MeshInstance3D).material_override = _danger_mat
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.05
	tm.bottom_radius = 0.07
	tm.height = 0.1
	tm.material = _danger_mat
	tip.mesh = tm
	tip.rotation.z = -PI * 0.5
	tip.position = Vector3(0.38, (bottle_pivot.get_node("NozzleHead") as Node3D).position.y, 0.0)
	bottle_pivot.add_child(tip)
	_build_gpu_mist()
	_build_wet_decal()


func _tint_bottle(model: Node3D) -> void:
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var sticker := String(mi.name).contains("sticker")
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if src == null:
				continue
			var m := src.duplicate() as BaseMaterial3D
			m.vertex_color_use_as_albedo = false
			m.metallic = 0.0
			m.metallic_texture = null
			if sticker:
				m.albedo_color = Color(1.08, 1.05, 0.98)
			else:
				m.albedo_color = Color(0.45, 0.8, 0.86)
				m.roughness = 0.22
				m.clearcoat_enabled = true
				m.clearcoat = 0.8
				m.rim_enabled = true
				m.rim = 0.4
			mi.set_surface_override_material(s, m)


func _build_gpu_mist() -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return
	_gpu_mist = GPUParticles3D.new()
	_gpu_mist.name = "MistGPU"
	_gpu_mist.amount = 220
	_gpu_mist.lifetime = 0.6
	_gpu_mist.emitting = false
	_gpu_mist.position = NOZZLE
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(1, 0, 0)
	pm.spread = 8.0
	pm.flatness = 0.7
	pm.initial_velocity_min = 11.0
	pm.initial_velocity_max = 14.0
	pm.damping_min = 9.0
	pm.damping_max = 11.0
	pm.gravity = Vector3(0, -1.2, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.25))
	sc.add_point(Vector2(1.0, 1.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	grad.colors = PackedColorArray([Color(0.8, 0.95, 1.0, 0.0), Color(0.8, 0.95, 1.0, 0.85), Color(0.8, 0.95, 1.0, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	_gpu_mist.process_material = pm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft_dot()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	quad.material = mat
	_gpu_mist.draw_pass_1 = quad
	_gpu_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gpu_mist.visibility_aabb = AABB(Vector3(-0.5, -1.2, -1.4), Vector3(8.2, 2.4, 2.8))
	add_child(_gpu_mist)
	(mist_pivot.get_node("MistCone") as Node3D).visible = false
	mist_particles.visible = false


static func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _build_wet_decal() -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	g.colors = PackedColorArray([Color(0.2, 0.32, 0.4, 0.5), Color(0.2, 0.32, 0.4, 0.3), Color(0.2, 0.32, 0.4, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	_wet = Decal.new()
	_wet.name = "BekasBasah"
	_wet.texture_albedo = t
	_wet.size = Vector3(6.4, 0.6, 1.8)
	_wet.position = Vector3(4.2, 0.1, 0.0)
	_wet.upper_fade = 0.3
	_wet.lower_fade = 0.3
	_wet.modulate = Color(1, 1, 1, 0)
	_wet.visible = false
	add_child(_wet)


func _process(delta: float) -> void:
	if _danger_mat == null:
		return
	var u := 0.15
	if phase == Phase.WINDUP:
		u = 0.78
	elif phase == Phase.COMMIT:
		u = 1.0
	elif phase == Phase.RECOVERY:
		u = 0.35
	_pulse_phase = DangerLook.pulse(_danger_mat, _pulse_phase, delta, u)


func _visual_spray(on: bool) -> void:
	if _gpu_mist != null:
		_gpu_mist.emitting = on
	if _wet == null:
		return
	if _wet_tw != null:
		_wet_tw.kill()
	_wet.visible = true
	_wet_tw = create_tween()
	if on:
		_wet_tw.tween_property(_wet, "modulate:a", 1.0, 0.4)
	else:
		_wet_tw.tween_interval(0.4)
		_wet_tw.tween_property(_wet, "modulate:a", 0.0, 2.2)
		_wet_tw.tween_callback(func() -> void: _wet.visible = false)


func _on_windup_start() -> void:
	AudioManager.play_at(global_position, "squeak", -5.0, 1.25, 16.0)


func _windup_process(_delta: float, progress: float) -> void:
	# Tell diegetik >= 0.7 dtk: tuas pemicu perlahan tertarik ke belakang & botol sedikit bergetar
	if _lever_node != null:
		_lever_node.rotation.z = _lever_base_rot_z + deg_to_rad(28.0 * progress)
	bottle_pivot.scale = Vector3(1.0 + 0.08 * progress, 1.0 - 0.06 * progress, 1.0 + 0.08 * progress)
	bottle_pivot.rotation.z = sin(progress * 44.0) * 0.06 * progress


func _on_commit_start() -> void:
	bottle_pivot.rotation.z = 0.0
	bottle_pivot.scale = Vector3(1.12, 0.9, 1.12)
	var tw := create_tween()
	tw.tween_property(bottle_pivot, "scale", Vector3.ONE, 0.16)
	mist_pivot.visible = true
	mist_pivot.scale.x = 1.0
	mist_particles.emitting = true
	_visual_spray(true)
	AudioManager.play_spray_pssh(global_position)


func _commit_process(_delta: float, t: float) -> bool:
	var push_dir := global_transform.basis.x.normalized()
	for body in spray_area.get_overlapping_bodies():
		if _is_player(body) and body.has_method("apply_push"):
			body.call("apply_push", push_dir * push_strength)
	return t >= spray_duration


func _on_recovery_start() -> void:
	_stop_spray_visuals()


func _stop_spray_visuals() -> void:
	mist_particles.emitting = false
	mist_pivot.visible = false
	_visual_spray(false)
	if _lever_node != null:
		_lever_node.rotation.z = _lever_base_rot_z
	bottle_pivot.scale = Vector3.ONE
	bottle_pivot.rotation = Vector3.ZERO


func _on_reset() -> void:
	_stop_spray_visuals()


func _on_ignore_meow() -> void:
	# Gerak kecil pura-pura tuli: botol sedikit goyang tanpa menyemprot
	var tw := create_tween()
	tw.tween_property(bottle_pivot, "rotation:z", 0.12, 0.1)
	tw.tween_property(bottle_pivot, "rotation:z", 0.0, 0.14)
