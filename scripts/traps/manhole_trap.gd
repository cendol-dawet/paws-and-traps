extends TrapRhythm
## Got Lapar (Zone 1). Kebohongan: "aku cuma tutup got besi, injak saja".
## Tell (±0,9 dtk): tutup bergetar berdenting dua kali + uap tipis. Commit: tutup bergeser, lubang terbuka
## ±1,6 dtk (hitbox = lubang, hanya bila kucing menginjak / mendarat rendah). Recovery: tutup menutup.
## Varian 1 (recovery palsu): tutup "selesai" lalu tell yang sama dan membuka susulan bila kucing masih dekat.
## Ukuran Tahap 1: lubang r 0,55, bibir 0,72, tutup 0,64 (dulu 0,85/1,1/0,97) agar ada lajur aman ≥ 0,9 m.
## Migrasi ke TrapRhythm: ikut reset respawn, beku saat menang, kombo, Meong. Path scene & nama node tetap.

## Arah geser cadangan (bila kamera tidak ada). Saat commit tutup bergeser MENJAUHI kamera main penuh
## (≥ diameter tutup) agar tidak pernah menutupi lubang dari sudut pandang pemain.
@export var slide_direction: Vector3 = Vector3(1.0, 0.0, 0.0)
@export var slide_distance: float = 1.45
@export var open_duration: float = 0.13
@export var stay_open_time: float = 1.6
## Skala ukuran visual + lubang terhadap aset lama (r 0,85 → ±0,55)
@export var size_scale: float = 0.65

const PIT_R: float = 0.85
const PIT_SHADER := preload("res://shaders/pit_interior.gdshader")
## Kedalaman sumur virtual (interior mapping) di bawah cakram lubang
const PIT_DEPTH: float = 1.7

var _lid_closed_pos: Vector3 = Vector3(0.0, 0.038, 0.0)
var _pit_r: float = 0.55
var _lid_from: Vector3
var _slide_dn: Vector3 = Vector3.RIGHT
## Pemicu yang ditahan kombo/rival: dicatat agar bisa dilaporkan bila kucing lewat sebelum tell sempat dimulai
var _pending_why: String = ""
## Log uji: alasan tiap pemicu gagal + kejadian buka (posisi kucing saat lubang terbuka)
var trigger_log: Array[String] = []
var open_log: Array[String] = []

@onready var trigger_zone: Area3D = $TriggerZone
@onready var pit_zone: Area3D = $PitZone
@onready var lid_pivot: Node3D = $LidPivot


func _build() -> void:
	if death_caption == "":
		death_caption = "Got berdenting, jangan diinjak."
	if punchline == "":
		punchline = "Glek!"
	say_height = 1.4
	windup_time = maxf(windup_time, 0.9)
	recovery_time = MIN_RECOVERY
	fake_rest_time = 0.3
	followup_radius = 3.5
	pattern_variants = 2
	cooldown_time = maxf(cooldown_time, 0.5)
	commit_shake = true
	_lid_closed_pos = lid_pivot.position
	_build_pit_look()
	var k := size_scale
	for n in ["OuterRim", "BlackHoleDisc"]:
		var m := get_node_or_null(n) as Node3D
		if m != null:
			m.scale = Vector3(k, 1.0, k)
	lid_pivot.scale = Vector3(k, 1.0, k)
	_pit_r = PIT_R * k
	var pcs := pit_zone.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if pcs != null and pcs.shape is CylinderShape3D:
		var s := (pcs.shape as CylinderShape3D).duplicate() as CylinderShape3D
		s.radius = _pit_r
		pcs.shape = s
	pit_zone.monitoring = false
	_hazards.append(pit_zone)
	# Pemicu lama (silinder r 3,4) tetap dipakai sebagai area pemicu bersama
	var tcs := trigger_zone.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if tcs != null and tcs.shape is CylinderShape3D:
		var ts := (tcs.shape as CylinderShape3D).duplicate() as CylinderShape3D
		ts.radius = 5.4
		tcs.shape = ts
	trigger_zone.body_entered.connect(_on_trigger_body_entered)
	trigger_zone.body_exited.connect(_on_trigger_body_exited)
	_triggers.append(trigger_zone)


