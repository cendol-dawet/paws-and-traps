extends TrapRhythm
## Akar Nongol (Zone 2, Babak 1). Kebohongan: "cuma celah tanah retak biasa."
## Tell (0,75 dtk, khas): tanah retak bergetar, kerikil tanah meloncat, celah menyala tipis.
## Commit: akar kayu melengkung mencuat cepat menutup lebar jalur (hitbox <= visual, aktif saat mencuat).
## Recovery: akar bertahan 1,4 dtk sebagai rintangan solid sebelum menarik diri kembali ke tanah.

var _crack: Node3D
var _root_pivot: Node3D
var _hazard: Area3D
var _solid_col: CollisionShape3D
var _dirt_particles: CPUParticles3D
var _rustled: bool = false


func _build() -> void:
	windup_time = maxf(windup_time, 0.75)
	recovery_time = 1.4
	cooldown_time = 0.55
	lure_mode = Lure.ATTACK
	if punchline == "":
		punchline = "KREK! Nyangkut kan?"
	if death_caption == "":
		death_caption = "Akar dulu, kucing kemudian."
	say_height = 2.0

	var soil_mat := TrapMesh.noise_mat("root_soil", Color(0.22, 0.14, 0.08), Color(0.34, 0.22, 0.13),
		Color(0.45, 0.31, 0.2), 1.8, 2.8, 0.94, 3.0, 0.75)
	var bark_mat := TrapMesh.noise_mat("root_bark", Color(0.2, 0.12, 0.07), Color(0.33, 0.2, 0.11),
		Color(0.44, 0.28, 0.16), 1.5, 3.2, 0.9, 3.2, 0.75)
	var moss_mat := TrapMesh.noise_mat("root_moss", Color(0.18, 0.34, 0.14), Color(0.26, 0.48, 0.18),
		Color(0.36, 0.58, 0.22), 2.6, 4.0, 0.88, 2.2, 0.55)

	# Retakan tanah rata di permukaan (umpan samar)
	_crack = TrapMesh.pivot(self, Vector3.ZERO, "SoilCrack")
	TrapMesh.box(_crack, Vector3(0.0, 0.015, 0.0), Vector3(2.5, 0.03, 0.55), soil_mat)
	for i in range(6):
		var ox: float = -1.0 + float(i) * 0.4
		TrapMesh.sphere(_crack, Vector3(ox, 0.04, sin(float(i) * 1.9) * 0.2), 0.08, soil_mat, Vector3(1.2, 0.5, 1.0), 6)
	add_tell_glow(_crack, Vector3(0.0, 0.04, 0.0), 0.06, Color(0.88, 0.52, 0.18), Vector3(9.0, 0.35, 1.1))

	# Lengkungan akar kayu bengkok organik (tersembunyi di bawah y = -1.25)
	_root_pivot = TrapMesh.pivot(self, Vector3(0.0, -1.25, 0.0), "RootArch")
	_root_pivot.visible = false
	var pts: Array[Vector3] = [
		Vector3(-1.05, 0.0, 0.04),
		Vector3(-0.78, 0.56, -0.04),
		Vector3(-0.34, 0.94, 0.05),
		Vector3(0.12, 1.02, -0.03),
		Vector3(0.58, 0.84, 0.06),
		Vector3(0.92, 0.42, -0.02),
		Vector3(1.08, 0.0, 0.03),
	]
	var radii: Array[float] = [0.21, 0.19, 0.2, 0.18, 0.17, 0.16, 0.2]
	for i in range(pts.size() - 1):
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var mid: Vector3 = (p0 + p1) * 0.5
		var seg := p1 - p0
		var m := TrapMesh.cyl(_root_pivot, mid, radii[i + 1], radii[i], seg.length() + 0.14, bark_mat, Vector3.ZERO, 9)
		m.quaternion = Quaternion(Vector3.UP, seg.normalized())
		TrapMesh.sphere(_root_pivot, p0, radii[i] * 1.02, bark_mat, Vector3(1.05, 0.95, 1.05), 8)
	# Ranting akar samping & lumut alami
	TrapMesh.cyl(_root_pivot, Vector3(-0.56, 0.84, 0.18), 0.03, 0.08, 0.52, bark_mat, Vector3(0.45, 0.0, 0.55), 6)
	TrapMesh.cyl(_root_pivot, Vector3(0.45, 1.04, -0.14), 0.025, 0.07, 0.46, bark_mat, Vector3(-0.4, 0.0, -0.5), 6)
	TrapMesh.sphere(_root_pivot, Vector3(-0.28, 1.04, 0.02), 0.13, moss_mat, Vector3(1.6, 0.55, 1.1), 8)
	TrapMesh.sphere(_root_pivot, Vector3(0.55, 0.92, 0.05), 0.11, moss_mat, Vector3(1.4, 0.5, 1.0), 8)

	# Hitbox <= visual lengkungan akar (hanya aktif saat mencuat)
	_hazard = make_hazard(Vector3(2.1, 0.95, 0.42), Vector3(0.0, 0.55, 0.0), _root_pivot)

	# Penghalang solid saat akar sudah muncul (bisa dilompati saat recovery atau dilewati setelah masuk tanah)
	var sb := StaticBody3D.new()
	_solid_col = CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(2.1, 0.72, 0.38)
	_solid_col.shape = bsh
	_solid_col.position = Vector3(0.0, 0.36, 0.0)
	_solid_col.disabled = true
	sb.add_child(_solid_col)
	add_child(sb)

	_dirt_particles = CPUParticles3D.new()
	_dirt_particles.position = Vector3(0.0, 0.08, 0.0)
	_dirt_particles.emitting = false
	_dirt_particles.one_shot = true
	_dirt_particles.explosiveness = 0.92
	_dirt_particles.amount = 18
	_dirt_particles.lifetime = 0.46
	var pm := SphereMesh.new()
	pm.radius = 0.07
	pm.height = 0.14
	pm.material = soil_mat
	_dirt_particles.mesh = pm
	_dirt_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dirt_particles.emission_box_extents = Vector3(1.1, 0.05, 0.25)
	_dirt_particles.direction = Vector3(0, 1, 0)
	_dirt_particles.spread = 45.0
	_dirt_particles.initial_velocity_min = 2.4
	_dirt_particles.initial_velocity_max = 4.4
	_dirt_particles.gravity = Vector3(0, -10.5, 0)
	add_child(_dirt_particles)

	make_trigger(Vector3(3.2, 1.8, 2.8), Vector3(0.0, 0.8, 0.0))


