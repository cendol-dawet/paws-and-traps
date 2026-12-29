extends TrapRhythm
## Kotak Surat Penembak (Zone 1). Kebohongan: "aku cuma menerima surat".
## Tell: bendera kuning naik-turun sendiri & kotak menoleh ke kucing. Wind-up: pintu bergetar terbuka,
## gulungan koran mengintip. Commit: tembak koran lurus; serangan susulan 0,85 dtk kemudian (bendera tersentak + decit 0,7 dtk sebelumnya).
## Recovery: pintu menganga, terengah-engah = jendela aman lewat. Meong: Seg2 terpancing langsung
## (tetap ada tembakan susulan), Seg3 pura-pura tidak dengar lalu menembak terlambat.
## Lokal: mulut kotak menghadap -Z.

@export var aim_limit_deg: float = 60.0
@export var shot_speed: float = 14.0
@export var shot_life: float = 1.4
## Bidikan menebak dari arah lari kucing SAAT decit engsel (tell). Lari lurus terus = kena;
## berhenti, berbalik, atau belok tajam setelah mendengar decit = koran lewat di depan hidung.
@export var lead_factor: float = 1.0
## Tembakan susulan; tell susulan (bendera tersentak + decit) 0,7 dtk sebelumnya (= wind-up minimum)
@export var followup_delay: float = 0.85
const FOLLOWUP_TELL: float = TrapRhythm.MIN_WINDUP
## Moncong mengikuti kucing saat diam; tell nyata = decit engsel + "klik" moncong berhenti menunjuk titik bidik
## (posisi + laju kucing × sisa tell). Lurus terus = kena, rem/berbalik sesudah decit = lolos.
var _locked: bool = false
var _lock_target: Vector3 = Vector3.ZERO
var _lock_yaw: float = 0.0
@export var trigger_size: Vector3 = Vector3(8.0, 2.4, 5.8)

const RED := Color(0.84, 0.24, 0.22)
const MOUTH := Vector3(0.0, 1.17, -0.36)

var _aim: Node3D
var _door: Node3D
var _flag: Node3D
var _peek: Node3D
var _shots_fired: int = 0
var _pred_pos: Vector3
var _pred_vel: Vector3
var _pred_t: float = 0.0
var _flag_t: float = 0.0


class Paper extends Area3D:
	var velocity: Vector3
	var life: float = 1.4
	var trap: Node
	var visual: Node3D

	func _physics_process(delta: float) -> void:
		life -= delta
		global_position += velocity * delta
		visual.rotation.z += delta * 14.0
		for b in get_overlapping_bodies():
			if b.is_in_group("player") or b.name == "PlayerCat":
				if is_instance_valid(trap):
					trap.call("kill_player", b)
				_poof()
				return
			if not (b is CharacterBody3D) and not (b is AnimatableBody3D):
				_poof()
				return
		if life <= 0.0:
			_poof()

	func _poof() -> void:
		set_physics_process(false)
		set_deferred("monitoring", false)
		var tw := create_tween()
		tw.tween_property(visual, "scale", Vector3(1.6, 0.2, 1.6), 0.08)
		tw.tween_callback(queue_free)