## Varian 1 = recovery palsu (buka susulan). Tanpa tipuan.
func _variant_setup(v: int) -> void:
	super._variant_setup(v)
	_cycle_fake = false


## Bibir got terang hangat (terbaca di aspal teduh) + sumur bata dalam (interior mapping), bukan cakram hitam datar
func _build_pit_look() -> void:
	var rim := get_node_or_null("OuterRim") as MeshInstance3D
	if rim != null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.74, 0.66, 0.54)
		m.roughness = 0.5
		m.metallic = 0.1
		m.emission_enabled = true
		m.emission = Color(1.0, 0.78, 0.52)
		m.emission_energy_multiplier = 0.16
		rim.material_override = m
	var disc := get_node_or_null("BlackHoleDisc") as MeshInstance3D
	if disc != null:
		var sm := ShaderMaterial.new()
		sm.shader = PIT_SHADER
		sm.set_shader_parameter("radius", 0.94 * size_scale)
		sm.set_shader_parameter("depth", PIT_DEPTH)
		disc.material_override = sm
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Pemicu "menuju lubang": lintasan kucing (laju dihaluskan) melewati lubang (jarak terdekat ≤ r + 0,25) dan kucing
## belum melewatinya, serta tiba sebelum lubang menutup lagi. Tidak bergantung jendela prediksi sempit ±0,45 dtk:
## pemicu yang tertahan kombo tetap diproses (tell penuh) selama kucing masih menuju lubang.
## Kucing yang sudah memilih lajur aman di pinggir (lintasan meleset) tidak memicunya.
func _should_trigger() -> bool:
	if not player_in_trigger():
		_flush_pending("left_trigger")
		return false
	var h := _heading()
	if h == "":
		return true
	_flush_pending(h)
	return false


## "" = kucing menuju lubang (picu); selain itu alasan tidak memicu
func _heading() -> String:
	var p := get_player()
	if p == null:
		return "no_player"
	if p.global_position.y - global_position.y > 0.6:
		return "above"
	var rel := Vector2(global_position.x - p.global_position.x, global_position.z - p.global_position.z)
	if rel.length() < _pit_r + 0.25:
		return ""
	var v := Vector2(smooth_vel.x, smooth_vel.z)
	var sp2 := v.length_squared()
	if sp2 < 0.25:
		return "still"
	var t_ca := rel.dot(v) / sp2
	if t_ca <= 0.0:
		return "passed"
	var miss := (rel - v * t_ca).length()
	if miss > _pit_r + 0.25:
		return "lane_clear"
	if t_ca > windup_time + open_duration + stay_open_time:
		return "too_far"
	return ""


func _on_trigger_blocked(why: String) -> void:
	if _pending_why == "":
		_log_trigger("PENDING %s" % why)
	_pending_why = why


## Kucing berhenti menuju lubang selagi pemicu tertahan: catat alasannya (pemicu gagal)
func _flush_pending(why: String) -> void:
	if _pending_why == "":
		return
	_log_trigger("FAILED %s (tertahan %s)" % [why, _pending_why])
	_pending_why = ""


func _log_trigger(msg: String) -> void:
	var p := get_player()
	var line := "%.2f %s cat=%s" % [_now(), msg, str(p.global_position.snappedf(0.01)) if p != null else "-"]
	trigger_log.append(line)
	if trace:
		print("GOT_TRIGGER ", line)


func _start_windup() -> void:
	if _pending_why != "":
		_log_trigger("FIRED_LATE (tertahan %s)" % _pending_why)
		_pending_why = ""
	super._start_windup()


