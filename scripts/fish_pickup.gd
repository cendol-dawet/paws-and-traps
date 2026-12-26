class_name FishPickup
extends Area3D
## Ikan asin collectible. Dipasang di jalur berisiko atau sebagai umpan troll di depan trap.
## Visual prosedural (tanpa file aset), berputar & melayang; diambil saat disentuh kucing.

const BODY_COLOR := Color(0.78, 0.84, 0.9)
const BELLY_COLOR := Color(0.98, 0.9, 0.62)

var _t: float = 0.0
var _base_y: float = 0.0
var _taken: bool = false
var _visual: Node3D
## Tahap A+: varian "ikan berdecit" = tell ikan risiko (bukan trap): saat kucing mendekat ikan
## menggeliat + berdecit, tanda ikan ini dijaga sesuatu. Hanya dipasang di ikan jalur risiko.
var squeak: bool = false
var _squeaked: bool = false
var _wiggle: float = 0.0


static func spawn(parent: Node, pos: Vector3, squeaky: bool = false) -> Area3D:
	var f := Area3D.new()
	f.set_script(load("res://scripts/fish_pickup.gd"))
	f.name = "Fish"
	f.set("squeak", squeaky)
	parent.add_child(f)
	f.global_position = pos
	return f


## Ikan meloncat keluar dari trap (hadiah Balas)
static func pop_from(parent: Node, from_pos: Vector3, to_pos: Vector3) -> void:
	var f := spawn(parent, from_pos)
	f.set("_base_y", to_pos.y + 0.45)
	f.set_physics_process(false)
	var tw := f.create_tween()
	var mid := (from_pos + to_pos) * 0.5 + Vector3(0.0, 1.6, 0.0)
	tw.tween_property(f, "global_position", mid, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(f, "global_position", to_pos + Vector3(0.0, 0.45, 0.0), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: f.set_physics_process(true))


func _ready() -> void:
	add_to_group("fish")
	monitorable = false
	_base_y = position.y if _base_y == 0.0 else _base_y
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.42
	cs.shape = sh
	add_child(cs)
	_build_visual()
	body_entered.connect(_on_body_entered)


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = BODY_COLOR
	skin.metallic = 0.55
	skin.roughness = 0.3
	skin.emission_enabled = true
	skin.emission = Color(0.55, 0.7, 0.9)
	skin.emission_energy_multiplier = 0.35
	var belly := StandardMaterial3D.new()
	belly.albedo_color = BELLY_COLOR
	belly.roughness = 0.5
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	body.mesh = sm
	body.material_override = skin
	body.scale = Vector3(0.55, 0.75, 1.6)
	_visual.add_child(body)
	var b2 := MeshInstance3D.new()
	b2.mesh = sm
	b2.material_override = belly
	b2.scale = Vector3(0.45, 0.5, 1.3)
	b2.position = Vector3(0.0, -0.035, 0.02)
	_visual.add_child(b2)
	var tail := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.26, 0.2, 0.04)
	tail.mesh = pm
	tail.material_override = skin
	tail.rotation_degrees = Vector3(0.0, 90.0, 180.0)
	tail.position = Vector3(0.0, 0.0, 0.3)
	_visual.add_child(tail)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.05, 0.05, 0.06)
	for sx in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.022
		em.height = 0.044
		eye.mesh = em
		eye.material_override = eye_mat
		eye.position = Vector3(0.075 * sx, 0.04, -0.17)
		_visual.add_child(eye)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.7, 0.85, 1.0)
	glow.light_energy = 0.6
	glow.omni_range = 1.4
	glow.shadow_enabled = false
	_visual.add_child(glow)


func _physics_process(delta: float) -> void:
	_t += delta
	if _visual == null:
		return
	_visual.rotation.y += delta * 2.4
	_visual.position.y = sin(_t * 3.0) * 0.08
	if squeak and not _taken:
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p != null:
			var d := p.global_position.distance_to(global_position)
			if d < 3.2 and not _squeaked:
				_squeaked = true
				_wiggle = 0.6
				AudioManager.play("squeak", -6.0)
			elif d > 5.5:
				_squeaked = false
		if _wiggle > 0.0:
			_wiggle = maxf(_wiggle - delta, 0.0)
			var w := sin(_wiggle * 50.0) * (_wiggle / 0.6)
			_visual.rotation.z = w * 0.5
			_visual.scale = Vector3.ONE * (1.0 + 0.25 * absf(w))
		else:
			_visual.rotation.z = 0.0


func _on_body_entered(body: Node3D) -> void:
	if _taken or body == null or not (body.is_in_group("player") or body.name == "PlayerCat"):
		return
	if body.get("is_dead") == true:
		return
	_taken = true
	GameManager.collect_fish()
	AudioManager.play("fish", -4.0)
	set_deferred("monitoring", false)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_visual, "scale", Vector3.ONE * 1.8, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_visual, "position:y", 0.7, 0.3)
	tw.chain().tween_property(_visual, "scale", Vector3.ONE * 0.01, 0.14)
	tw.chain().tween_callback(queue_free)
