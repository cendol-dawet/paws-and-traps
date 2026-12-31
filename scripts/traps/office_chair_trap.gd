extends Node3D

enum State { IDLE, SLIDING, COOLDOWN }

@export var slide_speed: float = 15.2
@export var slide_distance: float = 11.2
@export var spin_speed: float = 15.0
@export var reset_delay: float = 2.2

var _state: State = State.IDLE
var _traveled: float = 0.0

@onready var trigger_zone: Area3D = $TriggerZone
@onready var chair_carrier: Node3D = $ChairCarrier
@onready var chair_spin: Node3D = $ChairCarrier/ChairSpin
@onready var hitbox: Area3D = $ChairCarrier/Hitbox

# --- Visual Tahap 4 (semua anak ChairSpin; Hitbox & timing tidak disentuh) ---
const CASTER_RADIUS: float = 0.075
const SHAKE_PERIOD: float = 1.9 # getar idle berkala sebagai isyarat (tidak ada jendela telegraph)
const SHAKE_LEN: float = 0.32
var _wheels: Array[Node3D] = []
var _danger_mat: StandardMaterial3D
var _pulse_phase: float = 0.0
var _idle_t: float = 0.0


func _ready() -> void:
	trigger_zone.body_entered.connect(_on_trigger_entered)
	hitbox.body_entered.connect(_on_hitbox_entered)
	set_physics_process(false)
	_build_visual()


## Ganti kaki silang + dudukan kotak dengan bodi kursi kantor: kaki bintang 5 + roda caster (bahaya,
## merah berdenyut), dudukan & sandaran membulat berbahan kain, cangkang plastik di bawah dudukan.
func _build_visual() -> void:
	for n in ["BaseLeg1", "BaseLeg2", "SeatCushion", "Backrest"]:
		var old := chair_spin.get_node_or_null(n) as Node3D
		if old != null:
			old.visible = false
	_danger_mat = DangerLook.make_material(0.4)
	var plastic := DangerLook.body_material(Color(0.13, 0.14, 0.16), 0.32, 0.0, 0.4)
	var fabric := SoftShapes.leather(Color(0.42, 0.22, 0.11))
	var chrome := SoftShapes.chrome()
	# Hub tengah
	_add_cyl(chair_spin, Vector3(0, 0.15, 0), 0.11, 0.13, 0.1, plastic)
	for i in range(5):
		var ang := TAU * float(i) / 5.0
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.44, 0.06, 0.09)
		lm.material = plastic
		leg.mesh = lm
		leg.position = dir * 0.26 + Vector3(0, 0.15, 0)
		leg.rotation = Vector3(0.0, -ang, deg_to_rad(-6.0))
		chair_spin.add_child(leg)
		# Garpu caster + roda (poros mendatar, tegak lurus kaki)
		var tip := dir * 0.47
		_add_cyl(chair_spin, tip + Vector3(0, 0.13, 0), 0.03, 0.03, 0.06, chrome)
		var fork := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.1, 0.06, 0.08)
		fm.material = plastic
		fork.mesh = fm
		fork.position = tip + Vector3(0, CASTER_RADIUS + 0.04, 0)
		fork.rotation.y = -ang
		chair_spin.add_child(fork)
		var wheel_pivot := Node3D.new()
		wheel_pivot.position = tip + Vector3(0, CASTER_RADIUS, 0)
		wheel_pivot.rotation.y = -ang
		chair_spin.add_child(wheel_pivot)
		var wheel := Node3D.new() # poros roda = sumbu Z lokal pivot (tegak lurus kaki)
		wheel_pivot.add_child(wheel)
		var w := _add_cyl(wheel, Vector3.ZERO, CASTER_RADIUS, CASTER_RADIUS, 0.06, _danger_mat)
		w.rotation.x = PI * 0.5
		_wheels.append(wheel)
	# Tabung gas krom + cangkang plastik di bawah dudukan
	_add_cyl(chair_spin, Vector3(0, 0.4, 0), 0.045, 0.045, 0.46, chrome)
	_add_cyl(chair_spin, Vector3(0, 0.29, 0), 0.07, 0.08, 0.16, plastic)
	_add_cyl(chair_spin, Vector3(0, 0.63, 0), 0.36, 0.3, 0.08, plastic)
	# Dudukan & sandaran kulit cokelat cognac yang menggembung, dengan bantal sandaran berjahit
	var seat_m := SoftShapes.rounded_box(Vector3(0.92, 0.19, 0.86), 0.085, Vector3(0, 0.045, 0), 0.004, 9.0)
	SoftShapes.mesh_instance(chair_spin, seat_m, fabric, Vector3(0, 0.76, -0.02))
	# Bibir depan dudukan melengkung (waterfall) agar siluet tidak kotak
	var lip := _add_cyl(chair_spin, Vector3(0, 0.735, -0.42), 0.085, 0.085, 0.84, fabric)
	lip.rotation.z = PI * 0.5
	var back_root := Node3D.new()
	back_root.position = Vector3(0, 1.3, 0.4)
	back_root.rotation_degrees.x = 9.0 # sandaran sedikit rebah ke belakang
	chair_spin.add_child(back_root)
	# Punggung sandaran berlapis kulit lebih gelap (bukan cangkang hitam yang terbaca seperti monitor)
	var back_leather := SoftShapes.leather(Color(0.3, 0.16, 0.08))
	var shell_m := SoftShapes.rounded_box(Vector3(0.84, 0.82, 0.12), 0.055, Vector3(0, 0, 0.025))
	SoftShapes.mesh_instance(back_root, shell_m, back_leather, Vector3(0, 0, 0.04))
	var pad_m := SoftShapes.rounded_box(Vector3(0.78, 0.76, 0.15), 0.07, Vector3(0, 0, 0.05), 0.003, 9.0)
	SoftShapes.mesh_instance(back_root, pad_m, fabric, Vector3(0, 0, -0.04))
	# Panel sandaran: dua bantal bertumpuk (atas & pinggang) memberi kesan jahitan melintang
	var lumbar_m := SoftShapes.rounded_box(Vector3(0.7, 0.26, 0.08), 0.04, Vector3(0, 0, 0.025))
	SoftShapes.mesh_instance(back_root, lumbar_m, fabric, Vector3(0, -0.2, -0.13))
	# Penyangga sandaran krom
	var spine := MeshInstance3D.new()
	var spm := SoftShapes.rounded_box(Vector3(0.1, 0.5, 0.05), 0.02)
	spine.mesh = spm
	spine.material_override = chrome
	spine.position = Vector3(0, 0.9, 0.46)
	chair_spin.add_child(spine)
	# Sandaran tangan: tiang plastik + bantalan kulit
	for sx in [-0.49, 0.49]:
		_add_cyl(chair_spin, Vector3(sx, 0.86, 0.02), 0.03, 0.035, 0.22, plastic)
		SoftShapes.mesh_instance(chair_spin, SoftShapes.rounded_box(Vector3(0.1, 0.06, 0.42), 0.028), plastic, Vector3(sx, 0.99, 0.02))


