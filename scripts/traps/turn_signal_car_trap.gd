extends TrapRhythm
## Mobil Sein (Zone 1, Babak 1). Kebohongan: "aku cuma parkir".
## Umpan: mobil parkir rapi menempel tembok kanan, lajur di sampingnya tampak lapang.
## Tell (≥ 0,7 dtk, selalu jujur): lampu sein KIRI berkedip oranye + bunyi tik-tok relay + roda depan membelok ke kiri.
## Commit: hidung mobil menyapu ke kiri (−X), berporos di roda belakang kiri; hitbox hanya sisi kiri moncong
## (bagian yang menghantam), ≤ visual. Tahan sebentar, lalu kembali parkir tanpa hitbox, berhenti bila kucing
## di jalur baliknya (tidak menjepit ke tembok/mobil tutorial). Jeda aman sesudahnya = cooldown_time (1,8 dtk).
## Jalur aman: celah ±1 m di kaki pagar halaman saku (moncong berhenti sebelum pagar) atau masuk halaman saku.
## Variasi hanya waktu (wind-up & tahan), sein selalu sisi yang sama dengan arah sapuan.
## Meong: terpancing langsung (kaget, menyein lalu menyapu) → lewat saat jeda aman.
## Lokal: depan mobil = −Z, sisi kiri = −X. Origin = tengah mobil di tanah.

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")

@export var body_color: Color = Color(0.93, 0.62, 0.16)
@export var sweep_deg: float = 38.0
@export var sweep_time: float = 0.34
@export var hold_time: float = 0.5
@export var return_time: float = 0.55
## Lajur di samping mobil: dari samping mobil tutorial (≈ 1 m sebelum bemper belakang) sampai 0,5 m lewat moncong
@export var trigger_size: Vector3 = Vector3(3.2, 2.0, 5.9)
@export var trigger_center: Vector3 = Vector3(-2.7, 1.0, 0.3)

## Poros = roda belakang kiri
const PIVOT := Vector3(-1.02, 0.0, 1.32)
const BLINK: float = 0.25

var _yaw: Node3D
var _steer: Array[Node3D] = []
var _sein_mat: StandardMaterial3D
var _brake_mat: StandardMaterial3D
var _hz: Area3D
var _blink_t: float = 0.0
var _blink_on: bool = false
var _ret_t: float = -1.0
var _ret_from: float = 0.0
var _returns: int = 0
## true bila sedang kembali parkir (dibaca uji & trap tetangga)
var returning: bool = false
var waiting_for_cat: bool = false
signal parked_again(count: int)


