extends Node3D

enum State { IDLE, WINDUP, ROLLING, COOLDOWN }

@export var roll_speed: float = 15.4
@export var roll_distance: float = 11.6
@export var reset_delay: float = 2.0

var _state: State = State.IDLE
var _traveled: float = 0.0

@onready var trigger_zone: Area3D = $TriggerZone
@onready var can_carrier: Node3D = $CanCarrier
@onready var tip_pivot: Node3D = $CanCarrier/TipPivot
@onready var spin_pivot: Node3D = $CanCarrier/TipPivot/SpinPivot
@onready var hitbox: Area3D = $CanCarrier/Hitbox
@onready var lid_mesh: MeshInstance3D = $CanCarrier/TipPivot/SpinPivot/LidMesh
@onready var roll_dust: CPUParticles3D = $CanCarrier/RollDust


func _ready() -> void:
	add_to_group("traps")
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
	can_carrier.position.x += step
	_traveled += step

	# Putar silinder saat menggelinding sepanjang +X lokal
	spin_pivot.rotation.y -= (roll_speed / 0.42) * delta

	# Cek tabrakan aktif setiap physics frame agar tidak luput pada kecepatan tinggi
	for body in hitbox.get_overlapping_bodies():
		if _is_player(body):
			_hit_player(body)
			break

	if _traveled >= roll_distance:
		_enter_cooldown()


func _on_trigger_zone_entered(body: Node3D) -> void:
	if _state == State.IDLE and _is_player(body):
		_windup_then_roll(body)


func _on_hitbox_entered(body: Node3D) -> void:
	if _state == State.ROLLING and _is_player(body):
		_hit_player(body)


func _start_rolling() -> void:
	_state = State.ROLLING
	_traveled = 0.0
	set_physics_process(true)

	# Rebahkan tong sampah 90 derajat & miringkan tutup sedikit
	tip_pivot.position = Vector3(0.0, 0.42, -0.52)
	tip_pivot.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	lid_mesh.position = Vector3(0.06, 0.58, 0.04)
	lid_mesh.rotation = Vector3(0.18, 0.0, -0.22)
	roll_dust.emitting = true


func _hit_player(player: Node3D) -> void:
	if player.has_method("set_killer"):
		player.call("set_killer", self)
	if player.has_method("hit_by_trap"):
		var roll_world_dir := global_transform.basis.x.normalized()
		var away := (player.global_position - can_carrier.global_position)
		away.y = 0.0
		var knock_dir := (roll_world_dir * 1.2 + away).normalized()
		player.call("hit_by_trap", knock_dir)


func _enter_cooldown() -> void:
	_state = State.COOLDOWN
	set_physics_process(false)
	roll_dust.emitting = false
	can_carrier.visible = false
	hitbox.monitoring = false

	await get_tree().create_timer(reset_delay).timeout
	if not is_inside_tree():
		return

	can_carrier.position = Vector3.ZERO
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


## Wind-up 0.45 dtk: tutup terangkat mengintip, tong bergoyang (tell khas benda), lalu menggelinding
func _windup_then_roll(body: Node3D) -> void:
	_state = State.WINDUP
	AudioManager.play("creak", -10.0, 1.4)
	var tw := create_tween()
	tw.tween_property(lid_mesh, "position:y", 1.2, 0.08)
	for i in 3:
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
	TrapRhythm.float_text(self, can_carrier.position + Vector3(0.0, 1.6, 0.0), "STRIKE! Hehe.", Color(1.0, 0.92, 0.55))


## Meong Pancingan: tong ikut terpancing & menggelinding dari jauh (lalu kucing lewat saat cooldown)
func hear_meow(_from: Vector3) -> bool:
	if _state != State.IDLE:
		return false
	_windup_then_roll(self)
	return true
