extends Node3D
## Jembatan Putri Malu (Zone 2, Babak 4 — melintasi danau air fatal).
## Kebohongan: "jembatan daun-papan cantik yang kokoh."
## Tiap ruas bergetar 0,72 dtk (tell daun mengkerut + bunyi gemerisik) setelah diinjak,
## lalu kedua belahan melipat ke bawah (collider mati -> kucing jatuh ke air = mati!),
## kemudian membuka kembali setelah `fold_reset_time`.

enum SegState { READY, SHIVER, FOLDED, UNFOLDING }

@export var segment_count: int = 4
@export var segment_length: float = 1.7
@export var bridge_width: float = 2.1
@export var deck_y: float = 0.30
@export var windup_time: float = 0.72
@export var fold_reset_time: float = 2.8
@export var direction_x: float = -1.0

var phase: int = 0  # 7 = beku (selaras TrapRhythm.Phase.FROZEN)
var _segments: Array[Dictionary] = []
var _frozen: bool = false


func _ready() -> void:
	add_to_group("traps")
	var wood_mat := TrapMesh.noise_mat("mimosa_wood", Color(0.36, 0.25, 0.14), Color(0.49, 0.35, 0.2),
		Color(0.62, 0.46, 0.28), 1.4, 2.2, 0.85, 2.0, 0.5)
	var leaf_mat := TrapMesh.noise_mat("mimosa_leaf", Color(0.24, 0.52, 0.18), Color(0.36, 0.68, 0.26),
		Color(0.5, 0.78, 0.34), 2.2, 3.0, 0.76, 1.8, 0.45)

	var half_w: float = bridge_width * 0.5
	for i in range(segment_count):
		var cx: float = direction_x * (float(i) + 0.5) * segment_length
		var seg_root := TrapMesh.pivot(self, Vector3(cx, deck_y, 0.0), "Seg%d" % i)

		# Dua daun/papan berengsel di kiri & kanan sumbu X
		var hinge_l := TrapMesh.pivot(seg_root, Vector3(0.0, 0.0, -half_w), "HingeL")
		TrapMesh.box(hinge_l, Vector3(0.0, -0.05, half_w * 0.5), Vector3(segment_length - 0.1, 0.1, half_w - 0.04), wood_mat)
		TrapMesh.box(hinge_l, Vector3(0.0, -0.01, half_w * 0.12), Vector3(segment_length - 0.04, 0.05, 0.26), leaf_mat)

		var hinge_r := TrapMesh.pivot(seg_root, Vector3(0.0, 0.0, half_w), "HingeR")
		TrapMesh.box(hinge_r, Vector3(0.0, -0.05, -half_w * 0.5), Vector3(segment_length - 0.1, 0.1, half_w - 0.04), wood_mat)
		TrapMesh.box(hinge_r, Vector3(0.0, -0.01, -half_w * 0.12), Vector3(segment_length - 0.04, 0.05, 0.26), leaf_mat)

		# Collider lantai solid (dimatikan saat terlipat)
		var deck_body := AnimatableBody3D.new()
		deck_body.sync_to_physics = false
		var dcs := CollisionShape3D.new()
		var dsh := BoxShape3D.new()
		dsh.size = Vector3(segment_length - 0.06, 0.12, bridge_width)
		dcs.shape = dsh
		dcs.position = Vector3(0.0, -0.06, 0.0)
		deck_body.add_child(dcs)
		seg_root.add_child(deck_body)

		# Sensor injak
		var sensor := Area3D.new()
		sensor.monitorable = false
		var scs := CollisionShape3D.new()
		var ssh := BoxShape3D.new()
		ssh.size = Vector3(segment_length - 0.16, 0.85, bridge_width - 0.12)
		scs.shape = ssh
		scs.position = Vector3(0.0, 0.35, 0.0)
		sensor.add_child(scs)
		seg_root.add_child(sensor)

		var seg_idx: int = i
		sensor.body_entered.connect(func(b: Node3D) -> void:
			_on_seg_entered(seg_idx, b)
		)

		_segments.append({
			"root": seg_root,
			"hl": hinge_l,
			"hr": hinge_r,
			"col": dcs,
			"state": SegState.READY,
			"t": 0.0,
		})

	GameManager.player_respawned.connect(_on_player_respawned)


func _on_seg_entered(idx: int, body: Node3D) -> void:
	if _frozen or body == null or not (body.is_in_group("player") or body.name == "PlayerCat"):
		return
	if body.get("is_dead") == true:
		return
	var s: Dictionary = _segments[idx]
	if int(s["state"]) == SegState.READY:
		s["state"] = SegState.SHIVER
		s["t"] = 0.0
		AudioManager.play_at((s["root"] as Node3D).global_position, "rustle", -4.0, 1.25)


func _physics_process(delta: float) -> void:
	if _frozen:
		return
	for s in _segments:
		var st: int = int(s["state"])
		if st == SegState.READY:
			continue
		s["t"] = float(s["t"]) + delta
		var t: float = float(s["t"])
		var hl := s["hl"] as Node3D
		var hr := s["hr"] as Node3D
		var col := s["col"] as CollisionShape3D

		match st:
			SegState.SHIVER:
				var j: float = sin(t * 58.0) * 0.06
				hl.rotation.x = j
				hr.rotation.x = -j
				if t >= windup_time:
					s["state"] = SegState.FOLDED
					s["t"] = 0.0
					col.disabled = true
					AudioManager.play_at((s["root"] as Node3D).global_position, "pop", -4.0, 0.78)
			SegState.FOLDED:
				var k: float = clampf(t / 0.18, 0.0, 1.0)
				hl.rotation.x = lerpf(0.0, deg_to_rad(82.0), k)
				hr.rotation.x = lerpf(0.0, -deg_to_rad(82.0), k)
				if t >= fold_reset_time:
					s["state"] = SegState.UNFOLDING
					s["t"] = 0.0
			SegState.UNFOLDING:
				var k2: float = clampf(t / 0.35, 0.0, 1.0)
				hl.rotation.x = lerpf(deg_to_rad(82.0), 0.0, k2)
				hr.rotation.x = lerpf(-deg_to_rad(82.0), 0.0, k2)
				if k2 >= 1.0:
					col.disabled = false
					hl.rotation.x = 0.0
					hr.rotation.x = 0.0
					s["state"] = SegState.READY
					s["t"] = 0.0


func freeze_trap() -> void:
	_frozen = true
	phase = 7
	_reset_all()


func _on_player_respawned(_p: Node3D) -> void:
	if _frozen:
		return
	_reset_all()


func _reset_all() -> void:
	for s in _segments:
		s["state"] = SegState.READY
		s["t"] = 0.0
		(s["hl"] as Node3D).rotation.x = 0.0
		(s["hr"] as Node3D).rotation.x = 0.0
		(s["col"] as CollisionShape3D).disabled = false
