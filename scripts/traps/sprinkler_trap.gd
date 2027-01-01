extends TrapRhythm
## Sprinkler Pendorong (Zone 2, Babak 3 & 4). Kebohongan: "cuma penyiram taman santai."
## Tell (0,72 dtk, khas): tutup kuningan bergetar + bunyi desis katup (`fizzle`).
## Commit: menyemprotkan air bertekanan mendorong kucing ke arah kolam/danau (air = mati!).
## Sebab-Akibat 2: ditabrak Topiari Anjing -> `jam_upward(3.0)` mengarahkan semprotan ke atas
## menjadi air mancur mini selama 3 detik (jalan kering dan aman!).

@export var push_strength: float = 5.2
@export var spray_time: float = 2.6
@export var push_dir_override: Vector3 = Vector3.ZERO
@export var spin_speed: float = 1.6

var _spinner: Node3D
var _jets: Node3D
var _spray_area_pos: Area3D
var _spray_area_neg: Area3D
var _particles: CPUParticles3D
var _jam_timer: float = 0.0
var _fizzled: bool = false


func _build() -> void:
	for c in get_children():
		c.queue_free()
	windup_time = maxf(windup_time, 0.72)
	recovery_time = 1.45
	cooldown_time = 0.55
	lure_mode = Lure.IGNORE
	ignore_text = "*desis* ...cuek."
	if punchline == "":
		punchline = "WUSSSH!"
	if death_caption == "":
		death_caption = "Kena semprot, nyemplung kolam."
	say_height = 1.9

	var brass := TrapMesh.mat("sprink_brass", Color(0.95, 0.76, 0.22), 0.22, 0.82)
	var pipe := TrapMesh.mat("sprink_pipe", Color(0.76, 0.24, 0.18), 0.38, 0.55)
	var hose_mat := TrapMesh.mat("sprink_hose", Color(0.18, 0.62, 0.28), 0.55, 0.05)
	var water_mat := StandardMaterial3D.new()
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.albedo_color = Color(0.45, 0.85, 1.0, 0.68)
	water_mat.roughness = 0.12
	water_mat.emission_enabled = true
	water_mat.emission = Color(0.35, 0.78, 1.0)
	water_mat.emission_energy_multiplier = 0.25

	# Dudukan penyiram air mencolok (merah-kuningan) + selang hijau taman yang langsung dikenali!
	TrapMesh.static_box(self, Vector3(0, 0.34, 0), Vector3(0.48, 0.68, 0.48))
	TrapMesh.cyl(self, Vector3(0, 0.07, 0), 0.38, 0.44, 0.14, pipe, Vector3.ZERO, 14)
	TrapMesh.cyl(self, Vector3(0, 0.36, 0), 0.11, 0.14, 0.56, pipe, Vector3.ZERO, 12)
	TrapMesh.cyl(self, Vector3(0, 0.62, 0), 0.16, 0.16, 0.06, brass, Vector3.ZERO, 12)
	# Selang air hijau terhubung dari pangkal penyiram menuju pinggir kolam (+X)
	TrapMesh.cyl(self, Vector3(0.85, 0.05, 0.05), 0.045, 0.045, 1.5, hose_mat, Vector3(0.0, 0.12, PI * 0.5), 8)
	TrapMesh.cyl(self, Vector3(1.55, 0.05, 0.28), 0.045, 0.045, 0.6, hose_mat, Vector3(0.0, -0.45, PI * 0.5), 8)
	add_tell_glow(self, Vector3(0.0, 0.76, 0.0), 0.095, Color(0.45, 0.92, 1.0))

	_spinner = TrapMesh.pivot(self, Vector3(0.0, 0.68, 0.0), "SpinnerPivot")
	TrapMesh.cyl(_spinner, Vector3(0, 0, 0), 0.14, 0.14, 0.16, brass, Vector3.ZERO, 12)
	TrapMesh.cyl(_spinner, Vector3(0.28, 0.03, 0), 0.05, 0.065, 0.48, brass, Vector3(0, 0, PI * 0.5), 8)
	TrapMesh.cyl(_spinner, Vector3(-0.28, 0.03, 0), 0.05, 0.065, 0.48, brass, Vector3(0, 0, PI * 0.5), 8)

	# Pancaran air kiri-kanan
	_jets = TrapMesh.pivot(_spinner, Vector3.ZERO, "Jets")
	_jets.visible = false
	TrapMesh.cyl(_jets, Vector3(2.15, 0.02, 0), 0.28, 0.06, 3.8, water_mat, Vector3(0, 0, PI * 0.5), 10)
	TrapMesh.cyl(_jets, Vector3(-2.15, 0.02, 0), 0.28, 0.06, 3.8, water_mat, Vector3(0, 0, -PI * 0.5), 10)

	# Area pendorong (NON-FATAL: mendorong ke air!)
	_spray_area_pos = _make_box_area(Vector3(3.8, 1.15, 0.9), Vector3(2.1, 0.02, 0.0), _spinner)
	_spray_area_pos.monitoring = false
	_spray_area_neg = _make_box_area(Vector3(3.8, 1.15, 0.9), Vector3(-2.1, 0.02, 0.0), _spinner)
	_spray_area_neg.monitoring = false

	# Partikel percikan air
	_particles = CPUParticles3D.new()
	_particles.position = Vector3(0.0, 0.52, 0.0)
	_particles.emitting = false
	_particles.amount = 28
	_particles.lifetime = 0.55
	var pm := SphereMesh.new()
	pm.radius = 0.06
	pm.height = 0.12
	pm.material = water_mat
	_particles.mesh = pm
	_particles.direction = Vector3(0, 1, 0)
	_particles.spread = 80.0
	_particles.initial_velocity_min = 2.6
	_particles.initial_velocity_max = 4.6
	_particles.gravity = Vector3(0, -8.5, 0)
	add_child(_particles)

	make_trigger(Vector3(8.0, 2.0, 8.0), Vector3(0.0, 0.9, 0.0))


