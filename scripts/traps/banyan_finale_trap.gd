extends Node3D
## Beringin Purba (Zone 2, Babak 6 Final — tajuk pohon realistis NatureKit + 2 sulur rambat berayun
## KONTINU bolak-balik seperti pendulum tanpa jeda diam + Gelombang Akar + Lonceng Angin!).
## 1. Tajuk Beringin Realistis: batang kolosal + akar banir + akar gantung + gugus tajuk 3D asli NatureKit.
## 2. Gelombang Akar Menjalar (Root Wave): retakan tanah menyala hangat (tell 0,8 dtk) lalu lengkungan akar
##    mencuat bergelombang menyapu Paruh A & Paruh B (bisa dilompati Space atau lewat celah aman).
## 3. Sulur Rambat Pendulum Kontinu (Sweeping Vine): 2 sulur berkayu berdaun & berbunga rambat yang terus
##    berayun bolak-balik setiap saat seperti pendulum alami (berhenti 2,5 dtk hanya saat Lonceng Angin F!).
## 4. Gag Penutup: saat kucing sampai depan pintu Mansion, dahan gag melambai usil di belakang ekor!

const NatureKit := preload("res://scripts/visual/nature_kit.gd")
const DecorTree := preload("res://scripts/visual/decor_tree.gd")

const WAVE_CYCLE: float = 3.9
const TELL_TIME: float = 0.8
const COMMIT_TIME: float = 0.44
const VINE_SPEED: float = 2.05
const VINE_MAX_ANGLE: float = 0.84

@export var active_z_near: float = -70.5
@export var gag_local_z: float = -18.8
@export var death_caption: String = "Sulur & akar Beringin Tua nggak suka tamu."

var phase: int = 0  # 7 = beku
var _frozen: bool = false
var _bowed: bool = false
var _swung_gag: bool = false
var _stun_timer: float = 0.0
var _wave_t: float = 0.0
var _vine_t: float = 0.0
var _wave_rows: Array[Dictionary] = []
var _vines: Array[Dictionary] = []
var _gag_bough: Node3D
var _player: Node3D


func _ready() -> void:
	add_to_group("traps")
	_build_banyan_tree()
	_build_root_waves()
	_build_sweeping_vines()
	GameManager.player_respawned.connect(_on_player_respawned)


