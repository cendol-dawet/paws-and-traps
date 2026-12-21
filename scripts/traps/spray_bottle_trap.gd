extends Node3D

@export var spray_duration: float = 1.25
@export var cooldown_time: float = 1.5
@export var push_strength: float = 12.6

var _is_spraying: bool = false
var _cooldown_timer: float = 0.0
var _spray_timer: float = 0.0

@onready var trigger_zone: Area3D = $TriggerZone
@onready var spray_area: Area3D = $SprayArea
@onready var bottle_pivot: Node3D = $BottlePivot
@onready var mist_pivot: Node3D = $MistPivot
@onready var mist_particles: CPUParticles3D = $MistParticles

# --- Visual Tahap 4 (SprayArea, timing, dan dorongan tidak disentuh) ---
const BOTTLE_PATH := "res://assets/interior/models/multi_cleaner_bottle/multi_cleaner_bottle_1k.gltf"
const BOTTLE_SCALE: float = 3.5 # 0.229 m nyata -> 0.8 m
const NOZZLE := Vector3(0.38, 0.87, 0.0) # ujung nosel (lokal trap), di dalam SprayArea
var _gpu_mist: GPUParticles3D
var _wet: Decal
var _wet_tw: Tween
var _danger_mat: StandardMaterial3D
var _pulse_phase: float = 0.0


func _ready() -> void:
	mist_pivot.visible = false
	mist_pivot.scale = Vector3(0.02, 1.0, 1.0)
	mist_particles.emitting = false
	trigger_zone.body_entered.connect(_on_trigger_entered)
	set_physics_process(false)
	_build_visual()


func _build_visual() -> void:
	# Botol multi_cleaner_bottle (CC0) di dalam BottlePivot agar ikut animasi tekan; fallback botol lama
	if ResourceLoader.exists(BOTTLE_PATH):
		var model := (load(BOTTLE_PATH) as PackedScene).instantiate() as Node3D
		if model != null:
			model.name = "BottleModel"
			model.scale = Vector3.ONE * BOTTLE_SCALE
			bottle_pivot.add_child(model)
			for n in ["BottleBody", "BottleNeck"]:
				(bottle_pivot.get_node(n) as Node3D).visible = false
			_tint_bottle(model)
			# Kepala semprot dibentuk ulang: tudung membulat biru tua + laras nosel ke +X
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
			# Pelatuk melengkung lebih besar di bawah tudung (warna bahaya dipasang di bawah)
			var lever := bottle_pivot.get_node("TriggerLever") as MeshInstance3D
			lever.position = Vector3(0.25, 0.72, 0.0)
			lever.rotation_degrees.z = -14.0
			lever.mesh = SoftShapes.rounded_box(Vector3(0.09, 0.27, 0.11), 0.04, Vector3(0.02, 0, 0))
	# Bagian bahaya: tuas pemicu + ujung nosel merah berdenyut
	_danger_mat = DangerLook.make_material(0.35)
	(bottle_pivot.get_node("TriggerLever") as MeshInstance3D).material_override = _danger_mat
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


## Botol plastik jadi biru-toska bening seperti cairan pembersih agar kontras dengan dinding krem;
## stiker label tetap teksturnya, dibuat sedikit lebih terang. Area semprot tidak tersentuh.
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


## Kabut kerucut berbutir (GPUParticles3D). Jangkauan dihitung agar tetap di dalam SprayArea
## (x 0.4..8.0, y -0.15..1.25, z ±1.05): v0 13, redaman 10, umur 0.6 s -> ±6 m; sebaran 8°, flatness 0.7.
## Renderer Compatibility: tetap CPUParticles + kerucut lama.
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
	# Butiran lama & kerucut padat diganti kabut GPU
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


## Bekas basah di lantai jalur semprot: muncul saat menyemprot, memudar 2.5 s setelah berhenti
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
	_pulse_phase = DangerLook.pulse(_danger_mat, _pulse_phase, delta, 1.0 if _is_spraying else (0.45 if _cooldown_timer > 0.0 else 0.15))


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
		_wet_tw.tween_property(_wet, "modulate:a", 0.0, 2.5)
		_wet_tw.tween_callback(func() -> void: _wet.visible = false)


func _physics_process(delta: float) -> void:
	if _is_spraying:
		_spray_timer -= delta
		var push_dir := global_transform.basis.x.normalized()
		for body in spray_area.get_overlapping_bodies():
			if _is_player(body) and body.has_method("apply_push"):
				body.call("apply_push", push_dir * push_strength)

		if _spray_timer <= 0.0:
			_stop_spray()
	elif _cooldown_timer > 0.0:
		_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
		if _cooldown_timer <= 0.0:
			var retriggered := false
			for body in trigger_zone.get_overlapping_bodies():
				if _is_player(body):
					_start_spray()
					retriggered = true
					break
			if not retriggered:
				set_physics_process(false)


func _on_trigger_entered(body: Node3D) -> void:
	if not _is_spraying and _cooldown_timer <= 0.0 and _is_player(body):
		_start_spray()


func _start_spray() -> void:
	_is_spraying = true
	set_physics_process(true)
	_spray_timer = spray_duration
	mist_pivot.visible = true
	mist_particles.emitting = true
	_visual_spray(true)

	# Animasi botol tertekan sedikit saat menyemprot
	var tw := create_tween()
	tw.set_parallel(true)
	mist_pivot.scale.x = 0.05
	tw.tween_property(mist_pivot, "scale:x", 1.0, 0.12)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(bottle_pivot, "scale", Vector3(1.12, 0.9, 1.12), 0.1)
	tw.chain().tween_property(bottle_pivot, "scale", Vector3.ONE, 0.14)


func _stop_spray() -> void:
	_is_spraying = false
	_cooldown_timer = cooldown_time
	mist_particles.emitting = false
	_visual_spray(false)

	var tw := create_tween()
	tw.tween_property(mist_pivot, "scale:x", 0.02, 0.12)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if not _is_spraying:
			mist_pivot.visible = false
	)


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
