extends Node3D
## Perang Sandal (final Zone 1, dulu "Hujan Sandal"). Kebohongan: "karpet merah sudah kelihatan, tinggal lari".
## Emak (jendela kiri, bersanggul) dan Pak Tetangga (jendela kanan, berpeci) saling melempar sandal jepit dari
## jendela siluet yang sudah ada; kucing terjebak di tengah. Tidak ada sandal dari langit: tiap sandal keluar dari
## tangan di jendela, ancang-ancang, lalu melengkung.
## Lintasan tetap dua paruh (A dekat, B jauh) dengan pos ronda beratap di tengah (zona netral, tidak dilempari).
## Pola tetap (tanpa acak), siklus CYCLE dtk: A damai [0, DRY), B damai [DRY, 2*DRY), lalu keduanya perang sebentar.
## Saat paruh perang, lemparan bergantian kiri-kanan tiap THROW_GAP dtk (bisa dihafal: Emak, Pak, Emak, Pak...).
## Watak tetap: Emak membidik ke DEPAN kucing (lari lurus = kena), Pak Tetangga membidik titik kucing SEKARANG
## (diam = kena). Kucing di luar paruh → mereka saling bidik kaki tembok seberang.
## Tell tiap lemparan ≥ 0,7 dtk: tangan keluar memegang sandal + ancang-ancang (WINDUP) lalu bayangan di aspal
## menandai titik jatuh selama FLIGHT dtk. Hitbox = badan sandal, hanya pada akhir jatuh (setinggi kucing).
## Yang menunggu perang reda (di garis start / di bawah pos ronda) lalu lewat saat damai lolos, jalan maupun sprint.
## Audio posisional dan hanya saat kucing di area final; sebelum itu jendela tenang (tidak ada ketukan dari start).

## Paruh damai 4,5 dtk: cukup untuk pemain yang menunggu perang reda lalu JALAN (A 13 m ≈ 3,6 dtk, B dari pos ronda
## 15 m ≈ 4,0 dtk + reaksi 0,25); yang lari tanpa menunggu tetap kena. Sprint nonstop A→B habis di tengah B.
const DRY: float = 4.5
const BOTH_WET: float = 0.4
const CYCLE: float = DRY * 2.0 + BOTH_WET
const THROW_GAP: float = 0.3
const WINDUP: float = 0.45
const FLIGHT: float = 0.8
const LIE_TIME: float = 1.1
## Ukuran sandal 2× sandal jendela Emak (sol 0,22 × 0,76 m): terbaca dari kamera 2,7 m
const SANDAL_K: float = 2.0
const HALF := Vector3(0.083, 0.03, 0.2)
const CAT_R: float = 0.18
const CAT_H: float = 0.58
const PAIR_GAP: float = 0.5
const START_T: float = DRY
## Area aktif: mulai di garis start final (CP5 ikut aktif: menunggu perang reda di CP5 = jam pola berjalan, sandal tidak
## pernah dibidik ke kucing di luar paruh). Masuk → tangan keluar dulu ≥ 1,25 dtk sebelum sandal pertama jatuh
@export var active_z_near: float = -66.8

@export var x_min: float = -4.0
@export var x_max: float = 2.0
@export var a_z: Vector2 = Vector2(-69.0, -81.5)
@export var b_z: Vector2 = Vector2(-84.1, -96.6)
## Jendela [posisi muka jendela, sisi (-1 kiri/Emak, +1 kanan/Pak Tetangga), paruh]
@export var windows: Array = [
	[Vector3(-4.08, 1.9, -73.0), -1, 0], [Vector3(2.08, 2.0, -77.5), 1, 0],
	[Vector3(-4.08, 2.1, -88.0), -1, 1], [Vector3(2.08, 1.9, -92.5), 1, 1],
]
@export var death_caption: String = "Emak 1, Pak 1, Kucing 0."

