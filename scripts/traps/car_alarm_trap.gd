extends TrapRhythm
## Mobil Alarm (Zone 1). Kebohongan: "mobil kosong yang tertidur tidak mungkin bergerak".
## Umpan: ikan di belakang bagasi. Tell: lampu depan berkedip (mengedip) saat kucing mendekat.
## Wind-up: lampu mundur putih + "BIP BIP" + lampu hazard. Commit 1: mundur cepat (hitbox bemper).
## Serangan susulan: gagang pintu "klik" (lonceng lagi) lalu pintu sopir (kanan, +X) terbanting.
## Recovery: alarm panik, pintu menganga = jendela aman lewat (dipersingkat). Lalu pintu menutup & mobil maju lagi.
## Pintu sopir adalah recovery palsu bawaan: mobil berhenti mundur seolah selesai, lalu "klik" → pintu terbanting.
## Meong Pancingan: Seg1 terpancing langsung; Seg4 (depan gerbang) pura-pura tidur lalu menyerang terlambat.
## Lokal: depan mobil = -Z, belakang = +Z, sisi sopir = +X.
## Zone 1 Babak 1 (jawaban utama = NAIK ATAP): mobil Pak RT parkir MELINTANG gang, moncong ke tembok; satu-satunya
## celah darat (±0,8 m) di sisi bagasi. Mundur menutup celah itu (bemper setinggi ≤ 0,9 m), lalu pintu sopir
## terbanting di sisi seberang. Atap & kap tidak pernah kena hitbox, dan kucing yang berdiri di atas mobil ikut
## terbawa gerak mobil (tidak tergelincir). Kucing di atas mobil tidak memicu alarm.

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")

@export var body_color: Color = Color(0.16, 0.30, 0.56)
@export var reverse_distance: float = 3.0
@export var reverse_time: float = 0.34
## Tell susulan "klik" gagang pintu → banting: ≥ 0,7 dtk (TrapRhythm.MIN_WINDUP)
@export var door_delay: float = 0.7
## Pusat & ukuran area pemicu di belakang mobil (lokal)
@export var trigger_center: Vector3 = Vector3(1.0, 1.0, 3.9)
@export var trigger_size: Vector3 = Vector3(5.0, 2.0, 3.2)

var _carrier: Node3D
var _door_pivot: Node3D
var _rear_hazard: Area3D
var _door_hazard: Area3D
var _reverse_mat: StandardMaterial3D
var _hazard_mat: StandardMaterial3D
var _head_mat: StandardMaterial3D
var _door_shape: CollisionShape3D
var _winked: bool = false
var _door_opened: bool = false
var _blink_t: float = 0.0
var _body: AnimatableBody3D
var _carry_prev: Vector3 = Vector3.INF
const ROOF_SAFE_Y: float = 0.6


func _cat_on_car() -> bool:
	var p := get_player()
	if p == null:
		return false
	var lp := _carrier.to_local(p.global_position)
	return lp.y > ROOF_SAFE_Y and absf(lp.x) < 1.2 and absf(lp.z - 0.04) < 2.3


func _should_trigger() -> bool:
	return player_in_trigger() and not _cat_on_car()


## Kucing di atas mobil ikut terbawa (mundur/maju): selisih posisi carrier tiap frame fisika
func _carry_player() -> void:
	var now := _carrier.global_position
	if _carry_prev != Vector3.INF and now.distance_squared_to(_carry_prev) > 1e-8:
		var p := get_player() as CharacterBody3D
		if p != null and p.get("is_dead") != true and p.get("is_climbing") != true and _cat_on_car():
			p.global_position += now - _carry_prev
	_carry_prev = now


