extends TrapRhythm
## Patung Anjing Batu Taman (Zone 2, Babak 4 — model realistis chained_dog.glb bermaterial batu marmer tua,
## solid anti-tembus, mengelilingi Air Mancur tanpa pernah menembus, & AI kejar kontinu ala Roomba Zona 3!).
## Kebohongan: "patung anjing batu klasik berkalung tembaga di atas alas berukir."
## Tell (0,75 dtk, khas): mata batu menyala kuning-hangat, rahang terbuka menggeram, debu batu rontok.
## Commit (CHASE kontinu ala Roomba): mengejar kucing secara mulus & terus-menerus tanpa berhenti-berhenti
## selama kucing berada di tanah dalam zona kejar (`reach = 9.5 m`), sambil menghindari Air Mancur & dinding!
## Recovery & Return: saat kucing kabur keluar zona atau naik meja teh, berhenti sejenak (0,85 dtk) lalu
## berjalan kaki memutar balik ke alas batunya secara fisik (NOL teleport!).
## Sebab-Akibat 2: dipancing Meong (F) -> menerjang menabrak pipa Sprinkler -> air mancur mini aman 3 dtk!

const MODEL_PATH: String = "res://assets/characters/dog/chained_dog.glb"
const MODEL_SCALE: float = 1.48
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

@export var reach: float = 9.5
@export var chase_speed: float = 4.35
@export var return_speed: float = 3.35
@export var turn_smoothing: float = 4.2
@export var sprinkler_target: Node3D = null
## Lingkaran penghalang Air Mancur (world space) agar patung anjing 100% TIDAK pernah menembus air mancur!
@export var avoid_center: Vector3 = Vector3(19.5, 0.0, -53.2)
@export var avoid_radius: float = 3.05
## Batas aman koridor Plaza (world space X & Z) agar patung tidak pernah menembus tembok/kolam koi!
@export var bounds_min: Vector2 = Vector2(12.9, -60.1)
@export var bounds_max: Vector2 = Vector2(24.4, -46.0)

var _vis: Node3D
var _body_pivot: Node3D
var _head_pivot: Node3D
var _jaw_pivot: Node3D
var _tail_pivot: Node3D
var _legs: Array[Node3D] = []
var _hazard: Area3D
var _dust_burst: CPUParticles3D
var _home_pos: Vector3 = Vector3.ZERO
var _pos: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _target: Vector3 = Vector3.ZERO
var _walk_t: float = 0.0
var _bonked_sprinkler: bool = false
var _growled: bool = false
var _returning: bool = false
var _loaded_glb: bool = false


