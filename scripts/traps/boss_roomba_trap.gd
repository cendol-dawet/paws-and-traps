extends Node3D
const LevelPropKit = preload("res://scripts/level_prop_kit.gd")
## Bos Akhir Zona 3: "ROOMBA RAJA" Pembawa Kardus RUMAH MEONG!
## Roomba jumbo hitam-emas bermahkota yang menggendong kardus finish di punggungnya.
## 3 Pola Serangan Adil (Tell diegetik >= 0.75 dtk):
##   0: Seruduk Lurus (Charge Dash) — pancing menabrak dinding/pilar/perabot 3 kali!
##   1: Putaran Sikat Lebar (Wide Brush Spin) — sapuan di tempat + dorongan angin
##   2: Kejar Pendek lalu Rem Mendadak (Short Chase + Brake)
## Meong (F / Klik Kanan) langsung memancing Roomba Raja melakukan Seruduk Lurus ke arah sumber suara!
## Tabrakan ke-3: Roomba Raja pusing permanen (bintang berputar), mahkota jatuh, dan kardus RUMAH MEONG
## terlempar mendarat rapi ke lantai ruangan (mengaktifkan FinishBox)!

enum BossState { IDLE, WINDUP, CHARGE, SPIN_ATTACK, SHORT_CHASE, STUNNED, RECOVERY, DEFEATED, FROZEN }

@export var finish_box_path: NodePath = NodePath("")
## Batas dalam arena Ruang Keluarga Akhir (dunia XZ) agar bos tidak pernah keluar ruangan
@export var arena_min: Vector2 = Vector2(-8.2, -61.2)
@export var arena_max: Vector2 = Vector2(8.2, -45.8)
@export var box_land_pos: Vector3 = Vector3(0.0, 0.03, -54.5)

const BONKS_TO_DEFEAT: int = 3
const CHARGE_SPEED: float = 11.2
const CHASE_SPEED: float = 4.6
const WINDUP_DUR: float = 0.80

var state: BossState = BossState.IDLE
var bonk_count: int = 0
var _pattern_idx: int = 0
var _state_t: float = 0.0
var _home_pos: Vector3 = Vector3.ZERO
var _charge_dir: Vector3 = Vector3.FORWARD
var _charge_traveled: float = 0.0
var _lured_pos: Vector3 = Vector3.ZERO
var _has_lure: bool = false
var _respawn_block: float = 0.0
var _pulse_phase: float = 0.0
var _player: Node3D

var _carrier: Node3D
var _visual: Node3D
var _crown_pivot: Node3D
var _carried_box: Node3D
var _brushes: Array[Node3D] = []
var _stars_pivot: Node3D
var _smoke_particles: CPUParticles3D
var _spark_particles: CPUParticles3D
var _spin_ring: MeshInstance3D
var _bumper_mat: StandardMaterial3D
var _led_mat: StandardMaterial3D
var _hitbox: Area3D
var _spin_area: Area3D

var phase: int = 0 # kompatibilitas inspeksi grup traps


func _ready() -> void:
	add_to_group("traps")
	add_to_group("boss_roomba")
	_home_pos = global_position
	_build_boss_visual()
	_build_areas()
	GameManager.player_respawned.connect(_on_player_respawned)


