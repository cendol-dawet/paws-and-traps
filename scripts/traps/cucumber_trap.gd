extends TrapRhythm
## Timun Kaget (Zone 2, Babak 1 — NON-FATAL). Kebohongan: "cuma gundukan tanah biasa di pinggir jalan."
## Tell (0,72 dtk, khas): gundukan tanah bergetar + suara gemerisik + celah hijau mengintip.
## Commit: timun hijau besar mencuat cepat ke atas. TIDAK membunuh langsung: membuat kucing
## loncat kaget terpental ke belakang/samping (berbahaya bila di dekat kolam air atau akar!).
## Recovery: timun berdiri terpampang lalu perlahan turun kembali.

const SCARE_PUSH_H: float = 7.2
const SCARE_PUSH_Y: float = 4.6

var _mound: Node3D
var _cucumber: Node3D
var _scare_zone: Area3D
var _dirt_particles: CPUParticles3D
var _scared_this_cycle: bool = false
var _pop_y: float = -0.92


func _build() -> void:
	# Bersihkan child scene lama bila di-instance dari .tscn
	for c in get_children():
		c.queue_free()
	windup_time = maxf(windup_time, 0.72)
	recovery_time = 1.4
	cooldown_time = 0.6
	lure_mode = Lure.ATTACK
	if punchline == "":
		punchline = "HIYAA! TIMUN!"
	if death_caption == "":
		death_caption = "TIMUN! Jantung kucing tidak siap."
	say_height = 1.85

	var soil_mat := TrapMesh.noise_mat("cuc_soil", Color(0.24, 0.16, 0.1), Color(0.35, 0.24, 0.15),
		Color(0.45, 0.32, 0.2), 1.6, 2.5, 0.92, 2.8, 0.7)
	var cuc_mat := TrapMesh.noise_mat("cuc_skin", Color(0.11, 0.34, 0.12), Color(0.19, 0.52, 0.17),
		Color(0.34, 0.68, 0.24), 2.8, 3.5, 0.38, 2.2, 0.6, true)
	var tip_mat := TrapMesh.mat("cuc_tip", Color(0.14, 0.36, 0.13), 0.5)

	# Gundukan tanah kecil (selalu tampak sebagai umpan)
	_mound = TrapMesh.pivot(self, Vector3.ZERO, "Mound")
	TrapMesh.sphere(_mound, Vector3(0.0, 0.02, 0.0), 0.42, soil_mat, Vector3(1.15, 0.38, 1.15), 14)
	for i in range(5):
		var a: float = TAU * float(i) / 5.0
		TrapMesh.sphere(_mound, Vector3(cos(a) * 0.36, 0.05, sin(a) * 0.36), 0.1, soil_mat, Vector3(1.2, 0.6, 1.0), 8)
	add_tell_glow(_mound, Vector3(0.0, 0.16, 0.0), 0.07, Color(0.55, 0.95, 0.32), Vector3(1.6, 0.4, 1.0))

	# Timun hijau besar berbintil (tersembunyi di bawah tanah saat idle)
	_cucumber = TrapMesh.pivot(self, Vector3(0.0, _pop_y, 0.0), "Cucumber")
	_cucumber.visible = false
	TrapMesh.capsule(_cucumber, Vector3(0.0, 0.0, 0.0), 0.24, 1.15, cuc_mat, Vector3(0.08, 0.0, -0.06))
	for i in range(8):
		var a: float = TAU * float(i) / 8.0
		var y_off: float = -0.3 + float(i % 4) * 0.2
		TrapMesh.sphere(_cucumber, Vector3(cos(a) * 0.21, y_off, sin(a) * 0.21), 0.045, tip_mat, Vector3.ONE, 6)

	# Partikel tanah menyembur saat mencuat
	_dirt_particles = CPUParticles3D.new()
	_dirt_particles.position = Vector3(0.0, 0.12, 0.0)
	_dirt_particles.emitting = false
	_dirt_particles.one_shot = true
	_dirt_particles.explosiveness = 0.92
	_dirt_particles.amount = 14
	_dirt_particles.lifetime = 0.42
	var dm := SphereMesh.new()
	dm.radius = 0.06
	dm.height = 0.12
	dm.material = soil_mat
	_dirt_particles.mesh = dm
	_dirt_particles.direction = Vector3(0, 1, 0)
	_dirt_particles.spread = 52.0
	_dirt_particles.initial_velocity_min = 2.2
	_dirt_particles.initial_velocity_max = 4.2
	_dirt_particles.gravity = Vector3(0, -10, 0)
	add_child(_dirt_particles)

	# Trigger + zona kaget NON-FATAL (tidak memakai make_hazard!)
	make_trigger(Vector3(2.8, 1.8, 2.8), Vector3(0.0, 0.8, 0.0))
	_scare_zone = Area3D.new()
	_scare_zone.name = "ScareZone"
	_scare_zone.monitorable = false
	_scare_zone.monitoring = false
	var scs := CollisionShape3D.new()
	var ssh := BoxShape3D.new()
	ssh.size = Vector3(2.4, 1.6, 2.4)
	scs.shape = ssh
	_scare_zone.add_child(scs)
	_scare_zone.position = Vector3(0.0, 0.7, 0.0)
	add_child(_scare_zone)


