extends Node
## Render diagnostik (SEMENTARA): tampak atas ortografik per ruas untuk peta cahaya/teduh. Bukan bukti gameplay.
var shots := [["g3", Vector2(20, -29), 12.0], ["g5", Vector2(-1, -76), 12.0]]
func _ready() -> void:
	GameManager.reset_progress()
	var zone := (load("res://scenes/zone_1_street.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(zone)
	await get_tree().create_timer(1.0).timeout
	for c in zone.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	zone.add_child(cam)
	for s in shots:
		var p: Vector2 = s[1]
		cam.size = s[2]
		cam.global_position = Vector3(p.x, 9.0, p.y)
		cam.rotation_degrees = Vector3(-90, 0, 0)
		cam.current = true
		for i in 12:
			await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png("/tmp/kb/shots/top_%s.png" % s[0])
		print("SHOT ", s[0])
	get_tree().quit()
