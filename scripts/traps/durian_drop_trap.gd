extends TrapRhythm
## Durian Jatuh (Zone 2, Babak 2 — 1 pohon durian 3D raksasa ASLI di tepi jalan, NOL bola hijau buatan!).
## Kebohongan: "pohon durian besar di pinggir jalur yang tajuk aslinya menaungi jalan."
## Tell (0,8 dtk, khas): pohon durian bergetar + bunyi krek + buah durian bergoyang + cincin bayangan membesar.
## Commit: durian jatuh lurus dari rimbunan daun pohon lalu memantul sekali ke depan (hitbox <= r 0,32).
## Sebab-Akibat 1: terkena apel nyasar dari Pohon Apel (`hit_by_stray_apple()`) -> durian jatuh
## melengkung langsung mengganjal Chomper (`jam_bush_target.jam_with_durian(3.0)`).

const NatureKit := preload("res://scripts/visual/nature_kit.gd")
const SandalRain := preload("res://scripts/traps/sandal_rain_trap.gd")

@export var jam_bush_target: Node3D = null
@export var hang_height: float = 3.7

var _tree_pivot: Node3D
var _durian: Node3D
var _shadow_ring: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _hazard: Area3D
var _drop_t: float = 0.0
var _bounced: bool = false
var _cause_flight: bool = false
var _cause_start: Vector3 = Vector3.ZERO
var _cause_target: Vector3 = Vector3.ZERO
var _cause_t: float = 0.0
var _creaked: bool = false


func _build() -> void:
	windup_time = maxf(windup_time, 0.8)
	recovery_time = 1.65
	cooldown_time = 0.9
	lure_mode = Lure.IGNORE
	ignore_text = "*krek* ...ogah jatuh."
	if punchline == "":
		punchline = "DUK! Bukan rezeki, Pus."
	if death_caption == "":
		death_caption = "Durian jatuh. Bukan rezeki, Pus."
	say_height = 2.6

	var bark := TrapMesh.noise_mat("durian_bark", Color(0.24, 0.16, 0.1), Color(0.36, 0.24, 0.14),
		Color(0.46, 0.31, 0.19), 1.5, 2.8, 0.9, 2.8, 0.65)
	var shell := TrapMesh.noise_mat("durian_shell", Color(0.34, 0.42, 0.12), Color(0.56, 0.6, 0.18),
		Color(0.76, 0.72, 0.24), 3.4, 4.4, 0.76, 3.0, 0.7, true)
	var spike_mat := TrapMesh.mat("durian_spike", Color(0.52, 0.56, 0.17), 0.72)

	# 1 Pohon Durian 3D ASLI raksasa (NatureKit quat_CommonTree_3, tinggi ~8.8 m!) ditanam tepat di tepi
	# pagar utara jalur (z lokal = -1.75 -> world z = -20.25) dengan collider batang solid!
	# Tajuk daun 3D aslinya langsung menaungi atas jalan z = 0 (NOL bola hijau palsu, NOL tongkat kosong!).
	TrapMesh.static_box(self, Vector3(0.0, 1.4, -1.75), Vector3(0.66, 2.8, 0.66))
	_tree_pivot = TrapMesh.pivot(self, Vector3(0.0, 0.0, -1.75), "DurianTreePivot")
	var h3: float = maxf(NatureKit.mesh_height("quat_CommonTree_3"), 1.0)
	var main_tree := NatureKit.make_model("quat_CommonTree_3", 8.8 / h3, 0.45, true)
	_tree_pivot.add_child(main_tree)

	# 2 buah durian hiasan ikut menempel alami di rimbunan daun asli pohon durian
	for dp in [Vector3(-1.05, 4.35, 0.75), Vector3(0.95, 4.25, 0.95)]:
		var deco := TrapMesh.pivot(_tree_pivot, dp, "DecoDurian")
		TrapMesh.cyl(deco, Vector3(0.0, 0.28, 0.0), 0.022, 0.032, 0.22, bark, Vector3.ZERO, 6)
		_build_durian_body(deco, 0.76, shell, spike_mat, 18)

	# Tangkai pendek tersembunyi menghubungkan buah durian aktif ke rimbunan cabang asli di atasnya
	TrapMesh.cyl(_tree_pivot, Vector3(0.0, hang_height + 0.55, 1.75), 0.03, 0.045, 0.6, bark, Vector3.ZERO, 8)
	add_tell_glow(_tree_pivot, Vector3(0.0, hang_height + 0.34, 1.75), 0.08, Color(1.0, 0.85, 0.25))

	# Buah durian trap realistis: oval beralur, tangkai kayu, 32 duri piramida rapat menggantung dari tajuk asli!
	_durian = TrapMesh.pivot(self, Vector3(0.0, hang_height, 0.0), "Durian")
	TrapMesh.cyl(_durian, Vector3(0.0, 0.4, 0.0), 0.032, 0.045, 0.24, bark, Vector3.ZERO, 8)
	_build_durian_body(_durian, 1.0, shell, spike_mat, 32)

	# Cincin bayangan titik jatuh di tanah
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.albedo_color = Color(0.95, 0.9, 0.42, 0.0)
	_shadow_mat.albedo_texture = SandalRain.landing_ring_texture()
	_shadow_ring = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.45, 1.45)
	_shadow_ring.mesh = pm
	_shadow_ring.material_override = _shadow_mat
	_shadow_ring.position = Vector3(0.0, 0.025, 0.0)
	_shadow_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_ring)

	_hazard = make_hazard(Vector3(0.62, 0.64, 0.62), Vector3.ZERO, _durian)
	make_trigger(Vector3(3.0, 2.2, 3.0), Vector3(0.0, 0.9, 0.0))


