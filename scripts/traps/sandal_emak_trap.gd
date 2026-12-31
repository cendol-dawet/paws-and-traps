extends TrapRhythm
## Sandal Jepit Emak (Zone 1, Tahap A+). Kebohongan: "Emak cuma mengusir, tidak niat kena".
## Tell (≥ 0,45 dtk, ganda): jendela berderit terbuka, tangan Emak terangkat MEMEGANG SANDAL + "HUS!".
## Commit 1: sandal pertama sengaja melenceng (lewat atas kepala, jatuh di belakang kucing) = umpan.
## Recovery palsu (selalu): tangan masuk, kucing lega... lalu tangan muncul lagi dengan sandal kedua
## (tell sama) dan melempar ke titik kucing berdiri saat itu (tanpa membidik ke depan): diam = kena,
## bergerak = lolos. Tipuan (varian): tangan mengepal tanpa sandal, "Awas ya!", tidak melempar.
## Lokal: dinding menghadap +Z (jalan), jendela di tinggi ±2,1–2,9 m (tepat di atas pagar semak 2 m).

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")

@export var flight_time: float = 0.5
@export var miss_offset: float = 1.4

const WALL := Vector3(2.6, 3.3, 0.3)
const WIN_Y: float = 2.48
const WIN_SIZE := Vector2(0.92, 0.78)

var _shutters: Array[Node3D] = []
var _curtain: Node3D
var _arm: Node3D
var _hand_sandal: Node3D
var _proj: Array[Node3D] = []
var _proj_hz: Array[Area3D] = []
var _cur: int = 0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _fly_t: float = 0.0
var _landed: bool = false
var _miss_side: float = 1.0
var _ring: MeshInstance3D


