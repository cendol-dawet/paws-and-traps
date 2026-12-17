extends Node3D

enum State { PERCHED, TELEGRAPH, FALLING, BROKEN }

@export var perch_height: float = 3.5
@export var perch_offset: Vector3 = Vector3.ZERO
@export var telegraph_time: float = 0.16
@export var fall_speed: float = 28.0
@export var reset_delay: float = 2.4
@export var show_bracket: bool = true

var _state: State = State.PERCHED
var _fall_progress: float = 0.0
var _start_local_pos: Vector3 = Vector3.ZERO

@onready var trigger_zone: Area3D = $TriggerZone
@onready var pot_pivot: Node3D = $PotPivot
@onready var pot_visual: Node3D = $PotPivot/PotVisual
@onready var hitbox: Area3D = $PotPivot/Hitbox
@onready var shadow_indicator: MeshInstance3D = $ShadowIndicator
@onready var shatter_particles: CPUParticles3D = $ShatterParticles
@onready var perch_bracket: Node3D = $PerchBracket


func _ready() -> void:
	_start_local_pos = Vector3(perch_offset.x, maxf(perch_height, 14.0), perch_offset.z)
	pot_pivot.position = _start_local_pos
	pot_pivot.visible = false
	perch_bracket.visible = false

	shadow_indicator.visible = false
	hitbox.monitoring = false

	trigger_zone.body_entered.connect(_on_trigger_zone_entered)
	hitbox.body_entered.connect(_on_hitbox_entered)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _state != State.FALLING:
		return

	var total_dist := maxf(_start_local_pos.length(), 0.1)
	_fall_progress += (fall_speed / total_dist) * delta
	var t := clampf(_fall_progress, 0.0, 1.0)
	pot_pivot.position = _start_local_pos.lerp(Vector3.ZERO, t)
	pot_visual.rotation.z = sin(t * PI * 2.0) * 0.14

	# Cek benturan dengan pemain selama jatuh
	for body in hitbox.get_overlapping_bodies():
		if _is_player(body):
			_hit_player(body)
			break

	if t >= 1.0:
		_shatter_on_ground()


func _on_trigger_zone_entered(body: Node3D) -> void:
	if _state == State.PERCHED and _is_player(body):
		_start_telegraph()


func _on_hitbox_entered(body: Node3D) -> void:
	if _state == State.FALLING and _is_player(body):
		_hit_player(body)


func _start_telegraph() -> void:
	_state = State.TELEGRAPH
	shadow_indicator.visible = true
	shadow_indicator.scale = Vector3(0.25, 1.0, 0.25)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(shadow_indicator, "scale", Vector3.ONE, telegraph_time)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# Goyangkan pot sedikit sebelum jatuh
	tw.tween_property(pot_visual, "rotation:z", 0.16, telegraph_time * 0.45)
	tw.chain().tween_property(pot_visual, "rotation:z", -0.14, telegraph_time * 0.45)

	await get_tree().create_timer(telegraph_time).timeout
	if not is_inside_tree():
		return

	_fall_progress = 0.0
	pot_pivot.position = _start_local_pos
	pot_pivot.visible = true
	hitbox.monitoring = true
	_state = State.FALLING
	set_physics_process(true)


func _hit_player(player: Node3D) -> void:
	if player.has_method("hit_by_trap"):
		var away := player.global_position - global_position
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = Vector3(0.3, 0.0, 1.0)
		player.call("hit_by_trap", away.normalized())


func _shatter_on_ground() -> void:
	# Cek satu kali lagi area sekitar titik jatuh saat menghantam tanah
	for body in hitbox.get_overlapping_bodies():
		if _is_player(body):
			_hit_player(body)
			break

	_state = State.BROKEN
	set_physics_process(false)
	hitbox.monitoring = false
	pot_pivot.visible = false
	shadow_indicator.visible = false

	shatter_particles.restart()
	shatter_particles.emitting = true

	await get_tree().create_timer(reset_delay).timeout
	if not is_inside_tree():
		return

	pot_pivot.position = _start_local_pos
	pot_visual.rotation = Vector3.ZERO
	pot_pivot.visible = false
	pot_pivot.scale = Vector3.ONE

	_state = State.PERCHED

	for body in trigger_zone.get_overlapping_bodies():
		if _is_player(body):
			_start_telegraph()
			break


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