func _windup_process(_delta: float, progress: float) -> void:
	if progress < 0.08:
		AudioManager.play_at(global_position + Vector3(0, 0.4, 0), "rustle", -5.0, 1.15)
	_mound.position.x = sin(progress * 52.0) * 0.06
	_mound.position.z = cos(progress * 48.0) * 0.05
	if not is_fake_run and progress > 0.35:
		_cucumber.visible = true
		_cucumber.position.y = lerpf(_pop_y, -0.35, (progress - 0.35) / 0.65)


func _on_fake() -> void:
	_mound.position = Vector3.ZERO
	_cucumber.visible = false
	_cucumber.position.y = _pop_y


func _on_commit_start() -> void:
	_mound.position = Vector3.ZERO
	_scared_this_cycle = false
	_cucumber.visible = true
	_cucumber.position.y = -0.35
	_cucumber.scale = Vector3(0.82, 1.25, 0.82)
	_scare_zone.monitoring = true
	_dirt_particles.restart()
	_dirt_particles.emitting = true
	AudioManager.play_at(global_position + Vector3(0, 0.5, 0), "pop", -2.0, 1.25)
	AudioManager.play_at(global_position + Vector3(0, 0.5, 0), "smug", -6.0, 1.35)
	say(punchline, Color(0.55, 1.0, 0.48), 1.25)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_cucumber, "position:y", 0.56, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cucumber, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _commit_process(_delta: float, t: float) -> bool:
	if not _scared_this_cycle:
		for b in _scare_zone.get_overlapping_bodies():
			if _is_player(b) and b.get("is_dead") != true and b.has_method("apply_push"):
				_scared_this_cycle = true
				var away := b.global_position - global_position
				away.y = 0.0
				if away.length_squared() < 0.01:
					away = global_transform.basis.x
				away = away.normalized()
				# Non-fatal! Kucing loncat kaget ke belakang/samping (bisa nyemplung kolam di dekatnya)
				b.call("apply_push", away * SCARE_PUSH_H + Vector3(0.0, SCARE_PUSH_Y, 0.0))
				AudioManager.play_at(b.global_position, "jump", -3.0, 1.45)
				break
	if t >= 0.34:
		_scare_zone.monitoring = false
		return true
	return false


func _on_recovery_start() -> void:
	_scare_zone.monitoring = false


func _recovery_process(_delta: float, t: float) -> void:
	_cucumber.rotation.z = sin(t * 14.0) * 0.09 * exp(-t * 2.5)


func _on_reset() -> void:
	_scare_zone.monitoring = false
	_scared_this_cycle = false
	_mound.position = Vector3.ZERO
	_cucumber.rotation = Vector3.ZERO
	var tw := create_tween()
	tw.tween_property(_cucumber, "position:y", _pop_y, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if phase == Phase.IDLE or phase == Phase.COOLDOWN:
			_cucumber.visible = false
	)


func _on_ignore_meow() -> void:
	var tw := create_tween()
	tw.tween_property(_mound, "scale", Vector3(1.1, 0.85, 1.1), 0.1)
	tw.tween_property(_mound, "scale", Vector3.ONE, 0.15)


func get_kill_focus() -> Vector3:
	return global_position + Vector3(0.0, 0.65, 0.0)
