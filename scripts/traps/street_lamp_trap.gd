extends TrapRhythm
## Lampu Jalan Penunduk (Zone 1). Kebohongan: "aku menerangi jalanmu, Pus".
## Umpan: lingkaran cahaya hangat di trotoar. Tell: seluruh lampu berputar pelan mengikuti kucing.
## Wind-up: tiang berderit melengkung ke belakang (arah bidikan terkunci di awal wind-up).
## Commit: membanting ke depan; hitbox tipis sepanjang tiang + kepala lampu (≤ visual).
## Recovery: tergeletak redup (aman dilompati/dipijak), lalu berdiri lagi. Recovery palsu (Seg2): berdiri
## tegak & cahaya hangat lagi seolah selesai, lalu berderit + kedip cepat dan membanting susulan. Tipuan pertama Seg2 tanpa derit
## (ancaman nyata selalu berderit + lampu berkedip cepat). Meong: Seg2 terpancing, lajur tipuan pura-pura tuli.
## Lokal: tiang berdiri di origin, membanting ke arah -Z (diputar `_aim` dalam batas aim_limit).

@export var aim_limit_deg: float = 35.0
@export var slam_time: float = 0.18
@export var impact_hold: float = 0.12
@export var trigger_size: Vector3 = Vector3(3.2, 2.2, 4.4)
## Pola pertemuan tetap (bukan acak, bukan "lolos 2×"): pertemuan ke-1 nyata, ke-2 tipuan→nyata, ke-3 nyata, ulang.
## Hitungan bertahan melewati respawn. Tipuan tanpa derit & tanpa lajur cahaya berkedip.
@export var fake_pattern: bool = true
## Pertemuan nyata yang sudah terjadi (dibaca uji)
var encounter: int = 0
var _enc_faked: bool = false

const POLE_H: float = 3.9
const IRON := Color(0.15, 0.17, 0.2)

var _aim: Node3D
var _bend: Node3D
var _bulb_mat: StandardMaterial3D
var _light: OmniLight3D
var _trigger: Area3D
var _aim_target: float = 0.0
var _base_energy: float = 1.6
## Lingkaran cahaya di aspal (umpan + tell): bulat mengikuti kucing; ancaman nyata = memanjang jadi lajur bantingan
var _pool: MeshInstance3D
var _pool_mat: StandardMaterial3D
var _was_near: bool = false
var _notice_t: float = 0.0
## Detik sejak kucing masuk radius sampai reaksi pertama terlihat (dibaca uji headless)
var first_reaction_delay: float = -1.0
var _near_t: float = 0.0


