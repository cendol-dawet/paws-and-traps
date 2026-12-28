extends Node3D
## Hujan Sandal Emak (final Zone 1). Kebohongan: "karpet merah sudah kelihatan, tinggal lari".
## Lintasan dibagi dua paruh (A dekat, B jauh) dengan pos ronda beratap di tengah. Pola tetap (tanpa acak):
## siklus CYCLE dtk; A kering [0, DRY), B kering [DRY, 2*DRY), lalu keduanya basah sebentar.
## Paruh basah dihujani rentetan (volley) sandal tiap VOLLEY_GAP dtk dari ketinggian DROP_H.
## Tell: sandal terlihat jatuh ≥ 1 dtk sebelum menyentuh tinggi kucing + teriakan Emak saat paruh mulai basah.
## Hitbox = badan sandal (0,17 × 0,40 m) pada posisi jatuhnya saat itu; tidak ada area mematikan lain.
## Kering DRY dtk cukup untuk menyeberangi satu paruh dengan sprint (A 13 m ≈ 2,6 dtk, B 13,8 m ≈ 2,7 dtk),
## tidak cukup dengan jalan (3,8 m/s × 3,2 dtk = 12,2 m). B sengaja lebih panjang: sisa stamina sprint nonstop
## (±0,9 dtk) + jalan hanya menempuh ±13,5 m dalam jendela B. Sprint nonstop A→B kehabisan stamina (3,5 dtk) di tengah B; yang istirahat
## satu siklus di pos ronda lolos. Trap tidak bisa dikalahkan: pola berjalan terus, respawn mengulang pola.

const DRY: float = 3.2
const BOTH_WET: float = 0.4
const CYCLE: float = DRY * 2.0 + BOTH_WET
const VOLLEY_GAP: float = 0.6
const DROP_H: float = 5.2
const FALL_G: float = 7.0
const LIE_TIME: float = 0.45
const COL_GAP: float = 0.5
const ROW_GAP: float = 0.62
const HALF := Vector3(0.083, 0.03, 0.2)
const CAT_R: float = 0.18
const CAT_H: float = 0.58
## Fase awal (respawn/scene): A baru mulai basah, B kering = pemain melihat satu putaran dulu
const START_T: float = DRY

@export var x_min: float = -4.0
@export var x_max: float = 2.0
## Paruh A dan B: [z_dekat, z_jauh] (z_jauh < z_dekat, kucing berjalan ke -Z)
@export var a_z: Vector2 = Vector2(-69.0, -81.5)
@export var b_z: Vector2 = Vector2(-84.1, -96.6)
@export var death_caption: String = "Hujan sandal reda 3,2 detik. Staminamu 3,5 detik. Pos ronda gratis, lho."

var t: float = START_T
var phase: int = 0  # dibaca test/HUD; 7 = beku (selaras TrapRhythm.Phase.FROZEN)
var _frozen: bool = false
var _mm: Array[MultiMesh] = []
var _halves: Array = []
var _volleys: Array = []   # per paruh: Array[float] waktu mendarat dalam siklus
var _shout_done: Array = [false, false]
var _player: Node3D


func _ready() -> void:
	add_to_group("traps")
	_halves = [a_z, b_z]
	for h in 2:
		_volleys.append(_volley_times(h))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _sandal_mesh()
		var n := _cols() * _rows(h) * 3
		mm.instance_count = n
		mm.visible_instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.extra_cull_margin = 8.0
		add_child(mmi)
		_mm.append(mm)
	GameManager.player_respawned.connect(_on_player_respawned)


## Waktu mendarat rentetan untuk paruh h (dalam siklus). Paruh basah = kebalikan jendela keringnya.
func _volley_times(h: int) -> Array:
	var dry_start := 0.0 if h == 0 else DRY
	var dry_end := dry_start + DRY
	var out: Array = []
	# basah dari dry_end sampai dry_start + CYCLE; rentetan terakhir tepat sebelum kering dimulai
	var tl := dry_start + CYCLE - 0.05
	while tl >= dry_end - VOLLEY_GAP * 0.5:
		out.append(fposmod(tl, CYCLE))
		tl -= VOLLEY_GAP
	return out


func _cols() -> int:
	return int(floor((x_max - x_min) / COL_GAP)) + 1


func _rows(h: int) -> int:
	var z: Vector2 = _halves[h]
	return int(floor(absf(z.x - z.y) / ROW_GAP)) + 1


## Sandal jepit 1,5× sandal jendela Emak: sol putih + lapis biru (satu mesh gabungan untuk MultiMesh)
func _sandal_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sole := BoxMesh.new()
	sole.size = Vector3(HALF.x * 2.0, 0.035, HALF.z * 2.0)
	st.set_color(Color(0.93, 0.93, 0.9))
	st.append_from(sole, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)))
	var top := BoxMesh.new()
	top.size = Vector3(HALF.x * 1.8, 0.02, HALF.z * 1.9)
	st.append_from(top, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.027, 0)))
	var strap := BoxMesh.new()
	strap.size = Vector3(HALF.x * 1.6, 0.02, 0.025)
	st.append_from(strap, 0, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.05, -0.05)))
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.36, 0.78)
	mat.roughness = 0.7
	m.surface_set_material(0, mat)
	return m


