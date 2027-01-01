extends Node3D
## Jembatan Putri Malu (Zone 2, Babak 5 — Danau Teratai, tekstur papan kayu bilah realistis!).
## Visual: tiap ruas berupa 5 bilah papan kayu berserat melintang dengan celah tipis, balok penyangga bawah,
## paku besi tepi, serta rumbai daun putri malu organik dari NatureKit di sisi engsel.
## Tell (0,72 dtk, khas): bilah papan bergetar keras + bunyi krek kayu.
## Commit: papan melipat membuka ke bawah (kucing yang masih diam di situ jatuh ke danau fatal).
## Recovery: papan tertutup kembali rapi setelah 2,2 dtk; otomatis reset saat respawn.

const LevelPropKit := preload("res://scripts/level_prop_kit.gd")
const NatureKit := preload("res://scripts/visual/nature_kit.gd")

@export var segment_count: int = 3
@export var segment_length: float = 2.25
@export var bridge_width: float = 2.55
@export var direction_x: float = -1.0  # -1 = membentang ke arah -X (timur -> barat)
@export var tell_time: float = 0.72
@export var open_time: float = 2.2

var _segments: Array[Dictionary] = []
var _frozen: bool = false


func _ready() -> void:
	add_to_group("traps")
	_build_bridge()
	GameManager.player_respawned.connect(_on_player_respawned)


func _build_bridge() -> void:
	# 2 variasi papan kayu lapuk hangat berserat alami (LevelPropKit wood plank!) + balok gelap & paku besi
	var plank_a := LevelPropKit.get_wood_plank_material(Color(0.58, 0.39, 0.22))
	var plank_b := LevelPropKit.get_wood_plank_material(Color(0.49, 0.33, 0.18))
	var beam_dark := LevelPropKit.get_wood_plank_material(Color(0.32, 0.2, 0.11))
	var iron := TrapMesh.mat("bridge_iron", Color(0.18, 0.2, 0.22), 0.38, 0.78)
	var moss_h: float = maxf(NatureKit.mesh_height("quat_Plant_1"), 0.2)

	var plank_n: int = 5
	var slot_len: float = (segment_length - 0.12) / float(plank_n)
	var plank_w: float = slot_len * 0.84

	for i in range(segment_count):
		var seg := Node3D.new()
		seg.name = "MimosaSeg_%d" % i
		seg.position = Vector3(direction_x * (float(i) + 0.5) * segment_length, 0.28, 0.0)
		add_child(seg)

		# Tiang pancang kayu penyangga di air & balok engsel sisi utara-selatan
		for side in [-1.0, 1.0]:
			var ez: float = float(side) * (bridge_width * 0.5 + 0.1)
			TrapMesh.box(seg, Vector3(0.0, -0.02, ez), Vector3(segment_length + 0.04, 0.12, 0.16), beam_dark)
			TrapMesh.cyl(seg, Vector3(0.0, -0.58, ez), 0.09, 0.11, 1.25, beam_dark, Vector3.ZERO, 8)
			# Rumbai daun putri malu organik kecil di atas tiang engsel (bukan strip hijau neon!)
			var tuft := NatureKit.make_model("quat_Plant_1", 0.28 / moss_h, float(i) * 1.4 + float(side), false)
			tuft.position = Vector3(0.0, 0.04, ez + float(side) * 0.04)
			seg.add_child(tuft)

		# Dua daun pintu papan melintang realistis (kiri & kanan berengsel di tepi ±Z)
		var half_z: float = bridge_width * 0.5
		var left_piv := TrapMesh.pivot(seg, Vector3(0.0, 0.0, -half_z), "LeftLeaf")
		var right_piv := TrapMesh.pivot(seg, Vector3(0.0, 0.0, half_z), "RightLeaf")

		for side_idx in range(2):
			var piv: Node3D = left_piv if side_idx == 0 else right_piv
			var dir_z: float = 1.0 if side_idx == 0 else -1.0
			var leaf_d: float = half_z - 0.035
			var mid_z: float = dir_z * (leaf_d * 0.5 + 0.015)

			# Balok palang penyangga di bawah papan
			TrapMesh.box(piv, Vector3(0.0, -0.055, mid_z), Vector3(segment_length - 0.16, 0.06, 0.14), beam_dark)
			# 5 bilah papan kayu melintang sejajar dengan celah tipis realistis + paku besi!
			for pi in range(plank_n):
				var px: float = -segment_length * 0.5 + 0.06 + (float(pi) + 0.5) * slot_len
				var pmat: Material = plank_a if (pi + i + side_idx) % 2 == 0 else plank_b
				TrapMesh.box(piv, Vector3(px, 0.0, mid_z), Vector3(plank_w, 0.075, leaf_d), pmat)
				# 2 paku besi kecil di tepi engsel & tepi dalam papan
				var r1 := TrapMesh.cyl(piv, Vector3(px, 0.042, dir_z * 0.12), 0.022, 0.022, 0.015, iron, Vector3.ZERO, 6)
				r1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var r2 := TrapMesh.cyl(piv, Vector3(px, 0.042, dir_z * (leaf_d - 0.12)), 0.022, 0.022, 0.015, iron, Vector3.ZERO, 6)
				r2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Engsel besi di tepi luar
			TrapMesh.cyl(piv, Vector3(-segment_length * 0.34, 0.01, dir_z * 0.03), 0.035, 0.035, 0.22, iron, Vector3(0.0, 0.0, PI * 0.5), 6)
			TrapMesh.cyl(piv, Vector3(segment_length * 0.34, 0.01, dir_z * 0.03), 0.035, 0.035, 0.22, iron, Vector3(0.0, 0.0, PI * 0.5), 6)

		# Collider lantai solid (dimatikan saat papan terbuka!)
		var floor_body := StaticBody3D.new()
		floor_body.name = "BridgeFloor"
		var fcol := CollisionShape3D.new()
		var fsh := BoxShape3D.new()
		fsh.size = Vector3(segment_length - 0.04, 0.14, bridge_width)
		fcol.shape = fsh
		fcol.position = Vector3(0.0, -0.02, 0.0)
		floor_body.add_child(fcol)
		seg.add_child(floor_body)

		# Sensor injakan kucing
		var sensor := Area3D.new()
		sensor.monitorable = false
		var scol := CollisionShape3D.new()
		var ssh := BoxShape3D.new()
		ssh.size = Vector3(segment_length - 0.1, 0.9, bridge_width - 0.15)
		scol.shape = ssh
		scol.position = Vector3(0.0, 0.45, 0.0)
		sensor.add_child(scol)
		seg.add_child(sensor)

		var seg_idx: int = i
		sensor.body_entered.connect(func(b: Node3D) -> void: _on_stepped(seg_idx, b))

		_segments.append({
			"node": seg,
			"left": left_piv,
			"right": right_piv,
			"col": fcol,
			"state": 0,  # 0=idle, 1=tell, 2=open
			"t": 0.0,
		})