func _build() -> void:
	if punchline == "":
		punchline = "Lho, aku kan sudah nyalain sein."
	if death_caption == "":
		death_caption = "Sein kiri = belok kiri. Mobil ini jujur, kamu yang buru-buru."
	ignore_text = "(cuma parkir kok)"
	say_height = 2.4
	windup_time = maxf(windup_time, 0.8)
	recovery_time = maxf(recovery_time, hold_time)
	cooldown_time = maxf(cooldown_time, 1.8)
	pattern_variants = 3
	var pivot_root := Node3D.new()
	pivot_root.name = "RearWheelPivot"
	pivot_root.position = PIVOT
	add_child(pivot_root)
	_yaw = pivot_root
	var car := Node3D.new()
	car.name = "Car"
	car.position = -PIVOT
	_yaw.add_child(car)
	var body := AnimatableBody3D.new()
	body.name = "CarBody"
	# Digerakkan node induk (poros): sync_to_physics mati agar collider menempel visual
	body.sync_to_physics = false
	car.add_child(body)
	LevelPropKit.add_car_colliders(body)
	LevelPropKit.add_car_visual(car, body_color)
	# Roda depan dipindah ke pivot kemudi agar bisa membelok (tell)
	for side in [-1.0, 1.0]:
		var sp := Node3D.new()
		sp.position = Vector3(1.02 * side, 0.33, -1.28)
		car.add_child(sp)
		_steer.append(sp)
	for c in car.get_children():
		var n := c as Node3D
		if n == null or n is PhysicsBody3D or _steer.has(n):
			continue
		if absf(n.position.z + 1.28) < 0.01 and absf(n.position.y - 0.33) < 0.01:
			var sp: Node3D = _steer[0] if n.position.x < 0.0 else _steer[1]
			var gp := n.position
			car.remove_child(n)
			sp.add_child(n)
			n.position = gp - sp.position
	# Lampu sein kiri: depan, belakang, spion (oranye) + lampu rem
	_sein_mat = TrapMesh.emissive(Color(1.0, 0.55, 0.08), 0.0)
	_sein_mat.albedo_color = Color(0.55, 0.32, 0.1)
	_brake_mat = TrapMesh.emissive(Color(1.0, 0.15, 0.1), 0.0)
	_brake_mat.albedo_color = Color(0.5, 0.08, 0.06)
	TrapMesh.box(car, Vector3(-0.98, 0.62, -2.1), Vector3(0.14, 0.14, 0.06), _sein_mat)
	TrapMesh.box(car, Vector3(-1.06, 0.66, -1.6), Vector3(0.04, 0.08, 0.2), _sein_mat)
	# sein belakang kiri besar + lampu samping belakang: terbaca dari POV kucing yang datang dari belakang mobil
	TrapMesh.box(car, Vector3(-0.86, 0.66, 2.16), Vector3(0.3, 0.18, 0.05), _sein_mat)
	TrapMesh.box(car, Vector3(-1.06, 0.66, 1.75), Vector3(0.04, 0.12, 0.3), _sein_mat)
	TrapMesh.box(car, Vector3(-1.17, 0.98, -0.78), Vector3(0.05, 0.06, 0.12), _sein_mat)
	for lx in [-0.5, 0.5]:
		TrapMesh.box(car, Vector3(lx, 0.62, 2.155), Vector3(0.22, 0.12, 0.04), _brake_mat)
	# Hitbox ≤ visual: sisi kiri moncong (yang menghantam saat menyapu) + sudut bemper depan kiri
	# (sedikit di luar collider bodi agar tersentuh sebelum dorongan fisika; tetap di dalam visual spion/roda/bemper)
	_hz = make_hazard(Vector3(0.46, 0.8, 2.0), Vector3(-0.93, 0.5, -1.15), car)
	make_hazard(Vector3(1.0, 0.5, 0.26), Vector3(-0.55, 0.36, -2.06), car)
	# Bekas ban melengkung di aspal = jejak sapuan sebelumnya (petunjuk diegetik arah serangan)
	var skid := LevelPropKit.get_mat(Color(0.05, 0.05, 0.05), 0.9)
	for i in 7:
		var a := deg_to_rad(sweep_deg) * float(i) / 6.0
		var off := Vector3(0.0, 0.0, -1.28 - PIVOT.z).rotated(Vector3.UP, a)
		var m := TrapMesh.box(self, PIVOT + off + Vector3(-0.04, 0.011, 0), Vector3(0.2, 0.004, 0.42), skid)
		m.rotation.y = a
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.transparency = 0.55
	make_trigger(trigger_size, trigger_center)


func get_meow_point() -> Vector3:
	return to_global(Vector3(-1.1, 0.0, -1.6))


func get_kill_focus() -> Vector3:
	return to_global(Vector3(-1.6, 0.8, -2.2))


func _knock_dir(_p: Node3D) -> Vector3:
	return -global_transform.basis.x


## Variasi hanya waktu: 0 = 0,8/0,5; 1 = wind-up lebih panjang 1,1/0,35; 2 = 0,8 tahan lebih lama 0,9
func _variant_setup(v: int) -> void:
	super._variant_setup(v)
	fake_recovery = false
	_cycle_fake = false
	match v:
		1:
			windup_time = 1.1
			recovery_time = maxf(0.35, MIN_RECOVERY)
		2:
			windup_time = _base_windup
			recovery_time = 0.9
		_:
			windup_time = _base_windup
			recovery_time = maxf(hold_time, MIN_RECOVERY)