func get_kill_focus() -> Vector3:
	return global_position + Vector3(0.0, 0.3, 0.0)


func _knock_dir(_p: Node3D) -> Vector3:
	return Vector3.DOWN


func _on_windup_start() -> void:
	lid_pivot.position = _lid_closed_pos
	AudioManager.play_at(global_position, "lid_rattle", -9.0, 1.6, 16.0)


func _windup_process(_delta: float, progress: float) -> void:
	# Getar berdenting: makin cepat menjelang buka; denting kedua di tengah
	var f := 22.0 + 30.0 * progress
	lid_pivot.position.y = _lid_closed_pos.y + absf(sin(phase_time * f)) * 0.05
	lid_pivot.rotation.z = sin(phase_time * f * 0.5) * 0.05
	if phase_time >= windup_time * 0.5 and phase_time - get_physics_process_delta_time() < windup_time * 0.5:
		AudioManager.play_at(global_position, "lid_rattle", -9.0, 1.75, 16.0)


func _on_commit_start() -> void:
	lid_pivot.rotation = Vector3.ZERO
	_lid_from = _lid_closed_pos
	# Geser menjauhi kamera (horizontal): tutup jatuh di sisi jauh lubang, lubang selalu terlihat utuh
	_slide_dn = Vector3(slide_direction.x, 0.0, slide_direction.z)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		var away := global_position - cam.global_position
		away.y = 0.0
		if away.length_squared() > 0.01:
			_slide_dn = away
	if _slide_dn.length_squared() < 0.01:
		_slide_dn = Vector3.RIGHT
	_slide_dn = (global_transform.basis.inverse() * _slide_dn.normalized()).normalized()
	set_hazard(pit_zone, false)
	AudioManager.play_at(global_position, "lid_slide", -4.0, 1.0, 16.0)


func _commit_process(_delta: float, t: float) -> bool:
	var k := clampf(t / open_duration, 0.0, 1.0)
	lid_pivot.position = _lid_closed_pos + _slide_dn * slide_distance * (1.0 - pow(1.0 - k, 3.0))
	if k >= 0.65 and not pit_zone.monitoring:
		set_hazard(pit_zone, true)
		var p := get_player()
		if p != null:
			var line := "%.2f OPEN cat=%s d=%.2f tell=%.2f" % [_now(), str(p.global_position.snappedf(0.01)),
				Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length(), last_tell_time]
			open_log.append(line)
			if trace:
				print("GOT_OPEN ", line)
	if pit_zone.monitoring:
		_check_pit()
	return t >= open_duration + stay_open_time


## Lubang hanya menelan kucing yang menginjak / mendarat rendah (bukan melompat tinggi di atasnya)
func _check_pit() -> void:
	for body in pit_zone.get_overlapping_bodies():
		if not _is_player(body):
			continue
		var d := Vector2(body.global_position.x - global_position.x, body.global_position.z - global_position.z).length()
		var rel_y := body.global_position.y - global_position.y
		if rel_y < 0.30 and d < _pit_r:
			body.global_position.x = lerpf(body.global_position.x, global_position.x, 0.55)
			body.global_position.z = lerpf(body.global_position.z, global_position.z, 0.55)
			kill_player(body, Vector3.DOWN)
			return


## Base _check_hazards dibiarkan kosong: cek lubang memakai syarat tinggi di atas
func _check_hazards() -> void:
	pass


func _on_recovery_start() -> void:
	set_hazard(pit_zone, false)
	_lid_from = lid_pivot.position
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(lid_pivot, "position", _lid_closed_pos, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _on_reset() -> void:
	set_hazard(pit_zone, false)
	lid_pivot.position = _lid_closed_pos
	lid_pivot.rotation = Vector3.ZERO


func freeze_trap() -> void:
	super.freeze_trap()
	_on_reset()


func _on_kill_gag() -> void:
	AudioManager.play_at(get_kill_focus(), "smug", -6.0, 0.6, 16.0)
