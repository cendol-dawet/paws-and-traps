extends Node
## Peta okupansi collider (ASCII) + daftar trap. Sementara (dihapus akhir sesi).
func _ready() -> void:
	get_tree().root.call_deferred("add_child", preload("res://scenes/zone_1_street.tscn").instantiate())
	await get_tree().create_timer(0.5).timeout
	var zone := get_tree().root.get_node("Zone1Street")
	for tr in get_tree().get_nodes_in_group("traps"):
		print("TRAP ", tr.name, " pos=", (tr as Node3D).global_position.snappedf(0.01), " yaw=", snappedf(rad_to_deg((tr as Node3D).global_rotation.y), 1), " windup=", tr.get("windup_time"), " lure=", tr.get("lure_mode"))
	for c in zone.get_node("Checkpoints").get_children():
		print("CP ", c.name, " ", (c as Node3D).global_position)
	var space := (zone as Node3D).get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.12
	q.shape = sh
	q.collision_mask = 1 | 2
	var f := FileAccess.open("res://_kiro_bot/occ.txt", FileAccess.WRITE)
	var x0 := -8.0
	var x1 := 24.0
	var res := 0.25
	var z := 10.0
	while z > -114.0:
		var line := "%7.2f " % z
		var x := x0
		while x <= x1:
			var ch := "."
			for hy in [[0.35, "#"], [1.0, "^"], [1.7, "+"]]:
				q.transform = Transform3D(Basis.IDENTITY, Vector3(x, hy[0], z))
				if not space.intersect_shape(q, 1).is_empty():
					ch = hy[1]
					break
			line += ch
			x += res
		f.store_line(line)
		z -= res
	f.close()
	print("OCC_DONE")
	get_tree().quit()
