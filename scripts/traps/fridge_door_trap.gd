extends TrapRhythm
const LevelPropKit = preload("res://scripts/level_prop_kit.gd")
## Pintu Kulkas Membanting (Tahap C Zona 3 — Dapur).
## Gaya kulkas enamel retro krem-mint senada dapur Zone 3.
## Tell: pintu bergetar + embun dingin putih merembes keluar (0.75 dtk),
## lalu membanting membuka lebar 95 derajat melintasi lorong dapur!
## Sebab-Akibat 1: Roti gosong dari Toaster yang dipancing Meong dapat mengganjal pintu tetap aman 3.5 dtk!

@export var swing_angle_deg: float = 95.0
## +1 engsel kiri (-X), -1 engsel kanan (+X)
@export var hinge_side: float = -1.0

var _door_pivot: Node3D
var _hazard: Area3D
var _frost_mist: CPUParticles3D
var _jam_toast: MeshInstance3D
var _interior_light: OmniLight3D
var _seal_mat: StandardMaterial3D
var _jam_timer: float = 0.0
var _pulse_phase: float = 0.0


func _build() -> void:
	windup_time = maxf(windup_time, 0.75)
	recovery_time = maxf(recovery_time, 1.2)
	cooldown_time = maxf(cooldown_time, 0.65)
	say_height = 3.2
	if death_caption == "":
		death_caption = "Ketabrak pintu kulkas! Dingin sampai ke kumis."
	if punchline == "":
		punchline = "BRAK! Ambil susu atau ambil benjol?"

	add_to_group("fridge_traps")
	_build_visual()

	# Area pemicu di depan kulkas (+Z lokal) melintang jalur dapur
	make_trigger(Vector3(3.6, 2.2, 3.6), Vector3(0.0, 1.1, 2.6))
	# Hitbox bahaya menempel di daun pintu bawah (<= lebar daun pintu 2.15 m)
	var leaf_x := -hinge_side * 1.05
	_hazard = make_hazard(Vector3(1.98, 2.35, 0.28), Vector3(leaf_x, 1.48, 0.14), _door_pivot)


