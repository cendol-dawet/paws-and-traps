extends TrapRhythm
## Tong Loncat (Zone 1, Babak 3 "kejar"). Kebohongan: "aku tong biru penampung air, berat, tidak bisa ke mana-mana".
## Tell (0,8 dtk, khas): badan jongkok gepeng + tutup mengintip (dua mata di celah) + "glug-glug" air berguncang.
## Commit: kejar 3 loncatan (total ±4 m, laju rata-rata ±4,2 m/s: di antara jalan 3,8 dan sprint 5,2). Arah dikunci
## tiap jongkok ke perkiraan posisi kucing saat mendarat. Hitbox (≤ badan) hanya saat turun + mendarat.
## Recovery: capek terengah ±1,6 dtk (tutup naik-turun, napas) = jendela lewat. Lalu pulang ke ceruk tanpa hitbox
## dan tanpa collider. Meong: terpancing langsung (loncat ke arah suara, lalu capek).
## Jalur aman: berhenti/mundur saat tell (loncatan habis sebelum sampai), atau sprint menjauh, lalu lewat saat capek.

const HOPS: int = 3
const HOP_LEN: float = 1.35
const CROUCH_T: float = 0.08
const AIR_T: float = 0.24
const HOP_H: float = 0.55
const R: float = 0.38
const H: float = 0.92

@export var start_radius: float = 2.8
@export var tired_time: float = 1.6
@export var home_time: float = 1.3

var _body_root: Node3D
var _squash: Node3D
var _lid: Node3D
var _hz: Area3D
var _col: CollisionShape3D
var _carrier: Node3D
var _hop_i: int = 0
var _hop_t: float = 0.0
var _hop_from: Vector3
var _hop_to: Vector3
var _home_t: float = -1.0
var _home_from: Vector3
## Jumlah loncatan & jarak total siklus terakhir (dibaca uji)
var last_hops: int = 0
var last_travel: float = 0.0


func _build() -> void:
	if punchline == "":
		punchline = "Glug! Kena!"
	if death_caption == "":
		death_caption = "Tong jongkok + glug-glug = mau mengejar 3 loncatan. Jaga jarak, lewat saat ia ngos-ngosan."
	say_height = 1.7
	windup_time = maxf(windup_time, 0.8)
	recovery_time = maxf(tired_time, MIN_RECOVERY)
	cooldown_time = maxf(cooldown_time, home_time + 0.3)
	fake_recovery = false
	pattern_variants = 1
	tell_radius = maxf(tell_radius, 7.0)
	_carrier = Node3D.new()
	_carrier.name = "Carrier"
	add_child(_carrier)
	_squash = Node3D.new()
	_squash.name = "Squash"
	_carrier.add_child(_squash)
	_body_root = _squash
	var blue := TrapMesh.mat("hop_drum", Color(0.16, 0.36, 0.62), 0.48, 0.0, 0.2)
	var blue_dk := TrapMesh.mat("hop_drum_rib", Color(0.11, 0.25, 0.45), 0.55)
	var scuff := TrapMesh.mat("hop_drum_scuff", Color(0.42, 0.5, 0.58), 0.8)
	# Badan drum plastik: sedikit mengecil ke bawah, rusuk melingkar, bibir atas tebal, tepi bawah aus
	TrapMesh.cyl(_body_root, Vector3(0, H * 0.5, 0), R, R * 0.92, H, blue, Vector3.ZERO, 20)
	for ry in [0.2, 0.46, 0.72]:
		TrapMesh.cyl(_body_root, Vector3(0, ry, 0), R + 0.02, R + 0.02, 0.05, blue_dk, Vector3.ZERO, 20)
	TrapMesh.cyl(_body_root, Vector3(0, 0.03, 0), R * 0.93, R * 0.9, 0.06, scuff, Vector3.ZERO, 20)
	TrapMesh.cyl(_body_root, Vector3(0, H - 0.02, 0), R + 0.03, R + 0.03, 0.05, blue_dk, Vector3.ZERO, 20)
	# Tutup bulat (engsel belakang) + gagang; mata kuning di celah = cahaya tell ancaman nyata
	_lid = TrapMesh.pivot(_body_root, Vector3(0, H, R * 0.9), "Lid")
	TrapMesh.cyl(_lid, Vector3(0, 0.035, -R * 0.9), R + 0.04, R + 0.04, 0.07, blue_dk, Vector3.ZERO, 20)
	TrapMesh.box(_lid, Vector3(0, 0.09, -R * 0.9), Vector3(0.22, 0.04, 0.06), scuff)
	TrapMesh.box(_lid, Vector3(0, 0.02, 0.0), Vector3(0.12, 0.05, 0.05), scuff)
	for sx in [-1.0, 1.0]:
		add_tell_glow(_body_root, Vector3(0.1 * sx, H - 0.05, -R + 0.02), 0.035, Color(1.0, 0.86, 0.25))
	# Collider badan (dimatikan saat loncat & pulang)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	_carrier.add_child(body)
	_col = CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = R
	cs.height = H
	_col.shape = cs
	_col.position = Vector3(0, H * 0.5, 0)
	body.add_child(_col)
	# Hitbox ≤ badan
	_hz = make_hazard(Vector3(R * 1.7, H * 0.9, R * 1.7), Vector3(0, H * 0.45, 0), _carrier)


func get_meow_point() -> Vector3:
	return _carrier.global_position


func get_kill_focus() -> Vector3:
	return _carrier.global_position + Vector3(0, 0.6, 0)


func _should_trigger() -> bool:
	var p := get_player()
	if p == null or _home_t >= 0.0:
		return false
	var c := _carrier.global_position
	var now := Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length()
	var q := predict_player_pos(windup_time)
	var soon := Vector2(q.x - c.x, q.z - c.z).length()
	return now < start_radius or (soon < start_radius and now < start_radius + 3.6)


