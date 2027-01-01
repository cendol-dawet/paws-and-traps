extends TrapRhythm
## Sofa Penelan (Tahap C Zona 3) — Bantalan sofa empuk yang memancing kucing naik/mendekat.
## Tell: bantal bergetar & celah tengah menganga (0.75 dtk), lalu melipat menjepit cepat!
## Mendukung TrapRhythm, Meong (F / Klik Kanan), decor_only, respawn reset, freeze, dan caption unik.

var _left_cushion: Node3D
var _right_cushion: Node3D
var _seat_solid: StaticBody3D
var _hazard: Area3D
var _seam_mat: StandardMaterial3D
var _puff: CPUParticles3D
var _pulse_phase: float = 0.0


func _build() -> void:
	windup_time = maxf(windup_time, 0.75)
	recovery_time = maxf(recovery_time, 1.05)
	cooldown_time = maxf(cooldown_time, 0.65)
	say_height = 2.0
	if death_caption == "":
		death_caption = "Ditelan bantal sofa! Katanya sih empuk."
	if punchline == "":
		punchline = "NYAM! Bantal empuk rasa kucing!"

	_build_visual()

	# Area pemicu di atas & tepat di depan bantal sofa
	make_trigger(Vector3(2.4, 1.8, 2.2), Vector3(0.0, 0.9, 0.25))
	# Hitbox bahaya <= ukuran bantal dudukan (2.1 x 0.95 x 1.35)
	_hazard = make_hazard(Vector3(1.95, 0.95, 1.32), Vector3(0.0, 0.85, 0.05), self)


func _build_visual() -> void:
	var wood := SoftShapes.oak(Color(0.48, 0.31, 0.19), 1.4)
	var fabric := SoftShapes.fabric(Color(0.68, 0.30, 0.24), 0.35)
	var fabric_dark := SoftShapes.fabric(Color(0.46, 0.18, 0.15), 0.35)
	var pillow_mat := SoftShapes.fabric(Color(0.90, 0.82, 0.66), 0.3)

	# Kaki kayu bubut 4 sudut
	for sx in [-0.95, 0.95]:
		for sz in [-0.62, 0.62]:
			TrapMesh.cyl(self, Vector3(sx, 0.12, sz), 0.07, 0.05, 0.24, wood, Vector3.ZERO, 10)

	# Rangka dasar + sandaran belakang & lengan samping (solid)
	SoftShapes.mesh_instance(self, SoftShapes.rounded_box(Vector3(2.35, 0.26, 1.62), 0.07), fabric_dark, Vector3(0.0, 0.34, 0.0))
	SoftShapes.mesh_instance(self, SoftShapes.rounded_box(Vector3(2.35, 1.02, 0.36), 0.12), fabric, Vector3(0.0, 0.95, -0.68))
	for sx in [-1.1, 1.1]:
		SoftShapes.mesh_instance(self, SoftShapes.rounded_box(Vector3(0.28, 0.64, 1.56), 0.1), fabric, Vector3(sx, 0.72, 0.0))

	# Celah dalam bantal (gelap dengan aksen bahaya halus saat tell)
	_seam_mat = DangerLook.make_material(0.25)
	TrapMesh.box(self, Vector3(0.0, 0.49, 0.06), Vector3(1.85, 0.08, 1.18), _seam_mat)
	add_tell_glow(self, Vector3(-0.32, 0.56, 0.15), 0.08, Color(1.0, 0.35, 0.12))
	add_tell_glow(self, Vector3(0.32, 0.56, 0.15), 0.08, Color(1.0, 0.35, 0.12))

	# Dua belahan bantal dudukan berengsel di kiri & kanan agar bisa menganga lalu menjepit seperti rahang!
	_left_cushion = TrapMesh.pivot(self, Vector3(-0.94, 0.54, 0.08), "LeftCushion")
	var lc_m := SoftShapes.rounded_box(Vector3(0.92, 0.24, 1.32), 0.09, Vector3(0.0, 0.04, 0.0), 0.008, 7.0)
	SoftShapes.mesh_instance(_left_cushion, lc_m, fabric, Vector3(0.47, 0.06, 0.0))
	# Bantal hias kecil di pojok kiri
	SoftShapes.mesh_instance(_left_cushion, SoftShapes.rounded_box(Vector3(0.44, 0.34, 0.2), 0.09), pillow_mat, Vector3(0.34, 0.28, -0.44), Vector3(-14.0, 18.0, 0.0))

	_right_cushion = TrapMesh.pivot(self, Vector3(0.94, 0.54, 0.08), "RightCushion")
	var rc_m := SoftShapes.rounded_box(Vector3(0.92, 0.24, 1.32), 0.09, Vector3(0.0, 0.04, 0.0), 0.008, 7.0)
	SoftShapes.mesh_instance(_right_cushion, rc_m, fabric, Vector3(-0.47, 0.06, 0.0))

	# Collider solid rangka belakang/lengan + dudukan climbable (agar kucing bisa naik ke sofa!)
	var frame_body := StaticBody3D.new()
	frame_body.name = "SofaBackSolid"
	var bc := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(2.35, 1.45, 0.42)
	bc.shape = bsh
	bc.position = Vector3(0.0, 0.72, -0.68)
	frame_body.add_child(bc)
	add_child(frame_body)

	_seat_solid = StaticBody3D.new()
	_seat_solid.name = "SofaSeatClimbable"
	_seat_solid.add_to_group("climbable")
	var sc := CollisionShape3D.new()
	var ssh := BoxShape3D.new()
	ssh.size = Vector3(2.15, 0.66, 1.42)
	sc.shape = ssh
	sc.position = Vector3(0.0, 0.33, 0.06)
	_seat_solid.add_child(sc)
	add_child(_seat_solid)

	# Partikel debu bantal saat menjepit
	_puff = CPUParticles3D.new()
	_puff.name = "CushionPuff"
	_puff.position = Vector3(0.0, 0.78, 0.1)
	_puff.one_shot = true
	_puff.explosiveness = 0.88
	_puff.amount = 18
	_puff.lifetime = 0.55
	_puff.emitting = false
	var pm := SphereMesh.new()
	pm.radius = 0.075
	pm.height = 0.15
	pm.material = SoftShapes.plain(Color(0.92, 0.86, 0.76), 0.9)
	_puff.mesh = pm
	_puff.direction = Vector3(0, 1, 0)
	_puff.spread = 55.0
	_puff.initial_velocity_min = 2.0
	_puff.initial_velocity_max = 4.2
	_puff.gravity = Vector3(0, -5.0, 0)
	add_child(_puff)


