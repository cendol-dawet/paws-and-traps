extends TrapRhythm
## Pot Gantung Ayun (Zone 2, Babak 3 — Rumah Kaca).
## Kebohongan: "pot tanaman gantung cantik di pergola rumah kaca."
## Tell (0,75 dtk, khas): tali gantung bergetar keras, serbuk tanah rontok, pot bergoyang kencang, bunyi krek tali.
## Commit: tali putus, pot jatuh lurus menghantam lantai lalu pecah (hitbox <= pot r 0,34).
## Recovery: pecahan tanah hilang lalu pot baru digantung kembali dengan rapi.

const DecorTree := preload("res://scripts/visual/decor_tree.gd")
const SandalRain := preload("res://scripts/traps/sandal_rain_trap.gd")

@export var hang_height: float = 3.25
@export var beam_span: float = 5.2

var _swing_pivot: Node3D
var _rope: MeshInstance3D
var _pot: Node3D
var _shadow_ring: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _hazard: Area3D
var _dust_particles: CPUParticles3D
var _drop_t: float = 0.0
var _sway_t: float = 0.0
var _creaked: bool = false


func _build() -> void:
	windup_time = maxf(windup_time, 0.75)
	recovery_time = 1.55
	cooldown_time = 0.75
	lure_mode = Lure.ATTACK
	if punchline == "":
		punchline = "PRANG! Potnya licin!"
	if death_caption == "":
		death_caption = "Pot gantung jatuh pas di kepala."
	say_height = 2.4

	var wood := TrapMesh.noise_mat("hpot_wood", Color(0.32, 0.2, 0.12), Color(0.46, 0.3, 0.18),
		Color(0.58, 0.39, 0.24), 1.4, 2.8, 0.88, 2.6, 0.6)
	var iron := TrapMesh.mat("hpot_iron", Color(0.18, 0.2, 0.22), 0.42, 0.7)
	var rope_mat := TrapMesh.mat("hpot_rope", Color(0.72, 0.58, 0.36), 0.92)
	var clay := TrapMesh.noise_mat("hpot_clay", Color(0.56, 0.25, 0.14), Color(0.72, 0.35, 0.2),
		Color(0.84, 0.44, 0.26), 2.2, 3.0, 0.78, 2.2, 0.5)
	var soil := TrapMesh.mat("hpot_soil", Color(0.24, 0.15, 0.09), 0.95)
	var leaf_mat := DecorTree._leaf_mat(0)
	var flower_mat := TrapMesh.mat("hpot_flower", Color(0.95, 0.42, 0.52), 0.65)

	# Balok pergola kayu melintang di atas lorong (tinggi aman di atas kamera)
	TrapMesh.box(self, Vector3(0.0, hang_height + 0.95, 0.0), Vector3(beam_span, 0.2, 0.24), wood)
	TrapMesh.cyl(self, Vector3(0.0, hang_height + 0.8, 0.0), 0.04, 0.04, 0.2, iron, Vector3.ZERO, 8)

	# Pivot ayunan di kait balok
	_swing_pivot = TrapMesh.pivot(self, Vector3(0.0, hang_height + 0.72, 0.0), "SwingPivot")
	_rope = TrapMesh.cyl(_swing_pivot, Vector3(0.0, -0.42, 0.0), 0.025, 0.025, 0.84, rope_mat, Vector3.ZERO, 8)
	add_tell_glow(_swing_pivot, Vector3(0.0, -0.1, 0.0), 0.08, Color(1.0, 0.78, 0.28))

	# Pot terakota gantung berdaun rimbun
	_pot = TrapMesh.pivot(_swing_pivot, Vector3(0.0, -0.92, 0.0), "HangingPot")
	TrapMesh.cyl(_pot, Vector3(0.0, 0.0, 0.0), 0.34, 0.24, 0.42, clay, Vector3.ZERO, 12)
	TrapMesh.cyl(_pot, Vector3(0.0, 0.2, 0.0), 0.38, 0.36, 0.07, clay, Vector3.ZERO, 12)
	TrapMesh.cyl(_pot, Vector3(0.0, 0.21, 0.0), 0.31, 0.31, 0.03, soil, Vector3.ZERO, 10)
	TrapMesh.sphere(_pot, Vector3(0.0, 0.42, 0.0), 0.34, leaf_mat, Vector3(1.15, 0.82, 1.15), 10)
	TrapMesh.sphere(_pot, Vector3(-0.22, 0.34, 0.16), 0.22, leaf_mat, Vector3(1.0, 0.85, 1.0), 8)
	TrapMesh.sphere(_pot, Vector3(0.22, 0.32, -0.14), 0.21, leaf_mat, Vector3(1.0, 0.85, 1.0), 8)
	for a in [0.4, 2.1, 4.0, 5.4]:
		TrapMesh.sphere(_pot, Vector3(cos(a) * 0.26, 0.46, sin(a) * 0.26), 0.07, flower_mat, Vector3.ONE, 6)

	# Cincin bayangan jatuh di lantai
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.albedo_color = Color(0.95, 0.78, 0.42, 0.0)
	_shadow_mat.albedo_texture = SandalRain.landing_ring_texture()
	_shadow_ring = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.4, 1.4)
	_shadow_ring.mesh = pm
	_shadow_ring.material_override = _shadow_mat
	_shadow_ring.position = Vector3(0.0, 0.025, 0.0)
	_shadow_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_ring)

	# Partikel tanah rontok & pecahan
	_dust_particles = CPUParticles3D.new()
	_dust_particles.position = Vector3(0.0, hang_height - 0.3, 0.0)
	_dust_particles.emitting = false
	_dust_particles.amount = 18
	_dust_particles.lifetime = 0.55
	var dm := SphereMesh.new()
	dm.radius = 0.055
	dm.height = 0.11
	dm.material = clay
	_dust_particles.mesh = dm
	_dust_particles.direction = Vector3(0, -1, 0)
	_dust_particles.spread = 45.0
	_dust_particles.initial_velocity_min = 1.2
	_dust_particles.initial_velocity_max = 3.2
	_dust_particles.gravity = Vector3(0, -9.8, 0)
	add_child(_dust_particles)

	_hazard = make_hazard(Vector3(0.66, 0.62, 0.66), Vector3(0.0, 0.05, 0.0), _pot)
	make_trigger(Vector3(3.4, 2.2, 3.0), Vector3(0.0, 0.9, 0.0))


