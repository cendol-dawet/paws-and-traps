extends TrapRhythm
const LevelPropKit = preload("res://scripts/level_prop_kit.gd")
## Laci Penjegal (Tahap C Zona 3) — Lemari/nakas kayu di tepi dinding.
## Tell: gagang laci bergetar berisik (0.75 dtk), lalu laci meluncur keluar (+Z lokal) memotong jalur!
## Saat laci terbuka (recovery ~1.4 dtk), bagian atas laci menjadi platform solid grup "climbable"
## sehingga kucing bisa memanjat (E) ke atasnya.

@export var slide_out_dist: float = 2.25

var _drawer_node: Node3D
var _drawer_ext: MeshInstance3D
var _handle_node: Node3D
var _hazard: Area3D
var _drawer_climb_body: StaticBody3D
var _rail_mat: StandardMaterial3D
var _pulse_phase: float = 0.0


func _build() -> void:
	windup_time = maxf(windup_time, 0.75)
	recovery_time = maxf(recovery_time, 1.45)
	cooldown_time = maxf(cooldown_time, 0.6)
	say_height = 2.1
	if death_caption == "":
		death_caption = "Dijegal laci lemari! Kaki pendek memang rawan."
	if punchline == "":
		punchline = "BRAK! Laci penuh barang rahasia!"

	_build_visual()

	# Area pemicu melintang di depan lemari (+Z lokal)
	make_trigger(Vector3(2.4, 2.0, slide_out_dist + 1.2), Vector3(0.0, 1.0, (slide_out_dist + 1.2) * 0.5 + 0.35))
	# Hitbox bahaya menempel di ujung laci (<= lebar & tinggi laci visual)
	_hazard = make_hazard(Vector3(1.42, 0.62, 1.72), Vector3(0.0, 0.52, 0.08), _drawer_node)


func _build_visual() -> void:
	var oak := SoftShapes.oak(Color(0.56, 0.38, 0.24), 1.4)
	var oak_dark := SoftShapes.oak(Color(0.38, 0.24, 0.14), 1.4)
	var brass := LevelPropKit.get_mat(Color(0.84, 0.66, 0.30), 0.24, 0.88)
	_rail_mat = DangerLook.make_material(0.32)

	# Bodi lemari/nakas utama (solid anti-tembus, tinggi 1.55 m, lebar 1.8 m, kedalaman 1.05 m)
	SoftShapes.mesh_instance(self, SoftShapes.rounded_box(Vector3(1.82, 1.48, 1.04), 0.05), oak, Vector3(0.0, 0.76, 0.0))
	# Top meja lebih lebar sedikit + lis bawah
	SoftShapes.mesh_instance(self, SoftShapes.rounded_box(Vector3(1.94, 0.1, 1.14), 0.04), oak_dark, Vector3(0.0, 1.53, 0.0))
	SoftShapes.mesh_instance(self, SoftShapes.rounded_box(Vector3(1.74, 0.12, 0.96), 0.02), oak_dark, Vector3(0.0, 0.06, 0.0))
	# Laci atas dekoratif (diam)
	SoftShapes.mesh_instance(self, SoftShapes.rounded_box(Vector3(1.56, 0.38, 0.08), 0.02), oak, Vector3(0.0, 1.22, 0.53))
	TrapMesh.box(self, Vector3(0.0, 1.22, 0.60), Vector3(0.38, 0.06, 0.06), brass)
	# Rel peringatan merah di sisi bawah celah laci
	TrapMesh.box(self, Vector3(-0.79, 0.54, 0.52), Vector3(0.04, 0.54, 0.04), _rail_mat)
	TrapMesh.box(self, Vector3(0.79, 0.54, 0.52), Vector3(0.04, 0.54, 0.04), _rail_mat)
	add_tell_glow(self, Vector3(0.0, 0.88, 0.54), 0.065, Color(1.0, 0.32, 0.12))

	var cab_solid := StaticBody3D.new()
	cab_solid.name = "CabinetSolid"
	cab_solid.add_to_group("climbable")
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.92, 1.58, 1.12)
	cs.shape = sh
	cs.position = Vector3(0.0, 0.79, 0.0)
	cab_solid.add_child(cs)
	add_child(cab_solid)

	# Laci aktif (meluncur sepanjang +Z lokal)
	_drawer_node = TrapMesh.pivot(self, Vector3(0.0, 0.0, 0.0), "SlidingDrawer")
	# Kotak dalam laci (panjang pas bodi lemari saat tertutup, dan memanjang rapi saat keluar — tidak pernah tembus belakang!)
	var closed_depth := 0.88
	SoftShapes.mesh_instance(_drawer_node, SoftShapes.rounded_box(Vector3(1.48, 0.54, closed_depth), 0.03), oak_dark, Vector3(0.0, 0.52, 0.48 - closed_depth * 0.5))
	# Panel depan laci
	SoftShapes.mesh_instance(_drawer_node, SoftShapes.rounded_box(Vector3(1.56, 0.62, 0.09), 0.025), oak, Vector3(0.0, 0.52, 0.53))
	# Tutup papan atas rata di dalam laci (seperti isi buku/kain terlipat) supaya kucing bisa berdiri/panjat E!
	var cloth_mat := SoftShapes.fabric(Color(0.84, 0.76, 0.62), 0.3)
	SoftShapes.mesh_instance(_drawer_node, SoftShapes.rounded_box(Vector3(1.36, 0.08, closed_depth - 0.14), 0.02), cloth_mat, Vector3(0.0, 0.76, 0.46 - closed_depth * 0.5))
	# Papan sambungan rel yang tersimpan di dalam lemari & hanya terlihat saat laci meluncur keluar
	_drawer_ext = SoftShapes.mesh_instance(_drawer_node, SoftShapes.rounded_box(Vector3(1.44, 0.50, slide_out_dist), 0.02), oak_dark, Vector3(0.0, 0.50, -slide_out_dist * 0.5))
	_drawer_ext.visible = false
	# Gagang laci kuningan yang bergetar saat tell
	_handle_node = TrapMesh.pivot(_drawer_node, Vector3(0.0, 0.54, 0.61), "DrawerHandle")
	TrapMesh.box(_handle_node, Vector3(0.0, 0.0, 0.03), Vector3(0.46, 0.065, 0.065), brass)
	for sx in [-0.19, 0.19]:
		TrapMesh.box(_handle_node, Vector3(sx, 0.0, -0.01), Vector3(0.055, 0.055, 0.08), brass)

	# Platform solid grup "climbable" di atas laci (hanya aktif saat laci terbuka di fase RECOVERY)
	_drawer_climb_body = StaticBody3D.new()
	_drawer_climb_body.name = "DrawerClimbPlatform"
	_drawer_climb_body.add_to_group("climbable")
	_drawer_climb_body.collision_layer = 0
	var dcs := CollisionShape3D.new()
	var dsh := BoxShape3D.new()
	dsh.size = Vector3(1.48, 0.78, slide_out_dist + 0.1)
	dcs.shape = dsh
	dcs.position = Vector3(0.0, 0.41, 0.48 - (slide_out_dist + 0.1) * 0.5)
	_drawer_climb_body.add_child(dcs)
	_drawer_node.add_child(_drawer_climb_body)


