class_name TrapRhythm
extends Node3D
## Kerangka ritme trap bersama: Umpan → Tell → Wind-up → Commit → Recovery.
##
## Subclass cukup membangun visual + area di `_build()` lalu mengisi hook virtual.
## Aturan yang dijaga kerangka ini (lihat docs/BRIEF_GAMEPLAY_TRAP.md §3):
## - wind-up ancaman nyata minimal MIN_WINDUP; tell selalu diegetik & khas tiap benda (subclass);
## - hitbox (`make_hazard`) hanya monitoring selama COMMIT dan bentuknya dibuat dari ukuran visual;
## - recovery = jendela aman sempit untuk lewat (jalan/sprint, tanpa dash); trap tidak bisa dikalahkan dan tetap hidup;
## - recovery palsu (`fake_recovery`): trap pura-pura selesai, lalu menyerang susulan dengan tell khas yang sama;
## - tipuan (`fake_windups`) boleh ada, tapi tanpa tanda khas ancaman nyata (dipelajari setelah mati);
## - Meong Pancingan (`hear_meow`): trap bisa terpancing, pura-pura tuli, atau menyerang terlambat;
## - saat kucing respawn di dekatnya, trap di-reset ke idle dan diblok sebentar.
## Tahap A+ (§12 brief):
## - kombo: tell (wind-up) trap kedua menunggu ≥ COMBO_GAP sesudah commit trap lain di dekatnya,
##   dan trap ketiga menunggu bila dua trap lain baru saja commit (kombinasi maksimal 2 berurutan);
## - pola: 2–3 varian tetap per trap, maju satu langkah setelah kucing lolos 2× berturut-turut (tanpa acak);
## - setiap wind-up (nyata atau tipuan) memberi tahu kucing (kepala menoleh netral, idle batal);
## - commit memberi shake kecil 0,04 m / 0,1 dtk bila kucing dekat; caption polaroid per trap.

enum Phase { IDLE, TELL, WINDUP, COMMIT, RECOVERY, FAKE_REST, COOLDOWN, FROZEN }
## ATTACK = terpancing langsung; IGNORE = pura-pura tuli; LATE = menunggu dulu lalu menyerang
enum Lure { ATTACK, IGNORE, LATE }

## Tahap 1 rombak (dash dibuang): tell/wind-up ancaman nyata minimal 0,7 dtk
const MIN_WINDUP: float = 0.7
## Batas bawah recovery: cukup untuk beberapa langkah sprint
const MIN_RECOVERY: float = 0.55
const RESPAWN_RESET_RADIUS: float = 14.0
const RESPAWN_BLOCK_TIME: float = 1.0
const COMBO_GAP: float = 0.6
const COMBO_WINDOW: float = 2.5
const COMBO_RADIUS: float = 14.0
const PASSES_TO_SHIFT: int = 2
## Jejak commit terbaru semua trap: [{t, pos, id}] (bersama untuk kombo)
static var _commits: Array = []
## Trap yang sedang tell (wind-up): id -> {t, pos}. Trap kedua di dekatnya menunggu commit pertama.
static var _telling: Dictionary = {}
const TELL_RADIUS: float = 8.0
## Jejak alasan pemicu gagal (dibaca uji headless / debug). Hanya diisi bila `trace` aktif.
static var trace: bool = false
var block_log: Array[String] = []
var _last_block: String = ""

@export var windup_time: float = 0.5
## Jendela lewat (Tahap A: dipersingkat dari 1.4 → 0.8 dtk)
@export var recovery_time: float = 0.8
## Jeda sebelum trap siap memicu lagi (Tahap A: 1.0 → 0.4 dtk)
@export var cooldown_time: float = 0.4
## Recovery palsu: setelah recovery, trap pura-pura selesai selama fake_rest_time
## lalu menyerang susulan (wind-up dengan tell khas yang sama, min 0.7 dtk) bila kucing masih dekat
@export var fake_recovery: bool = false
@export var fake_rest_time: float = 0.45
## Jarak kucing (dari titik meong trap) agar serangan susulan dilakukan
@export var followup_radius: float = 5.5
@export var tell_radius: float = 9.0
## Jumlah wind-up tipuan di awal (tanpa tanda khas ancaman nyata, lalu "Bercanda~")
@export var fake_windups: int = 0
@export var lure_mode: Lure = Lure.ATTACK
## Untuk Lure.LATE: jeda sebelum wind-up setelah mendengar meong
@export var lure_delay: float = 1.1
@export var punchline: String = ""
@export var fake_text: String = "Bercanda~"
@export var ignore_text: String = "...hm? Nggak dengar."
@export var say_height: float = 2.4
## Hanya visual + collider (dekorasi yang identik dengan versi trap, agar kebohongannya tetap jalan)
@export var decor_only: bool = false
## Caption polaroid kematian (kosong = punchline)
@export var death_caption: String = ""
## Jumlah varian pola tetap (2–3). Varian maju setelah kucing lolos 2× berturut-turut.
@export_range(1, 3) var pattern_variants: int = 3
@export var commit_shake: bool = true