func _physics_process(delta: float) -> void:
	if _jam_timer > 0.0:
		_jam_timer = maxf(0.0, _jam_timer - delta)
		_jets.visible = true
		_jets.rotation.z = PI * 0.5
		_spray_area_pos.monitoring = false
		_spray_area_neg.monitoring = false
		_particles.emitting = true
		_particles.spread = 16.0
		_particles.initial_velocity_min = 4.2
		_particles.initial_velocity_max = 5.6
		if _jam_timer <= 0.0:
			_jets.rotation.z = 0.0
			_jets.visible = false
			_particles.emitting = false
			_particles.spread = 80.0
			_enter(Phase.IDLE)
		return
	super._physics_process(delta)


## Sebab-Akibat 2: ditabrak Topiari Anjing -> semprotan berbalik ke atas jadi air mancur mini aman!
func jam_upward(duration: float = 3.0) -> void:
	_jam_timer = duration
	_spray_area_pos.monitoring = false
	_spray_area_neg.monitoring = false
	_jets.visible = true
	_jets.rotation.z = PI * 0.5
	_particles.emitting = true
	AudioManager.play_at(global_position + Vector3(0, 0.6, 0), "clang", -2.0, 1.15)
	AudioManager.play_at(global_position + Vector3(0, 0.6, 0), "gush", -4.0, 1.25)
	say("Psssh! Bocor ke atas!", Color(0.65, 0.95, 1.0), 2.1)


func _on_windup_start() -> void:
	_fizzled = false


func _windup_process(_delta: float, progress: float) -> void:
	if not _fizzled:
		_fizzled = true
		AudioManager.play_at(global_position + Vector3(0, 0.6, 0), "fizzle", -3.0, 1.0)
	_spinner.position.x = sin(progress * 65.0) * 0.04
	_spinner.position.z = cos(progress * 58.0) * 0.04


func _on_commit_start() -> void:
	_spinner.position = Vector3.ZERO
	_jets.rotation.z = 0.0
	_jets.visible = true
	_spray_area_pos.monitoring = true
	_spray_area_neg.monitoring = true
	_particles.emitting = true
	AudioManager.play_at(global_position + Vector3(0, 0.5, 0), "gush", -4.5, 1.05)


func _commit_process(delta: float, t: float) -> bool:
	if push_dir_override.length_squared() < 0.01:
		_spinner.rotation.y += spin_speed * delta
	else:
		# Arahkan pancaran langsung mendorong menuju tepi kolam air dengan goyang sempit
		var target_yaw := atan2(-push_dir_override.z, push_dir_override.x)
		_spinner.rotation.y = target_yaw + sin(t * 2.8) * 0.35

	var dir_pos := _spinner.global_transform.basis.x.normalized()
	_push_area(_spray_area_pos, dir_pos)
	_push_area(_spray_area_neg, -dir_pos)
	return t >= spray_time


func _push_area(area: Area3D, jet_dir: Vector3) -> void:
	for b in area.get_overlapping_bodies():
		if _is_player(b) and b.get("is_dead") != true and b.has_method("apply_push"):
			var d := push_dir_override.normalized() if push_dir_override.length_squared() > 0.01 else jet_dir
			b.call("apply_push", d * push_strength)


func _on_recovery_start() -> void:
	_jets.visible = false
	_spray_area_pos.monitoring = false
	_spray_area_neg.monitoring = false
	_particles.emitting = false


func _on_reset() -> void:
	_jam_timer = 0.0
	_spinner.position = Vector3.ZERO
	_jets.rotation.z = 0.0
	_jets.visible = false
	_spray_area_pos.monitoring = false
	_spray_area_neg.monitoring = false
	_particles.emitting = false


func _on_ignore_meow() -> void:
	AudioManager.play_at(global_position + Vector3(0, 0.5, 0), "fizzle", -8.0, 1.4)


func get_kill_focus() -> Vector3:
	return global_position + Vector3(0.0, 0.65, 0.0)