func _sein(delta: float) -> void:
	_blink_t += delta
	var on := fmod(_blink_t, BLINK * 2.0) < BLINK
	if on != _blink_on:
		_blink_on = on
		AudioManager.play_at(global_position, "tick", -6.0, 1.0 if on else 0.78, 18.0)
	_sein_mat.emission_energy_multiplier = 7.0 if on else 0.0


func _on_windup_start() -> void:
	_blink_t = 0.0
	_blink_on = false
	_brake_mat.emission_energy_multiplier = 2.5


func _windup_process(delta: float, progress: float) -> void:
	_sein(delta)
	var steer := deg_to_rad(28.0) * clampf(progress * 1.6, 0.0, 1.0)
	for sp in _steer:
		sp.rotation.y = steer
	# mesin "gas" kecil: bodi bergetar
	_yaw.position.y = sin(phase_time * 55.0) * 0.018
	# moncong "ngintip" 2° ke kiri dulu: gerak awal searah sapuan, terlihat dari belakang
	_yaw.rotation.y = deg_to_rad(2.5) * clampf(progress * 2.0, 0.0, 1.0)


func _on_commit_start() -> void:
	_yaw.position.y = 0.0
	# Hitbox hanya selama sapuan (bagian yang menghantam), mati saat tahan & kembali
	for a in _hazards:
		set_hazard(a, true)
	AudioManager.play_at(global_position, "pounce", -4.0, 0.6, 18.0)


func _commit_process(delta: float, t: float) -> bool:
	_sein(delta)
	var k := clampf(t / sweep_time, 0.0, 1.0)
	_yaw.rotation.y = lerpf(deg_to_rad(2.5), deg_to_rad(sweep_deg), 1.0 - pow(1.0 - k, 2.0))
	if k >= 1.0:
		for a in _hazards:
			set_hazard(a, false)
		AudioManager.play_at(get_kill_focus(), "slam", -8.0, 1.3, 18.0)
		return true
	return false


func _recovery_process(delta: float, _t: float) -> void:
	_sein(delta)


func _on_reset() -> void:
	_sein_mat.emission_energy_multiplier = 0.0
	_brake_mat.emission_energy_multiplier = 0.0
	for sp in _steer:
		create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(sp, "rotation:y", 0.0, 0.3)
	if _yaw.rotation.y > 0.001:
		returning = true
		_ret_from = _yaw.rotation.y
		_ret_t = 0.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not returning:
		waiting_for_cat = false
		return
	_respawn_block = maxf(_respawn_block, 0.05)
	waiting_for_cat = _cat_in_return_path()
	if waiting_for_cat:
		_brake_mat.emission_energy_multiplier = 2.5 if fmod(phase_time, 0.4) < 0.2 else 0.0
		return
	_ret_t += delta
	var k := clampf(_ret_t / return_time, 0.0, 1.0)
	_yaw.rotation.y = lerpf(_ret_from, 0.0, k * k * (3.0 - 2.0 * k))
	if k >= 1.0:
		returning = false
		_brake_mat.emission_energy_multiplier = 0.0
		_returns += 1
		parked_again.emit(_returns)
		# jeda aman dihitung dari mobil benar-benar parkir
		_respawn_block = maxf(_respawn_block, cooldown_time)


## Kucing di sisi kanan moncong (jalur balik ke tembok) → mobil menunggu
func _cat_in_return_path() -> bool:
	var p := get_player()
	if p == null or p.get("is_dead") == true:
		return false
	var car := _yaw.get_node("Car") as Node3D
	var lp := car.to_local(p.global_position)
	return lp.x > 0.9 and lp.x < 1.06 + 1.2 and lp.z < -0.2 and lp.z > -2.5 and lp.y < 1.6


func _on_kill_gag() -> void:
	AudioManager.play_at(global_position, "honk", -6.0, 1.15, 18.0)


func _on_ignore_meow() -> void:
	_sein_mat.emission_energy_multiplier = 2.0
	create_tween().tween_property(_sein_mat, "emission_energy_multiplier", 0.0, 0.3)
