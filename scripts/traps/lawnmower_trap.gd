extends TrapRhythm
## Mesin Pemotong Rumput Liar (Zone 2, Babak 3 — tanpa mundur ajaib!).
## Kebohongan: "mesin potong rumput tukang kebun yang lagi parkir."
## Tell (0,8 dtk, khas): mesin batuk-batuk bergetar keras, asap knalpot mengepul, lampu mesin menyala.
## Commit: meluncur lurus sepanjang lokal -Z sejauh `charge_distance` (hitbox <= bodi mesin).
## Recovery & Return: berhenti sambil berasap, lalu BERPUTAR BALIK 180° secara fisik dengan roda berputar
## dan melaju pelan kembali ke posisi parkir, lalu berputar menghadap depan lagi!

@export var charge_speed: float = 9.0
@export var return_speed: float = 4.4
@export var charge_distance: float = 8.2

var _carrier: Node3D
var _vis: Node3D
var _wheels: Array[MeshInstance3D] = []
var _hazard: Area3D
var _smoke: CPUParticles3D
var _grass_spray: CPUParticles3D
var _traveled: float = 0.0
var _revved: bool = false
var _returning: bool = false
var _ret_stage: int = 0   # 0 = U-turn 180°, 1 = jalan pelan pulang, 2 = putar balik siap lagi
var _ret_t: float = 0.0


func _build() -> void:
	for c in get_children():
		c.queue_free()
	windup_time = maxf(windup_time, 0.8)
	recovery_time = 1.05
	cooldown_time = 0.45
	lure_mode = Lure.ATTACK
	if punchline == "":
		punchline = "BRRRMMM! Minggir!"
	if death_caption == "":
		death_caption = "Kena potong rumput, bulu ikutan rapi."
	say_height = 1.55

	var red_body := TrapMesh.mat("mower_red", Color(0.76, 0.16, 0.14), 0.34, 0.25)
	var steel := TrapMesh.mat("mower_steel", Color(0.68, 0.72, 0.76), 0.3, 0.8)
	var dark := TrapMesh.mat("mower_dark", Color(0.14, 0.15, 0.17), 0.82)
	var rubber := TrapMesh.mat("mower_rubber", Color(0.1, 0.1, 0.11), 0.9)
	var grass_c := TrapMesh.mat("mower_grass", Color(0.26, 0.56, 0.18), 0.85)
	var smoke_m := StandardMaterial3D.new()
	smoke_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_m.albedo_color = Color(0.86, 0.86, 0.84, 0.65)
	smoke_m.roughness = 0.95

	_carrier = TrapMesh.pivot(self, Vector3.ZERO, "MowerCarrier")
	_vis = TrapMesh.pivot(_carrier, Vector3.ZERO, "MowerVisual")

	TrapMesh.box(_vis, Vector3(0.0, 0.22, 0.0), Vector3(0.76, 0.18, 0.96), red_body)
	TrapMesh.box(_vis, Vector3(0.0, 0.38, -0.05), Vector3(0.46, 0.2, 0.52), dark)
	TrapMesh.cyl(_vis, Vector3(0.0, 0.51, -0.08), 0.18, 0.2, 0.12, steel, Vector3.ZERO, 12)
	TrapMesh.cyl(_vis, Vector3(0.26, 0.44, -0.18), 0.04, 0.04, 0.22, steel, Vector3(0.0, 0.0, -0.8), 8)
	TrapMesh.cyl(_vis, Vector3(-0.16, 0.5, 0.1), 0.05, 0.05, 0.06, red_body, Vector3.ZERO, 8)
	TrapMesh.box(_vis, Vector3(0.0, 0.42, 0.56), Vector3(0.56, 0.34, 0.44), dark)
	for sx in [-0.32, 0.32]:
		TrapMesh.cyl(_vis, Vector3(float(sx), 0.72, 0.68), 0.024, 0.024, 0.96, steel, Vector3(-0.68, 0.0, 0.0), 8)
	TrapMesh.cyl(_vis, Vector3(0.0, 1.08, 0.98), 0.032, 0.032, 0.7, dark, Vector3(0.0, 0.0, PI * 0.5), 8)

	_wheels.clear()
	for rx in [-0.41, 0.41]:
		for rz in [-0.34, 0.34]:
			var w := TrapMesh.cyl(_vis, Vector3(float(rx), 0.16, float(rz)), 0.16, 0.16, 0.09, rubber, Vector3(0.0, 0.0, PI * 0.5), 12)
			TrapMesh.cyl(_vis, Vector3(float(rx) * 1.04, 0.16, float(rz)), 0.075, 0.075, 0.095, steel, Vector3(0.0, 0.0, PI * 0.5), 10)
			_wheels.append(w)

	add_tell_glow(_vis, Vector3(0.0, 0.46, -0.34), 0.075, Color(1.0, 0.62, 0.18))

	_smoke = CPUParticles3D.new()
	_smoke.position = Vector3(0.34, 0.52, -0.18)
	_smoke.emitting = false
	_smoke.amount = 16
	_smoke.lifetime = 0.6
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	sm.material = smoke_m
	_smoke.mesh = sm
	_smoke.direction = Vector3(0.4, 1.0, 0.1)
	_smoke.spread = 28.0
	_smoke.initial_velocity_min = 1.2
	_smoke.initial_velocity_max = 2.4
	_smoke.gravity = Vector3(0, 0.8, 0)
	_vis.add_child(_smoke)

	_grass_spray = CPUParticles3D.new()
	_grass_spray.position = Vector3(0.0, 0.16, 0.35)
	_grass_spray.emitting = false
	_grass_spray.amount = 20
	_grass_spray.lifetime = 0.45
	var gm := BoxMesh.new()
	gm.size = Vector3(0.08, 0.025, 0.05)
	gm.material = grass_c
	_grass_spray.mesh = gm
	_grass_spray.direction = Vector3(0, 0.7, 1.0)
	_grass_spray.spread = 45.0
	_grass_spray.initial_velocity_min = 1.8
	_grass_spray.initial_velocity_max = 3.6
	_grass_spray.gravity = Vector3(0, -8.5, 0)
	_vis.add_child(_grass_spray)

	_hazard = make_hazard(Vector3(0.74, 0.55, 0.94), Vector3(0.0, 0.3, -0.02), _carrier)
	make_trigger(Vector3(3.6, 2.0, charge_distance + 1.5), Vector3(0.0, 0.9, -charge_distance * 0.45))


