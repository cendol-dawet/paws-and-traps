extends Node3D

@export var spray_duration: float = 1.5
@export var cooldown_interval: float = 1.75
@export var push_strength: float = 11.4

var _is_spraying: bool = false
var _timer: float = 1.0
var _pulse_time: float = 0.0

@onready var proximity_zone: Area3D = $ProximityZone
@onready var spray_area: Area3D = $SprayArea
@onready var nozzle_pivot: Node3D = $HoseBase/NozzlePivot
@onready var jet_pivot: Node3D = $JetPivot
@onready var water_particles: CPUParticles3D = $WaterParticles


func _ready() -> void:
	jet_pivot.visible = false
	jet_pivot.scale = Vector3(0.01, 1.0, 1.0)
	water_particles.emitting = false
	proximity_zone.body_entered.connect(_on_proximity_entered)


func _physics_process(delta: float) -> void:
	_pulse_time += delta
	_timer -= delta

	if _is_spraying:
		# Efek getar halus pada nozzle & denyut aliran air
		nozzle_pivot.rotation.z = sin(_pulse_time * 36.0) * 0.04
		var wobble := 1.0 + sin(_pulse_time * 24.0) * 0.08
		jet_pivot.scale.y = wobble
		jet_pivot.scale.z = wobble

		# Dorong pemain selama berada di dalam area semprotan air
		var push_dir := global_transform.basis.x.normalized()
		for body in spray_area.get_overlapping_bodies():
			if _is_player(body) and body.has_method("apply_push"):
				body.call("apply_push", push_dir * push_strength)

		if _timer <= 0.0:
			_stop_spray()
	else:
		nozzle_pivot.rotation.z = lerpf(nozzle_pivot.rotation.z, 0.0, 10.0 * delta)
		if _timer <= 0.0:
			_start_spray()


func _on_proximity_entered(body: Node3D) -> void:
	# Langsung semprot begitu pemain mendekat jika sedang tidak menyemprot
	if not _is_spraying and _is_player(body):
		_start_spray()


func _start_spray() -> void:
	_is_spraying = true
	_timer = spray_duration
	jet_pivot.visible = true
	water_particles.emitting = true

	var tw := create_tween()
	jet_pivot.scale.x = 0.05
	tw.tween_property(jet_pivot, "scale:x", 1.0, 0.14)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _stop_spray() -> void:
	_is_spraying = false
	_timer = cooldown_interval
	water_particles.emitting = false

	var tw := create_tween()
	tw.tween_property(jet_pivot, "scale:x", 0.02, 0.14)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if not _is_spraying:
			jet_pivot.visible = false
	)


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