func _build() -> void:
	windup_time = maxf(windup_time, 0.75)
	recovery_time = 0.85
	cooldown_time = 0.35
	tell_radius = reach + 3.5
	followup_radius = reach + 1.0
	lure_mode = Lure.ATTACK
	if punchline == "":
		punchline = "GUK! *KRAAK*"
	if death_caption == "":
		death_caption = "Patung anjing batu ternyata hidup."
	say_height = 1.75

	# Material PATUNG BATU TAMAN / MARMER TUA hangat bertekstur alami (BUKAN hijau polos!)
	var stone_statue := TrapMesh.noise_mat("dog_statue_stone", Color(0.56, 0.53, 0.47), Color(0.69, 0.65, 0.58),
		Color(0.8, 0.76, 0.68), 2.2, 3.6, 0.84, 2.8, 0.58, true)
	var stone_dark := TrapMesh.noise_mat("dog_statue_dark", Color(0.42, 0.4, 0.36), Color(0.54, 0.51, 0.45),
		Color(0.64, 0.6, 0.54), 1.8, 3.0, 0.88, 2.6, 0.55)
	var moss_hint := TrapMesh.noise_mat("dog_statue_moss", Color(0.24, 0.36, 0.17), Color(0.32, 0.44, 0.22),
		Color(0.4, 0.5, 0.26), 3.0, 4.0, 0.9, 2.0, 0.5)
	var copper_collar := TrapMesh.mat("dog_copper_collar", Color(0.68, 0.38, 0.2), 0.32, 0.78)
	var gold_bell := TrapMesh.mat("dog_gold_bell", Color(0.95, 0.78, 0.24), 0.22, 0.85)
	var eye_dark := TrapMesh.mat("dog_stone_eye", Color(0.14, 0.12, 0.1), 0.28, 0.2)

	# Alas batu berukir 2 tingkat + aksen lumut tipis di pinggir alas + cincin batas zona kejar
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

	# Root visual + body solid anti-tembus (kucing tidak bisa jalan menembus badan patung!)
	_vis = TrapMesh.pivot(self, Vector3(0, 0.18, 0), "StoneDogVis")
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

	# Hitbox gigitan depan (aktif saat CHASE)
	_hazard = make_hazard(Vector3(0.66, 0.72, 0.76), Vector3(0.0, 0.58, -0.62), _vis)

	# Partikel debu batu saat bangun & mengejar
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
	_vis.add_child(model_root)

	var body_o := Vector3(0.0, 0.42, 0.0)
	_body_pivot = TrapMesh.pivot(model_root, body_o, "BodyPivot")
	_add_part_mesh(_body_pivot, meshes["Torso"], stone_mat)

	# Kalung tembaga klasik (torus pas melingkari leher) + lonceng emas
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

	# Kepala + telinga + rahang + mata batu + tell glow menyala hangat saat aktif (mesh sudah di origin sendi!)
	var head_o: Vector3 = PART_ORIGIN["Head"]
	_head_pivot = TrapMesh.pivot(_body_pivot, head_o - body_o, "HeadPivot")
	_add_part_mesh(_head_pivot, meshes["Head"], stone_mat)
	for ear_name in ["EarL", "EarR"]:
		if meshes.has(ear_name):
			var eo: Vector3 = PART_ORIGIN[ear_name]
			var ep := TrapMesh.pivot(_head_pivot, eo - head_o, ear_name)
			_add_part_mesh(ep, meshes[ear_name], dark_stone)
	if meshes.has("Jaw"):
		var jaw_o: Vector3 = PART_ORIGIN["Jaw"]
		_jaw_pivot = TrapMesh.pivot(_head_pivot, jaw_o - head_o, "JawPivot")
		_add_part_mesh(_jaw_pivot, meshes["Jaw"], dark_stone)
	for sx in [-1.0, 1.0]:
		var eye_pos := Vector3(float(sx) * 0.05, 0.722, -0.522) - head_o
		TrapMesh.sphere(_head_pivot, eye_pos, 0.022, eye_mat, Vector3.ONE, 8)
		add_tell_glow(_head_pivot, eye_pos + Vector3(0.0, 0.0, -0.015), 0.02, Color(1.0, 0.72, 0.18))

	# Ekor batu
	if meshes.has("Tail"):
		var tail_o: Vector3 = PART_ORIGIN["Tail"]
		_tail_pivot = TrapMesh.pivot(_body_pivot, tail_o - body_o, "TailPivot")
		_add_part_mesh(_tail_pivot, meshes["Tail"], stone_mat)

	# 4 kaki berpivot agar berlari realistis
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
	_body_pivot = TrapMesh.pivot(_vis, Vector3.ZERO, "BodyPivot")
	TrapMesh.capsule(_body_pivot, Vector3(0, 0.56, 0.04), 0.24, 0.86, stone_mat, Vector3(PI * 0.5, 0, 0))
	TrapMesh.cyl(_body_pivot, Vector3(0, 0.72, -0.34), 0.22, 0.24, 0.09, collar_mat, Vector3(0.45, 0, 0), 14)
	TrapMesh.sphere(_body_pivot, Vector3(0, 0.62, -0.5), 0.07, bell_mat, Vector3.ONE, 10)
	_head_pivot = TrapMesh.pivot(_body_pivot, Vector3(0, 0.84, -0.44), "HeadPivot")
	TrapMesh.sphere(_head_pivot, Vector3(0, 0.04, 0.0), 0.25, stone_mat, Vector3(0.95, 0.92, 1.08), 12)
	TrapMesh.capsule(_head_pivot, Vector3(0, -0.02, -0.24), 0.12, 0.26, dark_stone, Vector3(PI * 0.5, 0, 0))
	for sx in [-0.12, 0.12]:
		TrapMesh.sphere(_head_pivot, Vector3(float(sx), 0.1, -0.22), 0.04, eye_mat, Vector3.ONE, 8)
		add_tell_glow(_head_pivot, Vector3(float(sx), 0.1, -0.25), 0.035, Color(1.0, 0.72, 0.18))
	_tail_pivot = TrapMesh.pivot(_body_pivot, Vector3(0, 0.68, 0.48), "TailPivot")
	TrapMesh.cyl(_tail_pivot, Vector3(0, 0.14, 0.08), 0.04, 0.06, 0.34, stone_mat, Vector3(-0.45, 0, 0), 8)
	_legs.clear()
	for lp in [Vector3(-0.18, 0.44, -0.26), Vector3(0.18, 0.44, -0.26), Vector3(-0.18, 0.44, 0.3), Vector3(0.18, 0.44, 0.3)]:
		var leg := TrapMesh.pivot(_body_pivot, lp, "Leg")
		TrapMesh.cyl(leg, Vector3(0, -0.2, 0), 0.07, 0.085, 0.42, stone_mat, Vector3.ZERO, 8)
		_legs.append(leg)


