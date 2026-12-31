extends TrapRhythm
## Topiari Anjing (Zone 2, Babak 3 — "Si Manis" versi kebun).
## Kebohongan: "patung semak anjing hiasan yang diam di atas batu."
## Tell (0,75 dtk, khas): mata bunga kuning menyala berkedip + bunyi geram kayu + daun rontok.
## Commit: menerjang kaku & terpatah-patah dalam jangkauan `reach` (top_speed 4,7 < sprint kucing 5,2).
## Recovery: tersendat & terguling miring 1,1 dtk dengan daun beterbangan.
## Sebab-Akibat 2: dipancing Meong (F) dan `sprinkler_target` terisi -> menerjang menabrak pipa Sprinkler
## sehingga semprotan berbalik ke atas jadi air mancur mini selama 3 detik!

const DecorTree := preload("res://scripts/visual/decor_tree.gd")

@export var reach: float = 4.6
@export var top_speed: float = 4.7
@export var sprinkler_target: Node3D = null

var _vis: Node3D
var _roll: Node3D
var _hazard: Area3D
var _leaf_burst: CPUParticles3D
var _home_pos: Vector3 = Vector3.ZERO
var _pos: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _target: Vector3 = Vector3.ZERO
var _bonked_sprinkler: bool = false
var _growled: bool = false