var t: float = START_T
var phase: int = 0  # dibaca test/HUD; 7 = beku (selaras TrapRhythm.Phase.FROZEN)
var active: bool = false
## Hitungan lemparan & bunyi (dibaca uji headless)
var throw_count: int = 0
var sound_count: int = 0
var _frozen: bool = false
var _halves: Array = []
var _arms: Array = []        # per jendela: {pivot, hand_sandal, face, nrm}
var _throws: Array = []      # per paruh: Array[{t_land, win}] dalam siklus
var _flying: Array = []      # sandal aktif: {node, shadow, from, to, t0, yaw, win}
var _pool: Array = []
var _shadow_pool: Array = []
var _war_announced: Array = [false, false]
var _passed: bool = false
var _player: Node3D
var _shadow_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("traps")
	_halves = [a_z, b_z]
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Tahap cahaya: titik jatuh = cincin terang hangat (inti sedikit gelap), terbaca di aspal teduh; bukan noda gelap
	_shadow_mat.albedo_color = Color(1, 1, 1, 0.5)
	_shadow_mat.albedo_texture = landing_ring_texture()
	_shadow_mat.vertex_color_use_as_albedo = false
	for h in 2:
		_throws.append(_throw_times(h))
	for w in windows:
		_arms.append(_build_arm(w[0], int(w[1])))
	for i in 32:
		var s := _make_sandal(self)
		s.top_level = true
		s.visible = false
		_pool.append(s)
		var sh := MeshInstance3D.new()
		var cm := PlaneMesh.new()
		cm.size = Vector2(1.0, 1.0)
		sh.mesh = cm
		sh.material_override = _shadow_mat.duplicate()
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sh.top_level = true
		sh.visible = false
		add_child(sh)
		_shadow_pool.append(sh)
	GameManager.player_respawned.connect(_on_player_respawned)


## Cincin titik jatuh sandal (dipakai juga Sandal Emak): tepi terang hangat + inti bayangan tipis
static var _ring_tex: Texture2D
static func landing_ring_texture() -> Texture2D:
	if _ring_tex != null:
		return _ring_tex
	var g := Gradient.new()
	g.set_color(0, Color(0.18, 0.1, 0.05, 0.45))
	g.add_point(0.55, Color(0.6, 0.42, 0.26, 0.2))
	g.add_point(0.8, Color(1.0, 0.86, 0.6, 1.0))
	g.set_color(g.get_point_count() - 1, Color(1.0, 0.78, 0.5, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 96
	t.height = 96
	_ring_tex = t
	return t


## Waktu mendarat lemparan paruh h (dalam siklus), bergantian kiri (genap) & kanan (ganjil).
## Mendarat hanya di jendela perang paruh itu: [akhir damai + 0,1, awal damai berikut − 0,05].
func _throw_times(h: int) -> Array:
	var dry_start := 0.0 if h == 0 else DRY
	var wet0 := dry_start + DRY + 0.1
	var wet1 := dry_start + CYCLE - 0.05
	var out: Array = []
	var n := 0
	var tl := wet0
	while tl <= wet1:
		out.append({"t": fposmod(tl, CYCLE), "side": -1 if n % 2 == 0 else 1})
		n += 1
		tl += THROW_GAP
	return out


## Lengan dari jendela: lengan baju (daster batik / kemeja kotak), tangan, sandal di genggaman
func _build_arm(face: Vector3, side: int) -> Dictionary:
	var nrm := Vector3(-side, 0, 0)  # menghadap jalan
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.top_level = true
	pivot.global_position = face + Vector3(0, -0.12, 0) + nrm * 0.02
	pivot.basis = Basis(Vector3.UP, atan2(nrm.x, nrm.z)).scaled(Vector3.ONE * 1.7)
	# lengan 1,7× dekat kamera: memudar bila menutupi kucing / menempel kamera (player_cat.gd, grup cam_fade)
	pivot.add_to_group("cam_fade")
	var sleeve: Material
	if side < 0:
		sleeve = TrapMesh.noise_mat("emak_batik", Color(0.36, 0.12, 0.1), Color(0.62, 0.26, 0.14),
			Color(0.82, 0.6, 0.3), 2.2, 6.0, 0.85, 1.5, 0.3, true)
	else:
		sleeve = TrapMesh.mat("pak_shirt", Color(0.3, 0.42, 0.56), 0.8)
	var skin := TrapMesh.mat("emak_skin", Color(0.72, 0.5, 0.36), 0.6)
	var arm := TrapMesh.pivot(pivot, Vector3(0, 0, -0.3))
	TrapMesh.capsule(arm, Vector3(0, 0, 0.22), 0.065, 0.46, sleeve, Vector3(PI * 0.5, 0, 0))
	TrapMesh.capsule(arm, Vector3(0, 0, 0.5), 0.045, 0.2, skin, Vector3(PI * 0.5, 0, 0))
	var hand := TrapMesh.pivot(arm, Vector3(0, 0.02, 0.62))
	TrapMesh.sphere(hand, Vector3.ZERO, 0.05, skin, Vector3(1.0, 0.8, 1.2))
	var held := _make_sandal(hand)
	held.position = Vector3(0, 0.1, 0.02)
	held.rotation = Vector3(-1.2, 0, 0)
	held.scale = Vector3.ONE
	arm.visible = false
	# Lampu kamar menyala di balik siluet saat giliran jendela ini melempar (tell cahaya)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.5, 0.35, 0.2)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.8, 0.45)
	glow.emission_energy_multiplier = 0.0
	var gm := TrapMesh.box(pivot, Vector3(0.0, 0.52, 0.04), Vector3(0.9, 0.1, 0.004), glow)
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"root": pivot, "arm": arm, "held": held, "face": face, "nrm": nrm, "side": side, "glow": glow}


## Sandal jepit asli: sol membulat dua lapis (putih bawah, biru atas) + tali Y biru (sama dengan Sandal Emak)
func _make_sandal(parent: Node3D) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var white := TrapMesh.mat("sandal_white", Color(0.93, 0.93, 0.9), 0.82)
	var blue := TrapMesh.mat("sandal_blue", Color(0.12, 0.32, 0.72), 0.7)
	TrapMesh.capsule(n, Vector3(0, 0, 0), 0.055, 0.27, white, Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, 0.22))
	TrapMesh.capsule(n, Vector3(0, 0.011, 0), 0.052, 0.265, blue, Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, 0.08))
	TrapMesh.cyl(n, Vector3(0, 0.03, -0.075), 0.006, 0.006, 0.04, blue, Vector3.ZERO, 6)
	for sx in [-1.0, 1.0]:
		TrapMesh.cyl(n, Vector3(0.025 * sx, 0.035, -0.035), 0.007, 0.007, 0.1, blue, Vector3(1.1, 0, -0.9 * sx), 6)
	n.scale = Vector3.ONE * SANDAL_K
	return n


