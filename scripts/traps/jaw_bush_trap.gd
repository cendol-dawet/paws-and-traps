extends TrapRhythm
## Semak Rahang (Zone 2, Babak 2). Kebohongan: "semak hias bundar yang sama persis dengan tetangganya."
## Tell (0,75 dtk, khas): belahan semak atas sedikit menganga (28°), bergetar, dan bagian dalam kelopak menyala.
## Commit: rahang membuka lebar (65°) lalu mengatup cepat (*chomp!*).
## Sebab-Akibat 1: `jam_with_durian(3.0)` mengganjal rahang tetap mangap aman selama 3 detik dengan
## durian tersangkut di antara gigi duri!

const DecorTree := preload("res://scripts/visual/decor_tree.gd")

var _upper_jaw: Node3D
var _lower_jaw: Node3D
var _wedged_durian: Node3D
var _hazard: Area3D
var _jam_timer: float = 0.0
var _snapped: bool = false


func _build() -> void:
	windup_time = maxf(windup_time, 0.75)
	recovery_time = 1.3
	cooldown_time = 0.55
	lure_mode = Lure.LATE
	lure_delay = 0.85
	if punchline == "":
		punchline = "KREK! Enak nih!"
	if death_caption == "":
		death_caption = "Semak hias ternyata karnivora."
	say_height = 2.0

	var bush_mat := TrapMesh.noise_mat("jaw_bush_leaf", Color(0.14, 0.34, 0.12), Color(0.23, 0.48, 0.17),
		Color(0.34, 0.62, 0.22), 2.8, 4.2, 0.86, 3.2, 0.72, true)
	var tuft_mat := DecorTree._leaf_mat(0)
	var mouth_mat := TrapMesh.mat("jaw_mouth", Color(0.58, 0.14, 0.18), 0.72)
	var tooth_mat := TrapMesh.mat("jaw_tooth", Color(0.95, 0.92, 0.82), 0.45)
	var d_shell := TrapMesh.noise_mat("durian_shell", Color(0.38, 0.44, 0.14), Color(0.58, 0.62, 0.2),
		Color(0.76, 0.72, 0.28), 3.0, 4.0, 0.72, 2.6, 0.65, true)

	# Rahang bawah (terlihat identik dengan semak hias bulat saat tertutup)
	_lower_jaw = TrapMesh.pivot(self, Vector3(0.0, 0.52, 0.0), "LowerJaw")
	TrapMesh.sphere(_lower_jaw, Vector3(0.0, -0.06, 0.0), 0.82, bush_mat, Vector3(1.05, 0.62, 1.05), 16)
	TrapMesh.cyl(_lower_jaw, Vector3(0.0, 0.02, 0.02), 0.62, 0.62, 0.06, mouth_mat, Vector3.ZERO, 14)
	for i in range(6):
		var a: float = lerpf(-0.95, 0.95, float(i) / 5.0)
		TrapMesh.cyl(_lower_jaw, Vector3(sin(a) * 0.58, 0.12, cos(a) * 0.58), 0.012, 0.06, 0.18, tooth_mat, Vector3.ZERO, 6)

	# Rahang atas (pivot di engsel belakang -Z agar terbuka ke depan +Z)
	_upper_jaw = TrapMesh.pivot(self, Vector3(0.0, 0.52, -0.45), "UpperJaw")
	TrapMesh.sphere(_upper_jaw, Vector3(0.0, 0.16, 0.45), 0.82, bush_mat, Vector3(1.05, 0.62, 1.05), 16)
	TrapMesh.sphere(_upper_jaw, Vector3(0.0, 0.54, 0.42), 0.36, tuft_mat, Vector3(1.3, 0.6, 1.2), 10)
	TrapMesh.cyl(_upper_jaw, Vector3(0.0, 0.04, 0.47), 0.6, 0.6, 0.05, mouth_mat, Vector3.ZERO, 14)
	for i in range(6):
		var a: float = lerpf(-0.95, 0.95, float(i) / 5.0)
		TrapMesh.cyl(_upper_jaw, Vector3(sin(a) * 0.56, -0.07, 0.45 + cos(a) * 0.56), 0.06, 0.012, 0.18, tooth_mat, Vector3.ZERO, 6)
	add_tell_glow(_lower_jaw, Vector3(0.0, 0.09, 0.35), 0.11, Color(1.0, 0.32, 0.25), Vector3(1.8, 0.5, 0.8))

	# Durian pengganjal (hanya muncul saat Sebab-Akibat 1 aktif)
	_wedged_durian = TrapMesh.pivot(self, Vector3(0.0, 0.70, 0.34), "WedgedDurian")
	_wedged_durian.visible = false
	TrapMesh.sphere(_wedged_durian, Vector3.ZERO, 0.32, d_shell, Vector3(0.95, 1.1, 0.95), 12)
	for i in range(8):
		var phi: float = acos(1.0 - 2.0 * (float(i) + 0.5) / 8.0)
		var theta: float = PI * (1.0 + sqrt(5.0)) * float(i)
		var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta)).normalized()
		var spike := TrapMesh.cyl(_wedged_durian, dir * 0.35, 0.008, 0.05, 0.13, d_shell, Vector3.ZERO, 5)
		spike.quaternion = Quaternion(Vector3.UP, dir)

	_hazard = make_hazard(Vector3(1.35, 0.9, 1.35), Vector3(0.0, 0.52, 0.15), self)
	make_trigger(Vector3(2.8, 1.8, 2.8), Vector3(0.0, 0.8, 0.25))


