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

const POLE_H: float = 3.9
const IRON := Color(0.15, 0.17, 0.2)

var _aim: Node3D
var _bend: Node3D
var _bulb_mat: StandardMaterial3D
var _light: OmniLight3D
var _trigger: Area3D
var _aim_target: float = 0.0
var _base_energy: float = 1.6


func _build() -> void:
	commit_shake = false
	if punchline == "":
		punchline = "Silau, ya? Hehe."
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


func _idle_process(delta: float, near: bool) -> void:
	# Tell: lampu diam-diam menoleh mengikuti kucing
	var target := _yaw_to_player() if near else 0.0
	_aim.rotation.y = lerp_angle(_aim.rotation.y, target, clampf(2.2 * delta, 0.0, 1.0))
	_light.light_energy = _base_energy + (0.25 * sin(phase_time * 7.0) if near else 0.0)


func _on_windup_start() -> void:
	_aim_target = _yaw_to_player()
	# Tanda khas ancaman nyata: derit logam. Tipuan melengkung diam-diam tanpa derit.
	if not is_fake_run:
		AudioManager.play("creak", -4.0)


func _windup_process(delta: float, progress: float) -> void:
	_aim.rotation.y = lerp_angle(_aim.rotation.y, _aim_target, clampf(12.0 * delta, 0.0, 1.0))
	# Melengkung ke belakang (menjauh dari arah banting) sambil bergetar
	_bend.rotation.x = deg_to_rad(22.0) * sin(progress * PI * 0.5) + sin(phase_time * 40.0) * 0.015
	if not is_fake_run:
		_light.light_energy = _base_energy * (0.4 if fmod(phase_time, 0.12) < 0.06 else 1.2)


func _on_fake() -> void:
	var tw := create_tween()
	tw.tween_property(_bend, "rotation:x", 0.0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_light.light_energy = _base_energy


func _on_commit_start() -> void:
	_light.light_energy = _base_energy * 1.6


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
		AudioManager.play("slam", -2.0)
		AudioManager.play("clang", -9.0, 1.3)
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