func _build_durian_body(parent: Node3D, sc: float, shell: Material, spike_mat: Material, spike_n: int) -> void:
	TrapMesh.sphere(parent, Vector3.ZERO, 0.3 * sc, shell, Vector3(0.88, 1.16, 0.88), 12)
	for i in range(spike_n):
		var phi: float = acos(1.0 - 2.0 * (float(i) + 0.5) / float(spike_n))
		var theta: float = PI * (1.0 + sqrt(5.0)) * float(i)
		var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta)).normalized()
		var surf_p := Vector3(dir.x * 0.26 * sc, dir.y * 0.33 * sc, dir.z * 0.26 * sc)
		var spike := TrapMesh.cyl(parent, surf_p + dir * (0.045 * sc), 0.005 * sc, 0.058 * sc, 0.125 * sc, spike_mat, Vector3.ZERO, 4)
		spike.quaternion = Quaternion(Vector3.UP, dir)


func _physics_process(delta: float) -> void:
	if _cause_flight:
		_cause_t += delta
		var k: float = clampf(_cause_t / 0.48, 0.0, 1.0)
		var pos := _cause_start.lerp(_cause_target, k)
		pos.y += sin(k * PI) * 1.35
		_durian.global_position = pos
		_durian.rotation.z -= delta * 11.0
		if k >= 1.0:
			_cause_flight = false
			_durian.visible = false
			AudioManager.play_at(_cause_target, "chomp", -1.5, 0.9)
			if is_instance_valid(jam_bush_target) and jam_bush_target.has_method("jam_with_durian"):
				jam_bush_target.call("jam_with_durian", 3.0)
			_enter(Phase.RECOVERY)
		return
	super._physics_process(delta)


func hit_by_stray_apple() -> void:
	if _cause_flight:
		return
	end_tell(self)
	_set_all_hazards(false)
	_shadow_mat.albedo_color.a = 0.0
	AudioManager.play_at(global_position + Vector3(0, hang_height, 0), "pop", -2.0, 0.9)
	say("Krek! Eh jatuh ke sana!", Color(1.0, 0.9, 0.42), 1.6)
	if is_instance_valid(jam_bush_target):
		_cause_flight = true
		_cause_t = 0.0
		_cause_start = _durian.global_position
		_cause_target = jam_bush_target.global_position + Vector3(0.0, 1.28, 0.0)
		_durian.visible = true
	else:
		_start_windup()


func _should_trigger() -> bool:
	return predicted_in_box(windup_time, Vector3.ZERO, Vector3(1.5, 1.5, 1.5), 7.5)


func _on_windup_start() -> void:
	_creaked = false
	_shadow_ring.scale = Vector3.ONE * 0.35


func _windup_process(_delta: float, progress: float) -> void:
	if not _creaked:
		_creaked = true
		AudioManager.play_at(global_position + Vector3(0, hang_height, 0), "creak", -3.0, 1.15)
	_tree_pivot.rotation.z = sin(progress * 48.0) * 0.018
	_tree_pivot.rotation.x = sin(progress * 36.0) * 0.014
	_durian.rotation.z = sin(progress * 44.0) * 0.24
	_shadow_ring.scale = Vector3.ONE * lerpf(0.35, 1.0, progress)
	_shadow_mat.albedo_color.a = lerpf(0.25, 0.85, progress)


func _on_fake() -> void:
	_tree_pivot.rotation = Vector3.ZERO
	_durian.rotation.z = 0.0
	_shadow_mat.albedo_color.a = 0.0


func _on_commit_start() -> void:
	_tree_pivot.rotation = Vector3.ZERO
	_drop_t = 0.0
	_bounced = false
	set_hazard(_hazard, true)


func _commit_process(delta: float, _t: float) -> bool:
	_drop_t += delta
	if not _bounced:
		var k: float = clampf(_drop_t / 0.28, 0.0, 1.0)
		_durian.position.y = lerpf(hang_height, 0.32, k * k)
		_durian.rotation.z += delta * 10.0
		if k >= 1.0:
			_bounced = true
			_drop_t = 0.0
			_shadow_mat.albedo_color.a = 0.0
			AudioManager.play_at(global_position + Vector3(0, 0.3, 0), "slam", -1.5, 0.95)
	else:
		var k2: float = clampf(_drop_t / 0.34, 0.0, 1.0)
		_durian.position.y = 0.32 + sin(k2 * PI) * 0.82
		_durian.position.x = k2 * 0.9
		_durian.rotation.z -= delta * 11.0
		if k2 >= 1.0:
			AudioManager.play_at(global_position + Vector3(0.9, 0.3, 0), "pop", -3.0, 0.85)
			return true
	return false


func _on_recovery_start() -> void:
	set_hazard(_hazard, false)


func _on_reset() -> void:
	_cause_flight = false
	_tree_pivot.rotation = Vector3.ZERO
	_durian.visible = true
	_durian.position = Vector3(0.0, hang_height, 0.0)
	_durian.rotation = Vector3.ZERO
	_shadow_mat.albedo_color.a = 0.0


func _on_ignore_meow() -> void:
	var tw := create_tween()
	tw.tween_property(_durian, "rotation:z", 0.25, 0.09)
	tw.tween_property(_durian, "rotation:z", 0.0, 0.14)


func get_kill_focus() -> Vector3:
	return _durian.global_position
