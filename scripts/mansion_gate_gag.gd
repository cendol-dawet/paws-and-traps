extends Node3D
## Gag Gerbang Mansion (akhir Zone 1). Kebohongan: "SELAMAT DATANG" + karpet merah + fanfare.
## Saat kucing hampir sampai, kedua daun gerbang membanting tutup (bonk non-fatal).
## Punchline: kucingnya kecil, jadi ia cukup menyelinap di sela jeruji (celah 0.5 m > badan 0.36 m).
## Setelah kucing lolos, gerbang membuka lagi dengan sebal. ZoneExit ada di balik gerbang.

signal cat_passed

const HINGE_X: float = 3.1
const LEAF_W: float = 3.05
const BAR_SPACING: float = 0.57
const OPEN_DEG: float = 80.0

var _left: Node3D
var _right: Node3D
var _sign: Label3D
var _slam_zone: Area3D
var _state: int = 0  # 0 terbuka menyambut, 1 wind-up, 2 tertutup, 3 lolos
var _t: float = 0.0
var _welcomed: bool = false
var _passed: bool = false


func _ready() -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.13, 0.14, 0.17)
	iron.metallic = 0.6
	iron.roughness = 0.35
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.8, 0.25)
	gold.metallic = 0.8
	gold.roughness = 0.25
	_left = _build_leaf(-HINGE_X, 1.0, iron, gold)
	_right = _build_leaf(HINGE_X, -1.0, iron, gold)
	_left.rotation.y = deg_to_rad(OPEN_DEG)
	_right.rotation.y = deg_to_rad(-OPEN_DEG)

	# Plang besi berbingkai emas 2 baris rapi di tengah atas gerbang (pas di dalam lebar 6,2 m — NOL terpotong tembok!)
	var plaque_back := MeshInstance3D.new()
	var pb_m := BoxMesh.new()
	pb_m.size = Vector3(4.55, 1.02, 0.12)
	plaque_back.mesh = pb_m
	plaque_back.material_override = iron
	plaque_back.position = Vector3(0.0, 4.5, 0.22)
	add_child(plaque_back)
	for by in [-0.52, 0.52]:
		var b_bar := MeshInstance3D.new()
		var bb_m := BoxMesh.new()
		bb_m.size = Vector3(4.68, 0.07, 0.16)
		b_bar.mesh = bb_m
		b_bar.material_override = gold
		b_bar.position = Vector3(0.0, 4.5 + float(by), 0.22)
		add_child(b_bar)

	_sign = Label3D.new()
	_sign.text = "MANSION TAMAN\nSELAMAT DATANG!"
	_sign.font_size = 44
	_sign.outline_size = 9
	_sign.pixel_size = 0.0064
	_sign.line_spacing = 2.0
	_sign.modulate = Color(1.0, 0.9, 0.5)
	_sign.outline_modulate = Color(0.16, 0.08, 0.02)
	_sign.position = Vector3(0.0, 4.5, 0.31)
	add_child(_sign)

	# Karpet merah dari luar sampai ke gerbang (visual, tanpa collider)
	var carpet := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(2.2, 0.02, 7.0)
	carpet.mesh = cm
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.55, 0.06, 0.08)
	cmat.roughness = 0.95
	carpet.material_override = cmat
	carpet.position = Vector3(0, 0.05, 3.6)
	carpet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(carpet)
	for sx in [-1.12, 1.12]:
		var trim := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.08, 0.025, 7.0)
		trim.mesh = tm
		trim.material_override = gold
		trim.position = Vector3(sx, 0.055, 3.6)
		trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(trim)

	_slam_zone = Area3D.new()
	_slam_zone.monitorable = false
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(6.2, 2.4, 3.6)
	cs.shape = sh
	_slam_zone.add_child(cs)
	_slam_zone.position = Vector3(0, 1.2, 2.3)
	add_child(_slam_zone)
	_slam_zone.body_entered.connect(_on_slam_zone_entered)
	set_process(true)