func _build_visual() -> void:
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color(0.86, 0.90, 0.84)
	enamel.roughness = 0.28
	enamel.clearcoat_enabled = true
	enamel.clearcoat = 0.6
	enamel.clearcoat_roughness = 0.2
	var interior_mat := SoftShapes.plain(Color(0.84, 0.94, 0.98), 0.35)
	var chrome := LevelPropKit.get_mat(Color(0.84, 0.86, 0.88), 0.16, 0.9)
	var dark := LevelPropKit.get_mat(Color(0.2, 0.21, 0.22), 0.5, 0.3)
	_seal_mat = DangerLook.make_material(0.25)

	# Plint bawah + bodi utama kulkas retro (2.3 x 4.3 x 2.0 m, pintu terpisah di z = +1.0)
	TrapMesh.box(self, Vector3(0.0, 0.12, -0.05), Vector3(2.1, 0.24, 1.85), dark)
	SoftShapes.mesh_instance(self, SoftShapes.rounded_box(Vector3(2.3, 4.3, 1.95), 0.24), enamel, Vector3(0.0, 2.39, -0.08))
	# Bagian dalam lemari pendingin (terlihat saat pintu membuka lebar!)
	TrapMesh.box(self, Vector3(0.0, 1.65, 0.86), Vector3(1.95, 2.55, 0.14), interior_mat)
	for sy in [1.0, 1.7, 2.35]:
		TrapMesh.box(self, Vector3(0.0, sy, 0.92), Vector3(1.88, 0.05, 0.18), chrome)
	# Karton susu & botol hias di rak dalam kulkas
	TrapMesh.box(self, Vector3(-0.45, 1.24, 0.90), Vector3(0.24, 0.42, 0.22), SoftShapes.plain(Color(0.95, 0.96, 0.98), 0.4))
	TrapMesh.cyl(self, Vector3(0.35, 1.92, 0.90), 0.1, 0.12, 0.38, SoftShapes.plain(Color(0.95, 0.65, 0.25), 0.3), Vector3.ZERO, 10)
	# Pintu freezer atas (tetap/statis) + lencana krom + kisi ventilasi bawah
	SoftShapes.mesh_instance(self, SoftShapes.rounded_box(Vector3(2.26, 1.22, 0.24), 0.08), enamel, Vector3(0.0, 3.88, 0.98))
	TrapMesh.box(self, Vector3(0.35, 3.92, 1.11), Vector3(0.6, 0.12, 0.03), chrome)
	TrapMesh.box(self, Vector3(-0.78, 3.86, 1.16), Vector3(0.1, 0.48, 0.08), chrome)
	for i in range(3):
		TrapMesh.box(self, Vector3(0.0, 0.36 + 0.085 * float(i), 0.94), Vector3(1.6, 0.035, 0.03), chrome)

	# Karet segel bahaya di celah pintu utama (tersembunyi di balik daun pintu saat tertutup)
	TrapMesh.box(self, Vector3(-hinge_side * 1.12, 1.72, 0.88), Vector3(0.05, 2.7, 0.06), _seal_mat)
	add_tell_glow(self, Vector3(-hinge_side * 1.04, 1.85, 0.84), 0.08, Color(0.35, 0.85, 1.0))

	# Lampu dingin di dalam kulkas
	_interior_light = OmniLight3D.new()
	_interior_light.light_color = Color(0.68, 0.92, 1.0)
	_interior_light.light_energy = 0.0
	_interior_light.omni_range = 4.5
	_interior_light.shadow_enabled = false
	_interior_light.position = Vector3(0.0, 2.1, 1.15)
	add_child(_interior_light)

	# Collider solid bodi kulkas utama (anti-tembus)
	var body_solid := StaticBody3D.new()
	body_solid.name = "FridgeBodySolid"
	var bcs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(2.35, 4.55, 2.1)
	bcs.shape = bsh
	bcs.position = Vector3(0.0, 2.28, -0.02)
	body_solid.add_child(bcs)
	add_child(body_solid)

	# Pivot engsel daun pintu utama bawah (membanting membuka lebar 95 derajat!)
	_door_pivot = TrapMesh.pivot(self, Vector3(hinge_side * 1.13, 0.0, 0.96), "DoorPivot")
	var leaf_x := -hinge_side * 1.13
	SoftShapes.mesh_instance(_door_pivot, SoftShapes.rounded_box(Vector3(2.26, 2.78, 0.24), 0.08), enamel, Vector3(leaf_x, 1.76, 0.06))
	# Gagang krom besar di sisi ujung bukaan
	var handle_x := -hinge_side * 1.92
	TrapMesh.box(_door_pivot, Vector3(handle_x, 2.15, 0.24), Vector3(0.11, 0.95, 0.09), chrome)
	for sy in [-0.4, 0.4]:
		TrapMesh.box(_door_pivot, Vector3(handle_x, 2.15 + float(sy), 0.17), Vector3(0.08, 0.07, 0.12), chrome)

	# Roti gosong pengganjal (hanya tampil saat Sebab-Akibat 1 aktif!)
	var toast_mat := StandardMaterial3D.new()
	toast_mat.albedo_color = Color(0.24, 0.14, 0.08)
	toast_mat.roughness = 0.88
	_jam_toast = TrapMesh.box(self, Vector3(-hinge_side * 0.95, 0.92, 1.06), Vector3(0.48, 0.46, 0.18), toast_mat)
	_jam_toast.rotation_degrees = Vector3(12.0, 28.0, 18.0)
	_jam_toast.visible = false

	# Partikel embun dingin putih merembes keluar saat tell & slam
	_frost_mist = CPUParticles3D.new()
	_frost_mist.name = "FrostMist"
	_frost_mist.position = Vector3(-hinge_side * 0.85, 1.25, 1.05)
	_frost_mist.amount = 28
	_frost_mist.lifetime = 0.75
	_frost_mist.emitting = false
	var mm := SphereMesh.new()
	mm.radius = 0.14
	mm.height = 0.28
	var mmat := StandardMaterial3D.new()
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.albedo_color = Color(0.86, 0.96, 1.0, 0.65)
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.material = mmat
	_frost_mist.mesh = mm
	_frost_mist.direction = Vector3(0, -0.2, 1.0)
	_frost_mist.spread = 42.0
	_frost_mist.initial_velocity_min = 1.6
	_frost_mist.initial_velocity_max = 3.8
	_frost_mist.gravity = Vector3(0, -1.8, 0)
	add_child(_frost_mist)