var phase: Phase = Phase.IDLE
var phase_time: float = 0.0
## Lama wind-up (tell) terakhir sebelum commit nyata, dtk (dibaca uji: harus ≥ MIN_WINDUP)
var last_tell_time: float = -1.0
var is_fake_run: bool = false
## true bila serangan ini dipicu meong (subclass boleh membidik sumber suara)
var lured: bool = false
var lure_pos: Vector3 = Vector3.ZERO

var _player: Node3D
var _fakes_left: int = 0
var _respawn_block: float = 0.0
var _late_t: float = -1.0
var _followup_used: bool = false
## true selama wind-up/commit serangan susulan recovery palsu
var is_followup: bool = false
var _trigger_count: int = 0
var _triggers: Array[Area3D] = []
var _hazards: Array[Area3D] = []
var variant: int = 0
var _pass_streak: int = 0
var _engaged: bool = false
var _killed_this_cycle: bool = false
## Varian "tipu": satu wind-up tipuan sebelum serangan nyata tiap siklus
var _cycle_fake: bool = false
var _cycle_faked: bool = false
var _base_fake_recovery: bool = false
var _base_windup: float = 0.5
var _base_fake_rest: float = 0.45
## Trap tetangga yang tidak boleh menyerang bersamaan (mis. Mobil Sein ↔ Mobil Alarm): trap ini menunggu
## selama rival wind-up/commit/recovery/recovery palsu atau sedang kembali ke posisi.
var rivals: Array[Node3D] = []


## Cahaya tell khas benda (mata di celah kotak surat, mata anjing, lampu kamar Emak...): menyala berkedip hanya
## selama wind-up ancaman NYATA (tipuan tetap gelap = bisa dipelajari). Bukan ikon: menempel di bagian benda.
var _tell_glows: Array[StandardMaterial3D] = []