func _build() -> void:
	if punchline == "":
		punchline = "TIN TIN! Minggir, Pus!"
	say_height = 2.6
	# Mobil butuh waktu maju kembali (0.45 dtk) sebelum boleh memicu lagi
	cooldown_time = maxf(cooldown_time, 0.5)
	_carrier = Node3D.new()
	_carrier.name = "Carrier"
	add_child(_carrier)

	var body := AnimatableBody3D.new()
	body.name = "CarBody"
	# Yang digerakkan node induk (Carrier): dengan sync_to_physics bawaan (true) collider tertinggal di posisi awal
	body.sync_to_physics = false
	_carrier.add_child(body)
	LevelPropKit.add_car_colliders(body)
	LevelPropKit.add_car_visual(_carrier, body_color)
	_body = body
	body.add_to_group("climbable")

	# Lampu mundur (putih) & lampu hazard (oranye) di belakang; lampu depan sebagai "mata"
	_reverse_mat = _emissive(Color(1.0, 1.0, 0.95), 0.0)
	_hazard_mat = _emissive(Color(1.0, 0.55, 0.1), 0.0)
	_head_mat = _emissive(Color(1.0, 0.95, 0.72), 0.25)
	for lx in [-0.42, 0.42]:
		_box(_carrier, Vector3(lx, 0.62, 2.15), Vector3(0.16, 0.14, 0.04), _reverse_mat)
	for lx in [-0.98, 0.98]:
		_box(_carrier, Vector3(lx, 0.62, 2.13), Vector3(0.1, 0.18, 0.05), _hazard_mat)
		_box(_carrier, Vector3(lx, 0.62, -2.11), Vector3(0.1, 0.18, 0.05), _hazard_mat)
	for lx in [-0.72, 0.72]:
		_box(_carrier, Vector3(lx, 0.62, -2.115), Vector3(0.4, 0.21, 0.05), _head_mat)

	# Pintu sopir kanan: engsel di depan (z -0.42), daun pintu ke belakang
	_door_pivot = Node3D.new()
	_door_pivot.name = "DoorPivot"
	_door_pivot.position = Vector3(1.08, 0.0, -0.42)
	_carrier.add_child(_door_pivot)
	var paint := LevelPropKit.get_car_paint(body_color)
	_box(_door_pivot, Vector3(0.0, 0.62, 0.55), Vector3(0.12, 0.62, 1.1), paint)
	_box(_door_pivot, Vector3(0.0, 1.13, 0.55), Vector3(0.08, 0.4, 1.0), LevelPropKit.get_mat(Color(0.22, 0.32, 0.42), 0.1, 0.4))
	_box(_door_pivot, Vector3(0.07, 0.78, 0.92), Vector3(0.04, 0.05, 0.18), LevelPropKit.get_mat(Color(0.82, 0.84, 0.87), 0.2, 0.78))
	var door_body := AnimatableBody3D.new()
	door_body.sync_to_physics = false
	_door_pivot.add_child(door_body)
	var dcs := CollisionShape3D.new()
	_door_shape = dcs
	var dsh := BoxShape3D.new()
	dsh.size = Vector3(0.12, 0.62, 1.05)
	dcs.shape = dsh
	dcs.position = Vector3(0.0, 0.62, 0.55)
	door_body.add_child(dcs)

	# Hitbox ≤ visual: bemper+bagasi belakang, dan daun pintu
	# (bemper visual sampai z 2.25; hitbox sampai 2.3 agar kontak dengan collider bodi terbaca)
	_rear_hazard = make_hazard(Vector3(2.0, 0.8, 0.5), Vector3(0.0, 0.5, 2.05), _carrier)
	_door_hazard = make_hazard(Vector3(0.14, 0.6, 1.0), Vector3(0.0, 0.62, 0.55), _door_pivot)
	make_trigger(trigger_size, trigger_center)