func _physics_process(delta: float) -> void:
	if _returning and phase != Phase.FROZEN:
		_process_physical_return(delta)
		return
	super._physics_process(delta)


func _process_physical_return(delta: float) -> void:
	_ret_t += delta
	match _ret_stage:
		0:
			# Tahap 0: putar balik 180° di tempat secara fisik
			var k: float = clampf(_ret_t / 0.46, 0.0, 1.0)
			_carrier.rotation.y = lerpf(0.0, PI, k)
			_spin_wheels(delta * 5.0)
			if k >= 1.0:
				_ret_stage = 1
				_ret_t = 0.0
		1:
			# Tahap 1: berjalan maju pelan pulang ke posisi parkir awal (non-fatal)
			var step: float = return_speed * delta
			_carrier.position.z = minf(0.0, _carrier.position.z + step)
			_vis.position.y = absf(sin(_ret_t * 14.0)) * 0.025
			_spin_wheels(delta * 12.0)
			if _carrier.position.z >= -0.02:
				_carrier.position.z = 0.0
				_vis.position.y = 0.0
				_ret_stage = 2
				_ret_t = 0.0
		2:
			# Tahap 2: putar balik menghadap depan (0°) siap patroli lagi
			var k2: float = clampf(_ret_t / 0.46, 0.0, 1.0)
			_carrier.rotation.y = lerpf(PI, TAU, k2)
			_spin_wheels(delta * 5.0)
			if k2 >= 1.0:
				_carrier.rotation.y = 0.0
				_returning = false
				_enter(Phase.IDLE)


func _spin_wheels(amount: float) -> void:
	for w in _wheels:
		if is_instance_valid(w):
			w.rotation.x -= amount


func _should_trigger() -> bool:
	if _returning:
		return false
	return predicted_in_box(windup_time, Vector3(0.0, 0.4, -charge_distance * 0.42), Vector3(1.8, 1.2, charge_distance * 0.48), 9.5)


func _on_windup_start() -> void:
	_revved = false
	_smoke.emitting = true


func _windup_process(_delta: float, progress: float) -> void:
	if not _revved:
		_revved = true
		AudioManager.play_at(global_position + Vector3(0, 0.4, 0), "growl", -3.5, 1.35)
	_vis.position.x = sin(progress * 66.0) * 0.055
	_vis.position.y = absf(sin(progress * 42.0)) * 0.045
	_vis.rotation.z = sin(progress * 54.0) * 0.05


func _on_fake() -> void:
	_vis.position = Vector3.ZERO
	_vis.rotation = Vector3.ZERO
	_smoke.emitting = false


func _on_commit_start() -> void:
	_vis.position = Vector3.ZERO
	_vis.rotation = Vector3.ZERO
	_traveled = 0.0
	_smoke.emitting = true
	_grass_spray.emitting = true
	set_hazard(_hazard, true)
	AudioManager.play_at(global_position + Vector3(0, 0.4, 0), "whoosh", -2.5, 0.85)


func _commit_process(delta: float, _t: float) -> bool:
	var step: float = charge_speed * delta
	_carrier.position.z -= step
	_traveled += step
	_vis.position.y = absf(sin(_traveled * 8.0)) * 0.03
	_spin_wheels(delta * 24.0)
	return _traveled >= charge_distance


func _on_recovery_start() -> void:
	set_hazard(_hazard, false)
	_smoke.emitting = false
	_grass_spray.emitting = false
	_vis.position = Vector3.ZERO
	AudioManager.play_at(_carrier.global_position, "pop", -5.0, 0.7)


func _on_reset() -> void:
	_smoke.emitting = false
	_grass_spray.emitting = false
	_vis.position = Vector3.ZERO
	_vis.rotation = Vector3.ZERO
	# Jika baru selesai melaju (bukan respawn jauh), putar balik & jalan pulang secara fisik!
	if _carrier.position.length() > 0.25 and _respawn_block <= 0.0:
		_returning = true
		_ret_stage = 0
		_ret_t = 0.0
	else:
		_returning = false
		_carrier.position = Vector3.ZERO
		_carrier.rotation = Vector3.ZERO


func get_kill_focus() -> Vector3:
	return _carrier.global_position + Vector3(0.0, 0.45, 0.0)