func _build() -> void:
	windup_time = maxf(windup_time, 0.75)
	recovery_time = 1.15
	cooldown_time = 0.45
	tell_radius = reach + 4.0
	followup_radius = reach + 1.0
	lure_mode = Lure.ATTACK
	if punchline == "":
		punchline = "Guk! *krek*"
	if death_caption == "":
		death_caption = "Patung taman ternyata galak."
	say_height = 1.55

	var hedge_dark := DecorTree._leaf_mat(2)
	var stone := TrapMesh.noise_mat("topiary_stone", Color(0.56, 0.53, 0.48), Color(0.68, 0.64, 0.58),
		Color(0.76, 0.72, 0.65), 1.4, 2.2, 0.88, 2.2, 0.5)
	var collar_mat := TrapMesh.mat("topiary_collar", Color(0.84, 0.24, 0.2), 0.55)
	var flower_mat := TrapMesh.mat("topiary_flower", Color(1.0, 0.84, 0.22), 0.5)

	# Alas batu taman & tanda lingkaran tanah tipis (jangkauan jujur)
	TrapMesh.cyl(self, Vector3(0, 0.04, 0), 0.72, 0.78, 0.08, stone, Vector3.ZERO, 12)
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = reach - 0.06
	rm.outer_radius = reach + 0.04
	rm.rings = 32
	rm.ring_segments = 6
	ring.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.45, 0.36, 0.22, 0.36)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.roughness = 0.95
	ring.material_override = rmat
	ring.position = Vector3(0, 0.015, 0)
	ring.scale = Vector3(1.0, 0.1, 1.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	# Tubuh patung semak anjing (lokal -Z = depan)
	_vis = TrapMesh.pivot(self, Vector3(0, 0.08, 0), "TopiaryDogVis")
	_roll = TrapMesh.pivot(_vis, Vector3.ZERO, "RollPivot")
	TrapMesh.capsule(_roll, Vector3(0, 0.52, 0), 0.28, 0.95, hedge_dark, Vector3(PI * 0.5, 0, 0))
	TrapMesh.sphere(_roll, Vector3(0, 0.78, -0.45), 0.27, hedge_dark, Vector3(0.95, 0.9, 1.1), 12)
	TrapMesh.capsule(_roll, Vector3(0, 0.72, -0.72), 0.14, 0.34, hedge_dark, Vector3(PI * 0.5, 0, 0))
	# Telinga runcing, ekor pom-pom & kalung bunga taman
	TrapMesh.cyl(_roll, Vector3(-0.18, 1.05, -0.38), 0.02, 0.09, 0.26, hedge_dark, Vector3(0.15, 0, 0.22), 8)
	TrapMesh.cyl(_roll, Vector3(0.18, 1.05, -0.38), 0.02, 0.09, 0.26, hedge_dark, Vector3(0.15, 0, -0.22), 8)
	TrapMesh.sphere(_roll, Vector3(0, 0.76, 0.56), 0.16, hedge_dark, Vector3.ONE, 10)
	TrapMesh.cyl(_roll, Vector3(0, 0.66, -0.32), 0.24, 0.24, 0.09, collar_mat, Vector3(0.35, 0, 0), 12)
	for fi in range(6):
		var fa: float = TAU * float(fi) / 6.0
		TrapMesh.sphere(_roll, Vector3(cos(fa) * 0.24, 0.66 + sin(fa) * 0.06, -0.32 + sin(fa) * 0.22), 0.055, flower_mat, Vector3.ONE, 6)
	# 4 kaki kaku
	for lx in [-0.18, 0.18]:
		for lz in [-0.28, 0.28]:
			TrapMesh.cyl(_roll, Vector3(float(lx), 0.22, float(lz)), 0.08, 0.09, 0.44, hedge_dark, Vector3.ZERO, 8)
	# Mata bunga kuning berkedip (tell diegetik)
	add_tell_glow(_roll, Vector3(-0.13, 0.85, -0.68), 0.06, Color(1.0, 0.88, 0.18))
	add_tell_glow(_roll, Vector3(0.13, 0.85, -0.68), 0.06, Color(1.0, 0.88, 0.18))

	_hazard = make_hazard(Vector3(0.56, 0.58, 0.68), Vector3(0.0, 0.58, -0.58), _vis)

	_leaf_burst = CPUParticles3D.new()
	_leaf_burst.position = Vector3(0, 0.65, 0)
	_leaf_burst.emitting = false
	_leaf_burst.one_shot = true
	_leaf_burst.explosiveness = 0.85
	_leaf_burst.amount = 14
	_leaf_burst.lifetime = 0.55
	var lm := BoxMesh.new()
	lm.size = Vector3(0.12, 0.03, 0.08)
	lm.material = hedge_dark
	_leaf_burst.mesh = lm
	_leaf_burst.direction = Vector3(0, 1, 0)
	_leaf_burst.spread = 80.0
	_leaf_burst.initial_velocity_min = 1.6
	_leaf_burst.initial_velocity_max = 3.6
	_leaf_burst.gravity = Vector3(0, -7, 0)
	_vis.add_child(_leaf_burst)

	_home_pos = Vector3.ZERO
	_pos = _home_pos
	_yaw = 0.0
	make_trigger(Vector3(reach * 1.9, 2.0, reach * 1.9), Vector3(0, 0.9, 0))


func _should_trigger() -> bool:
	var p := get_player()
	if p == null or p.get("is_dead") == true:
		return false
	return Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < reach


func _on_windup_start() -> void:
	_growled = false
	_bonked_sprinkler = false
	_leaf_burst.restart()
	_leaf_burst.emitting = true


func _windup_process(_delta: float, progress: float) -> void:
	if not _growled:
		_growled = true
		AudioManager.play_at(global_position + Vector3(0, 0.7, 0), "growl", -4.0, 1.2)
	_roll.rotation.z = sin(progress * 52.0) * 0.08
	_roll.position.y = sin(progress * 26.0) * 0.04


func _on_fake() -> void:
	_roll.rotation = Vector3.ZERO
	_roll.position = Vector3.ZERO


func _on_commit_start() -> void:
	_roll.rotation = Vector3.ZERO
	_roll.position = Vector3.ZERO
	if lured and is_instance_valid(sprinkler_target):
		_target = sprinkler_target.global_position
	else:
		var p := get_player()
		_target = p.global_position if p != null else global_position
	set_hazard(_hazard, true)


func _commit_process(delta: float, t: float) -> bool:
	if lured and is_instance_valid(sprinkler_target):
		_target = sprinkler_target.global_position
	else:
		var p := get_player()
		if p != null and p.get("is_dead") != true:
			_target = p.global_position

	var local_target: Vector3 = to_local(_target)
	var to_t: Vector3 = local_target - _vis.position
	to_t.y = 0.0
	var dist := to_t.length()
	if dist > 0.15:
		var dir := to_t / dist
		var want_yaw := atan2(-dir.x, -dir.z)
		_yaw = lerp_angle(_yaw, want_yaw, clampf(delta * 5.6, 0.0, 1.0))
		_vis.rotation.y = _yaw
		var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
		_pos += forward * top_speed * delta
		var d_home := Vector2(_pos.x - _home_pos.x, _pos.z - _home_pos.z)
		if d_home.length() > reach:
			d_home = d_home.normalized() * reach
			_pos.x = _home_pos.x + d_home.x
			_pos.z = _home_pos.z + d_home.y
		_vis.position = Vector3(_pos.x, 0.08 + absf(sin(t * 15.0)) * 0.14, _pos.z)
		_roll.rotation.x = sin(t * 15.0) * 0.12

	# Sebab-Akibat 2: menabrak pipa Sprinkler -> air mancur mini aman 3 detik!
	if lured and is_instance_valid(sprinkler_target) and not _bonked_sprinkler:
		var sd := Vector2(
			_vis.global_position.x - sprinkler_target.global_position.x,
			_vis.global_position.z - sprinkler_target.global_position.z
		).length()
		if sd < 1.35:
			_bonked_sprinkler = true
			if sprinkler_target.has_method("jam_upward"):
				sprinkler_target.call("jam_upward", 3.0)
			_leaf_burst.restart()
			_leaf_burst.emitting = true
			say(punchline, Color(0.75, 1.0, 0.65), 1.6)
			return true

	return t >= 1.45


func _on_recovery_start() -> void:
	set_hazard(_hazard, false)
	var tw := create_tween()
	tw.tween_property(_roll, "rotation:z", 0.55, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_leaf_burst.restart()
	_leaf_burst.emitting = true


func _on_reset() -> void:
	_pos = _home_pos
	_vis.position = Vector3(_home_pos.x, 0.08, _home_pos.z)
	_vis.rotation.y = 0.0
	_yaw = 0.0
	_roll.rotation = Vector3.ZERO
	_roll.position = Vector3.ZERO


func get_kill_focus() -> Vector3:
	return _vis.global_position + Vector3(0.0, 0.65, 0.0)
