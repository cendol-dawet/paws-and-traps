extends Node3D

@export var spin_speed: float = 2.05
@export var push_strength: float = 10.6

@onready var spinner_pivot: Node3D = $SpinnerPivot
@onready var spray_area_pos: Area3D = $SpinnerPivot/SprayAreaPos
@onready var spray_area_neg: Area3D = $SpinnerPivot/SprayAreaNeg


func _physics_process(delta: float) -> void:
	spinner_pivot.rotation.y += spin_speed * delta

	var dir_pos := spinner_pivot.global_transform.basis.x.normalized()
	_push_overlapping(spray_area_pos, dir_pos)
	_push_overlapping(spray_area_neg, -dir_pos)


func _push_overlapping(area: Area3D, jet_dir: Vector3) -> void:
	for body in area.get_overlapping_bodies():
		if _is_player(body) and body.has_method("apply_push"):
			var radial := body.global_position - global_position
			radial.y = 0.0
			var push_dir := (radial.normalized() * 0.65 + jet_dir * 0.35) if radial.length_squared() > 0.01 else jet_dir
			body.call("apply_push", push_dir.normalized() * push_strength)


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