func _build() -> void:
	if punchline == "":
		punchline = "Ada kiriman buat Pus! PLAK!"
	fake_text = "Cuma brosur~"
	if death_caption == "":
		death_caption = "Decit engsel? Rem dulu, Pus."
	say_height = 2.1
	# Tiang kayu tetap; kotak di atasnya menoleh
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.42, 0.29, 0.18)
	post_mat.roughness = 0.85
	_mesh_cyl(self, Vector3(0, 0.52, 0), 0.08, 0.09, 1.04, post_mat)
	var body := StaticBody3D.new()
	add_child(body)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.1
	sh.height = 1.0
	cs.shape = sh
	cs.position = Vector3(0, 0.5, 0)
	body.add_child(cs)

	_aim = Node3D.new()
	_aim.name = "Aim"
	add_child(_aim)
	var red := StandardMaterial3D.new()
	red.albedo_color = RED
	red.roughness = 0.42
	red.metallic = 0.25
	_mesh_box(_aim, Vector3(0, 1.15, 0.02), Vector3(0.42, 0.26, 0.7), red)
	var arch := _mesh_cyl(_aim, Vector3(0, 1.28, 0.02), 0.21, 0.21, 0.7, red)
	arch.rotation_degrees.x = 90.0
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.04, 0.04)
	_mesh_box(_aim, Vector3(0, 1.2, -0.325), Vector3(0.36, 0.3, 0.02), dark)
	var kotak_col := StaticBody3D.new()
	_aim.add_child(kotak_col)
	var kcs := CollisionShape3D.new()
	var ksh := BoxShape3D.new()
	ksh.size = Vector3(0.42, 0.45, 0.7)
	kcs.shape = ksh
	kcs.position = Vector3(0, 1.2, 0.02)
	kotak_col.add_child(kcs)

	# Pintu depan (engsel bawah) & koran mengintip di dalam mulut
	_door = Node3D.new()
	_door.position = Vector3(0, 1.02, -0.37)
	_aim.add_child(_door)
	_mesh_box(_door, Vector3(0, 0.18, 0), Vector3(0.42, 0.38, 0.03), red)
	_peek = Node3D.new()
	_peek.position = MOUTH + Vector3(0, -0.02, 0.18)
	_aim.add_child(_peek)
	_peek.add_child(_paper_visual())

	# Bendera kuning di sisi kanan (titik lemah asli)
	_flag = Node3D.new()
	_flag.position = Vector3(0.24, 1.1, 0.12)
	_aim.add_child(_flag)
	var yellow := StandardMaterial3D.new()
	yellow.albedo_color = Color(0.98, 0.8, 0.2)
	yellow.roughness = 0.4
	_mesh_box(_flag, Vector3(0, 0.2, 0), Vector3(0.03, 0.4, 0.04), yellow)
	_mesh_box(_flag, Vector3(0, 0.36, -0.1), Vector3(0.03, 0.12, 0.18), yellow)

	make_trigger(trigger_size, Vector3(0, 1.0, -trigger_size.z * 0.5 - 0.4))


func _paper_visual() -> Node3D:
	var root := Node3D.new()
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.93, 0.9, 0.82)
	paper.roughness = 0.9
	var band := StandardMaterial3D.new()
	band.albedo_color = Color(0.35, 0.36, 0.4)
	var roll := _mesh_cyl(root, Vector3.ZERO, 0.09, 0.09, 0.42, paper)
	roll.rotation_degrees.x = 90.0
	var b := _mesh_cyl(root, Vector3.ZERO, 0.094, 0.094, 0.08, band)
	b.rotation_degrees.x = 90.0
	return root


func _mesh_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _mesh_cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func get_kill_focus() -> Vector3:
	return _aim.to_global(Vector3(0, 1.2, 0))


func _should_trigger() -> bool:
	if player_in_trigger():
		return true
	return predicted_in_box(windup_time, Vector3(0, 1.0, -trigger_size.z * 0.5 - 0.4), trigger_size * 0.5, 10.0)


## Kunci bidikan SAAT TELL (decit + mata + klik moncong berhenti): titik temu = posisi + laju (dihaluskan) ×
## (sisa tell + waktu terbang). Moncong diam menunjuk titik itu selama tell = arah serangan terbaca.
## Lurus terus = kena; rem, berbalik, atau belok sesudah decit = koran lewat di depan hidung.
func _lock_aim(lead_t: float) -> void:
	_locked = true
	var p := get_player()
	if p == null:
		_lock_yaw = _aim.rotation.y
		return
	var muzzle := _aim.to_global(MOUTH + Vector3(0, 0, -0.3))
	var base := p.global_position + Vector3(0, 0.3, 0)
	var target := base
	for i in 3:
		var travel := Vector2(target.x - muzzle.x, target.z - muzzle.z).length() / shot_speed
		target = base + smooth_vel * (lead_t + travel) * lead_factor
	_lock_target = target
	var lt := to_local(target)
	var lim := deg_to_rad(aim_limit_deg)
	_lock_yaw = clampf(atan2(-lt.x, -lt.z), -lim, lim)
	AudioManager.play_at(get_kill_focus(), "mb_click", -2.0, 1.0, 16.0)


