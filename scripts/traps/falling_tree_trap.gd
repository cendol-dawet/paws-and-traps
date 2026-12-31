extends TrapRhythm
## Pohon Tumbang (Zone 2, Babak 1). Kebohongan: "pohon pinus tua yang diam di tepi jalan."
## Tell (0,8 dtk, khas): bunyi krek kayu, batang bergetar, daun-daun rontok dari puncak, retak pangkal menyala.
## Commit: roboh cepat ke arah lokal +X (hitbox = batang + tajuk pohon, hanya aktif saat jatuh).
## Recovery: batang rebah di tanah menjadi rintangan `climbable` (bisa dilewati lewat celah aman atau dipanjat E).

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")

@export var fall_duration: float = 0.26
@export var tree_scale: float = 1.05

var _fall_pivot: Node3D
var _hazard: Area3D
var _fallen_body: StaticBody3D
var _fallen_col: CollisionShape3D
var _leaf_particles: CPUParticles3D
var _impact_particles: CPUParticles3D
var _impacted: bool = false
var _played_creak: bool = false


func _build() -> void:
	for c in get_children():
		c.queue_free()
	windup_time = maxf(windup_time, 0.8)
	recovery_time = 2.6
	cooldown_time = 0.6
	lure_mode = Lure.ATTACK
	if punchline == "":
		punchline = "KREK... BRUK!"
	if death_caption == "":
		death_caption = "Pohonnya rebahan. Kamu di bawahnya."
	say_height = 2.8

	var bark := TrapMesh.noise_mat("fall_bark", Color(0.24, 0.15, 0.09), Color(0.36, 0.22, 0.13),
		Color(0.46, 0.29, 0.17), 1.4, 3.0, 0.9, 3.0, 0.7)
	var leaf_dark := LevelPropKit.get_pine_foliage_material(false)
	var leaf_light := LevelPropKit.get_pine_foliage_material(true)

	# Pangkal batang di y = 0 agar roboh alami ke lokal +X
	_fall_pivot = TrapMesh.pivot(self, Vector3.ZERO, "FallPivot")
	TrapMesh.cyl(_fall_pivot, Vector3(0, 1.35 * tree_scale, 0), 0.22 * tree_scale, 0.34 * tree_scale, 2.7 * tree_scale, bark, Vector3.ZERO, 12)
	TrapMesh.cyl(_fall_pivot, Vector3(0, 1.95 * tree_scale, 0), 0.18 * tree_scale, 1.15 * tree_scale, 1.35 * tree_scale, leaf_dark, Vector3.ZERO, 12)
	TrapMesh.cyl(_fall_pivot, Vector3(0, 2.8 * tree_scale, 0), 0.12 * tree_scale, 0.92 * tree_scale, 1.25 * tree_scale, leaf_light, Vector3.ZERO, 12)
	TrapMesh.cyl(_fall_pivot, Vector3(0, 3.55 * tree_scale, 0), 0.03 * tree_scale, 0.62 * tree_scale, 1.1 * tree_scale, leaf_dark, Vector3.ZERO, 12)
	add_tell_glow(_fall_pivot, Vector3(0.24 * tree_scale, 0.35, 0.0), 0.09, Color(1.0, 0.68, 0.22), Vector3(0.5, 1.8, 1.2))

	# Hitbox batang+tajuk hanya aktif saat jatuh (mengikuti FallPivot)
	_hazard = make_hazard(Vector3(0.55 * tree_scale, 3.6 * tree_scale, 0.85 * tree_scale), Vector3(0.0, 2.0 * tree_scale, 0.0), _fall_pivot)

	# Collider batang rebah saat recovery (climbable -> bisa dipanjat E!)
	_fallen_body = StaticBody3D.new()
	_fallen_body.name = "FallenTrunkClimbable"
	_fallen_body.add_to_group("climbable")
	_fallen_col = CollisionShape3D.new()
	var fsh := BoxShape3D.new()
	fsh.size = Vector3(3.1 * tree_scale, 0.56, 0.72)
	_fallen_col.shape = fsh
	_fallen_col.position = Vector3(1.85 * tree_scale, 0.28, 0.0)
	_fallen_col.disabled = true
	_fallen_body.add_child(_fallen_col)
	add_child(_fallen_body)

	# Partikel daun rontok saat wind-up (tell visual khas)
	_leaf_particles = CPUParticles3D.new()
	_leaf_particles.position = Vector3(0.0, 2.6 * tree_scale, 0.0)
	_leaf_particles.emitting = false
	_leaf_particles.amount = 18
	_leaf_particles.lifetime = 0.85
	var lm := BoxMesh.new()
	lm.size = Vector3(0.14, 0.03, 0.1)
	lm.material = leaf_light
	_leaf_particles.mesh = lm
	_leaf_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_leaf_particles.emission_sphere_radius = 0.9 * tree_scale
	_leaf_particles.direction = Vector3(0.4, -1.0, 0.0)
	_leaf_particles.spread = 35.0
	_leaf_particles.gravity = Vector3(0, -3.2, 0)
	_leaf_particles.initial_velocity_min = 0.6
	_leaf_particles.initial_velocity_max = 1.6
	add_child(_leaf_particles)

	# Partikel debu benturan saat menyentuh tanah
	_impact_particles = CPUParticles3D.new()
	_impact_particles.position = Vector3(2.2 * tree_scale, 0.15, 0.0)
	_impact_particles.emitting = false
	_impact_particles.one_shot = true
	_impact_particles.explosiveness = 0.95
	_impact_particles.amount = 20
	_impact_particles.lifetime = 0.55
	var dm := SphereMesh.new()
	dm.radius = 0.14
	dm.height = 0.28
	dm.material = TrapMesh.mat("fall_dust", Color(0.72, 0.62, 0.46), 0.95)
	_impact_particles.mesh = dm
	_impact_particles.direction = Vector3(0, 1, 0)
	_impact_particles.spread = 78.0
	_impact_particles.initial_velocity_min = 1.8
	_impact_particles.initial_velocity_max = 4.0
	_impact_particles.gravity = Vector3(0, -6, 0)
	add_child(_impact_particles)

	make_trigger(Vector3(4.2, 2.2, 2.8), Vector3(1.8, 1.0, 0.0))