func _build_banyan_tree() -> void:
	var bark := TrapMesh.noise_mat("banyan_bark", Color(0.22, 0.15, 0.09), Color(0.35, 0.24, 0.15),
		Color(0.46, 0.33, 0.21), 1.2, 3.0, 0.92, 3.2, 0.75)

	# Batang kolosal + 8 akar banir besar + 12 akar gantung melengkung (semua menapak tanah y = 0!)
	TrapMesh.cyl(self, Vector3(0.0, 4.4, 0.0), 1.35, 2.25, 8.8, bark, Vector3.ZERO, 14)
	for i in range(8):
		var a: float = TAU * float(i) / 8.0
		TrapMesh.cyl(self, Vector3(cos(a) * 2.0, 1.2, sin(a) * 2.0), 0.24, 0.52, 2.8, bark, Vector3(sin(a) * 0.45, 0, -cos(a) * 0.45), 8)
	for i in range(12):
		var a: float = TAU * float(i) / 12.0
		var r: float = 2.4 + float(i % 2) * 0.95
		TrapMesh.cyl(self, Vector3(cos(a) * r, 3.6, sin(a) * r), 0.06, 0.12, 7.2, bark, Vector3(sin(a) * 0.07, 0, -cos(a) * 0.07), 7)

	# Rumpun pohon beringin raksasa 3D asli NatureKit — SEMUA berakar kokoh di tanah y = 0 (NOL batang melayang!)
	var h1: float = maxf(NatureKit.mesh_height("quat_CommonTree_1"), 1.0)
	var h3: float = maxf(NatureKit.mesh_height("quat_CommonTree_3"), 1.0)
	var grove_specs := [
		["quat_CommonTree_3", Vector3(-0.2, 0.0, 0.0), 13.8 / h3, 0.3],
		["quat_CommonTree_1", Vector3(-1.8, 0.0, -5.8), 11.8 / h1, 1.5],
		["quat_CommonTree_3", Vector3(-1.6, 0.0, 6.2), 12.2 / h3, 2.8],
		["quat_CommonTree_1", Vector3(-2.4, 0.0, -11.5), 11.2 / h1, 3.9],
		["quat_CommonTree_3", Vector3(-2.8, 0.0, 11.8), 10.6 / h3, 5.0],
		["quat_CommonTree_1", Vector3(11.4, 0.0, -2.5), 11.5 / h1, 0.9],
		["quat_CommonTree_3", Vector3(11.6, 0.0, 8.5), 10.8 / h3, 2.2],
		["quat_CommonTree_1", Vector3(11.4, 0.0, -12.5), 10.5 / h1, 4.4],
	]
	for gs in grove_specs:
		var m := NatureKit.make_model(str(gs[0]), float(gs[2]), float(gs[3]), true)
		m.position = gs[1]
		add_child(m)

	# 2 dahan penopang tinggi untuk sulur pendulum (membentang rapi di y = 6.5 dari pohon kiri ke pohon kanan)
	for wz in [-76.8, -95.6]:
		var lz: float = float(wz) - (-87.5)
		TrapMesh.cyl(self, Vector3(5.6, 6.55, lz), 0.16, 0.22, 13.2, bark, Vector3(0.0, 0.0, PI * 0.5), 8)

	# Batang samping di balik pagar kiri teras + Dahan Gag organik (berdaun NatureKit, menapak di y = 0!)
	var side_tree := NatureKit.make_model("quat_CommonTree_1", 7.8 / h1, 2.1, true)
	side_tree.position = Vector3(-0.6, 0.0, gag_local_z)
	add_child(side_tree)
	_gag_bough = TrapMesh.pivot(self, Vector3(-0.2, 4.78, gag_local_z), "GagBough")
	TrapMesh.cyl(_gag_bough, Vector3(2.85, 0.22, 0.0), 0.12, 0.24, 5.8, bark, Vector3(0.0, 0.0, -1.5), 10)
	var ph: float = maxf(NatureKit.mesh_height("quat_Plant_1"), 0.2)
	for gx in [4.2, 5.1, 5.65]:
		var sprig := NatureKit.make_model("quat_Plant_1", 1.15 / ph, float(gx) * 1.3, false)
		sprig.position = Vector3(float(gx), 0.25, 0.0)
		_gag_bough.add_child(sprig)


func _build_root_waves() -> void:
	# 6 baris gelombang akar organik (3 di Paruh A, 3 di Paruh B), tiap baris punya celah aman bergantian
	var bark := TrapMesh.noise_mat("wave_root_bark", Color(0.24, 0.14, 0.08), Color(0.38, 0.23, 0.13),
		Color(0.5, 0.32, 0.18), 1.6, 3.0, 0.9, 3.0, 0.72)
	var moss := DecorTree._core_leaf_mat(0)
	var rows := [
		[-82.8, -1.9, 0.0],
		[-78.8, 1.9, 0.52],
		[-74.8, 0.0, 1.04],
		[-101.6, 1.9, 1.55],
		[-97.6, -1.9, 2.07],
		[-93.6, 0.0, 2.59],
	]
	for rd in rows:
		var wz: float = float(rd[0])
		var gap_x: float = float(rd[1])
		var delay: float = float(rd[2])
		var local_p := Vector3(5.8, 0.0, wz - (-87.5))

		var row_root := Node3D.new()
		row_root.position = local_p
		add_child(row_root)

		var glow_mat := StandardMaterial3D.new()
		glow_mat.albedo_color = Color(0.35, 0.2, 0.1)
		glow_mat.emission_enabled = true
		glow_mat.emission = Color(1.0, 0.58, 0.18)
		glow_mat.emission_energy_multiplier = 0.0
		glow_mat.roughness = 0.92

		var arch_pivot := TrapMesh.pivot(row_root, Vector3(0.0, -0.95, 0.0), "RootArchRow")
		arch_pivot.visible = false
		for seg_x in [-2.1, 0.0, 2.1]:
			if absf(float(seg_x) - gap_x) < 0.8:
				continue
			var cm := TrapMesh.box(row_root, Vector3(float(seg_x), 0.018, 0.0), Vector3(1.75, 0.025, 0.24), glow_mat)
			cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			TrapMesh.cyl(arch_pivot, Vector3(float(seg_x) - 0.55, 0.34, 0.0), 0.12, 0.16, 0.72, bark, Vector3(0, 0, -0.45), 8)
			TrapMesh.cyl(arch_pivot, Vector3(float(seg_x), 0.56, 0.0), 0.14, 0.14, 0.98, bark, Vector3(0, 0, PI * 0.5), 8)
			TrapMesh.cyl(arch_pivot, Vector3(float(seg_x) + 0.55, 0.34, 0.0), 0.12, 0.16, 0.72, bark, Vector3(0, 0, 0.45), 8)
			TrapMesh.sphere(arch_pivot, Vector3(float(seg_x), 0.64, 0.02), 0.13, moss, Vector3(1.6, 0.5, 1.0), 8)

		_wave_rows.append({
			"world_z": wz,
			"gap_x": gap_x,
			"delay": delay,
			"glow_mat": glow_mat,
			"arch": arch_pivot,
			"sounded_tell": false,
			"sounded_pop": false,
		})


