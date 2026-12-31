extends TrapRhythm
## Tong Gelinding (Zone 1). Kebohongan: "aku cuma tong sampah, diam di ceruk".
## Tell (≥ 0,7 dtk): tutup terangkat mengintip + tong bergoyang + decit. Commit: rebah lalu menggelinding ±8,5 m/s
## melintang lajur; hitbox = penampang tong rebah (r 0,45). Pemicu = INTERSEP: tell dimulai saat kucing diperkirakan
## tiba di lajur tong tepat ketika tong sampai di titik itu (laju kucing dihaluskan, TrapRhythm.predict_player_pos).
## Lari lurus = kena; berhenti atau berbalik setelah decit = tong lewat di depan hidung.
## Recovery palsu (roll_back): tong rebah diam seolah selesai, lalu tell yang sama dan menggelinding balik.
## Selesai: tong berdiri di tempat lalu meluncur pulang ke ceruk tanpa hitbox (selalu terlihat, tidak menghilang).
## Meong: terpancing langsung (menggelinding dari jauh) → lewat saat tong pulang.
## Lokal: menggelinding ke +X dari origin. Path scene & nama node lama dipertahankan.

@export var roll_speed: float = 8.5
@export var roll_distance: float = 11.6
## Lama berdiri + meluncur pulang (dulu: lama tong menghilang sebelum muncul)
@export var reset_delay: float = 1.2
@export var roll_back: bool = false
@export var roll_back_radius: float = 7.0
## Sesudah pulang ke ceruk: tong "ngos-ngosan" dengan tutup terbuka miring, tidak bisa memicu = jendela lewat jujur
## (tutup miring terbuka = aman; tutup menutup rapat lagi = siap mengintip). Cukup untuk jalan 3 m + reaksi.
@export var home_rest_time: float = 1.7

var _traveled: float = 0.0
var _dir: float = 1.0
var _home_t: float = -1.0
var _home_from: float = 0.0
var _rest_x: float = 0.0

@onready var trigger_zone: Area3D = $TriggerZone
@onready var can_carrier: Node3D = $CanCarrier
@onready var tip_pivot: Node3D = $CanCarrier/TipPivot
@onready var spin_pivot: Node3D = $CanCarrier/TipPivot/SpinPivot
@onready var hitbox: Area3D = $CanCarrier/Hitbox
@onready var lid_mesh: MeshInstance3D = $CanCarrier/TipPivot/SpinPivot/LidMesh
@onready var roll_dust: CPUParticles3D = $CanCarrier/RollDust


func _build() -> void:
	if death_caption == "":
		death_caption = "Tutup ngintip, tong menggelinding."
	if punchline == "":
		punchline = "STRIKE!"
	say_height = 1.6
	windup_time = maxf(windup_time, 0.75)
	recovery_time = maxf(fake_rest_time, MIN_RECOVERY)
	fake_rest_time = 0.05
	fake_recovery = roll_back
	followup_radius = roll_back_radius
	pattern_variants = 2
	cooldown_time = maxf(cooldown_time, reset_delay)
	# Hitbox disamakan dengan penampang tong rebah (r 0.43-0.46), bukan 0.58 yang lebih besar dari visual
	var hcs := hitbox.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if hcs != null and hcs.shape is SphereShape3D:
		var s := (hcs.shape as SphereShape3D).duplicate() as SphereShape3D
		s.radius = 0.45
		hcs.shape = s
	hitbox.monitorable = false
	hitbox.monitoring = false
	_hazards.append(hitbox)
	trigger_zone.monitoring = false
	_set_upright_pose()


## Variasi: 1 = recovery palsu dibalik (ada/tidak gelinding balik). Tanpa tipuan.
func _variant_setup(v: int) -> void:
	super._variant_setup(v)
	_cycle_fake = false


func get_meow_point() -> Vector3:
	return can_carrier.global_position


func get_kill_focus() -> Vector3:
	return can_carrier.global_position + Vector3(0.0, 0.5, 0.0)


func _knock_dir(p: Node3D) -> Vector3:
	var away := p.global_position - can_carrier.global_position
	away.y = 0.0
	return (global_transform.basis.x.normalized() * _dir * 1.2 + away).normalized()


## Intersep: kapan kucing tiba di garis tong (lokal z = 0) dibanding kapan tong tiba di x kucing
func _should_trigger() -> bool:
	var p := get_player()
	if p == null:
		return false
	var lp := to_local(p.global_position)
	if lp.x < -0.5 or lp.x > roll_distance + 0.5 or absf(lp.z) > 7.0:
		return false
	var lv := global_transform.basis.inverse() * smooth_vel
	if absf(lp.z) < 0.6:
		# sudah di lajur: picu bila tong bisa tiba selagi kucing masih di sana
		return absf(lv.z) < 1.0 and lp.x > 0.6
	if lp.z * lv.z >= -0.05:
		return false
	var t_cat := -lp.z / lv.z
	var x_at := lp.x + lv.x * t_cat
	if x_at < 0.5 or x_at > roll_distance:
		return false
	var t_can := windup_time + 0.08 + x_at / roll_speed
	return t_cat <= t_can + 0.02