func _build_boss_visual() -> void:
	_carrier = TrapMesh.pivot(self, Vector3.ZERO, "BossCarrier")
	_visual = TrapMesh.pivot(_carrier, Vector3.ZERO, "VisualDisc")

	var black_shell := DangerLook.body_material(Color(0.08, 0.08, 0.10), 0.22, 0.25, 0.7)
	var gold := LevelPropKit.get_mat(Color(0.95, 0.76, 0.22), 0.20, 0.92)
	var gold_dark := LevelPropKit.get_mat(Color(0.76, 0.56, 0.14), 0.30, 0.85)
	_bumper_mat = DangerLook.make_material(0.45)

	# Piringan jumbo radius 1.15 m
	TrapMesh.cyl(_visual, Vector3(0, 0.16, 0), 1.12, 1.16, 0.30, black_shell, Vector3.ZERO, 28)
	# Lis emas mewah bertingkat di bagian atas
	var ring_m := TorusMesh.new()
	ring_m.inner_radius = 0.92
	ring_m.outer_radius = 1.12
	ring_m.material = gold
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = ring_m
	ring_mi.position.y = 0.31
	ring_mi.scale = Vector3(1.0, 0.55, 1.0)
	_visual.add_child(ring_mi)

	# Bumper merah menyala sekeliling
	var bmp_m := TorusMesh.new()
	bmp_m.inner_radius = 1.08
	bmp_m.outer_radius = 1.22
	bmp_m.material = _bumper_mat
	var bmp_mi := MeshInstance3D.new()
	bmp_mi.mesh = bmp_m
	bmp_mi.position.y = 0.14
	bmp_mi.scale = Vector3(1.0, 1.35, 1.0)
	_visual.add_child(bmp_mi)

	# Visor mata LED di bagian depan (-Z lokal)
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(1.0, 0.75, 0.15)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(1.0, 0.72, 0.12)
	_led_mat.emission_energy_multiplier = 2.0
	TrapMesh.box(_visual, Vector3(0.0, 0.24, -1.06), Vector3(0.76, 0.12, 0.14), _led_mat)

	# 3 sikat samping emas berputar
	for sx in [-0.78, 0.78]:
		var bp := TrapMesh.pivot(_visual, Vector3(sx, 0.04, -0.78), "SideBrush")
		for i in range(4):
			var a := TAU * float(i) / 4.0
			var arm := TrapMesh.box(bp, Vector3(cos(a) * 0.22, 0.0, sin(a) * 0.22), Vector3(0.46, 0.025, 0.045), gold_dark)
			arm.rotation.y = -a
		_brushes.append(bp)

	# Mahkota emas Raja di depan atas
	_crown_pivot = TrapMesh.pivot(_visual, Vector3(0.0, 0.34, -0.62), "RoyalCrown")
	TrapMesh.cyl(_crown_pivot, Vector3(0, 0.10, 0), 0.28, 0.25, 0.18, gold, Vector3.ZERO, 12)
	for i in range(5):
		var a := TAU * float(i) / 5.0
		var spike := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.01
		cm.bottom_radius = 0.065
		cm.height = 0.22
		cm.material = gold
		spike.mesh = cm
		spike.position = Vector3(cos(a) * 0.22, 0.25, sin(a) * 0.22)
		_crown_pivot.add_child(spike)
		# Permata merah kecil di ujung mahkota
		TrapMesh.sphere(_crown_pivot, Vector3(cos(a) * 0.22, 0.35, sin(a) * 0.22), 0.032, _bumper_mat, Vector3.ONE, 8)

	# Kardus RUMAH MEONG yang digendong di punggung Roomba Raja!
	_carried_box = TrapMesh.pivot(_visual, Vector3(0.0, 0.36, 0.12), "CarriedBox")
	var cb_mat := SoftShapes.plain(Color(0.76, 0.56, 0.34), 0.88)
	var cb_dark := SoftShapes.plain(Color(0.58, 0.40, 0.22), 0.9)
	TrapMesh.box(_carried_box, Vector3(0, 0.05, 0), Vector3(1.24, 0.08, 1.24), cb_dark)
	TrapMesh.box(_carried_box, Vector3(0, 0.36, 0.60), Vector3(1.24, 0.58, 0.07), cb_mat)
	TrapMesh.box(_carried_box, Vector3(0, 0.36, -0.60), Vector3(1.24, 0.58, 0.07), cb_mat)
	TrapMesh.box(_carried_box, Vector3(-0.60, 0.36, 0), Vector3(0.07, 0.58, 1.24), cb_mat)
	TrapMesh.box(_carried_box, Vector3(0.60, 0.36, 0), Vector3(0.07, 0.58, 1.24), cb_mat)
	# Selimut rajut lembut mengintip di dalam kardus
	TrapMesh.box(_carried_box, Vector3(0, 0.24, 0), Vector3(1.06, 0.28, 1.06), SoftShapes.fabric(Color(0.9, 0.62, 0.5), 0.35))
	for sz in [1.0, -1.0]:
		var lbl := Label3D.new()
		lbl.text = "RUMAH\nMEONG"
		lbl.font_size = 42
		lbl.pixel_size = 0.0044
		lbl.modulate = Color(0.24, 0.14, 0.07)
		lbl.outline_size = 0
		lbl.position = Vector3(0.0, 0.38, 0.65 * float(sz))
		lbl.rotation_degrees.y = 0.0 if float(sz) > 0.0 else 180.0
		_carried_box.add_child(lbl)

	# Cincin lantai saat Putaran Sikat Lebar
	_spin_ring = MeshInstance3D.new()
	var srm := TorusMesh.new()
	srm.inner_radius = 2.35
	srm.outer_radius = 2.62
	var srmat := StandardMaterial3D.new()
	srmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	srmat.albedo_color = Color(1.0, 0.32, 0.18, 0.65)
	srmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	srm.material = srmat
	_spin_ring.mesh = srm
	_spin_ring.scale = Vector3(1.0, 0.12, 1.0)
	_spin_ring.position.y = 0.08
	_spin_ring.visible = false
	_carrier.add_child(_spin_ring)

	# Bintang pusing di atas kepala
	_stars_pivot = TrapMesh.pivot(_carrier, Vector3(0.0, 1.45, 0.0), "DizzyStars")
	_stars_pivot.visible = false
	var st_mat := StandardMaterial3D.new()
	st_mat.albedo_color = Color(1.0, 0.90, 0.2)
	st_mat.emission_enabled = true
	st_mat.emission = Color(1.0, 0.85, 0.15)
	st_mat.emission_energy_multiplier = 2.4
	for i in range(5):
		var a := TAU * float(i) / 5.0
		TrapMesh.sphere(_stars_pivot, Vector3(cos(a) * 0.72, 0.0, sin(a) * 0.72), 0.10, st_mat, Vector3.ONE, 8)

	# Asap kerusakan (aktif setelah bonk 1+)
	_smoke_particles = CPUParticles3D.new()
	_smoke_particles.position = Vector3(0.0, 0.52, 0.0)
	_smoke_particles.amount = 18
	_smoke_particles.lifetime = 0.9
	_smoke_particles.emitting = false
	var smm := SphereMesh.new()
	smm.radius = 0.14
	smm.height = 0.28
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.28, 0.26, 0.26, 0.65)
	smm.material = smat
	_smoke_particles.mesh = smm
	_smoke_particles.direction = Vector3(0, 1, 0)
	_smoke_particles.spread = 32.0
	_smoke_particles.initial_velocity_min = 1.0
	_smoke_particles.initial_velocity_max = 2.4
	_smoke_particles.gravity = Vector3(0, 0.6, 0)
	_carrier.add_child(_smoke_particles)

	# Percikan api tabrakan
	_spark_particles = CPUParticles3D.new()
	_spark_particles.position = Vector3(0.0, 0.45, 0.0)
	_spark_particles.one_shot = true
	_spark_particles.explosiveness = 0.92
	_spark_particles.amount = 24
	_spark_particles.lifetime = 0.55
	_spark_particles.emitting = false
	var spm := BoxMesh.new()
	spm.size = Vector3(0.1, 0.1, 0.1)
	spm.material = st_mat
	_spark_particles.mesh = spm
	_spark_particles.direction = Vector3(0, 1, 0)
	_spark_particles.spread = 75.0
	_spark_particles.initial_velocity_min = 3.5
	_spark_particles.initial_velocity_max = 7.5
	_spark_particles.gravity = Vector3(0, -10.0, 0)
	_carrier.add_child(_spark_particles)