## 2 Sulur Rambat Berkayu & Berbunga Pendulum Kontinu (BUKAN palu hijau kaku, dan selalu berayun bolak-balik!)
func _build_sweeping_vines() -> void:
	var vine_wood := TrapMesh.noise_mat("vine_wood_pend", Color(0.26, 0.17, 0.09), Color(0.4, 0.27, 0.15),
		Color(0.5, 0.35, 0.2), 1.8, 3.0, 0.88, 2.8, 0.65)
	var vine_wrap := TrapMesh.noise_mat("vine_wrap_leaf", Color(0.18, 0.38, 0.12), Color(0.28, 0.52, 0.18),
		Color(0.4, 0.64, 0.22), 2.4, 3.6, 0.82, 2.2, 0.55)
	var bush_h: float = maxf(NatureKit.mesh_height("quat_Bush_Common_Flowers"), 0.2)
	var plant_h: float = maxf(NatureKit.mesh_height("quat_Plant_1"), 0.2)

	for vd in [[-76.8, 0.0], [-95.6, PI * 0.65]]:
		var wz: float = float(vd[0])
		var phase_off: float = float(vd[1])
		var pivot := TrapMesh.pivot(self, Vector3(5.8, 6.4, wz - (-87.5)), "PendulumVine")

		# Batang sulur utama berkayu + lilitan sulur hijau halus + gugus daun/bunga rambat di ujung pendulum!
		TrapMesh.cyl(pivot, Vector3(0.0, -2.92, 0.0), 0.065, 0.1, 5.84, vine_wood, Vector3.ZERO, 8)
		for wi in range(7):
			var wy: float = -0.8 - float(wi) * 0.72
			var ang: float = float(wi) * 1.1
			TrapMesh.cyl(pivot, Vector3(cos(ang) * 0.06, wy, sin(ang) * 0.06), 0.026, 0.032, 0.8, vine_wrap, Vector3(sin(ang) * 0.22, 0.0, -cos(ang) * 0.22), 6)
		var tip_cluster := NatureKit.make_model("quat_Bush_Common_Flowers", 0.88 / bush_h, phase_off, true)
		tip_cluster.position = Vector3(0.0, -6.02, 0.0)
		pivot.add_child(tip_cluster)
		var tip_leaves := NatureKit.make_model("quat_Plant_1", 0.7 / plant_h, phase_off + 1.2, false)
		tip_leaves.position = Vector3(0.0, -5.85, 0.0)
		tip_leaves.rotation.x = PI
		pivot.add_child(tip_leaves)
		var tip_knot := TrapMesh.sphere(pivot, Vector3(0.0, -5.76, 0.0), 0.2, vine_wood, Vector3(1.1, 0.9, 1.1), 10)
		tip_knot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

		# Pijar kuncup hangat tipis di ujung sulur agar selalu terbaca jelas saat berayun
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color(0.95, 0.78, 0.28)
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.82, 0.3)
		glow.emission_energy_multiplier = 1.1
		TrapMesh.sphere(pivot, Vector3(0.0, -5.72, 0.0), 0.11, glow, Vector3.ONE, 8)

		var init_ang: float = sin(phase_off) * VINE_MAX_ANGLE
		pivot.rotation.z = init_ang
		_vines.append({
			"pivot": pivot,
			"world_z": wz,
			"phase_off": phase_off,
			"glow": glow,
			"prev_sign": 1.0 if init_ang >= 0.0 else -1.0,
		})