func _build() -> void:
	if punchline == "":
		punchline = "Sandal Emak tidak pernah meleset dua kali."
	if fake_text == "Bercanda~":
		fake_text = "Awas ya, Pus!"
	ignore_text = "(Emak sedang nonton sinetron)"
	say_height = 3.6
	fake_recovery = true
	fake_rest_time = maxf(fake_rest_time, 0.35)
	followup_radius = 7.0
	windup_time = maxf(windup_time, 0.5)
	recovery_time = maxf(recovery_time, 0.55)
	cooldown_time = maxf(cooldown_time, 1.6)
	var plaster := LevelPropKit.get_wall_plaster_material(Color(0.88, 0.76, 0.6))
	var roof := LevelPropKit.get_roof_tile_material(Color(0.7, 0.32, 0.2))
	var frame := LevelPropKit.get_wood_plank_material(Color(0.42, 0.27, 0.16))
	var shutter_m := LevelPropKit.get_wood_plank_material(Color(0.24, 0.42, 0.38))
	var dark := TrapMesh.mat("emak_room", Color(0.05, 0.035, 0.03), 0.9)
	var curtain := LevelPropKit.get_fabric_material(Color(0.86, 0.66, 0.34))
	# Fasad rumah Emak: dinding plester + atap genteng pendek
	# Visual plester mulai 1,6 m (bagian bawah tersembunyi di dalam pagar semak; mencegah plester tembus semak)
	TrapMesh.box(self, Vector3(0, (WALL.y + 1.6) * 0.5, 0), Vector3(WALL.x, WALL.y - 1.6, WALL.z), plaster)
	TrapMesh.static_box(self, Vector3(0, WALL.y * 0.5, 0), WALL)
	TrapMesh.box(self, Vector3(0, WALL.y + 0.12, 0.25), Vector3(WALL.x + 0.4, 0.16, 0.9), roof, Vector3(0.32, 0, 0))
	# Jendela: ruang gelap, kusen, ambang, tirai, dua daun jendela
	var wz := WALL.z * 0.5
	TrapMesh.box(self, Vector3(0, WIN_Y, wz + 0.004), Vector3(WIN_SIZE.x, WIN_SIZE.y, 0.01), dark)
	_curtain = TrapMesh.pivot(self, Vector3(-WIN_SIZE.x * 0.25, WIN_Y + WIN_SIZE.y * 0.5, wz + 0.01))
	TrapMesh.box(_curtain, Vector3(0, -WIN_SIZE.y * 0.45, 0), Vector3(WIN_SIZE.x * 0.42, WIN_SIZE.y * 0.9, 0.012), curtain)
	# Siluet Emak (kepala bersanggul + bahu) di balik tirai: terlihat saat daun jendela mengintip terbuka
	var sil := TrapMesh.mat("emak_sil", Color(0.09, 0.06, 0.05), 0.9)
	var warm := LevelPropKit.get_fabric_material(Color(0.92, 0.64, 0.34))
	TrapMesh.box(self, Vector3(0, WIN_Y, wz + 0.006), Vector3(WIN_SIZE.x * 0.96, WIN_SIZE.y * 0.96, 0.004), warm)
	# Lampu kamar Emak menyala terang di balik siluet saat tangan bersandal keluar (hanya ancaman nyata)
	add_tell_glow(self, Vector3(-0.22, WIN_Y + 0.22, wz + 0.007), 0.12, Color(1.0, 0.82, 0.5), Vector3(1.0, 1.0, 0.05))
	TrapMesh.sphere(self, Vector3(0.1, WIN_Y + 0.08, wz + 0.009), 0.13, sil, Vector3(1.0, 1.15, 0.1))
	TrapMesh.sphere(self, Vector3(0.03, WIN_Y + 0.17, wz + 0.009), 0.09, sil, Vector3(1.2, 1.0, 0.1))
	TrapMesh.box(self, Vector3(0.08, WIN_Y - 0.27, wz + 0.009), Vector3(0.46, 0.3, 0.004), sil)
	for f in [[Vector3(0, WIN_Y + WIN_SIZE.y * 0.5 + 0.04, wz + 0.03), Vector3(WIN_SIZE.x + 0.16, 0.08, 0.07)],
			[Vector3(0, WIN_Y - WIN_SIZE.y * 0.5 - 0.05, wz + 0.06), Vector3(WIN_SIZE.x + 0.22, 0.06, 0.16)],
			[Vector3(-WIN_SIZE.x * 0.5 - 0.04, WIN_Y, wz + 0.03), Vector3(0.08, WIN_SIZE.y + 0.1, 0.07)],
			[Vector3(WIN_SIZE.x * 0.5 + 0.04, WIN_Y, wz + 0.03), Vector3(0.08, WIN_SIZE.y + 0.1, 0.07)]]:
		TrapMesh.box(self, f[0], f[1], frame)
	for sx in [-1.0, 1.0]:
		var h := TrapMesh.pivot(self, Vector3(WIN_SIZE.x * 0.5 * sx, WIN_Y, wz + 0.05))
		TrapMesh.box(h, Vector3(-WIN_SIZE.x * 0.25 * sx, 0, 0), Vector3(WIN_SIZE.x * 0.5 - 0.01, WIN_SIZE.y, 0.035), shutter_m)
		for k in range(4):
			TrapMesh.box(h, Vector3(-WIN_SIZE.x * 0.25 * sx, -0.27 + 0.18 * float(k), 0.02), Vector3(WIN_SIZE.x * 0.42, 0.025, 0.01), frame)
		_shutters.append(h)
	# Lengan Emak (daster batik) + tangan
	var sleeve := TrapMesh.noise_mat("emak_batik", Color(0.36, 0.12, 0.1), Color(0.62, 0.26, 0.14),
		Color(0.82, 0.6, 0.3), 2.2, 6.0, 0.85, 1.5, 0.3, true)
	var skin := TrapMesh.mat("emak_skin", Color(0.72, 0.5, 0.36), 0.6)
	skin.subsurf_scatter_enabled = true
	skin.subsurf_scatter_strength = 0.3
	_arm = TrapMesh.pivot(self, Vector3(0.12, WIN_Y - 0.05, wz - 0.25), "Arm")
	TrapMesh.capsule(_arm, Vector3(0, 0, 0.22), 0.065, 0.46, sleeve, Vector3(PI * 0.5, 0, 0))
	TrapMesh.capsule(_arm, Vector3(0, 0, 0.5), 0.045, 0.2, skin, Vector3(PI * 0.5, 0, 0))
	var hand := TrapMesh.pivot(_arm, Vector3(0, 0.02, 0.62))
	TrapMesh.sphere(hand, Vector3.ZERO, 0.05, skin, Vector3(1.0, 0.8, 1.2))
	_hand_sandal = TrapMesh.pivot(hand, Vector3(0, 0.1, 0.02))
	_make_sandal(_hand_sandal)
	_hand_sandal.rotation = Vector3(-1.2, 0, 0)
	_arm.visible = false
	_arm.add_to_group("cam_fade")
	# lengan + sandal 1,45× agar tangan & sandal terbaca dari kamera main (hitbox tetap ≤ sol visual)
	_arm.scale = Vector3.ONE * 1.45
	for i in 2:
		var p := Node3D.new()
		p.name = "Sandal%d" % i
		p.top_level = true
		add_child(p)
		_make_sandal(p)
		p.visible = false
		p.scale = Vector3.ONE * 1.4
		_proj.append(p)
		_proj_hz.append(make_hazard(Vector3(0.1, 0.08, 0.26), Vector3.ZERO, p))
	make_trigger(Vector3(6.0, 2.5, 6.2), Vector3(0, 1.2, 3.7))
	# cincin titik jatuh (sama dengan Perang Sandal): tepi terang hangat, terbaca di aspal teduh
	_ring = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	_ring.mesh = pm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_texture = preload("res://scripts/traps/sandal_rain_trap.gd").landing_ring_texture()
	_ring.material_override = rm
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.visible = false
	add_child(_ring)