func _emissive(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.roughness = 0.2
	return m


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func get_kill_focus() -> Vector3:
	return _carrier.global_position + Vector3(0.0, 1.0, 0.0)


## Meong diukur dari bemper belakang (sisi yang diincar), bukan tengah mobil
func get_meow_point() -> Vector3:
	return to_global(Vector3(0.0, 0.0, 2.2))


func _idle_process(_delta: float, near: bool) -> void:
	# Mengedip sekali (lampu depan) saat kucing pertama kali mendekat: "aku tidur kok"
	if near and not _winked:
		_winked = true
		var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tw.tween_property(_head_mat, "emission_energy_multiplier", 2.6, 0.08)
		tw.tween_property(_head_mat, "emission_energy_multiplier", 0.25, 0.25)
	elif not near:
		_winked = false


func _on_windup_start() -> void:
	_blink_t = 0.0
	_reverse_mat.emission_energy_multiplier = 3.0
	if not is_fake_run:
		AudioManager.play_at(to_global(Vector3(0, 0.6, 2.2)), "beep", -4.0, 1.0, 18.0)


func _windup_process(delta: float, progress: float) -> void:
	_blink_t += delta
	_hazard_mat.emission_energy_multiplier = 3.0 if fmod(_blink_t, 0.22) < 0.11 else 0.0
	# Bodi sedikit menunduk ke depan (ancang-ancang) sebelum melesat mundur
	_carrier.rotation.x = -0.03 * sin(progress * PI)
	_carrier.position.z = -0.12 * progress


func _on_commit_start() -> void:
	_door_opened = false
	set_hazard(_rear_hazard, true)
	AudioManager.play_at(to_global(Vector3(0, 0.6, 2.2)), "car_rev", -4.0, 1.0, 18.0)


func _commit_process(delta: float, t: float) -> bool:
	_blink_t += delta
	_hazard_mat.emission_energy_multiplier = 3.0 if fmod(_blink_t, 0.22) < 0.11 else 0.0
	var k := clampf(t / reverse_time, 0.0, 1.0)
	_carrier.position.z = lerpf(-0.12, reverse_distance, 1.0 - pow(1.0 - k, 2.0))
	_carrier.rotation.x = 0.0
	if k >= 1.0 and _rear_hazard.monitoring:
		set_hazard(_rear_hazard, false)
		# Tell susulan khas mobil: "klik" gagang pintu + kaca sopir bergetar
		AudioManager.play_at(to_global(Vector3(0, 0.6, 2.2)), "door_click", -2.0, 1.0, 14.0)
		var jig := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		for i in int(ceil(door_delay / 0.1)) - 1:
			jig.tween_property(_door_pivot, "rotation:y", 0.05, 0.05)
			jig.tween_property(_door_pivot, "rotation:y", 0.0, 0.05)
	var td := t - reverse_time - door_delay
	if td >= 0.0 and not _door_opened:
		_door_opened = true
		set_hazard(_door_hazard, true)
		# Collider pintu dimatikan selama ayunan agar hitbox (bukan dorongan fisika) yang mengenai kucing
		_door_shape.set_deferred("disabled", true)
		var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tw.tween_property(_door_pivot, "rotation:y", deg_to_rad(78.0), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		AudioManager.play_at(to_global(Vector3(0, 0.6, 2.2)), "door_slam", -4.0, 1.2, 18.0)
	return td >= 0.16


func _on_recovery_start() -> void:
	set_hazard(_door_hazard, false)
	_door_shape.set_deferred("disabled", false)
	_reverse_mat.emission_energy_multiplier = 0.0
	AudioManager.loop_start(_carrier, "siren", -9.0, 1.0, 22.0)


func _recovery_process(delta: float, _t: float) -> void:
	_blink_t += delta
	_hazard_mat.emission_energy_multiplier = 3.0 if fmod(_blink_t, 0.3) < 0.15 else 0.0
	_door_pivot.rotation.y = deg_to_rad(78.0) + sin(_blink_t * 9.0) * 0.04


func _on_reset() -> void:
	AudioManager.loop_stop(_carrier, "siren")
	_hazard_mat.emission_energy_multiplier = 0.0
	_reverse_mat.emission_energy_multiplier = 0.0
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.set_parallel(true)
	tw.tween_property(_door_pivot, "rotation:y", 0.0, 0.25)
	tw.tween_property(_carrier, "rotation:x", 0.0, 0.2)
	# Kembali parkir: tell 0,7 dtk (lampu depan berkedip + "TUT-TUT" kunci remote), lalu maju sampai selesai
	_returning = _carrier.position.z > 0.001
	if _returning:
		_ret_tell = 0.0
		AudioManager.play_at(to_global(Vector3(0, 0.6, -2.2)), "remote_chirp", -3.0, 1.0, 18.0)
		TrapRhythm.notify_tell(self, to_global(Vector3(0, 0, -2.2)))


## Maju kembali ke posisi parkir ±4,5 m/s (< sprint), tanpa berhenti. Didahului tell RETURN_TELL dtk:
## lampu depan berkedip ganda + "TUT-TUT" kunci remote nada rendah (beda dari BIP mundur).
## Hitbox kembali hanya bemper depan (sisi yang bergerak), setinggi bemper: kucing di atap aman.
const RETURN_SPEED: float = 4.5
const RETURN_TELL: float = 0.7
var _returning: bool = false
var _ret_tell: float = -1.0
var _front_hz: Area3D
var _ret_kill: bool = false
## Tidak pernah menunggu lagi (dibiarkan false; dibaca uji lama)
var waiting_for_cat: bool = false
var last_return_tell: float = -1.0


func _ensure_front_hz() -> void:
	if _front_hz != null:
		return
	_front_hz = Area3D.new()
	_front_hz.name = "ReturnHazard"
	_front_hz.monitorable = false
	_front_hz.monitoring = false
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.0, 0.75, 0.45)
	cs.shape = sh
	_front_hz.add_child(cs)
	_front_hz.position = Vector3(0.0, 0.45, -2.08)
	_carrier.add_child(_front_hz)


func get_death_caption() -> String:
	if _ret_kill:
		_ret_kill = false
		return "Kedip dua kali = mobil balik parkir."
	if death_caption == "":
		return "Bip-bip mundur, klik pintu terbanting."
	return super.get_death_caption()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_carry_player()
	if not _returning:
		return
	_ensure_front_hz()
	_respawn_block = maxf(_respawn_block, 0.05)
	if _ret_tell >= 0.0:
		_ret_tell += delta
		_head_mat.emission_energy_multiplier = 4.0 if fmod(_ret_tell, 0.35) < 0.12 else 0.25
		if _ret_tell >= 0.35 and _ret_tell - delta < 0.35:
			AudioManager.play_at(to_global(Vector3(0, 0.6, -2.2)), "remote_chirp", -3.0, 1.0, 18.0)
		if _ret_tell >= RETURN_TELL:
			last_return_tell = _ret_tell
			_ret_tell = -1.0
			_front_hz.monitoring = true
		return
	_head_mat.emission_energy_multiplier = 1.2
	_carrier.position.z = maxf(_carrier.position.z - RETURN_SPEED * delta, 0.0)
	if _front_hz.monitoring:
		for b in _front_hz.get_overlapping_bodies():
			if _is_player(b):
				_ret_kill = true
				kill_player(b, -global_transform.basis.z)
				break
	if _carrier.position.z <= 0.0:
		_park()


## Langsung parkir tanpa hitbox (selesai kembali, respawn, atau beku)
func _park() -> void:
	_ensure_front_hz()
	AudioManager.loop_stop(_carrier, "siren")
	_returning = false
	_ret_tell = -1.0
	_carrier.position = Vector3.ZERO
	_carrier.rotation = Vector3.ZERO
	_front_hz.monitoring = false
	_head_mat.emission_energy_multiplier = 0.25
	_door_pivot.rotation.y = 0.0
	_door_shape.set_deferred("disabled", false)


func _on_player_respawned(p: Node3D) -> void:
	# Mobil selalu langsung ke posisi parkir tanpa hitbox saat kucing respawn (dekat: fase ikut di-reset)
	if phase != Phase.FROZEN and (p.global_position.distance_to(global_position) <= RESPAWN_RESET_RADIUS \
			or phase == Phase.IDLE or phase == Phase.TELL or phase == Phase.COOLDOWN):
		_park()
	super._on_player_respawned(p)


func freeze_trap() -> void:
	super.freeze_trap()
	_park()


func _on_kill_gag() -> void:
	AudioManager.play_at(to_global(Vector3(0, 0.6, 2.2)), "honk", -4.0, 1.0, 18.0)
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for i in 2:
		tw.tween_property(_head_mat, "emission_energy_multiplier", 3.0, 0.06)
		tw.tween_property(_head_mat, "emission_energy_multiplier", 0.25, 0.12)


## Pura-pura tuli (bila lure_mode IGNORE): lampu depan mengedip malas sekali
func _on_ignore_meow() -> void:
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(_head_mat, "emission_energy_multiplier", 1.2, 0.2)
	tw.tween_property(_head_mat, "emission_energy_multiplier", 0.25, 0.4)