func _add_cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 20
	cm.rings = 1
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _process(delta: float) -> void:
	var sliding := _state == State.SLIDING
	_pulse_phase = DangerLook.pulse(_danger_mat, _pulse_phase, delta, 1.0 if sliding else 0.15)
	if sliding:
		# Roda caster berputar sebanding kecepatan luncur (v / r)
		for w in _wheels:
			w.rotation.z -= slide_speed / CASTER_RADIUS * delta
		chair_spin.position = Vector3.ZERO
		return
	if _state != State.IDLE:
		return
	# Getar gugup singkat berkala saat diam (visual saja)
	_idle_t = fmod(_idle_t + delta, SHAKE_PERIOD)
	if _idle_t < SHAKE_LEN:
		var k := sin(_idle_t / SHAKE_LEN * PI)
		chair_spin.position = Vector3(sin(_idle_t * 70.0) * 0.03, 0.0, cos(_idle_t * 55.0) * 0.025) * k
		chair_spin.rotation.y = sin(_idle_t * 45.0) * 0.06 * k
	else:
		chair_spin.position = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if _state != State.SLIDING:
		return

	var step := slide_speed * delta
	chair_carrier.position.x += step
	_traveled += step
	chair_spin.rotation.y += spin_speed * delta

	for body in hitbox.get_overlapping_bodies():
		if _is_player(body):
			_hit_player(body)
			break

	if _traveled >= slide_distance:
		_enter_cooldown()


func _on_trigger_entered(body: Node3D) -> void:
	if _state == State.IDLE and _is_player(body):
		_start_sliding()


func _on_hitbox_entered(body: Node3D) -> void:
	if _state == State.SLIDING and _is_player(body):
		_hit_player(body)


func _start_sliding() -> void:
	_state = State.SLIDING
	_traveled = 0.0
	set_physics_process(true)


func _hit_player(player: Node3D) -> void:
	if player.has_method("hit_by_trap"):
		var world_dir := global_transform.basis.x.normalized()
		var away := player.global_position - chair_carrier.global_position
		away.y = 0.0
		player.call("hit_by_trap", (world_dir * 1.2 + away).normalized())


func _enter_cooldown() -> void:
	_state = State.COOLDOWN
	set_physics_process(false)
	chair_carrier.visible = false
	hitbox.monitoring = false

	await get_tree().create_timer(reset_delay).timeout
	if not is_inside_tree():
		return

	chair_carrier.position = Vector3.ZERO
	chair_spin.rotation = Vector3.ZERO
	chair_carrier.visible = true
	hitbox.monitoring = true

	chair_carrier.scale = Vector3(0.75, 1.15, 0.75)
	var tw := create_tween()
	tw.tween_property(chair_carrier, "scale", Vector3.ONE, 0.22)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_state = State.IDLE

	for body in trigger_zone.get_overlapping_bodies():
		if _is_player(body):
			_start_sliding()
			break


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group("player") or body.name == "PlayerCat")
