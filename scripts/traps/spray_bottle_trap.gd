extends Node3D

@export var spray_duration: float = 1.25
@export var cooldown_time: float = 1.5
@export var push_strength: float = 12.6

var _is_spraying: bool = false
var _cooldown_timer: float = 0.0
var _spray_timer: float = 0.0

@onready var trigger_zone: Area3D = $TriggerZone
@onready var spray_area: Area3D = $SprayArea
@onready var bottle_pivot: Node3D = $BottlePivot
@onready var mist_pivot: Node3D = $MistPivot
@onready var mist_particles: CPUParticles3D = $MistParticles


func _ready() -> void:
	mist_pivot.visible = false
	mist_pivot.scale = Vector3(0.02, 1.0, 1.0)
	mist_particles.emitting = false
	trigger_zone.body_entered.connect(_on_trigger_entered)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _is_spraying:
		_spray_timer -= delta
		var push_dir := global_transform.basis.x.normalized()
		for body in spray_area.get_overlapping_bodies():
			if _is_player(body) and body.has_method("apply_push"):
				body.call("apply_push", push_dir * push_strength)

		if _spray_timer <= 0.0:
			_stop_spray()
	elif _cooldown_timer > 0.0:
		_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
		if _cooldown_timer <= 0.0:
			var retriggered := false
			for body in trigger_zone.get_overlapping_bodies():
				if _is_player(body):
					_start_spray()
					retriggered = true
					break
			if not retriggered:
				set_physics_process(false)


func _on_trigger_entered(body: Node3D) -> void:
	if not _is_spraying and _cooldown_timer <= 0.0 and _is_player(body):
		_start_spray()


func _start_spray() -> void:
	_is_spraying = true
	set_physics_process(true)
	_spray_timer = spray_duration
	mist_pivot.visible = true
	mist_particles.emitting = true

	# Animasi botol tertekan sedikit saat menyemprot
	var tw := create_tween()
	tw.set_parallel(true)
	mist_pivot.scale.x = 0.05
	tw.tween_property(mist_pivot, "scale:x", 1.0, 0.12)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(bottle_pivot, "scale", Vector3(1.12, 0.9, 1.12), 0.1)
	tw.chain().tween_property(bottle_pivot, "scale", Vector3.ONE, 0.14)


func _stop_spray() -> void:
	_is_spraying = false
	_cooldown_timer = cooldown_time
	mist_particles.emitting = false

	var tw := create_tween()
	tw.tween_property(mist_pivot, "scale:x", 0.02, 0.12)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if not _is_spraying:
			mist_pivot.visible = false
	)


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
