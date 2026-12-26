class_name TrapRhythm
extends Node3D
## Kerangka ritme trap bersama: Umpan → Tell → Wind-up → Commit → Recovery.
##
## Subclass cukup membangun visual + area di `_build()` lalu mengisi hook virtual.
## Aturan yang dijaga kerangka ini (lihat docs/BRIEF_GAMEPLAY_TRAP.md §3):
## - wind-up ancaman nyata minimal MIN_WINDUP; tell selalu diegetik & khas tiap benda (subclass);
## - hitbox (`make_hazard`) hanya monitoring selama COMMIT dan bentuknya dibuat dari ukuran visual;
## - recovery = jendela aman sempit untuk lewat (jalan + Terkam); trap tidak bisa dikalahkan dan tetap hidup;
## - recovery palsu (`fake_recovery`): trap pura-pura selesai, lalu menyerang susulan dengan tell khas yang sama;
## - tipuan (`fake_windups`) boleh ada, tapi tanpa tanda khas ancaman nyata (dipelajari setelah mati);
## - Meong Pancingan (`hear_meow`): trap bisa terpancing, pura-pura tuli, atau menyerang terlambat;
## - saat kucing respawn di dekatnya, trap di-reset ke idle dan diblok sebentar.

enum Phase { IDLE, TELL, WINDUP, COMMIT, RECOVERY, FAKE_REST, COOLDOWN, FROZEN }
## ATTACK = terpancing langsung; IGNORE = pura-pura tuli; LATE = menunggu dulu lalu menyerang
enum Lure { ATTACK, IGNORE, LATE }

const MIN_WINDUP: float = 0.4
## Batas bawah recovery: cukup untuk satu Terkam (1.6 m) + beberapa langkah
const MIN_RECOVERY: float = 0.55
const RESPAWN_RESET_RADIUS: float = 14.0
const RESPAWN_BLOCK_TIME: float = 1.0

@export var windup_time: float = 0.5
## Jendela lewat (Tahap A: dipersingkat dari 1.4 → 0.8 dtk)
@export var recovery_time: float = 0.8
## Jeda sebelum trap siap memicu lagi (Tahap A: 1.0 → 0.4 dtk)
@export var cooldown_time: float = 0.4
## Recovery palsu: setelah recovery, trap pura-pura selesai selama fake_rest_time
## lalu menyerang susulan (wind-up dengan tell khas yang sama, min 0.4 dtk) bila kucing masih dekat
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

var phase: Phase = Phase.IDLE
var phase_time: float = 0.0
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


func _ready() -> void:
	windup_time = maxf(windup_time, MIN_WINDUP)
	recovery_time = maxf(recovery_time, MIN_RECOVERY)
	_fakes_left = fake_windups
	_build()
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
					_start_windup()
			elif _respawn_block <= 0.0 and p != null and p.get("is_dead") != true and _should_trigger():
				lured = false
				_start_windup()
		Phase.WINDUP:
			_windup_process(delta, clampf(phase_time / windup_time, 0.0, 1.0))
			if phase_time >= windup_time:
				if is_fake_run:
					_on_fake()
					say(fake_text, Color(0.75, 0.95, 1.0))
					AudioManager.play("fake", -6.0)
					_enter(Phase.COOLDOWN)
				else:
					_enter(Phase.COMMIT)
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
					_on_windup_start()
				else:
					_finish_cycle()
		Phase.COOLDOWN:
			if phase_time >= cooldown_time:
				_enter(Phase.IDLE)
		_:
			pass


func _finish_cycle() -> void:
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
	_enter(Phase.WINDUP)
	_on_windup_start()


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


func kill_player(p: Node3D) -> void:
	if p.get("is_dead") == true:
		return
	if p.has_method("set_killer"):
		p.call("set_killer", self)
	p.call("hit_by_trap", _knock_dir(p))


## Dipanggil kucing selama kill cam: trap pamer gag puas
func kill_gag() -> void:
	if punchline != "":
		say(punchline, Color(1.0, 0.92, 0.55))
	_on_kill_gag()


func freeze_trap() -> void:
	_set_all_hazards(false)
	_late_t = -1.0
	_enter(Phase.FROZEN)


func _on_player_respawned(p: Node3D) -> void:
	if phase == Phase.FROZEN:
		return
	if p.global_position.distance_to(global_position) > RESPAWN_RESET_RADIUS:
		return
	_set_all_hazards(false)
	_late_t = -1.0
	lured = false
	is_followup = false
	_followup_used = false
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