## Sandal jepit: sol dua lapis (biru di atas putih), tali Y biru — bentuk sandal asli
func _make_sandal(parent: Node3D) -> void:
	var white := TrapMesh.mat("sandal_white", Color(0.93, 0.93, 0.9), 0.82)
	var blue := TrapMesh.mat("sandal_blue", Color(0.12, 0.32, 0.72), 0.7)
	TrapMesh.capsule(parent, Vector3(0, 0, 0), 0.055, 0.27, white, Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, 0.22))
	TrapMesh.capsule(parent, Vector3(0, 0.011, 0), 0.052, 0.265, blue, Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, 0.08))
	TrapMesh.cyl(parent, Vector3(0, 0.03, -0.075), 0.006, 0.006, 0.04, blue, Vector3.ZERO, 6)
	for sx in [-1.0, 1.0]:
		TrapMesh.cyl(parent, Vector3(0.025 * sx, 0.035, -0.035), 0.007, 0.007, 0.1, blue, Vector3(1.1, 0, -0.9 * sx), 6)


## Jalur atap jujur: Emak hanya mengusir kucing di jalur bawah (aspal depan rumahnya). Kucing di atas mobil
## (≥ 0,6 m) tidak memicu, tidak dikejar susulan, dan lemparan yang terlanjur jatuh di aspal jalur bawah.
## Saat kucing di atap, Emak cuma mengepalkan tangan kosong dari jendela ("Turun sini kalau berani!").
const ROOF_SAFE_Y: float = 0.6
var _roof_taunt_t: float = 0.0


func _cat_elevated() -> bool:
	var p := get_player()
	return p != null and p.global_position.y - global_position.y > ROOF_SAFE_Y


func _should_trigger() -> bool:
	return player_in_trigger() and not _cat_elevated()


func _player_near_for_followup() -> bool:
	return super._player_near_for_followup() and not _cat_elevated()


func get_meow_point() -> Vector3:
	return to_global(Vector3(0, 0, 3.2))


func get_kill_focus() -> Vector3:
	return _proj[_cur].global_position