func _build() -> void:
	commit_shake = false
	# pola lolos-2× diganti pola pertemuan tetap (jalur sekali lewat jarang memicu varian)
	pattern_variants = 1
	fake_windups = 0
	_fakes_left = 0
	if punchline == "":
		punchline = "Silau, ya? Hehe."
	if death_caption == "":
		death_caption = "Derit + lajur cahaya berkedip = tiang membanting ke tempat yang kamu tuju. Berhenti atau belok."
	say_height = 4.6
	cooldown_time = maxf(cooldown_time, 0.42)  # = lama berdiri lagi di _on_reset
	_aim = Node3D.new()
	_aim.name = "Aim"
	add_child(_aim)
	# Alas besi cor tetap (tidak ikut membungkuk)
	_cyl(self, Vector3(0, 0.12, 0), 0.26, 0.32, 0.24, IRON)
	_bend = Node3D.new()
	_bend.name = "Bend"
	_bend.position = Vector3(0.0, 0.2, 0.0)
	_aim.add_child(_bend)

	# Tiang bergaya klasik: batang tebal + cincin hias + lengan ke depan + kap lampu
	_cyl(_bend, Vector3(0, POLE_H * 0.5, 0), 0.12, 0.15, POLE_H, IRON)
	for ry in [0.35, 1.6, POLE_H - 0.15]:
		_cyl(_bend, Vector3(0, ry, 0), 0.19, 0.19, 0.08, Color(0.2, 0.22, 0.25))
	var arm := _cyl(_bend, Vector3(0, POLE_H + 0.05, 0.28), 0.06, 0.06, 0.62, IRON)
	arm.rotation_degrees.x = 90.0
	_cyl(_bend, Vector3(0, POLE_H - 0.02, 0.55), 0.14, 0.36, 0.26, IRON)
	_bulb_mat = StandardMaterial3D.new()
	_bulb_mat.albedo_color = Color(1.0, 0.9, 0.6)
	_bulb_mat.emission_enabled = true
	_bulb_mat.emission = Color(1.0, 0.82, 0.48)
	# Emissive bloom: bohlam di atas ambang glow (1.05) agar berpendar hangat di sore hari
	_bulb_mat.emission_energy_multiplier = 3.2
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.17
	sm.height = 0.3
	bulb.mesh = sm
	bulb.material_override = _bulb_mat
	bulb.position = Vector3(0, POLE_H - 0.2, 0.55)
	_bend.add_child(bulb)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.8, 0.5)
	_light.light_energy = _base_energy
	_light.omni_range = 5.5
	_light.shadow_enabled = false
	_light.position = Vector3(0, POLE_H - 0.4, 0.55)
	_bend.add_child(_light)

	# Collider tiang ikut membungkuk (bisa dipijak saat rebah)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false  # yang berputar node induk (Bend/Aim): collider harus ikut rebah
	_bend.add_child(body)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.28, POLE_H, 0.28)
	cs.shape = sh
	cs.position = Vector3(0, POLE_H * 0.5, 0)
	body.add_child(cs)

	# Hitbox ≤ visual: batang (Ø0.30) dari pinggang ke atas + kepala lampu (Ø0.72)
	make_hazard(Vector3(0.28, POLE_H - 0.6, 0.28), Vector3(0, 0.6 + (POLE_H - 0.6) * 0.5, 0), _bend)
	make_hazard(Vector3(0.66, 0.4, 0.9), Vector3(0, POLE_H - 0.05, 0.35), _bend)
	_trigger = make_trigger(trigger_size, Vector3(0.0, 1.0, -trigger_size.z * 0.5 - 0.3))
	if fake_text == "Bercanda~":
		fake_text = "Cuma nunduk hormat~"
	_pool_mat = StandardMaterial3D.new()
	_pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pool_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_pool_mat.albedo_color = Color(1.0, 0.72, 0.36, 0.32)
	_pool_mat.disable_receive_shadows = true
	# tepi lembut: gradasi radial (pusat terang → tepi pudar), bukan cakram datar
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_pool_mat.albedo_texture = gt
	_pool = MeshInstance3D.new()
	_pool.name = "LightPool"
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.0, 2.0)
	_pool.mesh = pm
	_pool.material_override = _pool_mat
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.position = Vector3(0, 0.03, 0.55)
	_pool.scale = Vector3(0.8, 1.0, 0.8)
	_aim.add_child(_pool)


func _cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = 0.55
	m.roughness = 0.42
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


func get_kill_focus() -> Vector3:
	return _bend.to_global(Vector3(0, POLE_H * 0.5, -0.3))


## Yaw lokal (radian) ke arah kucing, dibatasi aim_limit
func _yaw_to_player() -> float:
	var p := get_player()
	if p == null:
		return 0.0
	var lp := to_local(p.global_position)
	if Vector2(lp.x, lp.z).length() < 0.3:
		return _aim.rotation.y
	var yaw := atan2(-lp.x, -lp.z)
	var lim := deg_to_rad(aim_limit_deg)
	return clampf(yaw, -lim, lim)


## Waktu dari derit (mulai wind-up) sampai tiang benar-benar menghantam lajur (hitbox aktif)
func hit_time() -> float:
	return windup_time + slam_time * 0.9


