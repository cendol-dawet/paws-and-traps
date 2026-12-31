extends TrapRhythm
## Pohon Apel Penembak (Zone 2, Babak 2 — memakai model pohon 3D realistis NatureKit!).
## Kebohongan: "pohon buah manis rindang di tepi taman."
## Tell (0,78 dtk, khas): dahan ketapel melenting ke belakang + bunyi krek + kuncup berkedip.
## Commit: melontarkan apel merah cepat ke posisi perkiraan kucing (predict_player_pos).
## Recovery palsu: menembak apel ke-2 bila kucing buru-buru maju.
## Sebab-Akibat 1: bila dipancing Meong (F) dan `cause_target` terisi (Act2_DurianDrop),
## apel nyasar menghantam dahan durian sehingga durian jatuh mengganjal Chomper!

const NatureKit := preload("res://scripts/visual/nature_kit.gd")

@export var cause_target: Node3D = null
@export var apple_speed: float = 11.5

var _branch_pivot: Node3D
var _held_apple: Node3D
var _launch_origin: Marker3D
var _active_apples: Array[Dictionary] = []
var _apple_mesh: SphereMesh
var _apple_shape: SphereShape3D


func _build() -> void:
	for c in get_children():
		c.queue_free()
	windup_time = maxf(windup_time, 0.78)
	recovery_time = 0.95
	fake_recovery = true
	fake_rest_time = 0.45
	followup_radius = 8.5
	tell_radius = 10.5
	cooldown_time = 0.8
	lure_mode = Lure.ATTACK
	if punchline == "":
		punchline = "Tep! Satu apel lagi!"
	if death_caption == "":
		death_caption = "Satu apel sehari, kucing pergi."
	say_height = 3.2

	var bark := TrapMesh.noise_mat("apple_bark", Color(0.28, 0.18, 0.1), Color(0.42, 0.27, 0.15),
		Color(0.52, 0.34, 0.2), 1.4, 3.0, 0.88, 2.5, 0.6)
	var apple_mat := TrapMesh.mat("apple_red", Color(0.92, 0.14, 0.15), 0.24, 0.0, 0.5)
	var stem_mat := TrapMesh.mat("apple_stem", Color(0.32, 0.2, 0.1), 0.85)

	_apple_mesh = SphereMesh.new()
	_apple_mesh.radius = 0.21
	_apple_mesh.height = 0.4
	_apple_mesh.material = apple_mat
	_apple_shape = SphereShape3D.new()
	_apple_shape.radius = 0.21

	# Pohon realistis 3D dari NatureKit (quat_CommonTree_1) + collider batang solid!
	TrapMesh.static_box(self, Vector3(0, 1.3, 0), Vector3(0.58, 2.6, 0.58))
	var th: float = maxf(NatureKit.mesh_height("quat_CommonTree_1"), 1.0)
	var tree_vis := NatureKit.make_model("quat_CommonTree_1", 4.85 / th, 0.4, true)
	add_child(tree_vis)
	# Buah apel merah menggantung rapi di antara dedaunan asli
	for ap_pos in [
		Vector3(-0.78, 2.75, 0.72), Vector3(0.86, 3.05, 0.48),
		Vector3(0.22, 3.55, -0.78), Vector3(-0.28, 2.62, 0.92),
		Vector3(0.55, 2.82, -0.45),
	]:
		TrapMesh.sphere(self, ap_pos, 0.14, apple_mat, Vector3.ONE, 10)
		TrapMesh.cyl(self, ap_pos + Vector3(0, 0.14, 0), 0.014, 0.014, 0.1, stem_mat, Vector3.ZERO, 5)

	# Dahan ketapel yang melenting saat tell/wind-up
	_branch_pivot = TrapMesh.pivot(self, Vector3(0.35, 2.05, 0.0), "CatapultBranch")
	TrapMesh.cyl(_branch_pivot, Vector3(0.55, 0.18, 0.0), 0.065, 0.1, 1.25, bark, Vector3(0, 0, -1.25), 8)
	_held_apple = TrapMesh.sphere(_branch_pivot, Vector3(1.08, 0.34, 0.0), 0.21, apple_mat, Vector3.ONE, 12)
	add_tell_glow(_branch_pivot, Vector3(0.95, 0.42, 0.16), 0.07, Color(1.0, 0.35, 0.25))

	_launch_origin = Marker3D.new()
	_launch_origin.position = Vector3(1.08, 0.34, 0.0)
	_branch_pivot.add_child(_launch_origin)

	make_trigger(Vector3(7.5, 2.4, 7.5), Vector3(2.8, 1.0, 0.0))


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_update_apples(delta)