func _knock_dir(p: Node3D) -> Vector3:
	var d := _to - _from
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.01 else super._knock_dir(p)


func _variant_setup(v: int) -> void:
	super._variant_setup(v)
	fake_recovery = true
	match v:
		1:
			fake_rest_time = _base_fake_rest + 0.5   # kucing "lega" lebih lama
		2:
			_cycle_fake = true                        # kepalan tanpa sandal dulu


func _set_shutters(k: float) -> void:
	for i in range(_shutters.size()):
		_shutters[i].rotation.y = deg_to_rad(105.0) * k * (-1.0 if i == 0 else 1.0)


## Tengah cerita Emak: saat kucing di sekitar, daun jendela terbuka sedikit dan siluetnya mengintip (bukan tell
## serangan: serangan selalu didahului daun jendela terbanting penuh + "HUS!" + tangan memegang sandal).
var _peek: float = 0.0
func _idle_process(delta: float, near: bool) -> void:
	_peek = move_toward(_peek, 0.3 if near else 0.0, delta * 1.2)
	_set_shutters(_peek)
	_roof_taunt_t = maxf(_roof_taunt_t - delta, 0.0)
	if near and _roof_taunt_t <= 0.0 and _cat_elevated() and player_in_trigger():
		_roof_taunt_t = 6.0
		say("Turun sini kalau berani!", Color(1.0, 0.85, 0.6), 1.6)
		_arm.visible = true
		_hand_sandal.visible = false
		var tw := create_tween()
		tw.tween_property(_arm, "position:z", WALL.z * 0.5 + 0.02, 0.15)
		for i in 4:
			tw.tween_property(_arm, "rotation:x", -0.7, 0.1)
			tw.tween_property(_arm, "rotation:x", -0.35, 0.1)
		tw.tween_property(_arm, "position:z", WALL.z * 0.5 - 0.25, 0.2)
		tw.tween_callback(func() -> void:
			if phase == Phase.IDLE or phase == Phase.TELL or phase == Phase.COOLDOWN:
				_arm.visible = false
				_hand_sandal.visible = true
				_arm.rotation = Vector3.ZERO)