func _build_areas() -> void:
	_hitbox = Area3D.new()
	_hitbox.name = "BossHitbox"
	_hitbox.monitorable = false
	var hcs := CollisionShape3D.new()
	var hsh := CylinderShape3D.new()
	hsh.radius = 1.10
	hsh.height = 0.68
	hcs.shape = hsh
	hcs.position = Vector3(0.0, 0.34, 0.0)
	_hitbox.add_child(hcs)
	_carrier.add_child(_hitbox)

	_spin_area = Area3D.new()
	_spin_area.name = "SpinSweepArea"
	_spin_area.monitorable = false
	var scs := CollisionShape3D.new()
	var ssh := CylinderShape3D.new()
	ssh.radius = 2.55
	ssh.height = 0.72
	scs.shape = ssh
	scs.position = Vector3(0.0, 0.36, 0.0)
	_spin_area.add_child(scs)
	_carrier.add_child(_spin_area)


func _get_player() -> Node3D:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player


func get_meow_point() -> Vector3:
	return _carrier.global_position if _carrier != null else global_position


func get_death_caption() -> String:
	return "Dilindas Roomba Raja! Pancing dia nabrak tembok 3 kali, Pus!"


func get_kill_focus() -> Vector3:
	return (_carrier.global_position if _carrier != null else global_position) + Vector3(0.0, 0.85, 0.0)