func _should_trigger() -> bool:
	return predicted_in_box(windup_time, Vector3(1.9, 0.5, 0.0), Vector3(2.2, 1.2, 1.4), 7.5)


func _on_windup_start() -> void:
	_played_creak = false
	_leaf_particles.emitting = true


func _windup_process(_delta: float, progress: float) -> void:
	if not _played_creak:
		_played_creak = true
		AudioManager.play_at(global_position + Vector3(0, 1.4, 0), "creak", -3.0, 0.85)
	_fall_pivot.rotation.z = sin(progress * 42.0) * 0.065 - progress * 0.14


func _on_fake() -> void:
	_leaf_particles.emitting = false
	var tw := create_tween()
	tw.tween_property(_fall_pivot, "rotation:z", 0.0, 0.25)


func _on_commit_start() -> void:
	_impacted = false
	_leaf_particles.emitting = false
	set_hazard(_hazard, true)


func _commit_process(_delta: float, t: float) -> bool:
	var k: float = clampf(t / fall_duration, 0.0, 1.0)
	var eased: float = k * k
	_fall_pivot.rotation.z = lerpf(-0.14, -deg_to_rad(88.0), eased)
	if k >= 1.0:
		if not _impacted:
			_impacted = true
			AudioManager.play_at(global_position + Vector3(1.8, 0.3, 0), "slam", -1.5, 0.78)
			_impact_particles.restart()
			_impact_particles.emitting = true
		return true
	return false


func _on_recovery_start() -> void:
	set_hazard(_hazard, false)
	_fallen_col.disabled = false


func _on_reset() -> void:
	_leaf_particles.emitting = false
	_fallen_col.disabled = true
	var tw := create_tween()
	tw.tween_property(_fall_pivot, "rotation:z", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func get_kill_focus() -> Vector3:
	return global_position + global_transform.basis.x * 1.4 + Vector3(0.0, 0.7, 0.0)