func _physics_process(delta: float) -> void:
	if _frozen:
		return
	var p := _get_player()
	if p == null:
		return

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_retract_all_hazards(delta)
		return

	# Gag membungkuk sopan saat kucing mendekati tangga mansion
	if not _bowed and p.global_position.z < -102.5 and p.get("is_dead") != true:
		_bowed = true
		var tw := create_tween()
		tw.tween_property(_gag_bough, "rotation:z", -0.18, 0.5).set_trans(Tween.TRANS_SINE)
		TrapRhythm.float_text(self, Vector3(5.6, 3.0, gag_local_z - 0.6), "Silakan masuk, Tuan Kucing...", Color(0.95, 0.9, 0.58), 2.2)

	# Sulur pendulum SELALU berayun kontinu bolak-balik begitu kucing memasuki area Babak 6 (bahkan sejak CP5!)
	if p.global_position.z < -62.0 and p.global_position.z > -110.0:
		_vine_t += delta
		_update_pendulum_vines(p)

	var in_arena: bool = p.global_position.z < active_z_near and p.global_position.z > -105.0
	if in_arena and p.get("is_dead") != true:
		_wave_t = fposmod(_wave_t + delta, WAVE_CYCLE)
		_update_root_waves(delta, p)
	else:
		_retract_root_waves(delta)