func _physics_process(delta: float) -> void:
	if _frozen:
		return
	var p := _get_player()
	active = p != null and p.global_position.z < active_z_near and p.global_position.z > b_z.y - 6.0
	if not _passed and p != null and p.global_position.z < b_z.y - 0.6 and p.get("is_dead") != true:
		_on_passed()
	if not active:
		_hide_arms()
		return
	var prev := t
	t = fposmod(t + delta, CYCLE)
	for h in 2:
		_schedule_half(h, prev)
	_update_flying()
	_check_hit()


## Mulai ancang-ancang lemparan yang mendarat FLIGHT + WINDUP dtk lagi; lepas sandal tepat FLIGHT sebelum mendarat
func _schedule_half(h: int, prev: float) -> void:
	for th in _throws[h]:
		var tl: float = th["t"]
		var w := _win_index(h, int(th["side"]))
		if _crossed(prev, t, fposmod(tl - FLIGHT - WINDUP, CYCLE)):
			_begin_windup(w, h)
		if _crossed(prev, t, fposmod(tl - FLIGHT, CYCLE)):
			_release(w, h, tl)
	# Animasi ancang-ancang lengan (tangan keluar, terangkat ke belakang)
	for w in range(_arms.size()):
		var a: Dictionary = _arms[w]
		if a.has("wind_t"):
			var k := clampf((_cyc_since(float(a["wind_t"]))) / WINDUP, 0.0, 1.0)
			var arm: Node3D = a["arm"]
			arm.position.z = lerpf(-0.3, 0.05, clampf(k * 2.5, 0.0, 1.0))
			arm.rotation.x = lerpf(0.0, -1.25, clampf((k - 0.3) / 0.7, 0.0, 1.0))


func _win_index(h: int, side: int) -> int:
	for i in range(windows.size()):
		if int(windows[i][2]) == h and int(windows[i][1]) == side:
			return i
	return 0


static func _crossed(a: float, b: float, x: float) -> bool:
	if b >= a:
		return x > a and x <= b
	return x > a or x <= b


func _cyc_since(t0: float) -> float:
	return fposmod(t - t0, CYCLE)


func _begin_windup(w: int, h: int) -> void:
	var a: Dictionary = _arms[w]
	a["wind_t"] = t
	(a["arm"] as Node3D).visible = true
	(a["held"] as Node3D).visible = true
	(a["glow"] as StandardMaterial3D).emission_energy_multiplier = 2.2
	if not _war_announced[h]:
		_war_announced[h] = true
		_play(a["face"], "window_creak", -8.0, 1.4 if int(a["side"]) < 0 else 1.0)
		_play(a["face"], "hus", -6.0, 0.9 if int(a["side"]) < 0 else 0.7)
		var lines := ["Ini sandal siapa, Pak?!", "Punya Emak, nih!"]
		var root: Node3D = a["root"]
		TrapRhythm.float_text(self, to_local(root.global_position) + Vector3(0, 0.75, 0),
			lines[0 if int(a["side"]) < 0 else 1], Color(1.0, 0.85, 0.6), 1.4)