func add_tell_glow(parent: Node3D, pos: Vector3, radius: float, col: Color, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col.darkened(0.6)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.0
	m.roughness = 0.3
	var mi := TrapMesh.sphere(parent, pos, radius, m, scl, 10)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tell_glows.append(m)
	return mi


func _update_tell_glow() -> void:
	if _tell_glows.is_empty():
		return
	var e := 0.0
	if phase == Phase.WINDUP and not is_fake_run:
		e = 5.0 if fmod(phase_time, 0.16) < 0.1 else 1.6
	for m in _tell_glows:
		m.emission_energy_multiplier = e


func rival_busy() -> bool:
	for r in rivals:
		if not is_instance_valid(r):
			continue
		var ph := int(r.get("phase"))
		if ph == Phase.WINDUP or ph == Phase.COMMIT or ph == Phase.RECOVERY or ph == Phase.FAKE_REST:
			return true
		if r.get("returning") == true or r.get("_returning") == true:
			return true
	return false


func _ready() -> void:
	windup_time = maxf(windup_time, MIN_WINDUP)
	recovery_time = maxf(recovery_time, MIN_RECOVERY)
	_fakes_left = fake_windups
	_build()
	windup_time = maxf(windup_time, MIN_WINDUP)
	_base_fake_recovery = fake_recovery
	_base_windup = windup_time
	_base_fake_rest = fake_rest_time
	if decor_only:
		for a in find_children("*", "Area3D", true, false):
			a.queue_free()
		_hazards.clear()
		_triggers.clear()
		set_physics_process(false)
		return
	add_to_group("traps")
	GameManager.player_respawned.connect(_on_player_respawned)


# ---------------------------------------------------------------- hook virtual
func _build() -> void: pass
## Dipanggil tiap frame saat IDLE/TELL; `near` = kucing dalam tell_radius. Tempat tell diegetik.
func _idle_process(_delta: float, _near: bool) -> void: pass
## Pemicu terpenuhi tetapi ditahan (kombo/rival/respawn). Subclass boleh menyimpan pemicu tertunda.
func _on_trigger_blocked(_why: String) -> void: pass
## Kapan trap menyerang (default: kucing ada di trigger area)
func _should_trigger() -> bool: return player_in_trigger()
func _on_windup_start() -> void: pass
func _windup_process(_delta: float, _progress: float) -> void: pass
func _on_commit_start() -> void: pass
## Kembalikan true bila commit selesai (masuk recovery)
func _commit_process(_delta: float, _t: float) -> bool: return true
func _on_recovery_start() -> void: pass
func _recovery_process(_delta: float, _t: float) -> void: pass
func _on_reset() -> void: pass
func _on_fake() -> void: pass
func _on_kill_gag() -> void: pass
## Reaksi saat pura-pura tidak mendengar meong (gerak kecil khas benda)
func _on_ignore_meow() -> void: pass
## Recovery palsu: trap berpose "sudah selesai" (subclass menganimasikan pose normal)
func _on_fake_rest() -> void: pass
## Varian pola tetap (0 = sesuai konfigurasi). Tell tetap sama; yang berubah urutan/waktu.
## Default: 1 = recovery palsu dibalik (ada/tidak serangan susulan), 2 = satu tipuan sebelum serangan nyata.
func _variant_setup(v: int) -> void:
	fake_recovery = _base_fake_recovery
	windup_time = _base_windup
	fake_rest_time = _base_fake_rest
	_cycle_fake = false
	match v:
		1:
			fake_recovery = not _base_fake_recovery
		2:
			_cycle_fake = true
## Caption polaroid
func get_death_caption() -> String:
	return death_caption if death_caption != "" else punchline
## Titik yang diukur Meong Pancingan (default origin trap)
func get_meow_point() -> Vector3:
	return global_position
## Arah pental kucing saat kena (default menjauh dari trap)
func _knock_dir(player: Node3D) -> Vector3:
	var d := player.global_position - global_position
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.01 else Vector3.BACK
## Titik fokus kill cam
func get_kill_focus() -> Vector3:
	return global_position + Vector3(0.0, 1.0, 0.0)



# ---------------------------------------------------------------- prediksi (fondasi waktu, bersama)
## Serangan tiba 0,75–0,9 dtk sesudah tell dimulai: trap memicu dari posisi kucing yang DIPERKIRAKAN saat hitbox
## aktif, bukan posisi sekarang. Laju dihaluskan ±0,1 dtk (eksponensial) agar satu frame belok/berhenti tidak
## membuat tebakan melompat. Lurus terus = kena; berhenti, berbalik, atau belok setelah tell = lolos.
const PREDICT_SMOOTH: float = 0.1
var smooth_vel: Vector3 = Vector3.ZERO


func _track_player(delta: float) -> void:
	var p := get_player()
	if p == null:
		return
	var v: Variant = p.get("velocity")
	var vel: Vector3 = v if v is Vector3 else Vector3.ZERO
	vel.y = 0.0
	if p.get("is_dead") == true:
		vel = Vector3.ZERO
	smooth_vel = smooth_vel.lerp(vel, clampf(delta / PREDICT_SMOOTH, 0.0, 1.0))


## Posisi kucing (dunia) yang diperkirakan `t` dtk lagi, dari laju yang dihaluskan
func predict_player_pos(t: float) -> Vector3:
	var p := get_player()
	if p == null:
		return global_position
	return p.global_position + smooth_vel * maxf(t, 0.0)


## true bila kucing (sekarang atau perkiraan `t` dtk lagi) berada di kotak lokal `center` ± `half`.
## Dipakai trap yang hitbox-nya aktif `t` dtk setelah tell: tell dimulai saat kucing diperkirakan masuk area hantam.
func predicted_in_box(t: float, center: Vector3, half: Vector3, max_dist: float = 9.0) -> bool:
	var p := get_player()
	if p == null or p.get("is_dead") == true:
		return false
	if p.global_position.distance_to(global_position) > max_dist:
		return false
	for q in [p.global_position, predict_player_pos(t)]:
		var lp := to_local(q) - center
		if absf(lp.x) <= half.x and absf(lp.y) <= half.y + 1.0 and absf(lp.z) <= half.z:
			return true
	return false

# ---------------------------------------------------------------- pembangun area
## Area pemicu (monitorable=false). Kembalikan area agar subclass bisa menaruhnya.
func make_trigger(size: Vector3, offset: Vector3, parent: Node3D = null) -> Area3D:
	var a := _make_box_area(size, offset, parent if parent != null else self)
	a.name = "TriggerZone"
	a.body_entered.connect(_on_trigger_body_entered)
	a.body_exited.connect(_on_trigger_body_exited)
	_triggers.append(a)
	return a


func _on_trigger_body_entered(b: Node3D) -> void:
	if _is_player(b):
		_trigger_count += 1


func _on_trigger_body_exited(b: Node3D) -> void:
	if _is_player(b):
		_trigger_count = maxi(_trigger_count - 1, 0)


## Cek langsung tumpang-tindih (tahan teleport/respawn, tidak bergantung hitungan masuk/keluar)
func player_in_trigger() -> bool:
	if _trigger_count <= 0 and phase != Phase.TELL:
		return false
	for a in _triggers:
		for b in a.get_overlapping_bodies():
			if _is_player(b):
				return true
	return false


## Hitbox mematikan. Ukuran harus ≤ visual bagian berbahaya. Aktif hanya selama COMMIT.
func make_hazard(size: Vector3, offset: Vector3, parent: Node3D) -> Area3D:
	var a := _make_box_area(size, offset, parent)
	a.name = "Hazard"
	a.monitoring = false
	_hazards.append(a)
	return a


func _make_box_area(size: Vector3, offset: Vector3, parent: Node3D) -> Area3D:
	var a := Area3D.new()
	a.monitorable = false
	a.position = offset
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	a.add_child(cs)
	parent.add_child(a)
	return a


# ---------------------------------------------------------------- siklus
func _physics_process(delta: float) -> void:
	phase_time += delta
	_track_player(delta)
	_update_tell_glow()
	_respawn_block = maxf(_respawn_block - delta, 0.0)
	match phase:
		Phase.IDLE, Phase.TELL:
			var p := get_player()
			var near: bool = p != null and p.get("is_dead") != true \
				and p.global_position.distance_to(global_position) < tell_radius
			if near and phase == Phase.IDLE:
				_enter(Phase.TELL)
			elif not near and phase == Phase.TELL:
				_enter(Phase.IDLE)
			_idle_process(delta, near)
			if _late_t >= 0.0:
				_late_t -= delta
				if _late_t < 0.0 and _respawn_block <= 0.0:
					if combo_blocked(self) or rival_busy():
						_late_t = 0.05
					else:
						_start_windup()
			elif p != null and p.get("is_dead") != true and _should_trigger():
				var why := ""
				if _respawn_block > 0.0:
					why = "respawn_block"
				elif rival_busy():
					why = "rival"
				else:
					why = combo_block_reason(self)
				if why == "":
					_note_block("")
					lured = false
					_start_windup()
				else:
					_note_block(why)
					_on_trigger_blocked(why)
			else:
				_note_block("")
		Phase.WINDUP:
			_windup_process(delta, clampf(phase_time / windup_time, 0.0, 1.0))
			if phase_time >= windup_time:
				if is_fake_run:
					end_tell(self)
					_on_fake()
					say(fake_text, Color(0.75, 0.95, 1.0))
					AudioManager.play_at(global_position + Vector3(0, 1.0, 0), "fake", -8.0, 1.0, 14.0)
					_enter(Phase.COOLDOWN)
				else:
					last_tell_time = phase_time
					_enter(Phase.COMMIT)
					_commit_feedback()
					_on_commit_start()
		Phase.COMMIT:
			_check_hazards()
			if _commit_process(delta, phase_time):
				_set_all_hazards(false)
				_enter(Phase.RECOVERY)
				_on_recovery_start()
		Phase.RECOVERY:
			_recovery_process(delta, phase_time)
			if phase_time >= recovery_time:
				if fake_recovery and not _followup_used and _player_near_for_followup():
					_followup_used = true
					_enter(Phase.FAKE_REST)
					_on_fake_rest()
				else:
					_finish_cycle()
		Phase.FAKE_REST:
			if phase_time >= fake_rest_time:
				if _respawn_block <= 0.0 and _player_near_for_followup():
					is_followup = true
					is_fake_run = false
					_enter(Phase.WINDUP)
					begin_tell(self)
					notify_tell(self, get_meow_point())
					_on_windup_start()
				else:
					_finish_cycle()
		Phase.COOLDOWN:
			if phase_time >= cooldown_time:
				_enter(Phase.IDLE)
		_:
			pass


func _finish_cycle() -> void:
	# Lolos = kucing dekat saat commit dan tidak mati oleh trap ini di siklus ini
	if _engaged and not _killed_this_cycle:
		var p := get_player()
		if p != null and p.get("is_dead") != true:
			_pass_streak += 1
			if _pass_streak >= PASSES_TO_SHIFT and pattern_variants > 1:
				_pass_streak = 0
				variant = (variant + 1) % pattern_variants
				_variant_setup(variant)
	_engaged = false
	_killed_this_cycle = false
	_cycle_faked = false
	_on_reset()
	lured = false
	is_followup = false
	_followup_used = false
	_enter(Phase.COOLDOWN)


func _player_near_for_followup() -> bool:
	var p := get_player()
	return p != null and p.get("is_dead") != true \
		and p.global_position.distance_to(get_meow_point()) < followup_radius


func _enter(p: Phase) -> void:
	phase = p
	phase_time = 0.0


func _start_windup() -> void:
	_late_t = -1.0
	is_followup = false
	_followup_used = false
	is_fake_run = _fakes_left > 0
	if is_fake_run:
		_fakes_left -= 1
	elif _cycle_fake and not _cycle_faked and not lured:
		is_fake_run = true
		_cycle_faked = true
	_enter(Phase.WINDUP)
	begin_tell(self)
	notify_tell(self, get_meow_point())
	_on_windup_start()


## Commit dimulai: catat untuk kombo, tandai kucing "terlibat" (untuk hitungan lolos), shake kecil
func _commit_feedback() -> void:
	end_tell(self)
	register_commit(self)
	var p := get_player()
	_engaged = p != null and p.get("is_dead") != true \
		and p.global_position.distance_to(get_meow_point()) < maxf(followup_radius, 5.5)
	if commit_shake and p != null and p.has_method("shake_commit"):
		p.call("shake_commit", get_meow_point())


# ---------------------------------------------------------------- kombo (bersama semua trap)
## Jam kombo = waktu fisika game (bukan jam dinding): jeda kombo tetap benar saat frame tersendat / dijeda
static func _now() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)