func _physics_process(delta: float) -> void:
	if _returning and phase != Phase.FROZEN:
		# Jika kucing masuk lagi ke zona kejar saat patung sedang berjalan pulang -> langsung kejar lagi!
		if _should_trigger():
			_returning = false
			_enter(Phase.COMMIT)
			return
		_process_return(delta)
		return
	super._physics_process(delta)


func _animate_stride(delta: float, rate: float, amp: float) -> void:
	_walk_t += delta * rate
	for i in range(_legs.size()):
		# Gallop/trot diagonal: FL(0)+BR(3) berpasangan, FR(1)+BL(2) berpasangan
		var ph: float = 0.0 if (i == 0 or i == 3) else PI
		_legs[i].rotation.x = sin(_walk_t + ph) * amp
	if _tail_pivot != null:
		_tail_pivot.rotation.z = sin(_walk_t * 1.35) * 0.24
	if _head_pivot != null:
		_head_pivot.rotation.x = sin(_walk_t * 0.5) * 0.06


## Membelokkan arah gerak melingkari Air Mancur & memaksa posisi world selalu di luar lingkaran Air Mancur & dalam Plaza!
func _steer_and_step(world_target: Vector3, speed: float, delta: float, turn_rate: float) -> void:
	var cur_world: Vector3 = to_global(_pos)
	var to_t := Vector2(world_target.x - cur_world.x, world_target.z - cur_world.z)
	var dist := to_t.length()
	if dist < 0.08:
		return
	var desired_dir := to_t / dist

	# Hindari lingkaran Air Mancur dengan gaya tangensial mulus agar anjing berlari mengelilingi kolam!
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

	# Ubah arah desired_dir (world) ke ruang lokal node patung agar rotasi yaw konsisten
	var local_dir_3: Vector3 = global_transform.basis.inverse() * Vector3(desired_dir.x, 0.0, desired_dir.y)
	var local_dir := Vector2(local_dir_3.x, local_dir_3.z).normalized()
	var want_yaw := atan2(-local_dir.x, -local_dir.y)
	_yaw = lerp_angle(_yaw, want_yaw, clampf(delta * turn_rate, 0.0, 1.0))
	_vis.rotation.y = _yaw

	var forward_local := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var next_local := _pos + forward_local * speed * delta
	var next_world: Vector3 = to_global(next_local)

	# Hard clamp anti-tembus: Air Mancur (push out radial) + batas Plaza + batas leash `reach`!
	var nf := Vector2(next_world.x - avoid_center.x, next_world.z - avoid_center.z)
	if nf.length() < avoid_radius:
		var nrm := nf.normalized() if nf.length() > 0.001 else Vector2(0.0, -1.0)
		next_world.x = avoid_center.x + nrm.x * avoid_radius
		next_world.z = avoid_center.z + nrm.y * avoid_radius

	next_world.x = clampf(next_world.x, bounds_min.x, bounds_max.x)
	next_world.z = clampf(next_world.z, bounds_min.y, bounds_max.y)

	next_local = to_local(next_world)
	next_local.y = 0.0
	var d_home := Vector2(next_local.x - _home_pos.x, next_local.z - _home_pos.z)
	if d_home.length() > reach:
		d_home = d_home.normalized() * reach
		next_local.x = _home_pos.x + d_home.x
		next_local.z = _home_pos.z + d_home.y
	_pos = next_local