func _on_windup_start() -> void:
	AudioManager.play_at(to_global(Vector3(0, WIN_Y, 0.3)), "window_creak", -8.0, 1.15, 18.0)
	AudioManager.play_at(to_global(Vector3(0, WIN_Y, 0.3)), "hus", -3.0, 1.0, 18.0)
	_arm.visible = true
	_hand_sandal.visible = not is_fake_run
	if not is_followup:
		var tw := create_tween()
		tw.tween_method(_set_shutters, _peek, 1.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _windup_process(_delta: float, progress: float) -> void:
	# Tangan keluar jendela lalu terangkat ke belakang (ancang-ancang); tipuan = kepalan menggoyang
	var out := clampf(progress * 2.5, 0.0, 1.0)
	_arm.position.z = lerpf(WALL.z * 0.5 - 0.25, WALL.z * 0.5 + 0.05, out)
	if is_fake_run:
		_arm.rotation.x = -0.5 + sin(phase_time * 26.0) * 0.18
	else:
		_arm.rotation.x = lerpf(0.0, -1.25, clampf((progress - 0.3) / 0.7, 0.0, 1.0))
	_curtain.rotation.z = sin(phase_time * 9.0) * 0.08


func _on_fake() -> void:
	var tw := create_tween()
	tw.tween_property(_arm, "position:z", WALL.z * 0.5 - 0.25, 0.2)
	tw.tween_callback(func() -> void: _arm.visible = false)
	tw.tween_method(_set_shutters, 1.0, 0.0, 0.2)


func _on_commit_start() -> void:
	_cur = 1 if is_followup else 0
	var p := get_player()
	var ppos := p.global_position if p != null else to_global(Vector3(0, 0, 3.5))
	_from = _hand_sandal.global_position
	var ground := ppos
	if ppos.y - global_position.y > ROOF_SAFE_Y:
		# kucing sempat naik atap selama tell: sandal jatuh di aspal jalur bawah (tidak menjangkau atap)
		ppos = to_global(Vector3(0, 0, 1.3))
		ground = ppos
	if is_followup and not _cat_elevated():
		_to = Vector3(ground.x, ground.y + 0.1, ground.z)
	else:
		# Sengaja melenceng: lewat atas kepala, jatuh di belakang kucing (umpan "lega")
		var away := ppos - global_position
		away.y = 0.0
		away = away.normalized() if away.length_squared() > 0.01 else global_transform.basis.z
		_miss_side = -_miss_side
		var side := away.cross(Vector3.UP) * 0.35 * _miss_side
		_to = ppos + away * miss_offset + side + Vector3(0, 0.1, 0)
	_fly_t = 0.0
	_landed = false
	_hand_sandal.visible = false
	var pr := _proj[_cur]
	pr.visible = true
	pr.global_position = _from
	set_hazard(_proj_hz[_cur], true)
	_arm.rotation.x = 0.35
	AudioManager.play_at(to_global(Vector3(0, WIN_Y, 0.3)), "whoosh", -6.0, 1.0, 16.0)


func _commit_process(delta: float, _t: float) -> bool:
	_fly_t += delta
	var k := clampf(_fly_t / flight_time, 0.0, 1.0)
	_ring.visible = k < 1.0
	_ring.global_position = Vector3(_to.x, global_position.y + 0.016, _to.z)
	_ring.scale = Vector3.ONE * lerpf(0.35, 0.6, k)
	(_ring.material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, lerpf(0.35, 1.0, k))
	var pr := _proj[_cur]
	var pos := _from.lerp(_to, k)
	pos.y += sin(k * PI) * (1.1 if _cur == 0 else 0.55)
	pr.global_position = pos
	pr.rotation = Vector3(_fly_t * 22.0, atan2(_to.x - _from.x, _to.z - _from.z), 0.0)
	if k >= 1.0 and not _landed:
		_landed = true
		set_hazard(_proj_hz[_cur], false)
		pr.rotation = Vector3(0.0, pr.rotation.y + 0.7, 0.0)
		pr.global_position = Vector3(_to.x, _to.y - 0.08, _to.z)
		AudioManager.play_at(_to, "slap", -3.0, 1.0, 16.0)
	return _landed


func _on_recovery_start() -> void:
	# Tangan masuk kosong: "sudah, sudah..." (jendela tetap terbuka)
	var tw := create_tween()
	tw.tween_property(_arm, "position:z", WALL.z * 0.5 - 0.25, 0.25)
	tw.tween_callback(func() -> void: _arm.visible = false)


func _recovery_process(_delta: float, t: float) -> void:
	_curtain.rotation.z = sin(t * 5.0) * 0.05


func _on_fake_rest() -> void:
	_arm.visible = false


func _on_reset() -> void:
	_peek = 0.0
	_ring.visible = false
	for i in 2:
		set_hazard(_proj_hz[i], false)
	_hand_sandal.visible = true
	_arm.rotation = Vector3.ZERO
	_arm.position.z = WALL.z * 0.5 - 0.25
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_callback(func() -> void: _arm.visible = false)
	tw.tween_method(_set_shutters, absf(_shutters[0].rotation.y) / deg_to_rad(105.0), 0.0, 0.25)
	# Sandal yang tergeletak "diambil" Emak setelah sebentar
	tw.tween_interval(1.0)
	tw.tween_callback(func() -> void:
		for p in _proj:
			p.visible = false)


func _on_ignore_meow() -> void:
	_curtain.rotation.z = 0.1
	create_tween().tween_property(_curtain, "rotation:z", 0.0, 0.5)


func _on_kill_gag() -> void:
	AudioManager.play_at(to_global(Vector3(0, WIN_Y, 0.3)), "hus", -6.0, 1.2, 18.0)
