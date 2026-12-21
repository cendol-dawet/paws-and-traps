extends Node3D

enum State { CLOSED, OPENING, OPEN, CLOSING }

@export var slide_direction: Vector3 = Vector3(1.0, 0.0, 0.0)
@export var slide_distance: float = 1.75
@export var open_duration: float = 0.13
@export var stay_open_time: float = 2.6

var _state: State = State.CLOSED
var _lid_closed_pos: Vector3 = Vector3(0.0, 0.038, 0.0)

@onready var trigger_zone: Area3D = $TriggerZone
@onready var pit_zone: Area3D = $PitZone
@onready var lid_pivot: Node3D = $LidPivot


func _ready() -> void:
	_lid_closed_pos = lid_pivot.position
	trigger_zone.body_entered.connect(_on_trigger_entered)
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	if _state != State.OPEN:
		return

	for body in pit_zone.get_overlapping_bodies():
		if _is_player(body):
			# Hanya menjatuhkan kucing saat menginjak / mendarat rendah di atas lubang (bukan melompat tinggi di atasnya)
			var rel_y := body.global_position.y - global_position.y
			if rel_y < 0.30 and body.has_method("hit_by_trap"):
				# Tarik sedikit ke tengah lubang agar visual jatuh terlihat pas masuk got
				body.global_position.x = lerpf(body.global_position.x, global_position.x, 0.55)
				body.global_position.z = lerpf(body.global_position.z, global_position.z, 0.55)
				if body.has_method("set_killer"):
					body.call("set_killer", self)
				body.call("hit_by_trap", Vector3.DOWN)
				break


func _on_trigger_entered(body: Node3D) -> void:
	if _state == State.CLOSED and _is_player(body):
		_windup_then_open(body)


## Wind-up 0.4 dtk: tutup bergetar berdenting (tell khas benda), baru bergeser
func _windup_then_open(body: Node3D) -> void:
	_state = State.OPENING
	AudioManager.play("clang", -14.0, 1.6)
	var tw := create_tween()
	for i in 4:
		tw.tween_property(lid_pivot, "position:y", _lid_closed_pos.y + 0.05, 0.05)
		tw.tween_property(lid_pivot, "position:y", _lid_closed_pos.y, 0.05)
	await tw.finished
	if not is_inside_tree():
		return
	_open_manhole()


func get_kill_focus() -> Vector3:
	return global_position + Vector3(0.0, 0.3, 0.0)


func kill_gag() -> void:
	AudioManager.play("smug", -6.0, 0.6)
	TrapRhythm.float_text(self, Vector3(0.0, 1.4, 0.0), "Nyam. Glek!", Color(1.0, 0.92, 0.55))


func _open_manhole() -> void:
	_state = State.OPENING
	var dir_norm := Vector3(slide_direction.x, 0.0, slide_direction.z)
	if dir_norm.length_squared() < 0.01:
		dir_norm = Vector3.RIGHT
	dir_norm = dir_norm.normalized()

	var target_pos := _lid_closed_pos + dir_norm * slide_distance
	var tw := create_tween()
	tw.tween_property(lid_pivot, "position", target_pos, open_duration)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_state = State.OPEN
		set_physics_process(true)
	)

	# Aktifkan lubang sesaat setelah tutup bergeser terbuka sebagian
	await get_tree().create_timer(open_duration * 0.65).timeout
	if not is_inside_tree():
		return
	_state = State.OPEN
	set_physics_process(true)

	await get_tree().create_timer(stay_open_time).timeout
	if not is_inside_tree():
		return

	_close_manhole()


func _close_manhole() -> void:
	_state = State.CLOSING
	set_physics_process(false)
	var tw := create_tween()
	tw.tween_property(lid_pivot, "position", _lid_closed_pos, 0.25)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_state = State.CLOSED
		for body in trigger_zone.get_overlapping_bodies():
			if _is_player(body):
				_windup_then_open(body)
				break
	)


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