## Yaw lokal ke titik dunia, dibatasi aim_limit; NAN bila di luar kerucut/jangkauan banting
func _lane_yaw(q: Vector3, strict: bool) -> float:
	var lp := to_local(q)
	var d := Vector2(lp.x, lp.z).length()
	var yaw := atan2(-lp.x, -lp.z)
	var lim := deg_to_rad(aim_limit_deg)
	if strict and (d < 0.7 or d > POLE_H + 0.35 or absf(yaw) > lim + deg_to_rad(4.0)):
		return NAN
	return clampf(yaw, -lim, lim)


## Tell dimulai saat kucing (sekarang atau perkiraan saat hantam) berada di lajur banting
func _should_trigger() -> bool:
	var p := get_player()
	if p == null or p.global_position.distance_to(global_position) > tell_radius:
		return false
	return not is_nan(_lane_yaw(predict_player_pos(hit_time()), true)) or not is_nan(_lane_yaw(p.global_position, true))


func _start_windup() -> void:
	if fake_pattern and not lured and encounter % 3 == 1 and not _enc_faked:
		_enc_faked = true
		_fakes_left = maxi(_fakes_left, 1)
	super._start_windup()


func _idle_process(delta: float, near: bool) -> void:
	# Tell: lampu menoleh cepat mengikuti kucing (tidak tertahan kombo: menoleh bukan serangan).
	# Reaksi pertama (≤ 0,2 dtk): kedip "melirik" + lingkaran cahaya meluncur ke depan kaki kucing.
	if near and not _was_near:
		_notice_t = 0.18
		_near_t = 0.0
		first_reaction_delay = -1.0
		AudioManager.play_at(global_position + Vector3(0, POLE_H, 0), "tick", -10.0, 0.7, 16.0)
	_was_near = near
	if near:
		_near_t += delta
	var target := _yaw_to_player() if near else 0.0
	_aim.rotation.y = lerp_angle(_aim.rotation.y, target, clampf(9.0 * delta, 0.0, 1.0))
	_notice_t = maxf(_notice_t - delta, 0.0)
	_light.light_energy = _base_energy + (1.4 if _notice_t > 0.0 else (0.25 * sin(phase_time * 7.0) if near else 0.0))
	if near and first_reaction_delay < 0.0 and (_notice_t > 0.0 or absf(_aim.rotation.y) > 0.05):
		first_reaction_delay = _near_t
	# Lingkaran cahaya: di bawah kepala lampu saat sepi, meluncur ke kucing (≤ 3,6 m di lajur banting) saat dekat
	var pz := 0.55
	if near:
		var p := get_player()
		if p != null:
			var lp := to_local(p.global_position)
			pz = -clampf(Vector2(lp.x, lp.z).length(), 0.6, 3.6)
	_pool.position.z = lerpf(_pool.position.z, pz, clampf(10.0 * delta, 0.0, 1.0))
	_pool.scale = _pool.scale.lerp(Vector3(0.8, 1.0, 0.8), clampf(10.0 * delta, 0.0, 1.0))
	_pool_mat.albedo_color.a = 0.32 if near else 0.22


func _on_windup_start() -> void:
	# Arah terkunci sejak derit: ke posisi kucing yang diperkirakan saat tiang menghantam
	if lured or get_player() == null:
		_aim_target = _yaw_to_player()
	else:
		var y := _lane_yaw(predict_player_pos(hit_time()), true)
		_aim_target = y if not is_nan(y) else _yaw_to_player()
	# Tanda khas ancaman nyata: derit logam. Tipuan melengkung diam-diam tanpa derit.
	if not is_fake_run:
		AudioManager.play_at(global_position + Vector3(0, 2.0, 0), "creak", -2.0, 1.0, 20.0)