func _yaw_to_player() -> float:
	var p := get_player()
	if p == null:
		return 0.0
	var lp := to_local(p.global_position)
	if Vector2(lp.x, lp.z).length() < 0.3:
		return _aim.rotation.y
	var lim := deg_to_rad(aim_limit_deg)
	return clampf(atan2(-lp.x, -lp.z), -lim, lim)


func _idle_process(delta: float, near: bool) -> void:
	# Tell: bendera naik-turun sendiri & kotak pelan menoleh ke kucing
	_flag_t += delta
	var flag_target := (sin(_flag_t * 5.0) * 0.5 + 0.5) * -1.4 if near else 0.0
	_flag.rotation.x = lerpf(_flag.rotation.x, flag_target, clampf(8.0 * delta, 0.0, 1.0))
	var yaw_target := _yaw_to_player() if near else 0.0
	_aim.rotation.y = lerp_angle(_aim.rotation.y, yaw_target, clampf(2.0 * delta, 0.0, 1.0))


## Catat posisi & laju kucing pada saat tell (decit) untuk tebakan bidikan
func _sample_prediction() -> void:
	var p := get_player()
	if p == null:
		return
	_pred_pos = p.global_position
	var v: Variant = p.get("velocity")
	_pred_vel = v if v is Vector3 else Vector3.ZERO
	_pred_vel.y = 0.0
	_pred_t = 0.0


func _on_windup_start() -> void:
	if _tell_glows.is_empty():
		# Dua mata kuning menyala di dalam celah surat (hanya ancaman nyata)
		for sx in [-1.0, 1.0]:
			add_tell_glow(_aim, MOUTH + Vector3(0.07 * sx, 0.0, 0.03), 0.028, Color(1.0, 0.85, 0.2))
	_shots_fired = 0
	_locked = false
	_sample_prediction()
	if not is_fake_run:
		AudioManager.play_at(get_kill_focus(), "mb_hinge", -3.0, 1.0, 18.0)  # decit engsel = tanda tembakan sungguhan
		_lock_aim(windup_time)


func _windup_process(delta: float, progress: float) -> void:
	_pred_t += delta
	if _locked:
		_aim.rotation.y = lerp_angle(_aim.rotation.y, _lock_yaw, clampf(14.0 * delta, 0.0, 1.0))
	else:
		_aim.rotation.y = lerp_angle(_aim.rotation.y, _yaw_to_player(), clampf(9.0 * delta, 0.0, 1.0))
	_door.rotation.x = -progress * 1.5 + sin(phase_time * 45.0) * 0.06
	_peek.position.z = MOUTH.z + 0.18 - progress * 0.2
	_aim.position.z = 0.04 * progress  # condong ke belakang, ambil napas


func _on_fake() -> void:
	# Hanya brosur yang meluncur lemas jatuh di depan kotak
	_door.rotation.x = 0.0
	_peek.position.z = MOUTH.z + 0.18
	_aim.position.z = 0.0


func _on_commit_start() -> void:
	_fire()


func _commit_process(delta: float, t: float) -> bool:
	_pred_t += delta
	_aim.position.z = lerpf(_aim.position.z, 0.0, clampf(10.0 * delta, 0.0, 1.0))
	if _shots_fired == 1:
		# Serangan susulan: bidik ulang; tell khas = bendera tersentak naik + decit engsel pintu
		if t >= followup_delay - FOLLOWUP_TELL and _flag.rotation.x > -1.3:
			_flag.rotation.x = -1.4
			AudioManager.play_at(get_kill_focus(), "mb_hinge", -3.0, 1.25, 18.0)
			_sample_prediction()
			_lock_aim(FOLLOWUP_TELL)
		if _locked:
			_aim.rotation.y = lerp_angle(_aim.rotation.y, _lock_yaw, clampf(14.0 * delta, 0.0, 1.0))
		else:
			_aim.rotation.y = lerp_angle(_aim.rotation.y, _yaw_to_player(), clampf(9.0 * delta, 0.0, 1.0))
		if t >= followup_delay:
			_fire()
	return t >= followup_delay + 0.25


