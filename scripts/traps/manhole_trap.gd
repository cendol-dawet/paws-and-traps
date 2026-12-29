extends TrapRhythm
## Got Lapar (Zone 1). Kebohongan: "aku cuma tutup got besi, injak saja".
## Tell (±0,9 dtk): tutup bergetar berdenting dua kali + uap tipis. Commit: tutup bergeser, lubang terbuka
## ±1,6 dtk (hitbox = lubang, hanya bila kucing menginjak / mendarat rendah). Recovery: tutup menutup.
## Varian 1 (recovery palsu): tutup "selesai" lalu tell yang sama dan membuka susulan bila kucing masih dekat.
## Ukuran Tahap 1: lubang r 0,55, bibir 0,72, tutup 0,64 (dulu 0,85/1,1/0,97) agar ada lajur aman ≥ 0,9 m.
## Migrasi ke TrapRhythm: ikut reset respawn, beku saat menang, kombo, Meong. Path scene & nama node tetap.

@export var slide_direction: Vector3 = Vector3(1.0, 0.0, 0.0)
@export var slide_distance: float = 1.2
@export var open_duration: float = 0.13
@export var stay_open_time: float = 1.6
## Skala ukuran visual + lubang terhadap aset lama (r 0,85 → ±0,55)
@export var size_scale: float = 0.65

const PIT_R: float = 0.85

var _lid_closed_pos: Vector3 = Vector3(0.0, 0.038, 0.0)
var _pit_r: float = 0.55
var _lid_from: Vector3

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


## Pemicu dengan prediksi: tell dimulai bila kucing (di area pemicu) diperkirakan berada di atas lubang saat
## lubang terbuka (wind-up + 0,09 dtk). Kucing yang sudah memilih lajur aman di pinggir tidak memicunya.
func _should_trigger() -> bool:
	if not player_in_trigger():
		return false
	var q := predict_player_pos(windup_time + open_duration * 0.65)
	var d := Vector2(q.x - global_position.x, q.z - global_position.z).length()
	return d < _pit_r + 0.3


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
	set_hazard(pit_zone, false)
	AudioManager.play_at(global_position, "lid_slide", -4.0, 1.0, 16.0)


func _commit_process(_delta: float, t: float) -> bool:
	var dn := Vector3(slide_direction.x, 0.0, slide_direction.z)
	if dn.length_squared() < 0.01:
		dn = Vector3.RIGHT
	dn = dn.normalized()
	var k := clampf(t / open_duration, 0.0, 1.0)
	lid_pivot.position = _lid_closed_pos + dn * slide_distance * (1.0 - pow(1.0 - k, 3.0))
	if k >= 0.65 and not pit_zone.monitoring:
		set_hazard(pit_zone, true)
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
