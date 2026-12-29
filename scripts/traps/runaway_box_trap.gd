extends TrapRhythm
## Kardus Kabur (Zone 1, Tahap A+). Kebohongan: "kardus = tempat aman kucing" (diam, bisa dinaiki).
## Umpan: kardus biasa yang mengundang. Tell (≥ 0,45 dtk, ganda): kardus terangkat sedikit,
## kaki kecil bersepatu mengintip dari bawah + derap kaki. Wind-up 0,5 dtk.
## Commit: kardus kabur menyeberang lajur (lokal +X) — hitbox = badan kardus + kaki.
## Recovery: terengah di seberang (jendela lewat). Varian/recovery palsu: pura-pura jadi kardus biasa,
## lalu kaki mengintip lagi dan kabur balik. Tipuan: kardus bergoyang TANPA kaki (bukan ancaman).
## Meong: terpancing langsung (kabur duluan) → lewat saat recovery.

@export var dash_distance: float = 4.4
@export var dash_speed: float = 9.5

const SIZE := Vector3(0.72, 0.56, 0.62)
const LIFT: float = 0.12

var _carrier: Node3D
var _shell: Node3D
var _feet: Array[Node3D] = []
var _col: CollisionShape3D
var _hazard: Area3D
var _from_x: float = 0.0
var _to_x: float = 0.0
var _run_t: float = 0.0


func _build() -> void:
	if punchline == "":
		punchline = "Maaf, Pus! Kardusnya buru-buru."
	if fake_text == "Bercanda~":
		fake_text = "...cuma angin."
	say_height = 1.4
	recovery_time = maxf(recovery_time, 0.7)
	cooldown_time = maxf(cooldown_time, 1.3)
	_carrier = TrapMesh.pivot(self, Vector3.ZERO, "Carrier")
	_shell = TrapMesh.pivot(_carrier, Vector3.ZERO, "Shell")
	# Mata putih mengintip dari celah bawah kardus saat kaki keluar (hanya ancaman nyata)
	for sx in [-1.0, 1.0]:
		add_tell_glow(_shell, Vector3(0.09 * sx, 0.1, -SIZE.z * 0.5 - 0.005), 0.024, Color(1.0, 0.97, 0.85), Vector3(1.0, 0.7, 0.4))
	var card := TrapMesh.noise_mat("cardboard", Color(0.47, 0.32, 0.17), Color(0.63, 0.46, 0.27),
		Color(0.74, 0.57, 0.36), 0.09, 2.2, 0.93, 2.5, 0.45)
	var card_in := TrapMesh.mat("cardboard_in", Color(0.36, 0.24, 0.12), 0.95)
	var tape := TrapMesh.mat("box_tape", Color(0.78, 0.66, 0.42), 0.32, 0.0, 0.4)
	TrapMesh.box(_shell, Vector3(0, SIZE.y * 0.5, 0), SIZE, card)
	# Rongga atas gelap + empat tutup terbuka miring (bentuk kardus asli)
	TrapMesh.box(_shell, Vector3(0, SIZE.y - 0.004, 0), Vector3(SIZE.x - 0.04, 0.01, SIZE.z - 0.04), card_in)
	for f in [[Vector3(0, SIZE.y, SIZE.z * 0.5), Vector3(SIZE.x, 0.008, 0.3), Vector3(-0.55, 0, 0), Vector3(0, 0, 0.15)],
			[Vector3(0, SIZE.y, -SIZE.z * 0.5), Vector3(SIZE.x, 0.008, 0.3), Vector3(0.6, 0, 0), Vector3(0, 0, -0.15)],
			[Vector3(SIZE.x * 0.5, SIZE.y, 0), Vector3(0.3, 0.008, SIZE.z - 0.02), Vector3(0, 0, 0.5), Vector3(0.15, 0, 0)],
			[Vector3(-SIZE.x * 0.5, SIZE.y, 0), Vector3(0.3, 0.008, SIZE.z - 0.02), Vector3(0, 0, -0.42), Vector3(-0.15, 0, 0)]]:
		var hinge := TrapMesh.pivot(_shell, f[0])
		hinge.rotation = f[2]
		TrapMesh.box(hinge, f[3], f[1], card)
	# Lakban di sisi + tulisan cetak
	TrapMesh.box(_shell, Vector3(0, SIZE.y * 0.5, SIZE.z * 0.5 + 0.003), Vector3(0.09, SIZE.y + 0.002, 0.004), tape)
	TrapMesh.box(_shell, Vector3(0, SIZE.y * 0.5, -SIZE.z * 0.5 - 0.003), Vector3(0.09, SIZE.y + 0.002, 0.004), tape)
	var lbl := Label3D.new()
	lbl.text = "JANGAN\nDIBANTING"
	lbl.font_size = 40
	lbl.pixel_size = 0.0025
	lbl.modulate = Color(0.25, 0.15, 0.08, 0.85)
	lbl.outline_size = 0
	lbl.double_sided = false
	lbl.position = Vector3(SIZE.x * 0.5 + 0.004, SIZE.y * 0.55, 0.0)
	lbl.rotation = Vector3(0, PI * 0.5, 0)
	_shell.add_child(lbl)
	# Kaki kecil bersepatu (tersembunyi di dalam kardus saat diam)
	var sock := TrapMesh.mat("box_sock", Color(0.93, 0.9, 0.84), 0.85)
	var shoe := TrapMesh.mat("box_shoe", Color(0.82, 0.16, 0.12), 0.45, 0.0, 0.3)
	var sole := TrapMesh.mat("box_sole", Color(0.95, 0.93, 0.88), 0.6)
	for p in [Vector3(-0.18, 0, -0.15), Vector3(0.18, 0, -0.15), Vector3(-0.18, 0, 0.15), Vector3(0.18, 0, 0.15)]:
		var leg := TrapMesh.pivot(_carrier, p + Vector3(0, 0.16, 0), "Leg")
		TrapMesh.capsule(leg, Vector3(0, -0.07, 0), 0.028, 0.15, sock)
		TrapMesh.sphere(leg, Vector3(0.025, -0.135, 0), 0.045, shoe, Vector3(1.5, 0.75, 1.0))
		TrapMesh.box(leg, Vector3(0.025, -0.16, 0), Vector3(0.13, 0.012, 0.08), sole)
		_feet.append(leg)
	_col = TrapMesh.static_box(_carrier, Vector3(0, SIZE.y * 0.5, 0), SIZE, true)
	_hazard = make_hazard(Vector3(0.66, 0.5, 0.56), Vector3(0, 0.3, 0), _carrier)
	# Kedalaman ±4 m: kucing yang berlari lurus tiba di garis lari kardus tepat saat kardus lewat
	make_trigger(Vector3(dash_distance + 1.4, 2.0, 8.0), Vector3(dash_distance * 0.5, 1.0, 0.0))


