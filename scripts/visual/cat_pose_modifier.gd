extends SkeletonModifier3D
## Lapisan pose di atas klip animasi model kucing (dipasang oleh cat_rig.gd di bawah Skeleton3D).
## Membaca nilai yang ditulis cat_rig.gd dari pivot lama (HeadPivot / TailPivot) lalu memutar
## tulang leher, kepala, ekor, dan telinga di ruang skeleton. Murni visual.
##
## Ruang skeleton model: +Z = depan (moncong), +Y = atas, +X = kiri kucing.

var head_pitch := 0.0     # + = moncong naik
var head_yaw := 0.0       # + = menoleh ke kiri kucing
var head_roll := 0.0
var tail_yaw := 0.0
var tail_lift := 0.0      # + = ekor terangkat
var ear_back := 0.0       # 0..1, telinga rebah ke belakang

var _bones: Dictionary = {}


func _validate_bone_names() -> void:
	_cache()


func _cache() -> void:
	_bones.clear()
	var sk := get_skeleton()
	if sk == null:
		return
	for n in ["Neck1", "Neck2", "Head", "Tail1", "Tail2", "Tail3", "Tail4", "Ear_L", "Ear_R"]:
		_bones[n] = sk.find_bone(n)


func _rotate_global(sk: Skeleton3D, idx: int, q: Quaternion) -> void:
	if idx < 0:
		return
	var p := sk.get_bone_parent(idx)
	var pg := Quaternion.IDENTITY
	if p >= 0:
		pg = sk.get_bone_global_pose(p).basis.get_rotation_quaternion()
	var lr := sk.get_bone_pose_rotation(idx)
	sk.set_bone_pose_rotation(idx, (pg.inverse() * q * pg * lr).normalized())


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _bones.is_empty():
		_cache()
	# kepala: putaran dibagi ke leher & kepala supaya lehernya ikut, bukan kepala patah
	var q_head := Quaternion(Vector3.UP, head_yaw) * Quaternion(Vector3.RIGHT, -head_pitch) * Quaternion(Vector3.BACK, head_roll)
	var q_half := Quaternion.IDENTITY.slerp(q_head, 0.35)
	_rotate_global(sk, _bones.get("Neck1", -1), q_half)
	_rotate_global(sk, _bones.get("Head", -1), Quaternion.IDENTITY.slerp(q_head, 0.65))
	# ekor: kibasan menjalar dari pangkal
	var w := [0.45, 0.3, 0.2, 0.15]
	var names := ["Tail1", "Tail2", "Tail3", "Tail4"]
	for i in range(names.size()):
		var q := Quaternion(Vector3.UP, tail_yaw * w[i]) * Quaternion(Vector3.RIGHT, tail_lift * w[i])
		_rotate_global(sk, _bones.get(names[i], -1), q)
	# telinga rebah ke belakang (sumbu X kepala)
	if ear_back > 0.001:
		var hi: int = _bones.get("Head", -1)
		if hi >= 0:
			var hx := sk.get_bone_global_pose(hi).basis.x.normalized()
			for e in ["Ear_L", "Ear_R"]:
				var sgn := -1.0 if e == "Ear_L" else 1.0   # ujung telinga condong ke luar
				var q := Quaternion(hx, -0.9 * ear_back) * Quaternion(Vector3.BACK, sgn * 0.35 * ear_back)
				_rotate_global(sk, _bones.get(e, -1), q)