func _on_windup_start() -> void:
	_home_t = -1.0
	if is_followup:
		AudioManager.play_at(can_carrier.global_position, "bin_creak", -8.0, 1.4, 16.0)
		lid_mesh.position = Vector3(0.06, 0.7, 0.04)
		return
	AudioManager.play_at(can_carrier.global_position, "bin_creak", -6.0, 1.4, 16.0)


func _windup_process(_delta: float, progress: float) -> void:
	if is_followup:
		spin_pivot.rotation.x = sin(phase_time * 52.0) * 0.12
		return
	lid_mesh.position.y = 1.07 + 0.13 * clampf(progress * 4.0, 0.0, 1.0)
	tip_pivot.rotation.z = sin(phase_time * 52.0) * 0.12 * clampf(progress * 3.0, 0.0, 1.0)


func _on_commit_start() -> void:
	_traveled = 0.0
	if is_followup:
		_dir = -1.0
		spin_pivot.rotation.x = 0.0
	else:
		_dir = 1.0
		can_carrier.position.x = 0.0
		# Rebahkan tong 90° & miringkan tutup sedikit
		tip_pivot.position = Vector3(0.0, 0.42, -0.52)
		tip_pivot.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		lid_mesh.position = Vector3(0.06, 0.58, 0.04)
		lid_mesh.rotation = Vector3(0.18, 0.0, -0.22)
	set_hazard(hitbox, true)
	roll_dust.emitting = true
	AudioManager.loop_start(can_carrier, "bin_roll", -5.0, 1.0, 18.0)


func _commit_process(delta: float, _t: float) -> bool:
	var step := roll_speed * delta
	can_carrier.position.x += step * _dir
	_traveled += step
	spin_pivot.rotation.y -= (roll_speed / 0.42) * delta * _dir
	var limit := roll_distance if _dir > 0.0 else _rest_x
	if _traveled >= limit:
		can_carrier.position.x = roll_distance if _dir > 0.0 else 0.0
		set_hazard(hitbox, false)
		roll_dust.emitting = false
		AudioManager.loop_stop(can_carrier, "bin_roll")
		AudioManager.play_at(get_kill_focus(), "drum_thud", -6.0, 0.7, 16.0)
		_rest_x = can_carrier.position.x
		return true
	return false


func _on_fake_rest() -> void:
	roll_dust.emitting = false


## Selesai: berdiri di tempat (pantul kecil), lalu meluncur pulang tanpa hitbox
func _on_reset() -> void:
	AudioManager.loop_stop(can_carrier, "bin_roll")
	set_hazard(hitbox, false)
	roll_dust.emitting = false
	if not is_inside_tree():
		return
	_home_from = can_carrier.position.x
	_set_upright_pose()
	can_carrier.position.x = _home_from
	tip_pivot.scale = Vector3(0.8, 1.15, 0.8)
	create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(tip_pivot, "scale", Vector3.ONE, 0.22)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_home_t = 0.0 if _home_from > 0.01 else -1.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _home_t < 0.0:
		return
	_home_t += delta
	var dur := maxf(reset_delay - 0.25, 0.4)
	var k := clampf((_home_t - 0.25) / dur, 0.0, 1.0)
	can_carrier.position.x = lerpf(_home_from, 0.0, k * k * (3.0 - 2.0 * k))
	tip_pivot.rotation.z = sin(_home_t * 18.0) * 0.06 * (1.0 - k)
	if k >= 1.0:
		_home_t = -1.0
		tip_pivot.rotation.z = 0.0
		_respawn_block = maxf(_respawn_block, home_rest_time)
		lid_mesh.position = Vector3(0.1, 1.12, 0.0)
		lid_mesh.rotation = Vector3(0.0, 0.0, -0.35)
		var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tw.tween_interval(maxf(home_rest_time - 0.25, 0.1))
		tw.tween_callback(func() -> void:
			if phase == Phase.IDLE or phase == Phase.TELL or phase == Phase.COOLDOWN:
				lid_mesh.position = Vector3(0.0, 1.07, 0.0)
				lid_mesh.rotation = Vector3.ZERO
				AudioManager.play_at(can_carrier.global_position, "lid_rattle", -14.0, 0.8, 12.0))


func _on_player_respawned(p: Node3D) -> void:
	super._on_player_respawned(p)
	if phase == Phase.IDLE:
		_home_t = -1.0
		_set_upright_pose()
		can_carrier.position = Vector3.ZERO


func freeze_trap() -> void:
	super.freeze_trap()
	roll_dust.emitting = false
	AudioManager.loop_stop(can_carrier, "bin_roll")


func _set_upright_pose() -> void:
	tip_pivot.position = Vector3.ZERO
	tip_pivot.rotation = Vector3.ZERO
	tip_pivot.scale = Vector3.ONE
	spin_pivot.rotation = Vector3.ZERO
	lid_mesh.position = Vector3(0.0, 1.07, 0.0)
	lid_mesh.rotation = Vector3.ZERO
	roll_dust.emitting = false


func _on_kill_gag() -> void:
	AudioManager.play_at(get_kill_focus(), "smug", -6.0, 1.0, 16.0)
