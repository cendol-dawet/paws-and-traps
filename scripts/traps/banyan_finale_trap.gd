extends Node3D
## Beringin Tua (Zone 2, Babak 6 Final + Sebab-Akibat 3 Lonceng Angin + Gag Penutup).
## Pola tetap dua paruh (mirip Perang Sandal Zone 1):
## - Paruh A (a_z) aman [0, DRY), Paruh B (b_z) aman [DRY, 2*DRY), overlap sebentar BOTH_WET.
## - Gazebo Taman di antara A dan B selalu kering/aman + CP6 untuk isi stamina Sprint!
## - Sebab-Akibat 3: Lonceng Angin di samping Gazebo dibunyikan Meong (F) -> `stun_by_chime(1.6)`
##   menghentikan hujan buah sejenak 1,6 dtk sambil melongo ("Eh? Bunyi apa tuh...").
## - Gag penutup: saat kucing mendekati tangga mansion, dahan depan membungkuk sopan;
##   saat menyentuh ZoneExit, dahan mengayun usil tepat di atas ekor (non-fatal)!

const DecorTree := preload("res://scripts/visual/decor_tree.gd")
const SandalRain := preload("res://scripts/traps/sandal_rain_trap.gd")

const DRY: float = 3.4
const BOTH_WET: float = 0.35
const CYCLE: float = DRY * 2.0 + BOTH_WET
const DROP_GAP: float = 0.42
const FLIGHT: float = 0.78
const START_T: float = DRY

@export var active_z_near: float = -70.5
@export var x_min: float = -3.0
@export var x_max: float = 3.0
@export var a_z: Vector2 = Vector2(-72.0, -84.6)
@export var b_z: Vector2 = Vector2(-90.4, -102.8)
@export var gag_local_z: float = -18.8
@export var death_caption: String = "Beringin Tua tidak suka tamu."

var t: float = START_T
var phase: int = 0  # 7 = beku
var _frozen: bool = false
var _bowed: bool = false
var _swung_gag: bool = false
var _stun_timer: float = 0.0
var _drop_timer: float = 0.0
var _drop_idx: int = 0
var _halves: Array[Vector2] = []
var _active_drops: Array[Dictionary] = []
var _gag_bough: Node3D
var _fruit_mesh: SphereMesh
var _ring_mat: StandardMaterial3D
var _player: Node3D


func _ready() -> void:
	add_to_group("traps")
	_halves = [a_z, b_z]
	_build_banyan_tree()

	var fruit_mat := TrapMesh.mat("banyan_fruit", Color(0.62, 0.2, 0.13), 0.42)
	_fruit_mesh = SphereMesh.new()
	_fruit_mesh.radius = 0.25
	_fruit_mesh.height = 0.48
	_fruit_mesh.material = fruit_mat

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(1.0, 0.9, 0.62, 0.78)
	_ring_mat.albedo_texture = SandalRain.landing_ring_texture()

	GameManager.player_respawned.connect(_on_player_respawned)