func _on_windup_start() -> void:
	_held_apple.visible = true
	AudioManager.play_at(global_position + Vector3(0, 2.0, 0), "creak", -3.5, 1.35)


func _windup_process(_delta: float, progress: float) -> void:
	_branch_pivot.rotation.z = lerpf(0.0, 0.72, sin(progress * PI * 0.5))


func _on_fake() -> void:
	var tw := create_tween()
	tw.tween_property(_branch_pivot, "rotation:z", 0.0, 0.22).set_trans(Tween.TRANS_BACK)


func _on_commit_start() -> void:
	_held_apple.visible = false
	var tw := create_tween()
	tw.tween_property(_branch_pivot, "rotation:z", -0.45, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_branch_pivot, "rotation:z", 0.0, 0.25)
	AudioManager.play_at(global_position + Vector3(0, 2.1, 0), "pop", -2.5, 0.95)

	# Sebab-Akibat 1: dipancing Meong (F) -> apel nyasar menghantam dahan Durian!
	if lured and is_instance_valid(cause_target) and cause_target.has_method("hit_by_stray_apple"):
		_spawn_apple_to(cause_target.global_position + Vector3(0.0, 3.25, 0.0), true)
		say("Eh, meleset kena duren!", Color(1.0, 0.9, 0.5), 1.9)
		return

	var target_pos := predict_player_pos(0.28)
	target_pos.y = 0.36
	_spawn_apple_to(target_pos, false)


func _commit_process(_delta: float, t: float) -> bool:
	return t >= 0.24


func _on_fake_rest() -> void:
	_branch_pivot.rotation.z = 0.0
	_held_apple.visible = true


func _on_reset() -> void:
	_branch_pivot.rotation.z = 0.0
	_held_apple.visible = true


func _spawn_apple_to(target_world: Vector3, is_cause_shot: bool) -> void:
	var area := Area3D.new()
	area.monitorable = false
	var cs := CollisionShape3D.new()
	cs.shape = _apple_shape
	area.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = _apple_mesh
	area.add_child(mi)
	get_tree().current_scene.add_child(area)
	var start_pos := _launch_origin.global_position
	area.global_position = start_pos

	var to_target := target_world - start_pos
	var speed := 14.0 if is_cause_shot else apple_speed
	var flight_t := maxf(to_target.length() / speed, 0.16)
	_active_apples.append({
		"area": area,
		"vel": to_target / flight_t,
		"life": flight_t if is_cause_shot else 1.5,
		"is_cause": is_cause_shot,
	})


func _update_apples(delta: float) -> void:
	for i in range(_active_apples.size() - 1, -1, -1):
		var d: Dictionary = _active_apples[i]
		var area := d["area"] as Area3D
		if not is_instance_valid(area):
			_active_apples.remove_at(i)
			continue
		var vel: Vector3 = d["vel"]
		var is_cause: bool = d["is_cause"]
		area.global_position += vel * delta
		area.rotation.x += 12.0 * delta
		d["life"] = float(d["life"]) - delta

		if not is_cause and area.global_position.y < 0.34:
			area.global_position.y = 0.34
			vel.y = 0.0
			d["vel"] = vel

		var done := false
		if is_cause:
			if float(d["life"]) <= 0.0:
				if is_instance_valid(cause_target) and cause_target.has_method("hit_by_stray_apple"):
					cause_target.call("hit_by_stray_apple")
				done = true
		else:
			for b in area.get_overlapping_bodies():
				if _is_player(b):
					var knock := Vector3(vel.x, 0.0, vel.z).normalized()
					kill_player(b, knock)
					done = true
					break
				elif b is StaticBody3D and b.get_parent() != self:
					done = true
					break
			if float(d["life"]) <= 0.0:
				done = true

		if done:
			area.queue_free()
			_active_apples.remove_at(i)


func get_kill_focus() -> Vector3:
	return global_position + Vector3(0.0, 2.2, 0.0)