## Meong (F / Klik Kanan) langsung memancing Roomba Raja melakukan Seruduk Lurus ke arah suara kucing!
func hear_meow(from: Vector3) -> bool:
	if state == BossState.DEFEATED or state == BossState.FROZEN or state == BossState.STUNNED:
		return false
	if _respawn_block > 0.0:
		return false
	if from.distance_to(_carrier.global_position) > 13.5:
		return false
	_has_lure = true
	_lured_pos = from
	_pattern_idx = 0
	if state == BossState.IDLE or state == BossState.RECOVERY:
		_enter_windup()
	TrapRhythm.float_text(_carrier, Vector3(0, 1.7, 0), "BIP! Terpancing Meong!", Color(1.0, 0.86, 0.3), 1.2)
	return true


func _process(delta: float) -> void:
	if _bumper_mat == null:
		return
	var u := 0.2
	if state == BossState.WINDUP:
		u = 0.92
	elif state == BossState.CHARGE or state == BossState.SPIN_ATTACK or state == BossState.SHORT_CHASE:
		u = 1.0
	_pulse_phase = DangerLook.pulse(_bumper_mat, _pulse_phase, delta, u)
	var bspeed := 30.0 if state == BossState.SPIN_ATTACK else (16.0 if state == BossState.CHARGE else 8.0)
	if state == BossState.DEFEATED or state == BossState.STUNNED:
		bspeed = 1.5
	for bp in _brushes:
		bp.rotation.y += delta * bspeed
	if _stars_pivot != null and _stars_pivot.visible:
		_stars_pivot.rotation.y += delta * 5.8