func _on_windup_start() -> void:
	_home_t = -1.0
	_hop_i = 0
	last_hops = 0
	last_travel = 0.0
	if not is_fake_run:
		AudioManager.play_at(_carrier.global_position, "pop", -5.0, 0.55, 16.0)


func _windup_process(_delta: float, progress: float) -> void:
	# Jongkok gepeng + tutup mengintip + glug-glug (dua kali)
	var k := clampf(progress * 2.5, 0.0, 1.0)
	_squash.scale = Vector3(1.0 + 0.14 * k, 1.0 - 0.22 * k, 1.0 + 0.14 * k)
	_lid.rotation.x = deg_to_rad(16.0) * k + sin(phase_time * 30.0) * 0.04
	_squash.rotation.z = sin(phase_time * 26.0) * 0.03
	if phase_time >= windup_time * 0.5 and phase_time - get_physics_process_delta_time() < windup_time * 0.5:
		AudioManager.play_at(_carrier.global_position, "pop", -5.0, 0.48, 16.0)


func _on_commit_start() -> void:
	_col.set_deferred("disabled", true)
	_lid.rotation.x = deg_to_rad(10.0)
	_squash.rotation.z = 0.0
	_begin_hop()


## Jongkok: kunci arah ke perkiraan posisi kucing saat mendarat
func _begin_hop() -> void:
	_hop_t = 0.0
	_hop_from = _carrier.global_position
	var p := get_player()
	var tgt := lure_pos if (lured and p == null) else (predict_player_pos(CROUCH_T + AIR_T) if p != null else _hop_from)
	var d := tgt - _hop_from
	d.y = 0.0
	var L := minf(d.length(), HOP_LEN)
	_hop_to = _hop_from + (d.normalized() * L if L > 0.05 else Vector3.ZERO)
	AudioManager.play_at(_hop_from, "pop", -9.0, 0.7 + 0.08 * float(_hop_i), 14.0)


func _commit_process(delta: float, _t: float) -> bool:
	_hop_t += delta
	if _hop_t < CROUCH_T:
		var c := _hop_t / CROUCH_T
		_squash.scale = Vector3(1.12, 0.8 + 0.05 * c, 1.12)
		set_hazard(_hz, false)
		return false
	var a := clampf((_hop_t - CROUCH_T) / AIR_T, 0.0, 1.0)
	var pos := _hop_from.lerp(_hop_to, a)
	pos.y = _hop_from.y + 4.0 * HOP_H * a * (1.0 - a)
	_carrier.global_position = pos
	_squash.scale = Vector3(0.94, 1.1, 0.94) if a < 0.5 else Vector3.ONE
	# Hitbox hanya saat turun & mendarat
	var on := a >= 0.5
	if _hz.monitoring != on:
		set_hazard(_hz, on)
	if a >= 1.0:
		last_travel += _hop_from.distance_to(_hop_to)
		_hop_i += 1
		last_hops = _hop_i
		AudioManager.play_at(pos, "clang", -12.0, 0.55, 14.0)
		_squash.scale = Vector3(1.15, 0.82, 1.15)
		if _hop_i >= HOPS:
			return true
		_check_hazards()
		_begin_hop()
	return false


## Capek: terengah, tutup naik-turun, badan kembang-kempis (jendela lewat). Collider aktif lagi (badan diam).
func _on_recovery_start() -> void:
	set_hazard(_hz, false)
	_col.set_deferred("disabled", false)
	AudioManager.play_at(_carrier.global_position, "fake", -10.0, 0.7, 14.0)


func _recovery_process(_delta: float, t: float) -> void:
	var b := absf(sin(t * 7.0))
	_squash.scale = Vector3(1.0 + 0.05 * b, 1.0 - 0.07 * b, 1.0 + 0.05 * b)
	_lid.rotation.x = deg_to_rad(6.0 + 14.0 * b)


## Pulang ke ceruk: tanpa hitbox, tanpa collider
func _on_reset() -> void:
	set_hazard(_hz, false)
	_squash.scale = Vector3.ONE
	_lid.rotation.x = 0.0
	if not is_inside_tree():
		return
	_home_from = _carrier.position
	if _home_from.length() > 0.05:
		_home_t = 0.0
		_col.set_deferred("disabled", true)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _home_t < 0.0:
		return
	_respawn_block = maxf(_respawn_block, 0.05)
	_home_t += delta
	var k := clampf(_home_t / home_time, 0.0, 1.0)
	var pos := _home_from.lerp(Vector3.ZERO, k * k * (3.0 - 2.0 * k))
	pos.y = absf(sin(k * PI * 4.0)) * 0.12 * (1.0 - k)
	_carrier.position = pos
	if k >= 1.0:
		_snap_home()


func _snap_home() -> void:
	_home_t = -1.0
	_carrier.position = Vector3.ZERO
	_squash.scale = Vector3.ONE
	_squash.rotation = Vector3.ZERO
	_lid.rotation.x = 0.0
	_col.set_deferred("disabled", false)


func _on_player_respawned(p: Node3D) -> void:
	var near := phase != Phase.FROZEN and p.global_position.distance_to(global_position) <= RESPAWN_RESET_RADIUS
	super._on_player_respawned(p)
	if near:
		_snap_home()


func freeze_trap() -> void:
	super.freeze_trap()
	_snap_home()


func _on_kill_gag() -> void:
	AudioManager.play_at(_carrier.global_position, "pop", -4.0, 0.5, 14.0)


func _on_ignore_meow() -> void:
	_lid.rotation.x = 0.2
	create_tween().tween_property(_lid, "rotation:x", 0.0, 0.3)
