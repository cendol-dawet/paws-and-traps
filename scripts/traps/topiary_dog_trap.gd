extends TrapRhythm
## Patung Anjing Batu Taman (Zone 2, Babak 4 — konsep pengejaran, gallop, lunge cegat, & tumble
## disamakan persis dengan Si Manis Zona 1 (`chained_dog_trap.gd`), bermaterial patung batu/marmer klasik,
## solid anti-tembus Air Mancur & tembok Plaza, plus SFX gonggongan otomatis setiap 3 detik!).
## Sebab-Akibat 2: dipancing Meong (Klik Kanan / F) -> menerjang menabrak penyiram air -> air mancur mini aman 3 dtk!

const MODEL_PATH: String = "res://assets/characters/dog/chained_dog.glb"
const MODEL_SCALE: float = 1.48
const BODY_Y: float = 0.42
const BARK_INTERVAL: float = 3.0
const PART_ORIGIN: Dictionary = {
	"Head": Vector3(0.0, 0.64, -0.36),
	"Jaw": Vector3(0.0, 0.635, -0.47),
	"EarL": Vector3(0.062, 0.775, -0.40),
	"EarR": Vector3(-0.062, 0.775, -0.40),
	"Tail": Vector3(0.0, 0.51, 0.37),
	"LegFL": Vector3(0.088, 0.40, -0.165),
	"LegFR": Vector3(-0.088, 0.40, -0.165),
	"LegBL": Vector3(0.09, 0.42, 0.25),
	"LegBR": Vector3(-0.09, 0.42, 0.25),
}

enum Rec { PANT, TUMBLE, KILL, BONK }

@export var reach: float = 9.5
@export var top_speed: float = 4.45
@export var lunge_speed: float = 5.35
@export var lunge_time: float = 0.55
@export var accel: float = 16.0
@export var return_speed: float = 3.25
@export var sprinkler_target: Node3D = null
## Lingkaran penghalang Air Mancur (world space) agar patung anjing 100% TIDAK pernah menembus air mancur!
@export var avoid_center: Vector3 = Vector3(19.5, 0.0, -53.2)
@export var avoid_radius: float = 3.05
## Batas aman koridor Plaza (world space X & Z) agar patung tidak pernah menembus tembok/kolam koi!
@export var bounds_min: Vector2 = Vector2(12.9, -60.1)
@export var bounds_max: Vector2 = Vector2(24.4, -46.0)

var _vis: Node3D
var _roll: Node3D
var _body_pivot: Node3D
var _head_pivot: Node3D
var _jaw_pivot: Node3D
var _tail_pivot: Node3D
var _ears: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _hazard: Area3D
var _dust_burst: CPUParticles3D
var _home_pos: Vector3 = Vector3.ZERO
var _pos: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _speed: float = 0.0
var _gait: float = 0.0
var _t: float = 0.0
var _awake: float = 0.0
var _rec: Rec = Rec.PANT
var _lunge_target: Vector3 = Vector3.ZERO
var _target: Vector3 = Vector3.ZERO
var _bark_t: float = 0.0
var _bonked_sprinkler: bool = false
var _growled: bool = false
var _returning: bool = false
var _loaded_glb: bool = false

# Pose ala Si Manis Zona 1
var _p_head_pitch: float = 0.0
var _p_head_yaw: float = 0.0
var _p_jaw: float = 0.0
var _p_wag: float = 0.0
var _p_body_pitch: float = 0.0
var _p_crouch: float = 0.0
var _p_flail: float = 0.0