## Satu daun gerbang: rangka + jeruji vertikal ber-collider terpisah (celah 0.5 m) + ujung emas
func _build_leaf(hinge_x: float, dir: float, iron: Material, gold: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(hinge_x, 0.0, 0.0)
	add_child(pivot)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false  # daun diputar lewat pivot induk: jeruji ber-collider ikut menutup
	pivot.add_child(body)
	var x := 0.05
	while x <= LEAF_W + 0.001:
		var bar := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.035
		bm.bottom_radius = 0.035
		bm.height = 4.1
		bm.radial_segments = 8
		bar.mesh = bm
		bar.material_override = iron
		bar.position = Vector3(x * dir, 2.05, 0.0)
		pivot.add_child(bar)
		var tip := MeshInstance3D.new()
		var tipm := CylinderMesh.new()
		tipm.top_radius = 0.0
		tipm.bottom_radius = 0.06
		tipm.height = 0.18
		tipm.radial_segments = 8
		tip.mesh = tipm
		tip.material_override = gold
		tip.position = Vector3(x * dir, 4.19, 0.0)
		pivot.add_child(tip)
		var bcs := CollisionShape3D.new()
		var bsh := BoxShape3D.new()
		bsh.size = Vector3(0.07, 4.1, 0.07)
		bcs.shape = bsh
		bcs.position = bar.position
		body.add_child(bcs)
		x += BAR_SPACING
	# Palang horizontal atas & tengah (bawah palang tengah setinggi 0.82 m: kucing lewat di bawahnya)
	for ry in [0.9, 3.9]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(LEAF_W, 0.08, 0.06)
		rail.mesh = rm
		rail.material_override = iron
		rail.position = Vector3(LEAF_W * 0.5 * dir, ry, 0.0)
		pivot.add_child(rail)
		var rcs := CollisionShape3D.new()
		var rsh := BoxShape3D.new()
		rsh.size = rm.size
		rcs.shape = rsh
		rcs.position = rail.position
		body.add_child(rcs)
	# Lambang emas di tengah daun
	var crest := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.36
	tor.outer_radius = 0.44
	crest.mesh = tor
	crest.material_override = gold
	crest.rotation_degrees.x = 90.0
	crest.position = Vector3(LEAF_W * 0.55 * dir, 2.7, 0.0)
	pivot.add_child(crest)
	return pivot


func _process(delta: float) -> void:
	_t += delta
	match _state:
		0:
			# Menyambut: fanfare sekali saat kucing terlihat mendekat
			var p := get_tree().get_first_node_in_group("player") as Node3D
			if p != null and not _welcomed and p.global_position.distance_to(global_position) < 13.0:
				_welcomed = true
				AudioManager.play("fanfare", -6.0)
				TrapRhythm.float_text(self, Vector3(0, 3.4, 1.0), "Silakan masuk, Tamu Agung~", Color(1.0, 0.9, 0.55), 2.0)
		1:
			# Wind-up: daun bergetar & berderit
			_left.rotation.y = deg_to_rad(OPEN_DEG) + sin(_t * 50.0) * 0.03
			_right.rotation.y = deg_to_rad(-OPEN_DEG) - sin(_t * 50.0) * 0.03
			if _t >= 0.42:
				_slam()


func _on_slam_zone_entered(body: Node3D) -> void:
	if _state != 0 or not _is_player(body) or body.get("is_dead") == true:
		return
	_state = 1
	_t = 0.0
	AudioManager.play("creak", -4.0, 0.8)


func _slam() -> void:
	_state = 2
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_left, "rotation:y", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_right, "rotation:y", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(_on_slammed)


func _on_slammed() -> void:
	AudioManager.play("clang", -2.0)
	AudioManager.play("slam", -5.0)
	_sign.text = "MANSION TAMAN\nKHUSUS TAMU UNDANGAN"
	_sign.modulate = Color(1.0, 0.58, 0.46)
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var lp := to_local(p.global_position)
	if p.has_method("shake_commit"):
		p.call("shake_commit", global_position)
	if lp.z < -0.2:
		# Sudah lolos sebelum gerbang menutup
		TrapRhythm.float_text(self, Vector3(0, 3.4, -1.0), "Eh?! Kok lolos?!", Color(1.0, 0.8, 0.5), 1.8)
		return
	if lp.z < 1.6 and absf(lp.x) < 3.4 and p.has_method("apply_push"):
		p.call("apply_push", Vector3(0, 4.0, 0) + global_transform.basis.z * 9.0)
	TrapRhythm.float_text(self, Vector3(0, 3.4, 1.0), "BLAM! Maaf, khusus tamu undangan!", Color(1.0, 0.7, 0.5), 2.4)


## Dipanggil zona saat kucing menyentuh ZoneExit di balik gerbang
func on_cat_passed() -> void:
	if _passed:
		return
	_passed = true
	_state = 3
	AudioManager.play("smug", -4.0, 0.8)
	TrapRhythm.float_text(self, Vector3(0, 3.4, -1.0), "Hmph! Kucing kecil curang...", Color(1.0, 0.9, 0.6), 2.0)
	_sign.text = "MANSION TAMAN\n...silakan deh."
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_left, "rotation:y", deg_to_rad(35.0), 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_right, "rotation:y", deg_to_rad(-35.0), 0.9).set_trans(Tween.TRANS_SINE)
	cat_passed.emit()


func _is_player(b: Node) -> bool:
	return b != null and (b.is_in_group("player") or b.name == "PlayerCat")