static func register_commit(n: Node3D) -> void:
	var now := _now()
	_commits = _commits.filter(func(c: Dictionary) -> bool: return now - float(c["t"]) < COMBO_WINDOW + 0.5)
	_commits.append({"t": now, "pos": n.global_position, "id": n.get_instance_id()})


## true bila trap ini harus menunda tell-nya: trap lain di dekat baru commit < COMBO_GAP,
## atau dua trap lain sudah commit dalam COMBO_WINDOW (kombinasi maksimal 2 berurutan).
static func combo_blocked(n: Node3D) -> bool:
	return combo_block_reason(n) != ""


## Catat perubahan alasan tertahan (sekali per perubahan, bukan tiap frame)
func _note_block(why: String) -> void:
	if why == _last_block:
		return
	_last_block = why
	if why == "" or not trace:
		return
	var p := get_player()
	var msg := "%.2f %s blocked=%s cat=%s" % [_now(), name, why, str(p.global_position.snappedf(0.01)) if p != null else "-"]
	block_log.append(msg)
	print("TRAP_BLOCK ", msg)


## Alasan kombo menahan tell trap ini ("" = bebas): "tell:<trap>", "gap:<trap>", "max2"
static func combo_block_reason(n: Node3D) -> String:
	var now := _now()
	for id in _telling.keys():
		var e: Dictionary = _telling[id]
		if now - float(e["t"]) > 2.0:
			_telling.erase(id)
		elif int(id) != n.get_instance_id() and (e["pos"] as Vector3).distance_to(n.global_position) < TELL_RADIUS:
			var o := instance_from_id(int(id)) as Node
			return "tell:%s" % (o.name if o != null else "?")
	var ids := {}
	for c in _commits:
		if int(c["id"]) == n.get_instance_id():
			continue
		if (c["pos"] as Vector3).distance_to(n.global_position) > COMBO_RADIUS:
			continue
		var age := now - float(c["t"])
		if age < COMBO_GAP:
			var o2 := instance_from_id(int(c["id"])) as Node
			return "gap:%s" % (o2.name if o2 != null else "?")
		if age < COMBO_WINDOW:
			ids[c["id"]] = true
	return "max2" if ids.size() >= 2 else ""