func _physics_process(delta: float) -> void:
	if state == BossState.FROZEN:
		return
	_state_t += delta
	_respawn_block = maxf(_respawn_block - delta, 0.0)

	if state == BossState.DEFEATED:
		_visual.rotation.y += delta * 3.4
		_visual.rotation.z = sin(_state_t * 6.5) * 0.09
		return

	var p := _get_player()
	var player_in_room: bool = (
		p != null
		and p.get("is_dead") != true
		and p.global_position.x > arena_min.x - 2.6
		and p.global_position.x < arena_max.x + 2.6
		and p.global_position.z > arena_min.y - 3.2
		and p.global_position.z < arena_max.y + 3.2
	)

	match state:
		BossState.IDLE:
			_set_led(Color(0.25, 1.0, 0.45), 1.4)
			_visual.rotation.y += delta * 1.4
			if player_in_room and _respawn_block <= 0.0:
				_enter_windup()

		BossState.WINDUP:
			var prog := clampf(_state_t / WINDUP_DUR, 0.0, 1.0)
			var blink := 1.0 if fmod(_state_t, 0.14) < 0.08 else 0.3
			var col := Color(1.0, 0.14, 0.1) if _pattern_idx == 0 else (Color(1.0, 0.65, 0.1) if _pattern_idx == 1 else Color(1.0, 0.35, 0.15))
			_set_led(col, 2.8 * blink)

			var target := _lured_pos if _has_lure else (p.global_position if p != null else _carrier.global_position)
			var to_t := target - _carrier.global_position
			to_t.y = 0.0
			if to_t.length_squared() > 0.05:
				_charge_dir = to_t.normalized()
				var yaw := atan2(-_charge_dir.x, -_charge_dir.z)
				_visual.rotation.y = lerp_angle(_visual.rotation.y, yaw, delta * 10.0)

			if _pattern_idx == 0:
				# Seruduk Lurus tell: mundur pelan & bergetar
				_visual.position = Vector3(sin(prog * 55.0) * 0.05, 0.0, 0.25 * prog)
			elif _pattern_idx == 1:
				# Putaran Sikat Lebar tell: cincin peringatan lantai berdenyut
				_spin_ring.visible = true
				_spin_ring.scale = Vector3.ONE * lerpf(0.55, 1.0, prog)
				_spin_ring.scale.y = 0.12
				_visual.rotation.y += delta * 12.0 * prog
			else:
				_visual.position.x = sin(prog * 48.0) * 0.04

			if _state_t >= WINDUP_DUR:
				_visual.position = Vector3.ZERO
				_start_attack_pattern()

		BossState.CHARGE:
			_set_led(Color(1.0, 0.08, 0.08), 3.2)
			var step := CHARGE_SPEED * delta
			var next_pos := _carrier.global_position + _charge_dir * step
			_charge_traveled += step

			# Cek tabrakan dinding arena atau perabot solid!
			var bonked := _check_obstacle_hit(_carrier.global_position, next_pos)
			if bonked:
				_on_boss_bonked()
				return
			_carrier.global_position = next_pos
			_check_player_hit()
			if _charge_traveled >= 15.0 or _state_t >= 1.85:
				_enter_recovery()

		BossState.SPIN_ATTACK:
			_set_led(Color(1.0, 0.62, 0.1), 2.8)
			_spin_ring.visible = true
			_visual.rotation.y += delta * 20.0
			# Dorong kucing keluar di cincin sikat lebar + kena jika menyentuh bumper inti
			for body in _spin_area.get_overlapping_bodies():
				if _is_player(body) and body.has_method("apply_push"):
					var away := body.global_position - _carrier.global_position
					away.y = 0.0
					if away.length_squared() > 0.01:
						body.call("apply_push", away.normalized() * 11.5)
			_check_player_hit()
			if _state_t >= 1.35:
				_spin_ring.visible = false
				_enter_recovery()

		BossState.SHORT_CHASE:
			_set_led(Color(1.0, 0.2, 0.12), 2.6)
			if p != null and p.get("is_dead") != true:
				var to_p := p.global_position - _carrier.global_position
				to_p.y = 0.0
				if to_p.length_squared() > 0.08:
					_charge_dir = _charge_dir.lerp(to_p.normalized(), clampf(delta * 3.8, 0.0, 1.0)).normalized()
					var cand := _carrier.global_position + _charge_dir * CHASE_SPEED * delta
					cand.x = clampf(cand.x, arena_min.x, arena_max.x)
					cand.z = clampf(cand.z, arena_min.y, arena_max.y)
					_carrier.global_position = cand
					var yaw := atan2(-_charge_dir.x, -_charge_dir.z)
					_visual.rotation.y = lerp_angle(_visual.rotation.y, yaw, delta * 8.0)
			_check_player_hit()
			if _state_t >= 1.75:
				AudioManager.play_at(_carrier.global_position, "tire_screech", -5.0, 1.15, 18.0)
				_enter_recovery()

		BossState.STUNNED:
			_set_led(Color(0.35, 0.72, 1.0), 1.8)
			_visual.rotation.y += delta * 5.2
			_visual.rotation.z = sin(_state_t * 14.0) * 0.12
			if _state_t >= 1.8:
				_visual.rotation.z = 0.0
				_stars_pivot.visible = false
				_enter_recovery()

		BossState.RECOVERY:
			_set_led(Color(1.0, 0.78, 0.2), 1.2)
			if _state_t >= 1.15:
				_has_lure = false
				_pattern_idx = (_pattern_idx + 1) % 3
				state = BossState.IDLE
				_state_t = 0.0