func _process(delta: float) -> void:
	if _seam_mat == null:
		return
	var u := 0.95 if phase == Phase.WINDUP else (1.0 if phase == Phase.COMMIT else 0.08)
	_pulse_phase = DangerLook.pulse(_seam_mat, _pulse_phase, delta, u)


func _idle_process(delta: float, _near: bool) -> void:
	_left_cushion.rotation.z = lerpf(_left_cushion.rotation.z, 0.0, delta * 8.0)
	_right_cushion.rotation.z = lerpf(_right_cushion.rotation.z, 0.0, delta * 8.0)
	_left_cushion.position.x = lerpf(_left_cushion.position.x, -0.94, delta * 8.0)
	_right_cushion.position.x = lerpf(_right_cushion.position.x, 0.94, delta * 8.0)


func _on_windup_start() -> void:
	AudioManager.play_at(global_position, "creak", -3.0, 1.15, 16.0)


func _windup_process(_delta: float, progress: float) -> void:
	# Tell diegetik >= 0.75 dtk: kedua bantal bergetar & celah tengah menganga lebar
	var jitter := sin(progress * 54.0) * 0.055 * progress
	var spread := 0.24 * progress
	_left_cushion.position.x = -0.94 - spread
	_right_cushion.position.x = 0.94 + spread
	_left_cushion.rotation.z = deg_to_rad(-18.0 * progress) + jitter
	_right_cushion.rotation.z = deg_to_rad(18.0 * progress) - jitter


func _on_commit_start() -> void:
	set_hazard(_hazard, true)
	AudioManager.play_at(global_position, "chomp", -1.5, 0.9, 18.0)
	if _puff != null:
		_puff.restart()
		_puff.emitting = true


func _commit_process(_delta: float, t: float) -> bool:
	# Bantal melipat cepat ke tengah membentuk rahang sofa (0.14 dtk tutup, tahan sebentar 0.16 dtk)
	var k := clampf(t / 0.13, 0.0, 1.0)
	var ease_k := 1.0 - pow(1.0 - k, 3.0)
	_left_cushion.position.x = lerpf(-1.18, -0.82, ease_k)
	_right_cushion.position.x = lerpf(1.18, 0.82, ease_k)
	_left_cushion.rotation.z = lerpf(deg_to_rad(-18.0), deg_to_rad(72.0), ease_k)
	_right_cushion.rotation.z = lerpf(deg_to_rad(18.0), deg_to_rad(-72.0), ease_k)
	return t >= 0.34


func _recovery_process(_delta: float, t: float) -> void:
	var k := clampf(t / maxf(recovery_time, 0.1), 0.0, 1.0)
	_left_cushion.rotation.z = lerpf(deg_to_rad(72.0), 0.0, k)
	_right_cushion.rotation.z = lerpf(deg_to_rad(-72.0), 0.0, k)
	_left_cushion.position.x = lerpf(-0.82, -0.94, k)
	_right_cushion.position.x = lerpf(0.82, 0.94, k)


func _on_reset() -> void:
	_left_cushion.rotation = Vector3.ZERO
	_right_cushion.rotation = Vector3.ZERO
	_left_cushion.position = Vector3(-0.94, 0.54, 0.08)
	_right_cushion.position = Vector3(0.94, 0.54, 0.08)


func _on_ignore_meow() -> void:
	var tw := create_tween()
	tw.tween_property(_left_cushion, "rotation:z", deg_to_rad(8.0), 0.12)
	tw.parallel().tween_property(_right_cushion, "rotation:z", deg_to_rad(-8.0), 0.12)
	tw.tween_property(_left_cushion, "rotation:z", 0.0, 0.16)
	tw.parallel().tween_property(_right_cushion, "rotation:z", 0.0, 0.16)


func _knock_dir(player: Node3D) -> Vector3:
	var fwd := global_transform.basis.z.normalized()
	var away := player.global_position - global_position
	away.y = 0.0
	return (fwd * 0.8 + away.normalized() * 0.6 + Vector3(0, 0.5, 0)).normalized()