static func begin_tell(n: Node3D) -> void:
	_telling[n.get_instance_id()] = {"t": _now(), "pos": n.global_position}
	# Tell di dekat kucing: BGM merunduk agar decit/klik/geram terdengar jelas
	var p := n.get_tree().get_first_node_in_group("player") as Node3D if n.is_inside_tree() else null
	if p != null and p.global_position.distance_to(n.global_position) < 14.0:
		AudioManager.duck_bgm(1.4)


static func end_tell(n: Node3D) -> void:
	_telling.erase(n.get_instance_id())


## Beri tahu kucing ada tell (nyata/tipuan/umpan sama saja): kepala menoleh, idle batal bila dekat
static func notify_tell(n: Node3D, pos: Vector3) -> void:
	if n == null or not n.is_inside_tree():
		return
	var p := n.get_tree().get_first_node_in_group("player")
	if p != null and p.has_method("notice_danger"):
		p.call("notice_danger", pos)


## Meong Pancingan dari kucing. Kembalikan true bila trap "bereaksi" (untuk umpan balik HUD).
func hear_meow(from: Vector3) -> bool:
	if phase != Phase.IDLE and phase != Phase.TELL:
		return false
	if _respawn_block > 0.0 or _late_t >= 0.0:
		return false
	match lure_mode:
		Lure.IGNORE:
			say(ignore_text, Color(0.85, 0.85, 0.8), 1.2)
			_on_ignore_meow()
			return false
		Lure.LATE:
			lured = true
			lure_pos = from
			_late_t = lure_delay
			return true
		_:
			lured = true
			lure_pos = from
			if rival_busy() or combo_blocked(self):
				_late_t = 0.05
			else:
				_start_windup()
			return true