func _process_return(delta: float) -> void:
	if _body_pivot != null:
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	if _jaw_pivot != null:
		_jaw_pivot.rotation.x = lerpf(_jaw_pivot.rotation.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
	var d := Vector2(_pos.x - _home_pos.x, _pos.z - _home_pos.z).length()
	if d > 0.18:
		_steer_and_step(to_global(_home_pos), minf(return_speed, d * 4.5), delta, 5.8)
		_animate_stride(delta, 10.5, 0.42)
		var base_y: float = lerpf(0.18, 0.0, clampf(d / 1.2, 0.0, 1.0))
		_vis.position = Vector3(_pos.x, base_y + absf(sin(_walk_t)) * 0.06, _pos.z)
	else:
		_pos = _home_pos
		_vis.position = Vector3(_home_pos.x, 0.18, _home_pos.z)
		_yaw = lerp_angle(_yaw, 0.0, clampf(delta * 6.5, 0.0, 1.0))
		_vis.rotation.y = _yaw
		for leg in _legs:
			leg.rotation.x = lerpf(leg.rotation.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		if absf(angle_difference(_yaw, 0.0)) < 0.08:
			_yaw = 0.0
			_vis.rotation.y = 0.0
			_returning = false
			_enter(Phase.IDLE)


func get_meow_point() -> Vector3:
	return _vis.global_position if is_instance_valid(_vis) else global_position


func hear_meow(from: Vector3) -> bool:
	if phase == Phase.FROZEN or _respawn_block > 0.0:
		return false
	# Saat sedang mengejar (COMMIT) atau berjalan pulang, Meong (F) langsung memancing anjing menabrak Sprinkler!
	if phase == Phase.COMMIT and is_instance_valid(sprinkler_target):
		lured = true
		lure_pos = from
		_bonked_sprinkler = false
		_target = sprinkler_target.global_position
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
	# Hanya mengejar kalau kucing berada di tanah dalam radius `reach` (di atas meja teh/bangku aman!)
	if p.global_position.y > 0.72:
		return false
	return Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < reach


func _on_windup_start() -> void:
	_growled = false
	_bonked_sprinkler = false
	_dust_burst.restart()
	_dust_burst.emitting = true


func _windup_process(_delta: float, progress: float) -> void:
	if not _growled:
		_growled = true
		AudioManager.play_at(_vis.global_position + Vector3(0, 0.7, 0), "growl", -3.5, 1.05)
	if _body_pivot != null:
		_body_pivot.rotation.z = sin(progress * 48.0) * 0.07
	if _jaw_pivot != null:
		_jaw_pivot.rotation.x = deg_to_rad(lerpf(0.0, 26.0, progress))
	if _tail_pivot != null:
		_tail_pivot.rotation.z = sin(progress * 38.0) * 0.3


func _on_fake() -> void:
	if _body_pivot != null:
		_body_pivot.rotation = Vector3.ZERO
	if _jaw_pivot != null:
		_jaw_pivot.rotation.x = 0.0


func _on_commit_start() -> void:
	if _body_pivot != null:
		_body_pivot.rotation = Vector3.ZERO
	if lured and is_instance_valid(sprinkler_target):
		_target = sprinkler_target.global_position
	else:
		var p := get_player()
		_target = p.global_position if p != null else global_position
	set_hazard(_hazard, true)


## AI Kejar Kontinu ala Roomba Zona 3 — TIDAK berhenti-berhenti selama kucing masih di tanah dalam zona kejar!
func _commit_process(delta: float, _t: float) -> bool:
	if lured and is_instance_valid(sprinkler_target):
		_target = sprinkler_target.global_position
	else:
		var p := get_player()
		if p == null or p.get("is_dead") == true:
			return true
		var pd := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		if pd > reach + 0.85 or p.global_position.y > 0.78:
			return true
		_target = p.global_position

	_steer_and_step(_target, chase_speed, delta, turn_smoothing)
	_animate_stride(delta, 15.0, 0.58)
	if _jaw_pivot != null:
		_jaw_pivot.rotation.x = deg_to_rad(18.0 + absf(sin(_walk_t * 1.2)) * 14.0)
	var d_home_len: float = Vector2(_pos.x - _home_pos.x, _pos.z - _home_pos.z).length()
	var base_y: float = lerpf(0.18, 0.0, clampf(d_home_len / 1.2, 0.0, 1.0))
	_vis.position = Vector3(_pos.x, base_y + absf(sin(_walk_t)) * 0.1, _pos.z)
	if _body_pivot != null:
		_body_pivot.rotation.x = sin(_walk_t) * 0.08

	# Sebab-Akibat 2: menabrak pipa Sprinkler -> air mancur mini aman 3 detik!
	if lured and is_instance_valid(sprinkler_target) and not _bonked_sprinkler:
		var sd := Vector2(
			_vis.global_position.x - sprinkler_target.global_position.x,
			_vis.global_position.z - sprinkler_target.global_position.z
		).length()
		if sd < 1.45:
			_bonked_sprinkler = true
			if sprinkler_target.has_method("jam_upward"):
				sprinkler_target.call("jam_upward", 3.0)
			_dust_burst.restart()
			_dust_burst.emitting = true
			say(punchline, Color(0.95, 0.9, 0.6), 1.6)
			return true

	return false


func _on_recovery_start() -> void:
	set_hazard(_hazard, false)
	if _jaw_pivot != null:
		_jaw_pivot.rotation.x = 0.0
	if _body_pivot != null:
		var tw := create_tween()
		tw.tween_property(_body_pivot, "rotation:z", 0.18, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_body_pivot, "rotation:z", 0.0, 0.25)
	_dust_burst.restart()
	_dust_burst.emitting = true


func _on_reset() -> void:
	# Jangan teleport saat selesai kejar normal — berjalan kaki memutar balik ke alas batu!
	if _pos.distance_to(_home_pos) > 0.25 and _respawn_block <= 0.0:
		_returning = true
	else:
		_returning = false
		_pos = _home_pos
		_vis.position = Vector3(_home_pos.x, 0.18, _home_pos.z)
		_vis.rotation.y = 0.0
		_yaw = 0.0
		if _body_pivot != null:
			_body_pivot.rotation = Vector3.ZERO
		if _jaw_pivot != null:
			_jaw_pivot.rotation.x = 0.0
		for leg in _legs:
			leg.rotation.x = 0.0


func get_kill_focus() -> Vector3:
	return _vis.global_position + Vector3(0.0, 0.72, 0.0)
