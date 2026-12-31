extends Node
## Render diagnostik SEMENTARA (kucing ditaruh langsung, BUKAN bukti gameplay): cek celah sinar & bayangan kucing.
var shots := [
	["s1_seg1_teduh", Vector3(0.0, 0.1, 3.0), 0.0], ["s2_alarm_gap", Vector3(-1.2, 0.1, -6.8), 0.0],
	["s3_seg3_gap", Vector3(19.4, 0.1, -25.0), 0.0], ["s4_tong_gap", Vector3(5.6, 0.1, -46.0), 0.0],
	["s5_got_gap", Vector3(5.4, 0.1, -53.5), 0.0], ["s6_final_a", Vector3(-1.0, 0.1, -71.5), 0.0],
	["s7_seg2_terang", Vector3(5.0, 0.1, -18.4), -90.0],
]
func _ready() -> void:
	GameManager.reset_progress()
	var zone := (load("res://scenes/zone_1_street.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(zone)
	await get_tree().create_timer(1.0).timeout
	var cat := zone.get_node("PlayerCat") as CharacterBody3D
	for s in shots:
		cat.global_position = s[1]
		cat.set("_cam_yaw_deg", float(s[2]))
		(cat.get_node("VisualRoot") as Node3D).rotation.y = deg_to_rad(float(s[2]))
		cat.call("snap_camera")
		for i in 10:
			await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png("/tmp/kb/shots/%s.png" % s[0])
		var sh := cat.get_node_or_null("CatSunShadow")
		print("SHOT ", s[0], " shade=", sh.get("shade_amount") if sh else "-")
	get_tree().quit()