func set_hazard(a: Area3D, on: bool) -> void:
	a.monitoring = on


func _set_all_hazards(on: bool) -> void:
	for a in _hazards:
		a.set_deferred("monitoring", on)


func _check_hazards() -> void:
	for a in _hazards:
		if not a.monitoring:
			continue
		for b in a.get_overlapping_bodies():
			if _is_player(b):
				kill_player(b)
				return


func kill_player(p: Node3D, dir: Vector3 = Vector3.ZERO) -> void:
	if p.get("is_dead") == true or p.get("controls_locked") == true:
		return
	_killed_this_cycle = true
	_pass_streak = 0
	if p.has_method("set_killer"):
		p.call("set_killer", self)
	p.call("hit_by_trap", dir if dir != Vector3.ZERO else _knock_dir(p))


## Dipanggil kucing selama kill cam: trap pamer gag puas
## (Tahap A+: caption tampil di polaroid, bukan teks melayang; trap cukup pamer gerak + suara)
func kill_gag() -> void:
	_on_kill_gag()


func freeze_trap() -> void:
	end_tell(self)
	_set_all_hazards(false)
	_late_t = -1.0
	_enter(Phase.FROZEN)


func _on_player_respawned(p: Node3D) -> void:
	if phase == Phase.FROZEN:
		return
	if p.global_position.distance_to(global_position) > RESPAWN_RESET_RADIUS:
		return
	end_tell(self)
	_set_all_hazards(false)
	_late_t = -1.0
	lured = false
	is_followup = false
	_followup_used = false
	_engaged = false
	_killed_this_cycle = false
	_cycle_faked = false
	_on_reset()
	_enter(Phase.IDLE)
	_respawn_block = RESPAWN_BLOCK_TIME


# ---------------------------------------------------------------- utilitas
func get_player() -> Node3D:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player


func _is_player(body: Node) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")


## Teks melayang di atas trap (punchline, tipuan)
func say(text: String, color: Color = Color.WHITE, duration: float = 1.6) -> void:
	float_text(self, Vector3(0.0, say_height, 0.0), text, color, duration)


static func float_text(parent: Node3D, local_pos: Vector3, text: String, color: Color = Color.WHITE, duration: float = 1.6) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var old := parent.get_node_or_null("SayLabel")
	if old != null:
		old.name = "SayLabelOld"
		old.queue_free()
	var l := Label3D.new()
	l.name = "SayLabel"
	l.text = text
	l.font_size = 54
	l.outline_size = 14
	l.pixel_size = 0.0055
	l.modulate = color
	l.outline_modulate = Color(0.12, 0.06, 0.02)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 3
	l.position = local_pos
	parent.add_child(l)
	l.scale = Vector3.ONE * 0.5
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", local_pos.y + 0.35, duration)
	tw.tween_property(l, "modulate:a", 0.0, 0.25)
	tw.tween_callback(l.queue_free)