func _process(delta: float) -> void:
	if _rail_mat == null:
		return
	var u := 0.9 if phase == Phase.WINDUP else (1.0 if phase == Phase.COMMIT else 0.12)
	_pulse_phase = DangerLook.pulse(_rail_mat, _pulse_phase, delta, u)


func _on_windup_start() -> void:
	AudioManager.play_at(global_position, "lid_rattle", -2.5, 1.05, 16.0)


func _windup_process(_delta: float, progress: float) -> void:
	# Tell diegetik >= 0.75 dtk: gagang laci bergetar keras & laci menyembul-mundur gugup
	_handle_node.rotation.z = sin(progress * 64.0) * 0.24 * progress
	_drawer_node.position.z = 0.16 * progress + sin(progress * 52.0) * 0.05 * progress


func _on_commit_start() -> void:
	_handle_node.rotation.z = 0.0
	_drawer_climb_body.set_deferred("collision_layer", 0)
	if _drawer_ext != null:
		_drawer_ext.visible = true
	set_hazard(_hazard, true)
	AudioManager.play_drawer_slam(global_position)


func _commit_process(_delta: float, t: float) -> bool:
	var k := clampf(t / 0.16, 0.0, 1.0)
	var ease_k := 1.0 - pow(1.0 - k, 3.0)
	_drawer_node.position.z = lerpf(0.16, slide_out_dist, ease_k)
	if _drawer_ext != null:
		_drawer_ext.scale.z = maxf(_drawer_node.position.z / maxf(slide_out_dist, 0.1), 0.05)
		_drawer_ext.position.z = -(_drawer_node.position.z * 0.5)
	return t >= 0.26


func _on_recovery_start() -> void:
	# Laci terbuka lebar: aktifkan platform solid climbable agar kucing bisa panjat E ke atas laci!
	_drawer_node.position.z = slide_out_dist
	if _drawer_ext != null:
		_drawer_ext.visible = true
		_drawer_ext.scale.z = 1.0
		_drawer_ext.position.z = -slide_out_dist * 0.5
	_drawer_climb_body.set_deferred("collision_layer", 1)


func _recovery_process(_delta: float, t: float) -> void:
	# Tahan terbuka 75% fase recovery (bisa dipanjat E), lalu tutup perlahan di 25% terakhir
	var close_start := recovery_time * 0.76
	if t >= close_start:
		_drawer_climb_body.set_deferred("collision_layer", 0)
		var k := clampf((t - close_start) / maxf(recovery_time - close_start, 0.1), 0.0, 1.0)
		_drawer_node.position.z = lerpf(slide_out_dist, 0.0, k)
		if _drawer_ext != null:
			_drawer_ext.visible = _drawer_node.position.z > 0.15
			_drawer_ext.scale.z = maxf(_drawer_node.position.z / maxf(slide_out_dist, 0.1), 0.05)
			_drawer_ext.position.z = -(_drawer_node.position.z * 0.5)


func _on_reset() -> void:
	_drawer_node.position = Vector3.ZERO
	_handle_node.rotation = Vector3.ZERO
	if _drawer_ext != null:
		_drawer_ext.visible = false
	_drawer_climb_body.set_deferred("collision_layer", 0)


func _on_ignore_meow() -> void:
	var tw := create_tween()
	tw.tween_property(_drawer_node, "position:z", 0.22, 0.12)
	tw.tween_property(_drawer_node, "position:z", 0.0, 0.16)


func _knock_dir(_p: Node3D) -> Vector3:
	return (global_transform.basis.z.normalized() + Vector3(0, 0.35, 0)).normalized()