func _should_trigger() -> bool:
	return predicted_in_box(windup_time, Vector3.ZERO, Vector3(1.4, 1.0, 1.3), 7.0)


func _on_windup_start() -> void:
	_rustled = false


func _windup_process(_delta: float, progress: float) -> void:
	if not _rustled:
		_rustled = true
		AudioManager.play_at(global_position + Vector3(0, 0.3, 0), "rustle", -3.0, 0.9)
	_crack.position.x = sin(progress * 58.0) * 0.05
	_crack.position.z = cos(progress * 52.0) * 0.04


func _on_fake() -> void:
	_crack.position = Vector3.ZERO


func _on_commit_start() -> void:
	_crack.position = Vector3.ZERO
	_root_pivot.visible = true
	_root_pivot.position.y = -1.25
	set_hazard(_hazard, true)
	_dirt_particles.restart()
	_dirt_particles.emitting = true
	AudioManager.play_at(global_position + Vector3(0, 0.5, 0), "slam", -2.0, 1.1)
	var tw := create_tween()
	tw.tween_property(_root_pivot, "position:y", 0.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _commit_process(_delta: float, t: float) -> bool:
	return t >= 0.24


func _on_recovery_start() -> void:
	set_hazard(_hazard, false)
	_solid_col.disabled = false


func _on_reset() -> void:
	_solid_col.disabled = true
	_crack.position = Vector3.ZERO
	var tw := create_tween()
	tw.tween_property(_root_pivot, "position:y", -1.25, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if phase == Phase.IDLE or phase == Phase.COOLDOWN:
			_root_pivot.visible = false
	)


func get_kill_focus() -> Vector3:
	return global_position + Vector3(0.0, 0.7, 0.0)