func _build() -> void:
	windup_time = maxf(windup_time, 0.75)
	recovery_time = 0.9
	cooldown_time = 0.35
	tell_radius = reach + 3.5
	followup_radius = reach + 1.0
	lure_mode = Lure.ATTACK
	if punchline == "":
		punchline = "GUK! *KRAAK*"
	if death_caption == "":
		death_caption = "Patung anjing batu ternyata galak kayak Si Manis."
	say_height = 1.75

	var stone_statue := TrapMesh.noise_mat("dog_statue_stone", Color(0.56, 0.53, 0.47), Color(0.69, 0.65, 0.58),
		Color(0.8, 0.76, 0.68), 2.2, 3.6, 0.84, 2.8, 0.58, true)
	var stone_dark := TrapMesh.noise_mat("dog_statue_dark", Color(0.42, 0.4, 0.36), Color(0.54, 0.51, 0.45),
		Color(0.64, 0.6, 0.54), 1.8, 3.0, 0.88, 2.6, 0.55)
	var moss_hint := TrapMesh.noise_mat("dog_statue_moss", Color(0.24, 0.36, 0.17), Color(0.32, 0.44, 0.22),
		Color(0.4, 0.5, 0.26), 3.0, 4.0, 0.9, 2.0, 0.5)
	var copper_collar := TrapMesh.mat("dog_copper_collar", Color(0.68, 0.38, 0.2), 0.32, 0.78)
	var gold_bell := TrapMesh.mat("dog_gold_bell", Color(0.95, 0.78, 0.24), 0.22, 0.85)
	var eye_dark := TrapMesh.mat("dog_stone_eye", Color(0.14, 0.12, 0.1), 0.28, 0.2)

	# Alas batu berukir 2 tingkat + lumut + cincin batas zona kejar
	TrapMesh.cyl(self, Vector3(0, 0.06, 0), 0.86, 0.94, 0.12, stone_dark, Vector3.ZERO, 16)
	TrapMesh.cyl(self, Vector3(0, 0.15, 0), 0.7, 0.76, 0.08, stone_statue, Vector3.ZERO, 16)
	TrapMesh.sphere(self, Vector3(-0.62, 0.12, 0.35), 0.13, moss_hint, Vector3(1.5, 0.32, 1.1), 8)
	TrapMesh.sphere(self, Vector3(0.58, 0.12, -0.42), 0.11, moss_hint, Vector3(1.3, 0.3, 1.1), 8)

	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = reach - 0.07
	rm.outer_radius = reach + 0.05
	rm.rings = 52
	rm.ring_segments = 6
	ring.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.64, 0.56, 0.42, 0.28)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.roughness = 0.95
	ring.material_override = rmat
	ring.position = Vector3(0, 0.018, 0)
	ring.scale = Vector3(1.0, 0.08, 1.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	# Root visual + pivot roll (tumble ala Si Manis!) + body solid anti-tembus
	_vis = TrapMesh.pivot(self, Vector3(0, 0.18, 0), "StoneDogVis")
	_roll = TrapMesh.pivot(_vis, Vector3.ZERO, "RollPivot")
	var solid := StaticBody3D.new()
	solid.name = "DogSolidCollider"
	var scs := CollisionShape3D.new()
	var ssh := BoxShape3D.new()
	ssh.size = Vector3(0.62, 0.96, 1.12)
	scs.shape = ssh
	scs.position = Vector3(0.0, 0.52, -0.04)
	solid.add_child(scs)
	_vis.add_child(solid)

	_loaded_glb = _build_from_glb(stone_statue, stone_dark, copper_collar, gold_bell, eye_dark)
	if not _loaded_glb:
		_build_fallback_statue(stone_statue, stone_dark, copper_collar, gold_bell, eye_dark)

	# Hitbox gigitan moncong (aktif saat CHASE)
	_hazard = make_hazard(Vector3(0.66, 0.72, 0.76), Vector3(0.0, 0.58, -0.62), _vis)

	# Partikel debu batu
	_dust_burst = CPUParticles3D.new()
	_dust_burst.position = Vector3(0, 0.45, 0)
	_dust_burst.emitting = false
	_dust_burst.one_shot = true
	_dust_burst.explosiveness = 0.85
	_dust_burst.amount = 16
	_dust_burst.lifetime = 0.5
	var dm := SphereMesh.new()
	dm.radius = 0.07
	dm.height = 0.14
	dm.material = stone_statue
	_dust_burst.mesh = dm
	_dust_burst.direction = Vector3(0, 1, 0)
	_dust_burst.spread = 80.0
	_dust_burst.initial_velocity_min = 1.4
	_dust_burst.initial_velocity_max = 3.2
	_dust_burst.gravity = Vector3(0, -7, 0)
	_vis.add_child(_dust_burst)

	_home_pos = Vector3.ZERO
	_pos = _home_pos
	_yaw = 0.0
	make_trigger(Vector3(reach * 2.0, 2.2, reach * 2.0), Vector3(0, 0.9, 0))


func _build_from_glb(
	stone_mat: Material,
	dark_stone: Material,
	collar_mat: Material,
	bell_mat: Material,
	eye_mat: Material
) -> bool:
	if not ResourceLoader.exists(MODEL_PATH):
		return false
	var ps := load(MODEL_PATH) as PackedScene
	if ps == null:
		return false
	var src := ps.instantiate()
	var meshes: Dictionary = {}
	for n in src.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi != null and mi.mesh != null:
			meshes[mi.name] = mi.mesh
	src.free()
	if not meshes.has("Torso") or not meshes.has("Head"):
		return false

	var model_root := Node3D.new()
	model_root.name = "DogModelScale"
	model_root.scale = Vector3.ONE * MODEL_SCALE
	_roll.add_child(model_root)

	var body_o := Vector3(0.0, BODY_Y, 0.0)
	_body_pivot = TrapMesh.pivot(model_root, body_o, "BodyPivot")
	_add_part_mesh(_body_pivot, meshes["Torso"], stone_mat)

	var collar_piv := TrapMesh.pivot(_body_pivot, Vector3(0.0, 0.555, -0.285) - body_o, "CollarPivot")
	collar_piv.rotation.x = deg_to_rad(-38.0)
	var cm := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.095
	tm.outer_radius = 0.122
	tm.rings = 24
	tm.ring_segments = 8
	cm.mesh = tm
	cm.material_override = collar_mat
	cm.scale = Vector3(1.0, 0.72, 1.12)
	collar_piv.add_child(cm)
	TrapMesh.sphere(collar_piv, Vector3(0.0, -0.025, -0.126), 0.032, bell_mat, Vector3.ONE, 10)

	var head_o: Vector3 = PART_ORIGIN["Head"]
	_head_pivot = TrapMesh.pivot(_body_pivot, head_o - body_o, "HeadPivot")
	_add_part_mesh(_head_pivot, meshes["Head"], stone_mat)
	_ears.clear()
	for ear_name in ["EarL", "EarR"]:
		if meshes.has(ear_name):
			var eo: Vector3 = PART_ORIGIN[ear_name]
			var ep := TrapMesh.pivot(_head_pivot, eo - head_o, ear_name)
			_add_part_mesh(ep, meshes[ear_name], dark_stone)
			_ears.append(ep)
	if meshes.has("Jaw"):
		var jaw_o: Vector3 = PART_ORIGIN["Jaw"]
		_jaw_pivot = TrapMesh.pivot(_head_pivot, jaw_o - head_o, "JawPivot")
		_add_part_mesh(_jaw_pivot, meshes["Jaw"], dark_stone)
	for sx in [-1.0, 1.0]:
		var eye_pos := Vector3(float(sx) * 0.05, 0.722, -0.522) - head_o
		TrapMesh.sphere(_head_pivot, eye_pos, 0.022, eye_mat, Vector3.ONE, 8)
		add_tell_glow(_head_pivot, eye_pos + Vector3(0.0, 0.0, -0.015), 0.02, Color(1.0, 0.72, 0.18))

	if meshes.has("Tail"):
		var tail_o: Vector3 = PART_ORIGIN["Tail"]
		_tail_pivot = TrapMesh.pivot(_body_pivot, tail_o - body_o, "TailPivot")
		_add_part_mesh(_tail_pivot, meshes["Tail"], stone_mat)

	_legs.clear()
	for leg_name in ["LegFL", "LegFR", "LegBL", "LegBR"]:
		if meshes.has(leg_name):
			var lo: Vector3 = PART_ORIGIN[leg_name]
			var lp := TrapMesh.pivot(_body_pivot, lo - body_o, leg_name)
			_add_part_mesh(lp, meshes[leg_name], stone_mat)
			_legs.append(lp)

	return true


func _add_part_mesh(parent: Node3D, mesh: Mesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)


func _build_fallback_statue(
	stone_mat: Material,
	dark_stone: Material,
	collar_mat: Material,
	bell_mat: Material,
	eye_mat: Material
) -> void:
	_body_pivot = TrapMesh.pivot(_roll, Vector3(0, BODY_Y, 0), "BodyPivot")
	TrapMesh.capsule(_body_pivot, Vector3(0, 0.14, 0.04), 0.24, 0.86, stone_mat, Vector3(PI * 0.5, 0, 0))
	TrapMesh.cyl(_body_pivot, Vector3(0, 0.3, -0.34), 0.22, 0.24, 0.09, collar_mat, Vector3(0.45, 0, 0), 14)
	TrapMesh.sphere(_body_pivot, Vector3(0, 0.2, -0.5), 0.07, bell_mat, Vector3.ONE, 10)
	_head_pivot = TrapMesh.pivot(_body_pivot, Vector3(0, 0.42, -0.44), "HeadPivot")
	TrapMesh.sphere(_head_pivot, Vector3(0, 0.04, 0.0), 0.25, stone_mat, Vector3(0.95, 0.92, 1.08), 12)
	TrapMesh.capsule(_head_pivot, Vector3(0, -0.02, -0.24), 0.12, 0.26, dark_stone, Vector3(PI * 0.5, 0, 0))
	for sx in [-0.12, 0.12]:
		TrapMesh.sphere(_head_pivot, Vector3(float(sx), 0.1, -0.22), 0.04, eye_mat, Vector3.ONE, 8)
		add_tell_glow(_head_pivot, Vector3(float(sx), 0.1, -0.25), 0.035, Color(1.0, 0.72, 0.18))
	_tail_pivot = TrapMesh.pivot(_body_pivot, Vector3(0, 0.26, 0.48), "TailPivot")
	TrapMesh.cyl(_tail_pivot, Vector3(0, 0.14, 0.08), 0.04, 0.06, 0.34, stone_mat, Vector3(-0.45, 0, 0), 8)
	_legs.clear()
	for lp in [Vector3(-0.18, 0.02, -0.26), Vector3(0.18, 0.02, -0.26), Vector3(-0.18, 0.02, 0.3), Vector3(0.18, 0.02, 0.3)]:
		var leg := TrapMesh.pivot(_body_pivot, lp, "Leg")
		TrapMesh.cyl(leg, Vector3(0, -0.2, 0), 0.07, 0.085, 0.42, stone_mat, Vector3.ZERO, 8)
		_legs.append(leg)


func _reset_pose_vars() -> void:
	_p_head_pitch = 0.0
	_p_head_yaw = 0.0
	_p_jaw = 0.0
	_p_wag = 0.0
	_p_body_pitch = 0.0
	_p_crouch = 0.0
	_p_flail = 0.0


## Pose & animasi gallop persis Si Manis Zona 1 (`chained_dog_trap.gd`)!
func _apply_pose(_delta: float) -> void:
	if _vis == null or _body_pivot == null:
		return
	var d_home_len: float = Vector2(_pos.x - _home_pos.x, _pos.z - _home_pos.z).length()
	var base_y: float = lerpf(0.18, 0.0, clampf(d_home_len / 1.2, 0.0, 1.0))
	_vis.position = Vector3(_pos.x, base_y, _pos.z)
	_vis.rotation.y = _yaw

	var run := clampf(_speed / top_speed, 0.0, 1.0)
	var breathe := sin(_t * (2.2 if _awake < 0.5 else 4.8)) * (0.004 + 0.004 * _awake)
	var crouch := _p_crouch
	_body_pivot.position.y = BODY_Y - 0.06 * maxf(crouch, 0.0) + 0.05 * maxf(-crouch, 0.0) + absf(sin(_gait)) * 0.04 * run + breathe
	_body_pivot.rotation.x = _p_body_pitch - 0.12 * maxf(crouch, 0.0) + 0.36 * maxf(-crouch, 0.0)

	# 4 kaki: gallop berpasangan depan/belakang ala Si Manis, atau mengayuh saat tumble!
	var sw := 0.88 * run
	var paddle := _p_flail
	for i in range(_legs.size()):
		var l := _legs[i]
		var front := i < 2
		var ph := _gait + (0.0 if front else PI) + (0.35 if i % 2 == 1 else 0.0)
		var rx := sin(ph) * sw
		if paddle > 0.0:
			rx = lerpf(rx, sin(_t * 26.0 + float(i) * 1.7) * 0.7, paddle)
		if not front and crouch < 0.0:
			rx = lerpf(rx, 1.1, -crouch)
		if front and crouch > 0.0:
			rx = lerpf(rx, -0.35, crouch * (1.0 - run))
		l.rotation = Vector3(rx, 0.0, 0.0)

	if _head_pivot != null:
		_head_pivot.rotation.x = _p_head_pitch + sin(_gait * 2.0) * 0.05 * run
		_head_pivot.rotation.y = _p_head_yaw
	if _jaw_pivot != null:
		_jaw_pivot.rotation.x = -_p_jaw
	var up := smoothstep(0.0, 1.0, _awake)
	for i in range(_ears.size()):
		var s := 1.0 if i == 0 else -1.0
		_ears[i].rotation = Vector3(lerpf(0.85, -0.12, up) + 0.18 * run, 0.0, lerpf(-0.35 * s, -0.06 * s, up))
	if _tail_pivot != null:
		_tail_pivot.rotation = Vector3(-0.2 + 0.28 * run, sin(_t * 18.0) * 0.55 * _p_wag, 0.0)


func _physics_process(delta: float) -> void:
	if _returning and phase != Phase.FROZEN:
		if _should_trigger():
			_returning = false
			_enter(Phase.COMMIT)
			return
		_process_return(delta)
		return
	super._physics_process(delta)


func _idle_process(delta: float, near: bool) -> void:
	_t += delta
	_reset_pose_vars()
	var p := get_player()
	var cat_ok: bool = p != null and p.get("is_dead") != true
	if cat_ok and near:
		var pd := Vector2(p.global_position.x - _vis.global_position.x, p.global_position.z - _vis.global_position.z).length()
		if pd < reach + 2.8:
			# Melihat kucing mendekat -> telinga tegak, menatap kucing, & gonggong tiap 3 detik!
			_awake = minf(_awake + delta * 3.5, 1.0)
			var lp := to_local(p.global_position) - _pos
			var want_yaw := atan2(-lp.x, -lp.z)
			_p_head_yaw = clampf(wrapf(want_yaw - _yaw, -PI, PI), -0.7, 0.7)
			_bark_t -= delta
			if _bark_t <= 0.0:
				_bark_t = BARK_INTERVAL
				AudioManager.play_dog_bark(_vis.global_position, randf_range(0.78, 0.9), -2.5)
		else:
			_awake = maxf(_awake - delta * 1.8, 0.0)
	else:
		_awake = maxf(_awake - delta * 1.8, 0.0)
	_speed = maxf(_speed - 14.0 * delta, 0.0)
	_apply_pose(delta)


## Membidik ke depan arah lari kucing (lead <= 0,48 dtk) persis Si Manis Zona 1!
func _intercept_world() -> Vector3:
	var p := get_player()
	if p == null:
		return global_position
	var v: Variant = p.get("velocity")
	var vel: Vector3 = v if v is Vector3 else Vector3.ZERO
	vel.y = 0.0
	var d := Vector2(p.global_position.x - _vis.global_position.x, p.global_position.z - _vis.global_position.z).length()
	var lead := clampf((d - 0.55) / lunge_speed, 0.0, 0.48)
	return p.global_position + vel * lead


## Gerak ala Si Manis (akselerasi + batas belok bergantung kecepatan) + penghindaran Air Mancur & dinding Plaza!
func _steer_and_step(world_target: Vector3, max_spd: float, delta: float, turn_cap: float = 99.0) -> bool:
	var cur_world: Vector3 = to_global(_pos)
	var to_t := Vector2(world_target.x - cur_world.x, world_target.z - cur_world.z)
	var dist := to_t.length()
	var desired_dir := to_t / maxf(dist, 0.001)

	# Penghindaran tangensial Air Mancur agar anjing berlari mulus mengelilingi kolam tanpa pernah menembus!
	var from_fountain := Vector2(cur_world.x - avoid_center.x, cur_world.z - avoid_center.z)
	var fdist := from_fountain.length()
	var feel_r: float = avoid_radius + 1.15
	if fdist < feel_r and fdist > 0.001:
		var radial := from_fountain / fdist
		var inward: float = -desired_dir.dot(radial)
		if inward > -0.15:
			var tang_a := Vector2(-radial.y, radial.x)
			var tang_b := Vector2(radial.y, -radial.x)
			var tang := tang_a if tang_a.dot(desired_dir) >= tang_b.dot(desired_dir) else tang_b
			var blend: float = clampf((feel_r - fdist) / 1.15, 0.35, 1.0)
			desired_dir = (desired_dir.lerp(tang, blend) + radial * maxf(0.0, (avoid_radius + 0.35 - fdist) * 1.5)).normalized()

	var diff := 0.0
	if dist > 0.08:
		var local_dir_3: Vector3 = global_transform.basis.inverse() * Vector3(desired_dir.x, 0.0, desired_dir.y)
		var local_dir := Vector2(local_dir_3.x, local_dir_3.z).normalized()
		var want_yaw := atan2(-local_dir.x, -local_dir.y)
		diff = wrapf(want_yaw - _yaw, -PI, PI)
		var turn := minf(lerpf(8.5, 3.3, clampf(_speed / top_speed, 0.0, 1.0)), turn_cap)
		_yaw += clampf(diff, -turn * delta, turn * delta)

	var want_spd := max_spd * clampf(cos(diff), 0.15, 1.0)
	if dist < 0.2:
		want_spd = 0.0
	var acc := accel * (1.35 if max_spd > top_speed else 1.0)
	if want_spd > _speed:
		_speed = minf(_speed + acc * delta, want_spd)
	else:
		_speed = maxf(_speed - 20.0 * delta, want_spd)

	var forward_local := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var next_local := _pos + forward_local * _speed * delta
	var next_world: Vector3 = to_global(next_local)

	# Hard clamp anti-tembus: Air Mancur + batas Plaza + batas radius `reach`!
	var nf := Vector2(next_world.x - avoid_center.x, next_world.z - avoid_center.z)
	if nf.length() < avoid_radius:
		var nrm := nf.normalized() if nf.length() > 0.001 else Vector2(0.0, -1.0)
		next_world.x = avoid_center.x + nrm.x * avoid_radius
		next_world.z = avoid_center.z + nrm.y * avoid_radius

	next_world.x = clampf(next_world.x, bounds_min.x, bounds_max.x)
	next_world.z = clampf(next_world.z, bounds_min.y, bounds_max.y)

	next_local = to_local(next_world)
	next_local.y = 0.0
	var hit_leash := false
	var d_home := Vector2(next_local.x - _home_pos.x, next_local.z - _home_pos.z)
	if d_home.length() > reach:
		d_home = d_home.normalized() * reach
		next_local.x = _home_pos.x + d_home.x
		next_local.z = _home_pos.z + d_home.y
		hit_leash = true
	_pos = next_local
	_gait += _speed * delta * 3.1
	return hit_leash


func _process_return(delta: float) -> void:
	_t += delta
	_reset_pose_vars()
	_roll.transform = Transform3D.IDENTITY
	var d := Vector2(_pos.x - _home_pos.x, _pos.z - _home_pos.z).length()
	if d > 0.18:
		_awake = 1.0
		_steer_and_step(to_global(_home_pos), minf(return_speed, d * 4.5), delta, 6.0)
		_p_wag = 0.2
		_apply_pose(delta)
	else:
		_pos = _home_pos
		_speed = 0.0
		_yaw = lerp_angle(_yaw, 0.0, clampf(delta * 6.5, 0.0, 1.0))
		_apply_pose(delta)
		if absf(angle_difference(_yaw, 0.0)) < 0.08:
			_yaw = 0.0
			_returning = false
			_enter(Phase.IDLE)


func get_meow_point() -> Vector3:
	return _vis.global_position if is_instance_valid(_vis) else global_position


func hear_meow(from: Vector3) -> bool:
	if phase == Phase.FROZEN or _respawn_block > 0.0:
		return false
	if phase == Phase.COMMIT and is_instance_valid(sprinkler_target):
		lured = true
		lure_pos = from
		_bonked_sprinkler = false
		_target = sprinkler_target.global_position
		AudioManager.play_dog_bark(_vis.global_position, 0.92, -1.5)
		_bark_t = BARK_INTERVAL
		say("Guk?! Mana?!", Color(1.0, 0.9, 0.55), 1.4)
		return true
	if _returning or phase == Phase.RECOVERY or phase == Phase.COOLDOWN:
		_returning = false
		_enter(Phase.IDLE)
	return super.hear_meow(from)


func _should_trigger() -> bool:
	if _returning:
		return false
	var p := get_player()
	if p == null or p.get("is_dead") == true:
		return false
	if p.global_position.y > 0.72:
		return false
	return Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < reach


func _on_windup_start() -> void:
	_growled = false
	_bonked_sprinkler = false
	_dust_burst.restart()
	_dust_burst.emitting = true


func _windup_process(delta: float, progress: float) -> void:
	_t += delta
	_reset_pose_vars()
	_awake = maxf(_awake, clampf(progress * 3.0, 0.0, 1.0))
	if not _growled:
		_growled = true
		AudioManager.play_at(_vis.global_position + Vector3(0, 0.7, 0), "growl", -3.5, 0.95)
	var p := get_player()
	var tgt_world := sprinkler_target.global_position if (lured and is_instance_valid(sprinkler_target)) else (p.global_position if p != null else global_position)
	var local_t := to_local(tgt_world) - _pos
	if Vector2(local_t.x, local_t.z).length() > 0.05:
		_yaw = lerp_angle(_yaw, atan2(-local_t.x, -local_t.z), clampf(delta * 7.0, 0.0, 1.0))
	_speed = 0.0
	# Jongkok ancang-ancang & rahang bergetar geram persis Si Manis!
	_p_crouch = clampf((progress - 0.45) * 2.0, 0.0, 1.0)
	_p_jaw = 0.14 + sin(_t * 42.0) * 0.03
	_p_head_pitch = -0.14 * _p_crouch
	_apply_pose(delta)


func _on_fake() -> void:
	_reset_pose_vars()
	_apply_pose(0.0)


func _on_commit_start() -> void:
	_awake = 1.0
	_bark_t = BARK_INTERVAL
	AudioManager.play_dog_bark(_vis.global_position, 0.84, -1.2)
	if lured and is_instance_valid(sprinkler_target):
		_target = sprinkler_target.global_position
		_lunge_target = _target
	else:
		_lunge_target = _intercept_world()
		_target = _lunge_target
	_speed = maxf(_speed, 1.4)
	set_hazard(_hazard, true)


## Pengejaran ala Si Manis Zona 1: lunge cegat awal -> gallop penuh kontinu -> gonggong tiap 3 detik!
func _commit_process(delta: float, t: float) -> bool:
	_t += delta
	_reset_pose_vars()
	var p := get_player()
	if p != null and p.get("is_dead") == true:
		_rec = Rec.KILL
		return true

	# Gonggongan otomatis setiap 3.0 detik selama melihat & mengejar kucing!
	_bark_t -= delta
	if _bark_t <= 0.0:
		_bark_t = BARK_INTERVAL
		AudioManager.play_dog_bark(_vis.global_position, randf_range(0.78, 0.9), -1.2)

	var turn_cap := 99.0
	if lured and is_instance_valid(sprinkler_target):
		_target = sprinkler_target.global_position
	else:
		if p == null:
			_rec = Rec.PANT
			return true
		var pd := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		if pd > reach + 0.85 or p.global_position.y > 0.78:
			_rec = Rec.TUMBLE if _speed > 3.2 else Rec.PANT
			return true
		if t < lunge_time:
			_target = _lunge_target
			turn_cap = 2.0
		else:
			_target = _intercept_world()

	var vmax := lunge_speed if t < lunge_time else top_speed
	_steer_and_step(_target, vmax, delta, turn_cap)

	# Pose galak Si Manis: kepala menunduk menjulur & rahang menganga lebar makin dekat kucing!
	var near_cat := 0.0
	if p != null:
		var d_cat := Vector2(p.global_position.x - _vis.global_position.x, p.global_position.z - _vis.global_position.z).length()
		near_cat = 1.0 - clampf((d_cat - 0.35) / 1.4, 0.0, 1.0)
	_p_head_pitch = -0.28 - 0.36 * near_cat
	_p_jaw = 0.24 + absf(sin(_t * 9.5)) * 0.14 + 0.22 * near_cat
	_p_body_pitch = sin(_gait) * 0.06 - 0.08
	_p_crouch = 0.32
	_apply_pose(delta)

	# Sebab-Akibat 2: menabrak penyiram air -> air mancur mini aman 3 detik + anjing terjungkal!
	if lured and is_instance_valid(sprinkler_target) and not _bonked_sprinkler:
		var sd := Vector2(
			_vis.global_position.x - sprinkler_target.global_position.x,
			_vis.global_position.z - sprinkler_target.global_position.z
		).length()
		if sd < 1.45:
			_bonked_sprinkler = true
			_rec = Rec.BONK
			if sprinkler_target.has_method("jam_upward"):
				sprinkler_target.call("jam_upward", 3.0)
			_dust_burst.restart()
			_dust_burst.emitting = true
			say(punchline, Color(0.95, 0.9, 0.6), 1.6)
			return true

	return false


func _on_recovery_start() -> void:
	set_hazard(_hazard, false)
	_speed = 0.0
	match _rec:
		Rec.TUMBLE, Rec.BONK:
			recovery_time = 1.0
			AudioManager.play_at(_vis.global_position, "yelp", -4.5, 0.92, 16.0)
			_dust_burst.restart()
			_dust_burst.emitting = true
		Rec.KILL:
			recovery_time = 1.1
			AudioManager.play_at(_vis.global_position, "smug", -6.0, 0.85, 16.0)
		_:
			recovery_time = 0.75


func _recovery_process(delta: float, t: float) -> void:
	_t += delta
	_reset_pose_vars()
	match _rec:
		Rec.TUMBLE, Rec.BONK:
			# Terjungkal sebentar ala Si Manis lalu bangun sebal!
			var T := recovery_time
			var flip := smoothstep(0.08, 0.42, t)
			var back := smoothstep(T - 0.3, T - 0.05, t)
			var roll := PI * flip + PI * back
			var up := absf(sin(roll * 0.5))
			var b := Basis(Vector3.FORWARD, roll)
			_roll.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.34, 0)) * Transform3D(b, Vector3.ZERO) \
				* Transform3D(Basis.IDENTITY, Vector3(0, -0.34, 0))
			_p_flail = up
			_p_jaw = 0.3 * up
			if t > T - 0.06:
				_roll.transform = Transform3D.IDENTITY
		Rec.KILL:
			_p_crouch = -0.35
			_p_wag = 1.0
			_p_head_pitch = 0.22
		_:
			_p_jaw = 0.28 + absf(sin(t * 16.0)) * 0.14
			_p_wag = 0.35
	_apply_pose(delta)


func _on_reset() -> void:
	_roll.transform = Transform3D.IDENTITY
	if _pos.distance_to(_home_pos) > 0.25 and _respawn_block <= 0.0:
		_returning = true
	else:
		_returning = false
		_pos = _home_pos
		_speed = 0.0
		_yaw = 0.0
		_bark_t = 0.0
		_reset_pose_vars()
		_apply_pose(0.0)


func get_kill_focus() -> Vector3:
	return _vis.global_position + Vector3(0.0, 0.72, 0.0)