## Lepas sandal: dua sandal (sepasang) melengkung ke titik bidik; bayangan muncul di titik jatuh
func _release(w: int, h: int, t_land: float) -> void:
	var a: Dictionary = _arms[w]
	var side := int(a["side"])
	var hand: Node3D = a["held"]
	var from := hand.global_position
	var arm: Node3D = a["arm"]
	arm.rotation.x = 0.4
	(a["held"] as Node3D).visible = false
	(a["glow"] as StandardMaterial3D).emission_energy_multiplier = 0.4
	a.erase("wind_t")
	var tw := arm.create_tween()
	tw.tween_interval(0.12)
	tw.tween_property(arm, "position:z", -0.3, 0.12)
	tw.tween_callback(func() -> void: arm.visible = false)
	var targets := _aim(h, side)
	for k in range(targets.size()):
		if _pool.is_empty():
			break
		var s: Node3D = _pool.pop_back()
		var sh: MeshInstance3D = _shadow_pool.pop_back()
		var to: Vector3 = targets[k]
		s.visible = true
		s.global_position = from
		sh.visible = true
		sh.global_position = Vector3(to.x, global_position.y + 0.014, to.z)
		_flying.append({"quiet": true} if k > 0 else {})
		_flying[-1].merge({"node": s, "shadow": sh, "from": from + Vector3(0, 0, 0.12 * float(k)), "to": to,
			"t0": t, "yaw": atan2(to.x - from.x, to.z - from.z) + 0.6 * float(k), "landed": false, "spin": 15.0 + 4.0 * float(k)})
	throw_count += 1
	_play(from, "whoosh", -12.0, 0.85 if side < 0 else 0.7, 12.0)


## Titik bidik sepasang sandal. Kucing di paruh ini: Emak = posisi depan kucing (kecepatan × FLIGHT),
## Pak Tetangga = posisi kucing sekarang. Selain itu: kaki tembok seberang (saling serang).
func _aim(h: int, side: int) -> Array:
	var z: Vector2 = _halves[h]
	var p := _get_player()
	var w: Array = windows[_win_index(h, side)]
	var face: Vector3 = w[0]
	var tgt := Vector3(x_max - 0.45 if side < 0 else x_min + 0.45, 0.0, face.z + (0.8 if side < 0 else -0.8))
	var dir := Vector3(0, 0, -1)
	if p != null and p.get("is_dead") != true and p.global_position.z < z.x + 0.3 and p.global_position.z > z.y - 0.3:
		var v: Vector3 = p.get("velocity") if p.get("velocity") != null else Vector3.ZERO
		v.y = 0.0
		if v.length() > 0.5:
			dir = v.normalized()
		tgt = p.global_position + (v * FLIGHT if side < 0 else Vector3.ZERO)
	tgt.x = clampf(tgt.x, x_min + 0.2, x_max - 0.2)
	tgt.z = clampf(tgt.z, z.y + 0.2, z.x - 0.2)
	var second := tgt + dir * PAIR_GAP * (1.0 if side < 0 else -1.0)
	second.x = clampf(second.x, x_min + 0.2, x_max - 0.2)
	second.z = clampf(second.z, z.y + 0.2, z.x - 0.2)
	var gy := global_position.y + 0.02
	return [Vector3(tgt.x, gy, tgt.z), Vector3(second.x, gy, second.z)]


