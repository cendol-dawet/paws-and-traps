extends TrapRhythm
## Daun Got (Zone 1, Tahap A+). Kebohongan: "cuma tumpukan daun gugur, tanahnya padat".
## Di bawah daun ada tutup got longgar. Tell (≥ 0,45 dtk, ganda): daun bergoyang & menyibak keluar
## sehingga tepi besi got terlihat + bunyi kresek daun dan desir angin got. Wind-up 0,55 dtk.
## Commit: tutup got terguling masuk lubang, kucing yang menapak di atasnya jatuh (seperti got Seg1).
## Recovery: tutup menutup lagi, daun tertiup kembali = jendela lewat. Recovery palsu (varian): tutup
## "selesai", lalu kresek lagi dan terguling susulan. Dekorasi kembar = tumpukan daun yang memang daun.

@export var open_time: float = 0.95
@export var pit_radius: float = 0.5

const LID_R: float = 0.55
const PILE_R: float = 1.05

var _lid_pivot: Node3D
var _outer: Node3D
var _lid_leaves: MultiMeshInstance3D
var _outer_leaves: MultiMeshInstance3D
var _lid_angle: float = 0.0
static var _leaf_mesh: QuadMesh


func _build() -> void:
	if punchline == "":
		punchline = "Daunnya cuma hiasan. Gotnya asli."
	say_height = 1.3
	windup_time = maxf(windup_time, 0.55)
	recovery_time = maxf(recovery_time, 0.8)
	cooldown_time = maxf(cooldown_time, 0.6)
	var iron := TrapMesh.noise_mat("got_iron", Color(0.12, 0.12, 0.12), Color(0.22, 0.21, 0.2),
		Color(0.33, 0.3, 0.27), 0.35, 4.0, 0.62, 6.0, 0.9)
	iron.metallic = 0.55
	var dark := TrapMesh.mat("got_hole", Color(0.015, 0.012, 0.01), 1.0)
	# Lubang gelap (tertutup tutup & daun saat diam)
	TrapMesh.cyl(self, Vector3(0, 0.004, 0), LID_R, LID_R, 0.006, dark, Vector3.ZERO, 32)
	# Tepi besi got (rata dengan aspal, tertutup daun saat diam)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = LID_R - 0.01
	tm.outer_radius = LID_R + 0.11
	tm.rings = 40
	tm.ring_segments = 6
	rim.mesh = tm
	rim.material_override = iron
	rim.scale = Vector3(1.0, 0.25, 1.0)
	rim.position = Vector3(0, 0.008, 0)
	add_child(rim)
	# Tutup got berengsel di tepi -X
	_lid_pivot = TrapMesh.pivot(self, Vector3(-LID_R, 0.018, 0), "LidPivot")
	TrapMesh.cyl(_lid_pivot, Vector3(LID_R, 0.0, 0), LID_R - 0.015, LID_R - 0.015, 0.028, iron, Vector3.ZERO, 32)
	_lid_leaves = _leaf_layer(_lid_pivot, Vector3(LID_R, 0.0, 0), 0.0, LID_R - 0.02, 75, 11)
	_outer = TrapMesh.pivot(self, Vector3.ZERO, "OuterLeaves")
	_outer_leaves = _leaf_layer(_outer, Vector3.ZERO, LID_R - 0.08, PILE_R, 130, 23)
	# Pemicu lebar (±3,4 m): kucing yang berlari lurus tiba di atas got tepat saat tutup terguling
	make_trigger(Vector3(6.8, 2.0, 6.8), Vector3(0, 1.0, 0))


## Satu lapis daun kering (MultiMesh): kartu daun ber-alpha rebah, warna oranye-cokelat-kuning,
## menggunung di tengah. Posisi deterministik (seed tetap) supaya trap & dekorasi identik.
func _leaf_layer(parent: Node3D, center: Vector3, r0: float, r1: float, count: int, seed_v: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _get_leaf_mesh()
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var cols := [Color(0.72, 0.38, 0.12), Color(0.58, 0.3, 0.12), Color(0.82, 0.58, 0.2),
		Color(0.45, 0.26, 0.12), Color(0.66, 0.46, 0.18)]
	for i in range(count):
		var a := rng.randf() * TAU
		var r := sqrt(lerpf(r0 * r0 / (r1 * r1), 1.0, rng.randf())) * r1
		var mound := 1.0 - pow(r / PILE_R, 2.0)
		var y := 0.03 + 0.055 * mound + rng.randf() * 0.02
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -PI * 0.5 + rng.randf_range(-0.35, 0.35)) \
			* Basis(Vector3.FORWARD, rng.randf_range(-0.4, 0.4))
		var s := rng.randf_range(0.8, 1.25)
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * s), center + Vector3(cos(a) * r, y, sin(a) * r)))
		mm.set_instance_color(i, cols[rng.randi() % cols.size()])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mmi)
	return mmi