func get_meow_point() -> Vector3:
	return to_global(Vector3(dash_distance * 0.5, 0.0, 0.0))


func get_kill_focus() -> Vector3:
	return _carrier.global_position + Vector3(0, 0.5, 0)


func _knock_dir(p: Node3D) -> Vector3:
	var d := global_transform.basis.x * signf(_to_x - _from_x + 0.001)
	var away := p.global_position - _carrier.global_position
	away.y = 0.0
	return (d * 1.2 + away.normalized()).normalized()


func _set_lift(k: float) -> void:
	_shell.position.y = LIFT * k


func _on_windup_start() -> void:
	_col.set_deferred("disabled", true)
	if is_fake_run:
		AudioManager.play_at(get_kill_focus(), "rustle", -14.0, 1.3, 14.0)
	else:
		AudioManager.play_at(get_kill_focus(), "patter", -5.0, 1.0, 14.0)


func _windup_process(_delta: float, progress: float) -> void:
	if is_fake_run:
		# Tipuan: kardus bergoyang sendiri, tanpa kaki (kaki = tanda ancaman nyata)
		_shell.rotation.z = sin(progress * TAU * 3.0) * 0.05
		return
	# Kaki mengintip: kardus terangkat, kaki menghentak bergantian
	_set_lift(clampf(progress * 2.2, 0.0, 1.0))
	_shell.rotation.z = sin(progress * TAU * 4.0) * 0.03
	for i in range(_feet.size()):
		_feet[i].rotation.x = sin(progress * TAU * 5.0 + float(i) * PI) * 0.35


func _on_fake() -> void:
	_shell.rotation.z = 0.0
	_col.set_deferred("disabled", false)


func _on_commit_start() -> void:
	_from_x = _carrier.position.x
	_to_x = 0.0 if _from_x > dash_distance * 0.5 else dash_distance
	_run_t = 0.0
	_set_lift(1.0)
	_shell.rotation.z = 0.0
	set_hazard(_hazard, true)
	AudioManager.play_at(get_kill_focus(), "patter", -3.0, 1.35, 14.0)


func _commit_process(delta: float, _t: float) -> bool:
	_run_t += delta
	var dir := signf(_to_x - _from_x)
	_carrier.position.x = move_toward(_carrier.position.x, _to_x, dash_speed * delta)
	# Lari: kardus condong ke depan, kaki berayun cepat
	_shell.rotation.z = -0.12 * dir
	for i in range(_feet.size()):
		_feet[i].rotation.z = sin(_run_t * 34.0 + float(i % 2) * PI) * 0.8 * dir
	return is_equal_approx(_carrier.position.x, _to_x)


func _on_recovery_start() -> void:
	_shell.rotation.z = 0.0
	for f in _feet:
		f.rotation = Vector3.ZERO


func _recovery_process(_delta: float, t: float) -> void:
	# Terengah: kardus naik-turun pelan
	_shell.position.y = LIFT * (0.85 + 0.15 * sin(t * 16.0))


## Recovery palsu: kaki ditarik, kardus duduk diam seperti kardus biasa
func _on_fake_rest() -> void:
	var tw := create_tween()
	tw.tween_method(_set_lift, 1.0, 0.0, 0.15)


func _on_reset() -> void:
	set_hazard(_hazard, false)
	_shell.rotation = Vector3.ZERO
	if _carrier.position.x > 0.05:
		# Pulang jalan santai (tidak berbahaya), lalu jadi kardus lagi
		var tw := create_tween()
		tw.tween_method(_set_lift, _shell.position.y / LIFT, 1.0, 0.1)
		tw.tween_property(_carrier, "position:x", 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_method(_set_lift, 1.0, 0.0, 0.15)
		tw.tween_callback(func() -> void: _col.disabled = false)
	else:
		_set_lift(0.0)
		_col.set_deferred("disabled", false)
	for f in _feet:
		f.rotation = Vector3.ZERO


func _on_ignore_meow() -> void:
	var tw := create_tween()
	tw.tween_property(_shell, "rotation:z", 0.04, 0.1)
	tw.tween_property(_shell, "rotation:z", 0.0, 0.15)


func _on_kill_gag() -> void:
	AudioManager.play_at(get_kill_focus(), "patter", -6.0, 1.6, 14.0)