func _update_flying() -> void:
	for i in range(_flying.size() - 1, -1, -1):
		var f: Dictionary = _flying[i]
		var el := _cyc_since(float(f["t0"]))
		var s: Node3D = f["node"]
		var sh: MeshInstance3D = f["shadow"]
		var from: Vector3 = f["from"]
		var to: Vector3 = f["to"]
		if el < FLIGHT:
			var k := el / FLIGHT
			var pos := from.lerp(to, k)
			pos.y += sin(k * PI) * 1.3
			s.global_position = pos
			s.rotation = Vector3(el * float(f["spin"]), float(f["yaw"]), 0.0)
			# Bayangan titik jatuh menebal & membesar menjelang sandal tiba
			var r := lerpf(0.2, 0.42, k)
			sh.scale = Vector3(r * 1.0, 1.0, r * 1.6)
			sh.rotation.y = float(f["yaw"])
			(sh.material_override as StandardMaterial3D).albedo_color.a = lerpf(0.3, 0.95, k)
		elif el < FLIGHT + LIE_TIME:
			if not bool(f["landed"]):
				f["landed"] = true
				s.global_position = to
				s.rotation = Vector3(0.0, float(f["yaw"]) + 0.7, 0.0)
				sh.visible = false
				# satu "plak" per pasang (sandal kedua senyap), redam cepat dengan jarak
				if not f.has("quiet"):
					_play(to, "slap", -10.0, 0.85 + 0.1 * float(i % 3), 13.0)
		else:
			_free_sandal(i)


func _free_sandal(i: int) -> void:
	var f: Dictionary = _flying[i]
	(f["node"] as Node3D).visible = false
	(f["shadow"] as Node3D).visible = false
	_pool.append(f["node"])
	_shadow_pool.append(f["shadow"])
	_flying.remove_at(i)


func _check_hit() -> void:
	var p := _get_player()
	if p == null or p.get("is_dead") == true or p.get("controls_locked") == true:
		return
	if float(p.get("_respawn_grace")) > 0.0:
		return
	var cp := p.global_position
	for f in _flying:
		if bool(f["landed"]):
			continue
		var s: Node3D = f["node"]
		var sp := s.global_position
		# hanya akhir jatuh (sandal setinggi badan kucing) yang mematikan
		if sp.y - 0.05 > cp.y + CAT_H or sp.y + 0.05 < cp.y - 0.05:
			continue
		var d := cp - sp
		d.y = 0.0
		var local := d.rotated(Vector3.UP, -float(f["yaw"]))
		# hitbox ≤ sol visual: setengah lebar 0,05×K (visual 0,055×K), setengah panjang 0,2 (visual 0,38)
		var dx := maxf(absf(local.x) - 0.05 * SANDAL_K, 0.0)
		var dz := maxf(absf(local.z) - HALF.z, 0.0)
		if dx * dx + dz * dz < CAT_R * CAT_R:
			if p.has_method("set_killer"):
				p.call("set_killer", self)
			var kd := (f["to"] as Vector3) - (f["from"] as Vector3)
			kd.y = 0.0
			p.call("hit_by_trap", kd.normalized() if kd.length() > 0.1 else Vector3(0, 0, 1))
			return


func _hide_arms() -> void:
	for a in _arms:
		(a["arm"] as Node3D).visible = false
		(a["glow"] as StandardMaterial3D).emission_energy_multiplier = 0.0
		a.erase("wind_t")
	for i in range(_flying.size() - 1, -1, -1):
		_free_sandal(i)


## Setelah lolos: Emak & Pak Tetangga kompak menengok ke jalan
func _on_passed() -> void:
	_passed = true
	for w in [2, 3]:
		var a: Dictionary = _arms[w]
		TrapRhythm.float_text(self, to_local((a["root"] as Node3D).global_position) + Vector3(0, 0.8, 0),
			"Lho, kucingnya mana?", Color(1.0, 0.92, 0.7), 2.4)
	_play(windows[3][0], "hus", -8.0, 1.1)


func _play(pos: Vector3, sfx: String, db: float, pitch: float, max_d: float = 18.0) -> void:
	if not active and sfx != "hus":
		return
	sound_count += 1
	AudioManager.play_at(pos, sfx, db, pitch, max_d)


func get_death_caption() -> String:
	return death_caption


func get_kill_focus() -> Vector3:
	var p := _get_player()
	return (p.global_position if p != null else global_position) + Vector3(0, 0.6, 0)


## Paruh damai saat ini (0 = A, 1 = B, -1 = keduanya perang) — untuk uji & dekor
func dry_half() -> int:
	if t < DRY - 0.05:
		return 0
	if t < DRY * 2.0 - 0.05:
		return 1
	return -1


func freeze_trap() -> void:
	_frozen = true
	phase = 7
	_hide_arms()


func reset_pattern() -> void:
	t = START_T
	_war_announced = [false, false]
	_hide_arms()


func _on_player_respawned(p: Node3D) -> void:
	if _frozen:
		return
	if p.global_position.distance_to(Vector3((x_min + x_max) * 0.5, 0, a_z.x)) < 40.0:
		reset_pattern()


func _get_player() -> Node3D:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player