static func _get_leaf_mesh() -> QuadMesh:
	if _leaf_mesh != null:
		return _leaf_mesh
	# Tekstur daun kering: elips runcing + tulang daun, alpha scissor
	var w := 64
	var h := 40
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h):
		for x in range(w):
			var u := float(x) / float(w - 1) * 2.0 - 1.0
			var v := float(y) / float(h - 1) * 2.0 - 1.0
			var half := 0.92 * pow(maxf(1.0 - u * u, 0.0), 0.75) * (1.0 - 0.15 * u)
			if absf(v) < half:
				var vein := 1.0 - 0.35 * clampf(1.0 - absf(v) / 0.07, 0.0, 1.0)
				var side_vein := 1.0 - 0.12 * clampf(1.0 - absf(fposmod(u * 4.0 + absf(v) * 2.0, 1.0) - 0.5) / 0.1, 0.0, 1.0)
				var edge := clampf((half - absf(v)) / 0.25, 0.0, 1.0)
				var c := (0.62 + 0.38 * edge) * vein * side_vein
				img.set_pixel(x, y, Color(c, c, c, 1.0))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.88
	# Daun tipis: cahaya sore tembus sedikit (subsurface scattering)
	m.subsurf_scatter_enabled = true
	m.subsurf_scatter_strength = 0.25
	var q := QuadMesh.new()
	q.size = Vector2(0.17, 0.1)
	q.material = m
	_leaf_mesh = q
	return q


func get_kill_focus() -> Vector3:
	return global_position + Vector3(0, 0.3, 0)


func _on_windup_start() -> void:
	AudioManager.play("rustle", -4.0)
	if not is_fake_run:
		AudioManager.play("gush", -18.0, 0.55)


func _windup_process(_delta: float, progress: float) -> void:
	# Daun bergoyang & menyibak keluar: tepi besi got terlihat (tipuan hanya bergoyang, tidak menyibak)
	var shiver := sin(phase_time * 55.0) * 0.012
	_lid_leaves.position = Vector3(shiver, absf(shiver), -shiver)
	_outer_leaves.position = Vector3(-shiver, 0.0, shiver)
	if not is_fake_run:
		var part := clampf(progress * 1.8, 0.0, 1.0)
		_outer.scale = Vector3(1.0 + 0.32 * part, 1.0, 1.0 + 0.32 * part)
		_lid_leaves.position.y += 0.01 * part


func _on_fake() -> void:
	_lid_leaves.position = Vector3.ZERO
	_outer_leaves.position = Vector3.ZERO


func _on_commit_start() -> void:
	AudioManager.play("clang", -9.0, 0.8)
	var tw := create_tween()
	tw.tween_property(self, "_lid_angle", -1.45, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _commit_process(_delta: float, t: float) -> bool:
	_lid_pivot.rotation.z = _lid_angle
	_lid_leaves.visible = _lid_angle > -0.9
	if _lid_angle < -0.6:
		var p := get_player()
		if p != null and p.get("is_dead") != true:
			var rel := p.global_position - global_position
			if Vector2(rel.x, rel.z).length() < pit_radius and rel.y < 0.30:
				p.global_position.x = lerpf(p.global_position.x, global_position.x, 0.55)
				p.global_position.z = lerpf(p.global_position.z, global_position.z, 0.55)
				kill_player(p, Vector3.DOWN)
	return t >= open_time


func _on_recovery_start() -> void:
	# Tutup kembali, daun tertiup naik dari got lalu menutup lagi
	_lid_leaves.visible = true
	_lid_angle = 0.0
	var tw := create_tween()
	tw.tween_property(_lid_pivot, "rotation:z", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_lid_leaves, "position:y", 0.18, 0.12)
	tw.tween_property(_lid_leaves, "position:y", 0.0, 0.25)
	AudioManager.play("clang", -12.0, 1.2)


func _on_fake_rest() -> void:
	var tw := create_tween()
	tw.tween_property(_outer, "scale", Vector3.ONE, 0.2)


func _on_reset() -> void:
	_lid_angle = 0.0
	_lid_pivot.rotation.z = 0.0
	_lid_leaves.visible = true
	_lid_leaves.position = Vector3.ZERO
	_outer_leaves.position = Vector3.ZERO
	var tw := create_tween()
	tw.tween_property(_outer, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_SINE)


func _on_kill_gag() -> void:
	AudioManager.play("rustle", -8.0, 0.8)