func _update_root_waves(delta: float, p: Node3D) -> void:
	for r in _wave_rows:
		var local_t: float = fposmod(_wave_t - float(r["delay"]) + WAVE_CYCLE, WAVE_CYCLE)
		var gmat: StandardMaterial3D = r["glow_mat"]
		var arch: Node3D = r["arch"]
		var wz: float = float(r["world_z"])
		var gap_x: float = float(r["gap_x"])

		if local_t < TELL_TIME:
			gmat.emission_energy_multiplier = 2.8 if fmod(local_t, 0.16) < 0.09 else 0.9
			arch.visible = false
			arch.position.y = -0.95
			r["sounded_pop"] = false
			if not bool(r["sounded_tell"]) and absf(p.global_position.z - wz) < 12.0:
				r["sounded_tell"] = true
				AudioManager.play_at(Vector3(0, 0.2, wz), "rustle", -6.5, 0.95)
		elif local_t < TELL_TIME + COMMIT_TIME:
			gmat.emission_energy_multiplier = 0.4
			arch.visible = true
			arch.position.y = lerpf(arch.position.y, 0.0, clampf(delta * 24.0, 0.0, 1.0))
			if not bool(r["sounded_pop"]) and absf(p.global_position.z - wz) < 12.0:
				r["sounded_pop"] = true
				AudioManager.play_at(Vector3(0, 0.4, wz), "slam", -4.5, 1.1)
			if p.get("is_dead") != true and p.get("controls_locked") != true:
				if absf(p.global_position.z - wz) < 0.44 and p.global_position.y < 0.56:
					if absf(p.global_position.x - gap_x) > 0.82:
						if p.has_method("set_killer"):
							p.call("set_killer", self)
						p.call("hit_by_trap", Vector3(0.0, 0.55, 1.0))
		else:
			gmat.emission_energy_multiplier = lerpf(gmat.emission_energy_multiplier, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			arch.position.y = lerpf(arch.position.y, -0.95, clampf(delta * 10.0, 0.0, 1.0))
			if arch.position.y < -0.82:
				arch.visible = false
			r["sounded_tell"] = false
			r["sounded_pop"] = false


## Ayunan pendulum sinusoidal kontinu bolak-balik (NOL jeda diam di pinggir!)
func _update_pendulum_vines(p: Node3D) -> void:
	for v in _vines:
		var piv: Node3D = v["pivot"]
		var glow: StandardMaterial3D = v["glow"]
		var wz: float = float(v["world_z"])
		var ph: float = float(v["phase_off"])
		var ang: float = sin(_vine_t * VINE_SPEED + ph) * VINE_MAX_ANGLE
		var vel_sign: float = 1.0 if cos(_vine_t * VINE_SPEED + ph) >= 0.0 else -1.0
		piv.rotation.z = ang

		# Suara desiran angin tiap kali sulur melesat melewati titik terendah (ang menyeberang 0)
		var cur_sign: float = 1.0 if ang >= 0.0 else -1.0
		if cur_sign != float(v["prev_sign"]):
			v["prev_sign"] = cur_sign
			if absf(p.global_position.z - wz) < 11.5:
				AudioManager.play_at(Vector3(0.0, 1.1, wz), "whoosh", -6.0, 0.95)

		# Kuncup berpendar sedikit lebih terang saat melintas cepat di bawah
		var speed_factor: float = absf(cos(_vine_t * VINE_SPEED + ph))
		glow.emission_energy_multiplier = 0.7 + speed_factor * 1.4

		var tip_x: float = sin(ang) * 5.82
		var tip_y: float = 6.4 - cos(ang) * 5.82
		if p.get("is_dead") != true and p.get("controls_locked") != true:
			if absf(p.global_position.z - wz) < 0.52 and absf(p.global_position.x - tip_x) < 0.56 and absf(p.global_position.y - tip_y) < 0.62:
				if p.has_method("set_killer"):
					p.call("set_killer", self)
				p.call("hit_by_trap", Vector3(vel_sign, 0.45, 0.35).normalized())


func _retract_root_waves(delta: float) -> void:
	for r in _wave_rows:
		(r["glow_mat"] as StandardMaterial3D).emission_energy_multiplier = 0.0
		var arch: Node3D = r["arch"]
		arch.position.y = lerpf(arch.position.y, -0.95, clampf(delta * 10.0, 0.0, 1.0))
		if arch.position.y < -0.82:
			arch.visible = false


func _retract_all_hazards(delta: float) -> void:
	_retract_root_waves(delta)
	for v in _vines:
		(v["glow"] as StandardMaterial3D).emission_energy_multiplier = 0.0
		var piv: Node3D = v["pivot"]
		piv.rotation.z = lerpf(piv.rotation.z, -0.86, clampf(delta * 5.5, 0.0, 1.0))


## Sebab-Akibat 3: Lonceng Angin Gazebo dibunyikan Meong (F) -> Beringin & sulur tenang 2,5 dtk!
func stun_by_chime(duration: float = 2.5) -> void:
	if _frozen:
		return
	_stun_timer = maxf(_stun_timer, duration)
	TrapRhythm.float_text(self, Vector3(5.6, 3.4, 0.0), "Eh? Merdu juga bunyinya...", Color(0.95, 0.92, 0.58), 2.0)
	var tw := create_tween()
	tw.tween_property(_gag_bough, "rotation:z", 0.14, 0.25).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_gag_bough, "rotation:z", 0.0, 0.45)


## Gag penutup tepat saat kucing menyentuh ZoneExit & pintu ganda Mansion terbuka!
func on_cat_passed() -> void:
	if _swung_gag:
		return
	_swung_gag = true
	freeze_trap()
	AudioManager.play("troll", -3.0, 1.05)
	var tw := create_tween()
	tw.tween_property(_gag_bough, "rotation:z", -0.36, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_gag_bough, "rotation:z", -0.06, 0.45)
	TrapRhythm.float_text(self, Vector3(5.6, 3.0, gag_local_z - 0.6), "Eits, hampir kena ekor!", Color(1.0, 0.9, 0.42), 2.0)


func freeze_trap() -> void:
	_frozen = true
	phase = 7
	for r in _wave_rows:
		(r["glow_mat"] as StandardMaterial3D).emission_energy_multiplier = 0.0
		(r["arch"] as Node3D).visible = false
	for v in _vines:
		(v["glow"] as StandardMaterial3D).emission_energy_multiplier = 0.0


func _on_player_respawned(_p: Node3D) -> void:
	if _frozen:
		return
	_wave_t = 0.0
	_stun_timer = 0.0
	_bowed = false
	_gag_bough.rotation.z = 0.0


func get_death_caption() -> String:
	return death_caption


func get_kill_focus() -> Vector3:
	return global_position + Vector3(3.0, 2.2, 0.0)


func _get_player() -> Node3D:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player
