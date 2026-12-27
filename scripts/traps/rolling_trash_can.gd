extends Node3D

enum State { IDLE, WINDUP, ROLLING, REST, COOLDOWN }

@export var roll_speed: float = 15.4
@export var roll_distance: float = 11.6
## Tahap A: 2.0 → 1.2 dtk tong menghilang sebelum muncul & siap lagi
@export var reset_delay: float = 1.2
## Recovery palsu: setelah menggelinding, tong berhenti rebah seolah selesai, lalu mengintip-goyang
## (tell khas yang sama, ≥ 0,7 dtk) dan menggelinding balik ke posisi awal
@export var roll_back: bool = false
@export var fake_rest_time: float = 0.5
@export var roll_back_radius: float = 7.0

var _state: State = State.IDLE
## Tahap A+: 2 varian tetap (0 = sesuai konfigurasi, 1 = roll_back dibalik), maju setelah lolos 2×
var variant: int = 0
var _base_roll_back: bool = false
var _pass_streak: int = 0
var _engaged: bool = false
var _killed: bool = false
var _traveled: float = 0.0
var _dir: float = 1.0

@onready var trigger_zone: Area3D = $TriggerZone
@onready var can_carrier: Node3D = $CanCarrier
@onready var tip_pivot: Node3D = $CanCarrier/TipPivot
@onready var spin_pivot: Node3D = $CanCarrier/TipPivot/SpinPivot
@onready var hitbox: Area3D = $CanCarrier/Hitbox
@onready var lid_mesh: MeshInstance3D = $CanCarrier/TipPivot/SpinPivot/LidMesh
@onready var roll_dust: CPUParticles3D = $CanCarrier/RollDust


func _ready() -> void:
	add_to_group("traps")
	_base_roll_back = roll_back
	trigger_zone.body_entered.connect(_on_trigger_zone_entered)
	hitbox.body_entered.connect(_on_hitbox_entered)
	# Hitbox disamakan dengan penampang tong rebah (r 0.43-0.46), bukan 0.58 yang lebih besar dari visual
	var hcs := hitbox.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if hcs != null and hcs.shape is SphereShape3D:
		var s := (hcs.shape as SphereShape3D).duplicate() as SphereShape3D
		s.radius = 0.45
		hcs.shape = s
	_set_upright_pose()
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _state != State.ROLLING:
		return

	var step := roll_speed * delta
	can_carrier.position.x += step * _dir
	_traveled += step

	# Putar silinder saat menggelinding sepanjang ±X lokal
	spin_pivot.rotation.y -= (roll_speed / 0.42) * delta * _dir

	# Cek tabrakan aktif setiap physics frame agar tidak luput pada kecepatan tinggi
	for body in hitbox.get_overlapping_bodies():
		if _is_player(body):
			_hit_player(body)
			break

	if _traveled >= roll_distance:
		can_carrier.position.x = roll_distance if _dir > 0.0 else 0.0
		if roll_back and _dir > 0.0 and _player_near():
			_fake_rest()
		else:
			_enter_cooldown()


func _player_near() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p != null and p.get("is_dead") != true \
		and p.global_position.distance_to(can_carrier.global_position) < roll_back_radius


## Recovery palsu: tong rebah diam (debu reda) seolah sudah selesai, lalu tell susulan & balik
func _fake_rest() -> void:
	_state = State.REST
	set_physics_process(false)
	roll_dust.emitting = false
	await get_tree().create_timer(fake_rest_time).timeout
	if not is_inside_tree() or _state != State.REST:
		return
	if not _player_near():
		_enter_cooldown()
		return
	# Tell susulan khas tong: tutup mengintip + bergoyang + decit (≥ 0,7 dtk)
	TrapRhythm.notify_tell(self, can_carrier.global_position)
	AudioManager.play("creak", -10.0, 1.4)
	var lid0 := lid_mesh.position
	var tw := create_tween()
	tw.tween_property(lid_mesh, "position:y", lid0.y + 0.12, 0.1)
	for i in 5:
		tw.tween_property(spin_pivot, "rotation:y", spin_pivot.rotation.y + 0.25, 0.06)
		tw.tween_property(spin_pivot, "rotation:y", spin_pivot.rotation.y - 0.25, 0.06)
	tw.tween_property(lid_mesh, "position:y", lid0.y, 0.05)
	await tw.finished
	if not is_inside_tree() or _state != State.REST:
		return
	_dir = -1.0
	_traveled = 0.0
	_state = State.ROLLING
	roll_dust.emitting = true
	set_physics_process(true)


func _on_trigger_zone_entered(body: Node3D) -> void:
	if _state == State.IDLE and _is_player(body):
		_windup_then_roll(body)


func _on_hitbox_entered(body: Node3D) -> void:
	if _state == State.ROLLING and _is_player(body):
		_hit_player(body)