func _build_banyan_tree() -> void:
	var bark := TrapMesh.noise_mat("banyan_bark", Color(0.22, 0.15, 0.09), Color(0.35, 0.24, 0.15),
		Color(0.46, 0.33, 0.21), 1.2, 3.0, 0.92, 3.2, 0.75)
	var leaf_d := DecorTree._leaf_mat(2)
	var leaf_l := DecorTree._leaf_mat(0)
	var leaf_warm := DecorTree._leaf_mat(1)

	# Batang beringin raksasa + akar banir menjalar
	TrapMesh.cyl(self, Vector3(0.0, 4.4, 0.0), 1.35, 2.2, 8.8, bark, Vector3.ZERO, 14)
	for i in range(6):
		var a: float = TAU * float(i) / 6.0
		TrapMesh.cyl(self, Vector3(cos(a) * 1.9, 1.1, sin(a) * 1.9), 0.24, 0.52, 2.6, bark, Vector3(sin(a) * 0.45, 0, -cos(a) * 0.45), 8)
	# Akar gantung khas beringin
	for i in range(10):
		var a: float = TAU * float(i) / 10.0
		TrapMesh.cyl(self, Vector3(cos(a) * 2.8, 3.5, sin(a) * 2.8), 0.08, 0.16, 7.0, bark, Vector3(sin(a) * 0.08, 0, -cos(a) * 0.08), 7)
	# Tajuk daun bercelah (DecorTree shader) memayungi Paruh A & Paruh B
	TrapMesh.sphere(self, Vector3(1.2, 9.0, 0.0), 4.8, leaf_d, Vector3(1.35, 0.68, 2.35), 14)
	TrapMesh.sphere(self, Vector3(4.0, 8.2, -8.5), 3.7, leaf_l, Vector3(1.2, 0.65, 1.5), 12)
	TrapMesh.sphere(self, Vector3(4.0, 8.2, 8.5), 3.7, leaf_warm, Vector3(1.2, 0.65, 1.5), 12)
	TrapMesh.sphere(self, Vector3(3.4, 7.8, -16.5), 3.1, leaf_l, Vector3(1.15, 0.62, 1.35), 12)

	# Batang samping di balik pagar kiri teras + Dahan Gag (di depan kolom teras, tidak tembus pilar!)
	TrapMesh.cyl(self, Vector3(-0.3, 3.0, gag_local_z), 0.42, 0.62, 6.0, bark, Vector3.ZERO, 10)
	TrapMesh.sphere(self, Vector3(-0.3, 6.1, gag_local_z), 2.1, leaf_d, Vector3(1.2, 0.7, 1.2), 12)
	_gag_bough = TrapMesh.pivot(self, Vector3(-0.2, 4.75, gag_local_z), "GagBough")
	TrapMesh.cyl(_gag_bough, Vector3(2.85, 0.22, 0.0), 0.13, 0.26, 5.8, bark, Vector3(0.0, 0.0, -1.5), 10)
	TrapMesh.sphere(_gag_bough, Vector3(5.35, 0.42, 0.0), 0.92, leaf_l, Vector3(1.25, 0.68, 1.0), 12)
	TrapMesh.sphere(_gag_bough, Vector3(4.5, 0.65, 0.25), 0.68, leaf_warm, Vector3(1.15, 0.62, 0.95), 10)


func _physics_process(delta: float) -> void:
	if _frozen:
		return
	var p := _get_player()
	if p == null:
		return

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_update_drops(delta)
		return

	# Gag membungkuk sopan saat kucing mendekati tangga mansion
	if not _bowed and p.global_position.z < -102.5 and p.get("is_dead") != true:
		_bowed = true
		var tw := create_tween()
		tw.tween_property(_gag_bough, "rotation:z", -0.18, 0.5).set_trans(Tween.TRANS_SINE)
		TrapRhythm.float_text(self, Vector3(5.6, 3.0, gag_local_z - 0.6), "Silakan masuk, Tuan Kucing...", Color(0.95, 0.9, 0.58), 2.2)

	var in_arena: bool = p.global_position.z < active_z_near and p.global_position.z > -105.0
	if in_arena and p.get("is_dead") != true:
		t = fposmod(t + delta, CYCLE)
		_drop_timer -= delta
		if _drop_timer <= 0.0:
			_drop_timer = DROP_GAP
			_spawn_active_barrage(p)

	_update_drops(delta)


## Sebab-Akibat 3: Lonceng Angin di Gazebo dibunyikan Meong (F) -> Beringin melongo 1,6 dtk!
func stun_by_chime(duration: float = 1.6) -> void:
	if _frozen:
		return
	_stun_timer = maxf(_stun_timer, duration)
	_clear_drops()
	TrapRhythm.float_text(self, Vector3(5.6, 3.4, 0.0), "Eh? Bunyi apa tuh...", Color(0.95, 0.92, 0.58), 1.8)
	var tw := create_tween()
	tw.tween_property(_gag_bough, "rotation:z", 0.14, 0.25).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_gag_bough, "rotation:z", 0.0, 0.45)


func _half_is_dry(h: int) -> bool:
	if h == 0:
		return t < DRY
	return t >= DRY and t < DRY * 2.0