func _fire() -> void:
	_shots_fired += 1
	AudioManager.play_at(get_kill_focus(), "mb_thwack", -2.0, 1.0, 18.0)
	var muzzle := _aim.to_global(MOUTH + Vector3(0, 0, -0.3))
	var p := get_player()
	var dir := -_aim.global_transform.basis.z
	if p != null and _locked:
		_aim.rotation.y = _lock_yaw
		muzzle = _aim.to_global(MOUTH + Vector3(0, 0, -0.3))
		var flat0 := -_aim.global_transform.basis.z
		flat0 = Vector3(flat0.x, 0.0, flat0.z).normalized()
		var dist0 := Vector2(_lock_target.x - muzzle.x, _lock_target.z - muzzle.z).length()
		dir = (flat0 * maxf(dist0, 1.0) + Vector3(0, _lock_target.y - muzzle.y, 0)).normalized()
		_locked = false
	elif p != null:
		# Titik temu: posisi saat tell + laju × (waktu sejak tell + waktu terbang), diulang 2× agar konvergen
		var base := _pred_pos + Vector3(0, 0.3, 0)
		var target := base
		for i in 3:
			var travel := Vector2(target.x - muzzle.x, target.z - muzzle.z).length() / shot_speed
			target = base + _pred_vel * (_pred_t + travel) * lead_factor
		target.y = p.global_position.y + 0.3
		# Bidikan tetap dibatasi sudut leher kotak (aim_limit) agar sudut buta tetap ada
		var lt := to_local(target)
		var lim := deg_to_rad(aim_limit_deg)
		var yaw := clampf(atan2(-lt.x, -lt.z), -lim, lim)
		_aim.rotation.y = yaw
		muzzle = _aim.to_global(MOUTH + Vector3(0, 0, -0.3))
		dir = -_aim.global_transform.basis.z
		var flat := Vector3(dir.x, 0.0, dir.z).normalized()
		var dist := Vector2(target.x - muzzle.x, target.z - muzzle.z).length()
		dir = (flat * maxf(dist, 1.0) + Vector3(0, target.y - muzzle.y, 0)).normalized()
	var paper := Paper.new()
	paper.monitorable = false
	paper.velocity = dir * shot_speed
	paper.life = shot_life
	paper.trap = self
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.18, 0.18, 0.42)  # = gulungan koran Ø0.18 × 0.42
	cs.shape = sh
	paper.add_child(cs)
	paper.visual = _paper_visual()
	paper.add_child(paper.visual)
	get_parent().add_child(paper)
	paper.global_position = muzzle
	paper.look_at(muzzle + dir, Vector3.UP)
	_door.rotation.x = -1.5
	_peek.visible = false


func _on_recovery_start() -> void:
	_door.rotation.x = -1.5
	_flag.rotation.x = 0.0


func _recovery_process(_delta: float, t: float) -> void:
	_aim.position.y = absf(sin(t * 6.0)) * 0.03  # terengah-engah


func _on_reset() -> void:
	_peek.visible = true
	_peek.position.z = MOUTH.z + 0.18
	_aim.position = Vector3.ZERO
	var tw := create_tween()
	tw.tween_property(_door, "rotation:x", 0.0, 0.2)


func _on_kill_gag() -> void:
	var tw := create_tween()
	for i in 3:
		tw.tween_property(_flag, "rotation:x", -1.4, 0.08)
		tw.tween_property(_flag, "rotation:x", 0.0, 0.08)


## Pura-pura tuli: bendera turun pelan, kotak membuang muka
func _on_ignore_meow() -> void:
	var tw := create_tween()
	tw.tween_property(_aim, "rotation:y", _aim.rotation.y + 0.6, 0.3)
	tw.parallel().tween_property(_flag, "rotation:x", 0.0, 0.3)
