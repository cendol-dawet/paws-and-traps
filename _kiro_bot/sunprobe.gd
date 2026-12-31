extends Node
## Diagnostik SEMENTARA: apa yang menghalangi sinar ke titik lantai sasaran celah sinar
func _ready() -> void:
	GameManager.reset_progress()
	var zone := (load("res://scenes/zone_1_street.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(zone)
	await get_tree().create_timer(0.6).timeout
	var sun := zone.get_node("DirectionalLight3D") as DirectionalLight3D
	var d := -sun.global_transform.basis.z.normalized()
	print("SUN dir=", d)
	var geos: Array = []
	for g in zone.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and gi.is_visible_in_tree():
			geos.append(gi)
	print("casters=", geos.size())
	var pts := [Vector3(0, 0.05, -8), Vector3(-1.5, 0.05, -10), Vector3(19, 0.05, -29), Vector3(5.5, 0.05, -49.5),
		Vector3(5.0, 0.05, -56.6), Vector3(-1, 0.05, -76), Vector3(-1, 0.05, -91), Vector3(8, 0.05, -18.4)]
	var space := zone.get_world_3d().direct_space_state
	for p in pts:
		var to: Vector3 = p - d * 60.0
		var q := PhysicsRayQueryParameters3D.create(p, to)
		var hit := space.intersect_ray(q)
		var hn := "-"
		if not hit.is_empty():
			hn = "%s@%s" % [(hit["collider"] as Node).get_path(), str((hit["position"] as Vector3).snappedf(0.1))]
		var blockers: Array = []
		for gi in geos:
			var b: AABB = (gi as GeometryInstance3D).global_transform * (gi as GeometryInstance3D).get_aabb()
			var r = b.intersects_segment(p, to)
			if r != null:
				blockers.append("%s(%s)" % [str(zone.get_path_to(gi)).substr(0, 60), str((r as Vector3).snappedf(0.1))])
		print("PT ", p, " ray_hit=", hn, " aabb_blockers=", blockers.size(), " ", blockers.slice(0, 6))
	get_tree().quit()