func _cell(h: int, i: int, j: int, k: int) -> Vector3:
	var z: Vector2 = _halves[h]
	var ox := COL_GAP * 0.5 * float(k % 2)
	var oz := ROW_GAP * 0.5 * float((k / 2) % 2)
	var x := x_min + 0.1 + float(i) * COL_GAP + ox
	var zz := z.x - 0.2 - float(j) * ROW_GAP - oz
	return Vector3(minf(x, x_max - 0.1), 0.0, maxf(zz, z.y + 0.2))


## Tinggi sandal rentetan yang mendarat di tl pada waktu siklus `now` (−1 = tidak terlihat)
func _height(now: float, tl: float) -> float:
	var dt := fposmod(tl - now + CYCLE * 0.5, CYCLE) - CYCLE * 0.5   # waktu sampai mendarat
	var fall := sqrt(2.0 * DROP_H / FALL_G)
	if dt > fall or dt < -LIE_TIME:
		return -1.0
	if dt <= 0.0:
		return 0.0
	var s := fall - dt
	return maxf(DROP_H - 0.5 * FALL_G * s * s, 0.0)


func _physics_process(delta: float) -> void:
	if _frozen:
		return
	var prev := t
	t = fposmod(t + delta, CYCLE)
	for h in 2:
		_update_half(h, prev)
	_check_hit()


func _update_half(h: int, prev: float) -> void:
	var mm := _mm[h]
	var idx := 0
	var vol: Array = _volleys[h]
	var cols := _cols()
	var rows := _rows(h)
	for k in range(vol.size()):
		var tl: float = vol[k]
		var y := _height(t, tl)
		if y < 0.0:
			continue
		# teriakan Emak saat rentetan pertama paruh ini mulai terlihat jatuh (tell paruh basah)
		if k == vol.size() - 1 and not _shout_done[h]:
			_shout_done[h] = true
			AudioManager.play("hus", -7.0, 0.9 + 0.15 * float(h))
		for j in rows:
			for i in cols:
				if idx >= mm.instance_count:
					break
				var p := _cell(h, i, j, k) + Vector3(0, y + 0.02, 0)
				var spin := 0.0 if y < 1.4 else (y * 2.3 + float(i + j))
				var b := Basis(Vector3.UP, 0.35 * float((i * 7 + j * 3 + k) % 5 - 2)) * Basis(Vector3.RIGHT, spin)
				mm.set_instance_transform(idx, Transform3D(b, to_local(p) if is_inside_tree() else p))
				mm.set_instance_color(idx, Color(1, 1, 1))
				idx += 1
		if y == 0.0 and _height(prev, tl) > 0.0:
			AudioManager.play("slap", -9.0, 0.8 + 0.1 * float(k % 3))
	mm.visible_instance_count = idx
	# reset teriakan saat paruh kering
	if idx == 0:
		_shout_done[h] = false


func _check_hit() -> void:
	var p := _get_player()
	if p == null or p.get("is_dead") == true or p.get("controls_locked") == true:
		return
	if float(p.get("_respawn_grace")) > 0.0:
		return
	var cp := p.global_position
	var ground := global_position.y
	for h in 2:
		var z: Vector2 = _halves[h]
		if cp.z > z.x + 0.4 or cp.z < z.y - 0.4:
			continue
		var vol: Array = _volleys[h]
		for k in range(vol.size()):
			var y := _height(t, vol[k])
			if y <= 0.0:
				continue
			var sy := ground + y + 0.02
			if sy - HALF.y > cp.y + CAT_H + 0.05 or sy + HALF.y < cp.y - 0.05:
				continue
			# sandal terdekat di grid rentetan ini
			var c0 := _cell(h, 0, 0, k)
			var i := clampi(int(round((cp.x - c0.x) / COL_GAP)), 0, _cols() - 1)
			var j := clampi(int(round((c0.z - cp.z) / ROW_GAP)), 0, _rows(h) - 1)
			for di in [-1, 0, 1]:
				for dj in [-1, 0, 1]:
					var ii: int = clampi(i + di, 0, _cols() - 1)
					var jj: int = clampi(j + dj, 0, _rows(h) - 1)
					var c := _cell(h, ii, jj, k)
					var dx := maxf(absf(cp.x - c.x) - HALF.x, 0.0)
					var dz := maxf(absf(cp.z - c.z) - HALF.z, 0.0)
					if dx * dx + dz * dz < CAT_R * CAT_R:
						_kill(p)
						return


func _kill(p: Node3D) -> void:
	if p.has_method("set_killer"):
		p.call("set_killer", self)
	p.call("hit_by_trap", Vector3(0, 0, 1))


func get_death_caption() -> String:
	return death_caption


func get_kill_focus() -> Vector3:
	var p := _get_player()
	return (p.global_position if p != null else global_position) + Vector3(0, 0.6, 0)


## Paruh kering saat ini (0 = A, 1 = B, -1 = keduanya basah) — untuk uji & dekor
func dry_half() -> int:
	if t < DRY - 0.05:
		return 0
	if t < DRY * 2.0 - 0.05:
		return 1
	return -1


func freeze_trap() -> void:
	_frozen = true
	phase = 7
	for mm in _mm:
		mm.visible_instance_count = 0


func reset_pattern() -> void:
	t = START_T
	_shout_done = [false, false]


func _on_player_respawned(p: Node3D) -> void:
	if _frozen:
		return
	if p.global_position.distance_to(Vector3((x_min + x_max) * 0.5, 0, a_z.x)) < 40.0:
		reset_pattern()


func _get_player() -> Node3D:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player