func _process(delta: float) -> void:
	if _seal_mat == null:
		return
	var u := 0.9 if phase == Phase.WINDUP else (1.0 if phase == Phase.COMMIT else 0.1)
	_pulse_phase = DangerLook.pulse(_seal_mat, _pulse_phase, delta, u)


## Sebab-Akibat 1 (Dapur): roti gosong dari Toaster mengganjal pintu kulkas tetap aman 3.5 detik!
func jam_with_toast(duration: float = 3.5) -> void:
	_jam_timer = maxf(_jam_timer, duration)
	set_hazard(_hazard, false)
	end_tell(self)
	_frost_mist.emitting = false
	_door_pivot.rotation.y = deg_to_rad(hinge_side * 16.0)
	if _jam_toast != null:
		_jam_toast.visible = true
	AudioManager.play_at(global_position, "clang", -2.5, 1.25, 18.0)
	say("ROTI MENGGANJAL KULKAS! Aman 3.5 dtk!", Color(1.0, 0.92, 0.45), 2.3)
	if phase == Phase.WINDUP or phase == Phase.COMMIT:
		_enter(Phase.RECOVERY)


func _should_trigger() -> bool:
	if _jam_timer > 0.0:
		return false
	return player_in_trigger()


func _idle_process(delta: float, _near: bool) -> void:
	if _jam_timer > 0.0:
		_jam_timer = maxf(_jam_timer - delta, 0.0)
		_door_pivot.rotation.y = deg_to_rad(hinge_side * 16.0) + sin(_jam_timer * 18.0) * 0.02
		if _jam_timer <= 0.0:
			if _jam_toast != null:
				_jam_toast.visible = false
			_door_pivot.rotation.y = 0.0
		return
	_door_pivot.rotation.y = lerpf(_door_pivot.rotation.y, 0.0, delta * 6.0)
	_interior_light.light_energy = lerpf(_interior_light.light_energy, 0.0, delta * 6.0)


func _on_windup_start() -> void:
	_frost_mist.emitting = true
	AudioManager.play_at(global_position, "lid_rattle", -2.0, 0.85, 18.0)


func _windup_process(_delta: float, progress: float) -> void:
	# Tell diegetik >= 0.75 dtk: pintu bergetar membuka sedikit + embun dingin & cahaya kulkas merembes keluar
	var jitter := sin(progress * 56.0) * deg_to_rad(4.5) * progress
	_door_pivot.rotation.y = deg_to_rad(hinge_side * 10.0 * progress) + jitter
	_interior_light.light_energy = 2.2 * progress


func _on_commit_start() -> void:
	set_hazard(_hazard, true)
	_interior_light.light_energy = 3.2
	AudioManager.play_drawer_slam(global_position)


func _commit_process(_delta: float, t: float) -> bool:
	if _jam_timer > 0.0:
		return true
	var k := clampf(t / 0.2, 0.0, 1.0)
	var ease_k := 1.0 - pow(1.0 - k, 3.0)
	_door_pivot.rotation.y = deg_to_rad(hinge_side * lerpf(10.0, swing_angle_deg, ease_k))
	return t >= 0.32


func _recovery_process(delta: float, t: float) -> void:
	if _jam_timer > 0.0:
		_jam_timer = maxf(_jam_timer - delta, 0.0)
		if _jam_timer <= 0.0 and _jam_toast != null:
			_jam_toast.visible = false
		return
	_frost_mist.emitting = false
	var close_start := recovery_time * 0.52
	if t >= close_start:
		var k := clampf((t - close_start) / maxf(recovery_time - close_start, 0.1), 0.0, 1.0)
		_door_pivot.rotation.y = deg_to_rad(hinge_side * lerpf(swing_angle_deg, 0.0, k))
		_interior_light.light_energy = lerpf(3.0, 0.0, k)


func _on_reset() -> void:
	_jam_timer = 0.0
	if _jam_toast != null:
		_jam_toast.visible = false
	_frost_mist.emitting = false
	_door_pivot.rotation = Vector3.ZERO
	_interior_light.light_energy = 0.0


func _on_ignore_meow() -> void:
	var tw := create_tween()
	tw.tween_property(_door_pivot, "rotation:y", deg_to_rad(hinge_side * 10.0), 0.14)
	tw.tween_property(_door_pivot, "rotation:y", 0.0, 0.18)


func _knock_dir(_p: Node3D) -> Vector3:
	return (global_transform.basis.z.normalized() + Vector3(0, 0.35, 0)).normalized()