func _on_stepped(idx: int, body: Node3D) -> void:
	if _frozen or body == null:
		return
	if not (body.is_in_group("player") or body.name == "PlayerCat"):
		return
	if body.get("is_dead") == true:
		return
	var s: Dictionary = _segments[idx]
	if int(s["state"]) == 0:
		s["state"] = 1
		s["t"] = 0.0
		AudioManager.play_at((s["node"] as Node3D).global_position, "creak", -3.0, 1.15)


func _physics_process(delta: float) -> void:
	if _frozen:
		return
	for s in _segments:
		var st: int = int(s["state"])
		if st == 0:
			continue
		s["t"] = float(s["t"]) + delta
		var t: float = float(s["t"])
		var lp: Node3D = s["left"]
		var rp: Node3D = s["right"]
		var fcol: CollisionShape3D = s["col"]
		if st == 1:
			# Tell: bilah papan bergetar kencang 0,72 dtk
			var shake: float = sin(t * 58.0) * lerpf(0.03, 0.09, clampf(t / tell_time, 0.0, 1.0))
			lp.rotation.x = shake
			rp.rotation.x = -shake
			if t >= tell_time:
				s["state"] = 2
				s["t"] = 0.0
				fcol.disabled = true
				if AudioManager.has_method("play_wood_splash"):
					AudioManager.play_wood_splash((s["node"] as Node3D).global_position)
				else:
					AudioManager.play_at((s["node"] as Node3D).global_position, "rustle", -2.5, 0.9)
		elif st == 2:
			# Commit: papan terbuka melipat ke bawah -> kucing jatuh ke danau fatal
			lp.rotation.x = lerpf(lp.rotation.x, deg_to_rad(82.0), clampf(delta * 14.0, 0.0, 1.0))
			rp.rotation.x = lerpf(rp.rotation.x, -deg_to_rad(82.0), clampf(delta * 14.0, 0.0, 1.0))
			if t >= open_time:
				s["state"] = 0
				s["t"] = 0.0
				fcol.disabled = false
				var tw := create_tween().set_parallel(true)
				tw.tween_property(lp, "rotation:x", 0.0, 0.35).set_trans(Tween.TRANS_BACK)
				tw.tween_property(rp, "rotation:x", 0.0, 0.35).set_trans(Tween.TRANS_BACK)


func _on_player_respawned(_p: Node3D) -> void:
	for s in _segments:
		s["state"] = 0
		s["t"] = 0.0
		(s["col"] as CollisionShape3D).disabled = false
		(s["left"] as Node3D).rotation.x = 0.0
		(s["right"] as Node3D).rotation.x = 0.0


func freeze_trap() -> void:
	_frozen = true
	for s in _segments:
		s["state"] = 0
		(s["col"] as CollisionShape3D).disabled = false
		(s["left"] as Node3D).rotation.x = 0.0
		(s["right"] as Node3D).rotation.x = 0.0