func _windup_process(delta: float, progress: float) -> void:
	_aim.rotation.y = lerp_angle(_aim.rotation.y, _aim_target, clampf(12.0 * delta, 0.0, 1.0))
	if not is_fake_run:
		# Ancaman nyata: lingkaran memanjang jadi lajur bantingan (pangkal tiang → jatuhnya kepala lampu), berkedip
		var k := clampf(progress * 2.0, 0.0, 1.0)
		_pool.position.z = lerpf(_pool.position.z, -(POLE_H + 0.3) * 0.5, k)
		_pool.scale = Vector3(lerpf(0.8, 0.45, k), 1.0, lerpf(0.8, (POLE_H + 0.5) * 0.5, k))
		_pool_mat.albedo_color.a = 0.42 if fmod(phase_time, 0.12) < 0.06 else 0.16
	else:
		# Tipuan: lingkaran tetap bulat, cuma bergoyang malu-malu
		_pool.scale = Vector3(0.8, 1.0, 0.8) * (1.0 + 0.08 * sin(phase_time * 14.0))
	# Melengkung ke belakang (menjauh dari arah banting) sambil bergetar
	_bend.rotation.x = deg_to_rad(22.0) * sin(progress * PI * 0.5) + sin(phase_time * 40.0) * 0.015
	if not is_fake_run:
		_light.light_energy = _base_energy * (0.4 if fmod(phase_time, 0.12) < 0.06 else 1.2)


func _on_fake() -> void:
	# Punchline tipuan: lampu membungkuk hormat ke kucing (bukan membanting), lalu mengedip dua kali
	var tw := create_tween()
	tw.tween_property(_bend, "rotation:x", deg_to_rad(-18.0), 0.22).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_bend, "rotation:x", 0.0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	for i in 2:
		tw.parallel().tween_property(_light, "light_energy", 0.2, 0.06)
		tw.tween_property(_light, "light_energy", _base_energy * 1.6, 0.08)
	tw.tween_property(_light, "light_energy", _base_energy, 0.1)


func _on_commit_start() -> void:
	_light.light_energy = _base_energy * 1.6
	if not is_followup:
		encounter += 1
		_enc_faked = false


func _commit_process(_delta: float, t: float) -> bool:
	var k := clampf(t / slam_time, 0.0, 1.0)
	var start := deg_to_rad(22.0)
	_bend.rotation.x = lerpf(start, deg_to_rad(-90.0), k * k)
	# Hitbox hanya aktif di bagian turun terakhir (tiang benar-benar menghantam tanah)
	var on := _bend.rotation.x < deg_to_rad(-55.0)
	for a in _hazards:
		if a.monitoring != on:
			set_hazard(a, on)
	if k >= 1.0 and t - slam_time < 0.02:
		AudioManager.play_at(get_kill_focus(), "slam", 0.0, 1.0, 22.0)
		AudioManager.play_at(get_kill_focus(), "clang", -7.0, 1.3, 22.0)
		var p := get_player()
		# Shake commit (0,04 m / 0,1 dtk) tepat saat lampu menghantam, bukan saat mulai melengkung
		if p != null and p.has_method("shake_commit"):
			p.call("shake_commit", global_position)
	return t >= slam_time + impact_hold


func _recovery_process(_delta: float, t: float) -> void:
	# Bohlam berkedip lemah (pusing)
	_light.light_energy = _base_energy * (0.3 + 0.3 * absf(sin(t * 5.0)))


func _on_reset() -> void:
	_light.light_energy = _base_energy
	_pool_mat.albedo_color.a = 0.22
	var tw := create_tween()
	tw.tween_property(_bend, "rotation:x", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_aim, "rotation:y", 0.0, 0.4)


## Recovery palsu: berdiri tegak seperti biasa, cahaya hangat lagi ("sudah, lewat saja")
func _on_fake_rest() -> void:
	_light.light_energy = _base_energy
	var tw := create_tween()
	tw.tween_property(_bend, "rotation:x", 0.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_kill_gag() -> void:
	var tw := create_tween()
	for i in 3:
		tw.tween_property(_light, "light_energy", 0.1, 0.06)
		tw.tween_property(_light, "light_energy", _base_energy * 2.0, 0.06)
	tw.tween_property(_light, "light_energy", _base_energy, 0.1)


## Pura-pura tuli: lampu cuma berkedip sekali seperti korsleting kecil
func _on_ignore_meow() -> void:
	var tw := create_tween()
	tw.tween_property(_light, "light_energy", 0.2, 0.05)
	tw.tween_property(_light, "light_energy", _base_energy, 0.15)
