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
# Idle hidup Tahap A+ (bobot 0..1, ditulis cat_rig.gd; dipakai saat pose duduk)
var lick := 0.0           # jilat kaki depan kanan
var scratch := 0.0        # garuk telinga kiri dengan kaki belakang kiri
var yawn := 0.0           # menguap
var act_t := 0.0          # detik sejak aksi mulai
var pant := 0.0           # rad, rahang terbuka terengah (kelelahan sprint, ditulis cat_rig.gd)

var _bones: Dictionary = {}


func _validate_bone_names() -> void:
	_cache()


func _cache() -> void:
	_bones.clear()
	var sk := get_skeleton()
	if sk == null:
		return
	for n in ["Neck1", "Neck2", "Head", "Jaw", "Tail1", "Tail2", "Tail3", "Tail4", "Ear_L", "Ear_R",
			"Front_Upper_R", "Front_Lower_R", "Front_Paw_R", "Hind_Upper_L", "Hind_Lower_L", "Hind_Paw_L"]:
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
	# ---- idle: kaki dulu (rantai dari pangkal), lalu kepala menyesuaikan
	var hp := head_pitch
	var hy := head_yaw
	var hr := head_roll
	if lick > 0.001:
		# kaki depan kanan terangkat ke depan-atas dan ditekuk ke arah mulut; kepala menunduk ke kanan
		var bob := sin(act_t * 11.0)
		_rotate_global(sk, _bones.get("Front_Upper_R", -1), Quaternion(Vector3.RIGHT, -1.05 * lick) * Quaternion(Vector3.BACK, 0.25 * lick))
		_rotate_global(sk, _bones.get("Front_Lower_R", -1), Quaternion(Vector3.RIGHT, -1.0 * lick))
		_rotate_global(sk, _bones.get("Front_Paw_R", -1), Quaternion(Vector3.RIGHT, 0.6 * lick))
		hp += (-0.42 + 0.07 * bob) * lick
		hy += -0.28 * lick
		hr += 0.12 * lick
		_rotate_global(sk, _bones.get("Jaw", -1), Quaternion(Vector3.RIGHT, (0.12 + 0.1 * maxf(bob, 0.0)) * lick))
	if scratch > 0.001:
		# kaki belakang kiri naik ke telinga kiri dan menggaruk cepat; kepala miring ke kiri
		var sc := sin(act_t * 46.0) * 0.16
		_rotate_global(sk, _bones.get("Hind_Upper_L", -1), Quaternion(Vector3.RIGHT, (-1.75 + sc) * scratch) * Quaternion(Vector3.BACK, -0.6 * scratch))
		_rotate_global(sk, _bones.get("Hind_Lower_L", -1), Quaternion(Vector3.RIGHT, 1.1 * scratch))
		hr += -0.42 * scratch
		hy += 0.3 * scratch
		hp += -0.12 * scratch
	if yawn > 0.001:
		# mendongak, rahang terbuka lebar di puncak lalu menutup
		var open := sin(clampf(act_t / 1.5, 0.0, 1.0) * PI)
		hp += 0.55 * yawn * open
		_rotate_global(sk, _bones.get("Jaw", -1), Quaternion(Vector3.RIGHT, 0.95 * yawn * open))
	if pant > 0.001 and yawn < 0.05:
		_rotate_global(sk, _bones.get("Jaw", -1), Quaternion(Vector3.RIGHT, pant))
	# kepala: putaran dibagi ke leher & kepala supaya lehernya ikut, bukan kepala patah
	var q_head := Quaternion(Vector3.UP, hy) * Quaternion(Vector3.RIGHT, -hp) * Quaternion(Vector3.BACK, hr)
	var q_half := Quaternion.IDENTITY.slerp(q_head, 0.35)
	_rotate_global(sk, _bones.get("Neck1", -1), q_half)
	_rotate_global(sk, _bones.get("Head", -1), Quaternion.IDENTITY.slerp(q_head, 0.65))
	# ekor: kibasan menjalar dari pangkal
	var w := [0.45, 0.3, 0.2, 0.15]
	var names := ["Tail1", "Tail2", "Tail3", "Tail4"]
	for i in range(names.size()):
		var q := Quaternion(Vector3.UP, tail_yaw * w[i]) * Quaternion(Vector3.RIGHT, tail_lift * w[i])
		_rotate_global(sk, _bones.get(names[i], -1), q)
	# telinga rebah ke belakang (sumbu X kepala); sedikit saat menguap
	var eb := maxf(ear_back, 0.35 * yawn)
	if eb > 0.001:
		var hi: int = _bones.get("Head", -1)
		if hi >= 0:
			var hx := sk.get_bone_global_pose(hi).basis.x.normalized()
			for e in ["Ear_L", "Ear_R"]:
				var sgn := -1.0 if e == "Ear_L" else 1.0   # ujung telinga condong ke luar
				var q := Quaternion(hx, -0.9 * eb) * Quaternion(Vector3.BACK, sgn * 0.35 * eb)
				_rotate_global(sk, _bones.get(e, -1), q)