func _player_alive() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p != null and p.get("is_dead") != true


func _start_rolling() -> void:
	_state = State.ROLLING
	TrapRhythm.end_tell(self)
	TrapRhythm.register_commit(self)
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	_engaged = pl != null and pl.global_position.distance_to(global_position) < 7.0
	if pl != null and pl.has_method("shake_commit"):
		pl.call("shake_commit", can_carrier.global_position)
	_traveled = 0.0
	_dir = 1.0
	set_physics_process(true)

	# Rebahkan tong sampah 90 derajat & miringkan tutup sedikit
	tip_pivot.position = Vector3(0.0, 0.42, -0.52)
	tip_pivot.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	lid_mesh.position = Vector3(0.06, 0.58, 0.04)
	lid_mesh.rotation = Vector3(0.18, 0.0, -0.22)
	roll_dust.emitting = true


func _hit_player(player: Node3D) -> void:
	if player.get("is_dead") == true or player.get("controls_locked") == true:
		return
	_killed = true
	_pass_streak = 0
	if player.has_method("set_killer"):
		player.call("set_killer", self)
	if player.has_method("hit_by_trap"):
		var roll_world_dir := global_transform.basis.x.normalized() * _dir
		var away := (player.global_position - can_carrier.global_position)
		away.y = 0.0
		var knock_dir := (roll_world_dir * 1.2 + away).normalized()
		player.call("hit_by_trap", knock_dir)


func _enter_cooldown() -> void:
	_state = State.COOLDOWN
	if _engaged and not _killed and _player_alive():
		_pass_streak += 1
		if _pass_streak >= 2:
			_pass_streak = 0
			variant = (variant + 1) % 2
			roll_back = _base_roll_back if variant == 0 else not _base_roll_back
	_engaged = false
	_killed = false
	set_physics_process(false)
	roll_dust.emitting = false
	can_carrier.visible = false
	hitbox.monitoring = false

	await get_tree().create_timer(reset_delay).timeout
	if not is_inside_tree():
		return

	can_carrier.position = Vector3.ZERO
	_dir = 1.0
	_set_upright_pose()
	can_carrier.visible = true
	hitbox.monitoring = true

	# Efek muncul memantul kecil saat reset ke posisi awal
	# Pantulan di TipPivot (visual saja): skala non-uniform pada CanCarrier ikut ke Hitbox → error Jolt
	tip_pivot.scale = Vector3(0.7, 1.2, 0.7)
	var tw := create_tween()
	tw.tween_property(tip_pivot, "scale", Vector3.ONE, 0.22)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_state = State.IDLE

	# Jika pemain kebetulan masih berada di TriggerZone setelah reset
	for body in trigger_zone.get_overlapping_bodies():
		if _is_player(body):
			_windup_then_roll(body)
			break


func _set_upright_pose() -> void:
	tip_pivot.position = Vector3.ZERO
	tip_pivot.rotation = Vector3.ZERO
	spin_pivot.rotation = Vector3.ZERO
	lid_mesh.position = Vector3(0.0, 1.07, 0.0)
	lid_mesh.rotation = Vector3.ZERO
	roll_dust.emitting = false


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")


## Wind-up ≥ 0,7 dtk: tutup terangkat mengintip, tong bergoyang (tell khas benda), lalu menggelinding
func _windup_then_roll(body: Node3D) -> void:
	_state = State.WINDUP
	# Kombo (kecuali dipancing meong = pilihan pemain): tunggu jeda setelah commit trap lain
	while body != self and TrapRhythm.combo_blocked(self):
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	TrapRhythm.begin_tell(self)
	TrapRhythm.notify_tell(self, global_position)
	AudioManager.play("creak", -10.0, 1.4)
	var tw := create_tween()
	tw.tween_property(lid_mesh, "position:y", 1.2, 0.1)
	for i in 5:
		tw.tween_property(tip_pivot, "rotation:z", 0.12, 0.06)
		tw.tween_property(tip_pivot, "rotation:z", -0.12, 0.06)
	tw.tween_property(tip_pivot, "rotation:z", 0.0, 0.05)
	await tw.finished
	if not is_inside_tree():
		return
	_start_rolling()


func get_kill_focus() -> Vector3:
	return can_carrier.global_position + Vector3(0.0, 0.5, 0.0)


func kill_gag() -> void:
	AudioManager.play("smug", -6.0)


func get_death_caption() -> String:
	return "STRIKE! Sepuluh pin, satu kucing."


## Meong Pancingan: tong ikut terpancing & menggelinding dari jauh (lalu kucing lewat saat cooldown)
func hear_meow(_from: Vector3) -> bool:
	if _state != State.IDLE:
		return false
	_windup_then_roll(self)
	return true