func _physics_process(delta: float) -> void:
	if phase == Phase.IDLE or phase == Phase.COOLDOWN:
		_sway_t += delta
		_swing_pivot.rotation.z = sin(_sway_t * 1.9) * 0.075
	super._physics_process(delta)


func _should_trigger() -> bool:
	return predicted_in_box(windup_time, Vector3.ZERO, Vector3(1.5, 1.4, 1.3), 7.5)


func _on_windup_start() -> void:
	_creaked = false
	_shadow_ring.scale = Vector3.ONE * 0.35
	_dust_particles.position = Vector3(0.0, hang_height - 0.35, 0.0)
	_dust_particles.one_shot = false
	_dust_particles.emitting = true


func _windup_process(_delta: float, progress: float) -> void:
	if not _creaked:
		_creaked = true
		AudioManager.play_at(global_position + Vector3(0, hang_height, 0), "creak", -3.0, 1.25)
	_swing_pivot.rotation.z = sin(progress * 48.0) * lerpf(0.12, 0.24, progress)
	_shadow_ring.scale = Vector3.ONE * lerpf(0.35, 1.0, progress)
	_shadow_mat.albedo_color.a = lerpf(0.25, 0.85, progress)


func _on_fake() -> void:
	_swing_pivot.rotation.z = 0.0
	_shadow_mat.albedo_color.a = 0.0
	_dust_particles.emitting = false


func _on_commit_start() -> void:
	_swing_pivot.rotation.z = 0.0
	_rope.visible = false
	_drop_t = 0.0
	set_hazard(_hazard, true)
	AudioManager.play_at(global_position + Vector3(0, hang_height, 0), "pop", -2.5, 1.2)


func _commit_process(delta: float, _t: float) -> bool:
	_drop_t += delta
	var k: float = clampf(_drop_t / 0.27, 0.0, 1.0)
	var drop_end: float = -(hang_height + 0.48)
	_pot.position.y = lerpf(-0.92, drop_end, k * k)
	_pot.rotation.z += delta * 6.5
	if k >= 1.0:
		_shadow_mat.albedo_color.a = 0.0
		_pot.visible = false
		_dust_particles.position = Vector3(0.0, 0.28, 0.0)
		_dust_particles.direction = Vector3(0, 1, 0)
		_dust_particles.spread = 75.0
		_dust_particles.one_shot = true
		_dust_particles.restart()
		_dust_particles.emitting = true
		AudioManager.play_at(global_position + Vector3(0, 0.3, 0), "slam", -1.5, 1.15)
		return true
	return false


func _on_recovery_start() -> void:
	set_hazard(_hazard, false)
	_dust_particles.emitting = false


func _on_reset() -> void:
	_swing_pivot.rotation.z = 0.0
	_rope.visible = true
	_pot.visible = true
	_pot.position = Vector3(0.0, -0.92, 0.0)
	_pot.rotation = Vector3.ZERO
	_shadow_mat.albedo_color.a = 0.0
	_dust_particles.emitting = false


func get_kill_focus() -> Vector3:
	return _pot.global_position
