extends Node3D

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")

enum State { READY, TELEGRAPH, FALLING, LANDED }

@export var drop_height: float = 28.0
@export var telegraph_time: float = 0.16
@export var fall_speed: float = 78.0
@export var reset_delay: float = 2.8

var _state: State = State.READY

@onready var trigger_zone: Area3D = $TriggerZone
@onready var shadow_disc: MeshInstance3D = $ShadowDisc
@onready var tree_carrier: Node3D = $TreeCarrier
@onready var hitbox: Area3D = $TreeCarrier/Hitbox
@onready var impact_particles: CPUParticles3D = $ImpactParticles


func _ready() -> void:
	LevelPropKit.apply_tree_textures(self)
	tree_carrier.position.y = drop_height
	tree_carrier.visible = false
	shadow_disc.visible = false
	hitbox.monitoring = false
	impact_particles.emitting = false

	trigger_zone.body_entered.connect(_on_trigger_entered)
	hitbox.body_entered.connect(_on_hitbox_entered)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _state != State.FALLING:
		return

	tree_carrier.position.y = move_toward(tree_carrier.position.y, 0.0, fall_speed * delta)

	for body in hitbox.get_overlapping_bodies():
		if _is_player(body):
			_hit_player(body)
			break

	if tree_carrier.position.y <= 0.01:
		_on_landed()


func _on_trigger_entered(body: Node3D) -> void:
	if _state == State.READY and _is_player(body) and body.get("is_dead") != true:
		_start_telegraph()


func _on_hitbox_entered(body: Node3D) -> void:
	if _state == State.FALLING and _is_player(body):
		_hit_player(body)


func _start_telegraph() -> void:
	_state = State.TELEGRAPH
	shadow_disc.visible = true
	shadow_disc.scale = Vector3(0.2, 1.0, 0.2)

	var tw := create_tween()
	tw.tween_property(shadow_disc, "scale", Vector3.ONE, telegraph_time)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(telegraph_time).timeout
	if not is_inside_tree():
		return

	tree_carrier.position.y = drop_height
	tree_carrier.visible = true
	hitbox.monitoring = true
	_state = State.FALLING
	set_physics_process(true)


func _on_landed() -> void:
	for body in hitbox.get_overlapping_bodies():
		if _is_player(body):
			_hit_player(body)
			break

	_state = State.LANDED
	set_physics_process(false)
	hitbox.monitoring = false
	shadow_disc.visible = false
	AudioManager.play_tree_fall()

	impact_particles.restart()
	impact_particles.emitting = true

	# Efek squash kecil saat pohon menghantam tanah
	tree_carrier.scale = Vector3(1.2, 0.82, 1.2)
	var tw := create_tween()
	tw.tween_property(tree_carrier, "scale", Vector3.ONE, 0.25)\
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(reset_delay).timeout
	if not is_inside_tree():
		return

	tree_carrier.visible = false
	tree_carrier.position.y = drop_height
	_state = State.READY

	for body in trigger_zone.get_overlapping_bodies():
		if _is_player(body) and body.get("is_dead") != true:
			_start_telegraph()
			break


func _hit_player(player: Node3D) -> void:
	if player.has_method("hit_by_trap"):
		var away := player.global_position - global_position
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = Vector3(0.0, 0.0, 1.0)
		player.call("hit_by_trap", away.normalized())


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