func _enter_windup() -> void:
	state = BossState.WINDUP
	_state_t = 0.0
	AudioManager.play_at(_carrier.global_position, "beep", -2.0, 0.95, 22.0)
	if _pattern_idx == 0:
		AudioManager.play_at(_carrier.global_position, "car_rev", -4.0, 1.1, 20.0)


func _start_attack_pattern() -> void:
	_state_t = 0.0
	if _pattern_idx == 0:
		state = BossState.CHARGE
		_charge_traveled = 0.0
		AudioManager.play_at(_carrier.global_position, "whoosh", -2.5, 0.9, 20.0)
	elif _pattern_idx == 1:
		state = BossState.SPIN_ATTACK
		AudioManager.play_at(_carrier.global_position, "whoosh", -3.0, 1.35, 20.0)
	else:
		state = BossState.SHORT_CHASE


func _enter_recovery() -> void:
	state = BossState.RECOVERY
	_state_t = 0.0
	_spin_ring.visible = false


func _check_obstacle_hit(from_pos: Vector3, to_pos: Vector3) -> bool:
	# 1. Batas dinding Ruang Keluarga Akhir
	if to_pos.x <= arena_min.x or to_pos.x >= arena_max.x or to_pos.z <= arena_min.y or to_pos.z >= arena_max.y:
		return true
	# 2. Raycast ke perabot / tembok solid di depan bumper Roomba Raja
	var space := get_world_3d().direct_space_state
	if space != null:
		var ray_from := from_pos + Vector3(0.0, 0.45, 0.0)
		var ray_to := to_pos + _charge_dir * 1.18 + Vector3(0.0, 0.45, 0.0)
		var q := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
		q.collision_mask = 1
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var col: Object = hit.get("collider")
			if col is StaticBody3D and not String((col as Node).name).contains("Floor"):
				return true
	return false


func _on_boss_bonked() -> void:
	# Pukul mundur sedikit dari dinding agar tidak menempel
	_carrier.global_position -= _charge_dir * 0.45
	_carrier.global_position.x = clampf(_carrier.global_position.x, arena_min.x + 0.3, arena_max.x - 0.3)
	_carrier.global_position.z = clampf(_carrier.global_position.z, arena_min.y + 0.3, arena_max.y - 0.3)
	_spin_ring.visible = false
	bonk_count += 1
	AudioManager.play_roomba_bonk(_carrier.global_position)
	_spark_particles.restart()
	_spark_particles.emitting = true
	_smoke_particles.emitting = true

	var p := _get_player()
	if p != null and p.has_method("shake_commit"):
		p.call("shake_commit", _carrier.global_position)

	if bonk_count == 1:
		_crown_pivot.rotation_degrees = Vector3(0, 0, 18.0)
		TrapRhythm.float_text(_carrier, Vector3(0, 1.85, 0), "BONK! (1/3) Aduh kepalaku!", Color(1.0, 0.9, 0.35), 2.0)
		state = BossState.STUNNED
		_state_t = 0.0
		_stars_pivot.visible = true
	elif bonk_count == 2:
		_crown_pivot.rotation_degrees = Vector3(14.0, 0, -28.0)
		_smoke_particles.amount = 28
		TrapRhythm.float_text(_carrier, Vector3(0, 1.85, 0), "BONK! (2/3) Mahkota miring! 1 lagi!", Color(1.0, 0.72, 0.25), 2.2)
		state = BossState.STUNNED
		_state_t = 0.0
		_stars_pivot.visible = true
	else:
		_defeat_boss()


