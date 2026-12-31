extends Area3D

const COLOR_INACTIVE := Color(0.92, 0.20, 0.22, 1.0)
const COLOR_ACTIVE := Color(0.20, 0.90, 0.34, 1.0)

@export var checkpoint_id: String = ""
@export var checkpoint_label: String = ""
@export var trigger_width: float = 7.5

var is_activated: bool = false
var _wave_time: float = 0.0
var _flag_material: StandardMaterial3D

@onready var trigger_collider: CollisionShape3D = $CollisionShape3D
@onready var pole_pivot: Node3D = $PolePivot
@onready var flag_pivot: Node3D = $PolePivot/FlagPivot
@onready var flag_mesh: MeshInstance3D = $PolePivot/FlagPivot/FlagCloth
@onready var popup_layer: CanvasLayer = $PopupLayer
@onready var popup_panel: PanelContainer = $PopupLayer/CenterContainer/PopupPanel


func _ready() -> void:
	if is_instance_valid(trigger_collider) and trigger_collider.shape is BoxShape3D:
		var box := (trigger_collider.shape as BoxShape3D).duplicate() as BoxShape3D
		box.size = Vector3(trigger_width, 3.0, 1.5)
		trigger_collider.shape = box

	_flag_material = StandardMaterial3D.new()
	_flag_material.albedo_color = COLOR_INACTIVE
	_flag_material.roughness = 0.55
	flag_mesh.material_override = _flag_material

	popup_layer.visible = false
	popup_panel.modulate.a = 0.0

	body_entered.connect(_on_body_entered)
	pole_pivot.add_to_group("cam_fade")
	_move_pole_aside.call_deferred()

	# Jika pemain melanjutkan (Continue) tepat di checkpoint ini, tandai hijau tanpa popup ulang
	if GameManager.has_checkpoint and global_position.distance_to(GameManager.current_checkpoint_pos) < 0.75:
		is_activated = true
		_apply_active_visual(false)


## Tiang bendera dipindah ke sisi lajur (0,4 m dari tembok terdekat, ≤ 4,5 m): tidak berdiri di tengah lintasan
## kamera (kamera ±1,3 m vs bendera ±1,34 m). Area pemicu tetap selebar lajur di posisi semula.
func _move_pole_aside() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 0.6, 0)
	var best := INF
	var best_dir := Vector3.ZERO
	for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var q := PhysicsRayQueryParameters3D.create(from, from + d * 4.5)
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var dist := from.distance_to(hit["position"])
		if dist < best:
			best = dist
			best_dir = d
	if best < 4.5 and best > 0.6:
		pole_pivot.global_position = global_position + best_dir * (best - 0.4)
		# bendera berkibar ke arah lajur (menjauhi tembok)
		pole_pivot.rotation.y = atan2(best_dir.z, -best_dir.x)


func _process(delta: float) -> void:
	_wave_time += delta * (4.5 if is_activated else 2.6)
	flag_pivot.rotation.y = sin(_wave_time) * (0.18 if is_activated else 0.10)


func _on_body_entered(body: Node3D) -> void:
	if is_activated:
		return
	if body.is_in_group("player") or body.name == "PlayerCat":
		activate_checkpoint()


func activate_checkpoint() -> void:
	is_activated = true
	_apply_active_visual(true)
	AudioManager.play_checkpoint()
	GameManager.set_checkpoint(global_position, checkpoint_id, checkpoint_label)
	_show_checkpoint_notification()


func _apply_active_visual(animate: bool) -> void:
	_flag_material.albedo_color = COLOR_ACTIVE
	_flag_material.emission_enabled = true
	_flag_material.emission = Color(0.18, 0.85, 0.30, 1.0)
	_flag_material.emission_energy_multiplier = 0.35

	if animate:
		var tween := create_tween()
		pole_pivot.scale = Vector3(1.22, 0.76, 1.22)
		tween.tween_property(pole_pivot, "scale", Vector3(0.92, 1.16, 0.92), 0.14)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(pole_pivot, "scale", Vector3.ONE, 0.28)\
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _show_checkpoint_notification() -> void:
	popup_layer.visible = true
	popup_panel.pivot_offset = popup_panel.size * 0.5
	popup_panel.scale = Vector2(0.7, 0.7)
	popup_panel.modulate = Color(1, 1, 1, 0)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup_panel, "modulate:a", 1.0, 0.18)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup_panel, "scale", Vector2.ONE, 0.26)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_interval(1.15)
	tween.chain().tween_property(popup_panel, "modulate:a", 0.0, 0.32)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func() -> void: popup_layer.visible = false)