func _spawn_active_barrage(p: Node3D) -> void:
	for h in range(2):
		if _half_is_dry(h):
			continue
		var z_range: Vector2 = _halves[h]
		var target_z: float = lerpf(z_range.x, z_range.y, fposmod(float(_drop_idx) * 0.37, 1.0))
		var target_x: float = lerpf(x_min + 0.4, x_max - 0.4, fposmod(float(_drop_idx) * 0.618, 1.0))
		if _drop_idx % 2 == 0 and p.global_position.z <= z_range.x and p.global_position.z >= z_range.y:
			target_x = clampf(p.global_position.x, x_min + 0.4, x_max - 0.4)
			target_z = clampf(p.global_position.z - 0.8, z_range.y, z_range.x)
		_drop_idx += 1
		_spawn_drop(Vector3(target_x, 0.25, target_z))


func _spawn_drop(target_pos: Vector3) -> void:
	var fruit := MeshInstance3D.new()
	fruit.mesh = _fruit_mesh
	fruit.top_level = true
	get_tree().current_scene.add_child(fruit)
	fruit.global_position = target_pos + Vector3(0.0, 7.0, 0.0)

	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.2, 1.2)
	ring.mesh = pm
	ring.material_override = _ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.top_level = true
	get_tree().current_scene.add_child(ring)
	ring.global_position = Vector3(target_pos.x, 0.03, target_pos.z)

	_active_drops.append({
		"fruit": fruit,
		"ring": ring,
		"from": target_pos + Vector3(0.0, 7.0, 0.0),
		"to": target_pos,
		"age": 0.0,
	})
	AudioManager.play_at(target_pos + Vector3(0, 3.0, 0), "rustle", -7.0, 1.25)


func _update_drops(delta: float) -> void:
	var p := _get_player()
	for i in range(_active_drops.size() - 1, -1, -1):
		var d: Dictionary = _active_drops[i]
		d["age"] = float(d["age"]) + delta
		var k: float = clampf(float(d["age"]) / FLIGHT, 0.0, 1.0)
		var fruit := d["fruit"] as MeshInstance3D
		var ring := d["ring"] as MeshInstance3D
		var to_pos: Vector3 = d["to"]
		var from_pos: Vector3 = d["from"]

		if is_instance_valid(fruit):
			fruit.global_position = from_pos.lerp(to_pos, k * k)
		if is_instance_valid(ring):
			ring.scale = Vector3.ONE * lerpf(0.35, 1.05, k)

		if k >= 1.0:
			AudioManager.play_at(to_pos, "slam", -5.5, 1.35)
			if p != null and p.get("is_dead") != true and p.get("controls_locked") != true:
				var hd := Vector2(p.global_position.x - to_pos.x, p.global_position.z - to_pos.z).length()
				if hd < 0.56 and p.global_position.y < 0.85:
					if p.has_method("set_killer"):
						p.call("set_killer", self)
					p.call("hit_by_trap", Vector3(0.0, 0.5, 1.0))
			if is_instance_valid(fruit):
				fruit.queue_free()
			if is_instance_valid(ring):
				ring.queue_free()
			_active_drops.remove_at(i)


## Gag penutup tepat saat kucing menyentuh ZoneExit pintu mansion!
func on_cat_passed() -> void:
	if _swung_gag:
		return
	_swung_gag = true
	freeze_trap()
	AudioManager.play("troll", -3.0, 1.05)
	var tw := create_tween()
	tw.tween_property(_gag_bough, "rotation:z", -0.4, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_gag_bough, "rotation:z", -0.08, 0.4)
	TrapRhythm.float_text(self, Vector3(5.6, 3.0, gag_local_z - 0.6), "Eits, hampir kena ekor!", Color(1.0, 0.9, 0.42), 2.0)


func freeze_trap() -> void:
	_frozen = true
	phase = 7
	_clear_drops()


func _on_player_respawned(_p: Node3D) -> void:
	if _frozen:
		return
	t = START_T
	_stun_timer = 0.0
	_drop_timer = 0.2
	_bowed = false
	_gag_bough.rotation.z = 0.0
	_clear_drops()


func _clear_drops() -> void:
	for d in _active_drops:
		if is_instance_valid(d["fruit"]):
			(d["fruit"] as Node).queue_free()
		if is_instance_valid(d["ring"]):
			(d["ring"] as Node).queue_free()
	_active_drops.clear()


func get_death_caption() -> String:
	return death_caption


func get_kill_focus() -> Vector3:
	return global_position + Vector3(3.0, 2.5, 0.0)


func _get_player() -> Node3D:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player