## Dapat dipanggil uji headless maupun tabrakan ke-3: jatuhkan kardus RUMAH MEONG & aktifkan FinishBox!
func _defeat_boss() -> void:
	state = BossState.DEFEATED
	_state_t = 0.0
	_stars_pivot.visible = true
	_set_led(Color(0.35, 0.72, 1.0), 1.5)
	TrapRhythm.float_text(_carrier, Vector3(0, 2.0, 0), "K.O.! (3/3) KARDUSNYA JATUH!", Color(0.55, 1.0, 0.45), 2.6)
	AudioManager.play_troll()

	# Mahkota jatuh ke samping Roomba Raja
	var crown_tw := create_tween()
	crown_tw.set_parallel(true)
	crown_tw.tween_property(_crown_pivot, "position", Vector3(1.1, 0.14, -0.9), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	crown_tw.tween_property(_crown_pivot, "rotation_degrees", Vector3(72.0, 45.0, 110.0), 0.42)

	# Animasi lempar kardus ke lantai lalu serahkan ke FinishBox asli!
	var start_w := _carried_box.global_position
	_carried_box.visible = false
	var fb := _get_finish_box()
	if fb != null and fb.has_method("activate_from_boss"):
		fb.call("activate_from_boss", start_w, box_land_pos)


func _get_finish_box() -> Node3D:
	if finish_box_path != NodePath("") and has_node(finish_box_path):
		return get_node(finish_box_path) as Node3D
	var scene := get_tree().current_scene
	if scene != null:
		return scene.get_node_or_null("FinishBox") as Node3D
	return null


func _check_player_hit() -> void:
	if state == BossState.DEFEATED or state == BossState.FROZEN or state == BossState.STUNNED:
		return
	for body in _hitbox.get_overlapping_bodies():
		if _is_player(body):
			# Berdiri di atas ottoman/perabot (y >= 0.44 di atas bos) tetap aman!
			if body.global_position.y - _carrier.global_position.y < 0.46:
				if body.get("is_dead") != true and body.get("controls_locked") != true:
					if body.has_method("set_killer"):
						body.call("set_killer", self)
					var away := body.global_position - _carrier.global_position
					away.y = 0.0
					var dir := away.normalized() if away.length_squared() > 0.01 else Vector3.BACK
					body.call("hit_by_trap", dir)
				return


func _set_led(col: Color, energy: float) -> void:
	if _led_mat == null:
		return
	_led_mat.albedo_color = col
	_led_mat.emission = col
	_led_mat.emission_energy_multiplier = energy


func freeze_trap() -> void:
	state = BossState.FROZEN
	_spin_ring.visible = false


func _on_player_respawned(_p: Node3D) -> void:
	if state == BossState.FROZEN or state == BossState.DEFEATED:
		return
	bonk_count = 0
	_pattern_idx = 0
	_has_lure = false
	state = BossState.IDLE
	_state_t = 0.0
	_respawn_block = 1.2
	_carrier.global_position = _home_pos
	_visual.position = Vector3.ZERO
	_visual.rotation = Vector3.ZERO
	_crown_pivot.position = Vector3(0.0, 0.34, -0.62)
	_crown_pivot.rotation = Vector3.ZERO
	_carried_box.visible = true
	_stars_pivot.visible = false
	_smoke_particles.emitting = false
	_spin_ring.visible = false


func _is_player(body: Node) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