func _physics_process(delta: float) -> void:
	if _jam_timer > 0.0:
		_jam_timer = maxf(0.0, _jam_timer - delta)
		_upper_jaw.rotation.x = lerpf(_upper_jaw.rotation.x, -deg_to_rad(56.0), clampf(delta * 10.0, 0.0, 1.0))
		_wedged_durian.rotation.z = sin(_jam_timer * 14.0) * 0.08
		if _jam_timer <= 0.0:
			_wedged_durian.visible = false
			_upper_jaw.rotation.x = 0.0
			_enter(Phase.COOLDOWN)
		return
	super._physics_process(delta)


## Sebab-Akibat 1: durian mengganjal rahang tetap mangap aman selama `duration` detik
func jam_with_durian(duration: float = 3.0) -> void:
	end_tell(self)
	_set_all_hazards(false)
	_jam_timer = duration
	_wedged_durian.visible = true
	_upper_jaw.rotation.x = -deg_to_rad(56.0)
	AudioManager.play_at(global_position + Vector3(0, 0.6, 0), "chomp", -1.5, 0.82)
	say("Mmph! Kena duren!", Color(0.95, 0.9, 0.45), 2.3)


func _should_trigger() -> bool:
	return _jam_timer <= 0.0 and predicted_in_box(windup_time, Vector3(0.0, 0.4, 0.2), Vector3(1.25, 1.0, 1.25), 7.0)


func _on_windup_start() -> void:
	_snapped = false
	AudioManager.play_at(global_position + Vector3(0, 0.5, 0), "rustle", -3.0, 1.05)


func _windup_process(_delta: float, progress: float) -> void:
	_upper_jaw.rotation.x = -deg_to_rad(28.0) * progress + sin(progress * 44.0) * 0.04


func _on_fake() -> void:
	var tw := create_tween()
	tw.tween_property(_upper_jaw, "rotation:x", 0.0, 0.18)


func _on_commit_start() -> void:
	set_hazard(_hazard, true)
	var tw := create_tween()
	tw.tween_property(_upper_jaw, "rotation:x", -deg_to_rad(65.0), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if not _snapped and _jam_timer <= 0.0:
			_snapped = true
			AudioManager.play_at(global_position + Vector3(0, 0.5, 0), "chomp", -1.0, 1.05)
	)
	tw.tween_property(_upper_jaw, "rotation:x", 0.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)


func _commit_process(_delta: float, t: float) -> bool:
	return t >= 0.28


func _on_recovery_start() -> void:
	set_hazard(_hazard, false)


func _on_reset() -> void:
	_jam_timer = 0.0
	_wedged_durian.visible = false
	_upper_jaw.rotation.x = 0.0


func get_kill_focus() -> Vector3:
	return global_position + Vector3(0.0, 0.65, 0.0)
