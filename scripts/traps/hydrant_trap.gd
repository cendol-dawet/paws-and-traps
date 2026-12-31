extends TrapRhythm
## Hidran Ngompol (Zone 1, non-fatal). Kebohongan: "aku cuma bocor sedikit, minum yuk".
## Umpan: genangan & tetesan air yang ramah. Tell: baut atas berputar sendiri saat kucing mendekat.
## Wind-up: baut berputar cepat + gemuruh, hidran menggembung. Commit: semburan lurus mendorong kucing
## (ke got/jalur trap lain). Recovery: tergagap, menetes deras = jendela aman lewat. Recovery palsu (combo Seg2):
## tetesan berhenti & tutup kembali seolah selesai, lalu baut berputar + gemuruh lagi → semburan susulan lebih pendek.
## Meong: combo Seg2 terpancing; penjaga ikan di jalur tipuan pura-pura tuli (muncrat kecil saja).
## Lokal: semburan ke arah -Z.

@export var push_strength: float = 11.5
@export var spray_time: float = 1.3
@export var jet_length: float = 6.0
@export var trigger_size: Vector3 = Vector3(5.6, 2.2, 6.0)

const RED := Color(0.86, 0.18, 0.16)

var _bolt: Node3D
var _cap: Node3D
var _body_vis: Node3D
var _jet: Node3D
var _jet_mesh: MeshInstance3D
var _push_area: Area3D
var _drips: CPUParticles3D
var _spray: CPUParticles3D
var _geyser: CPUParticles3D


func _build() -> void:
	if punchline == "":
		punchline = "Kucing basah! Hihihi"
	fake_text = "Tes... tes..."
	say_height = 2.0
	_body_vis = Node3D.new()
	add_child(_body_vis)
	var red := StandardMaterial3D.new()
	red.albedo_color = RED
	red.roughness = 0.4
	red.metallic = 0.25
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color(0.8, 0.82, 0.85)
	chrome.metallic = 0.6
	chrome.roughness = 0.3
	_cyl(_body_vis, Vector3(0, 0.08, 0), 0.27, 0.31, 0.16, red)
	_cyl(_body_vis, Vector3(0, 0.48, 0), 0.2, 0.22, 0.72, red)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.3
	dome.mesh = sm
	dome.material_override = red
	dome.position = Vector3(0, 0.86, 0)
	_body_vis.add_child(dome)
	# Lubang samping: tutup outlet depan (-Z) yang terlempar saat menyembur
	var side := _cyl(_body_vis, Vector3(0.24, 0.6, 0), 0.08, 0.08, 0.14, chrome)
	side.rotation_degrees.z = 90.0
	_cap = Node3D.new()
	_cap.position = Vector3(0, 0.6, -0.22)
	_body_vis.add_child(_cap)
	var capm := _cyl(_cap, Vector3.ZERO, 0.1, 0.1, 0.1, chrome)
	capm.rotation_degrees.x = 90.0
	# Baut segilima di puncak (titik lemah asli)
	_bolt = Node3D.new()
	_bolt.position = Vector3(0, 1.02, 0)
	_body_vis.add_child(_bolt)
	var nut := _cyl(_bolt, Vector3.ZERO, 0.07, 0.07, 0.08, chrome)
	(nut.mesh as CylinderMesh).radial_segments = 5

	var body := StaticBody3D.new()
	add_child(body)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.3
	sh.height = 1.02
	cs.shape = sh
	cs.position = Vector3(0, 0.51, 0)
	body.add_child(cs)

	# Semburan: berkas air + partikel; area dorong mengikuti berkas
	_jet = Node3D.new()
	_jet.position = Vector3(0, 0.6, -0.25)
	_jet.visible = false
	add_child(_jet)
	var water := StandardMaterial3D.new()
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.55, 0.82, 1.0, 0.55)
	water.roughness = 0.1
	water.emission_enabled = true
	water.emission = Color(0.4, 0.75, 1.0)
	water.emission_energy_multiplier = 0.3
	_jet_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.1
	cm.bottom_radius = 0.45
	cm.height = jet_length
	_jet_mesh.mesh = cm
	_jet_mesh.material_override = water
	_jet_mesh.rotation_degrees.x = 90.0
	_jet_mesh.position = Vector3(0, -0.15, -jet_length * 0.5)
	_jet_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_jet.add_child(_jet_mesh)
	_spray = _particles(_jet, Vector3.FORWARD, 13.0, 28, 0.5, 8.0)
	_drips = _particles(self, Vector3.DOWN, 0.6, 6, 0.6, 20.0)
	_drips.position = Vector3(0, 0.55, -0.24)
	_drips.emitting = true
	_geyser = _particles(self, Vector3.UP, 9.0, 40, 1.0, 10.0)
	_geyser.position = Vector3(0, 1.05, 0)
	# Genangan ramah (umpan)
	var puddle := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.55
	pm.bottom_radius = 0.55
	pm.height = 0.01
	puddle.mesh = pm
	# Genangan: permukaan gelap licin yang memantulkan probe lingkungan (bukan air biru transparan)
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.1, 0.12, 0.13, 0.82)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.03
	wet.metallic = 0.0
	wet.metallic_specular = 0.9
	puddle.material_override = wet
	puddle.position = Vector3(0.05, 0.06, -0.6)
	puddle.scale = Vector3(1.0, 1.0, 0.7)
	add_child(puddle)

	_push_area = _make_box_area(Vector3(1.1, 1.2, jet_length), Vector3(0, 0.6, -jet_length * 0.5 - 0.2), self)
	_push_area.name = "PushArea"
	_push_area.monitoring = false
	make_trigger(trigger_size, Vector3(0, 1.0, -trigger_size.z * 0.5))


func _cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _particles(parent: Node3D, dir: Vector3, speed: float, amount: int, life: float, spread: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	var drop := SphereMesh.new()
	drop.radius = 0.06
	drop.height = 0.12
	drop.radial_segments = 6
	drop.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.7, 0.9, 1.0, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = m
	p.mesh = drop
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed * 0.85
	p.initial_velocity_max = speed * 1.1
	p.gravity = Vector3(0, -6.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	parent.add_child(p)
	return p


func get_kill_focus() -> Vector3:
	return global_position + Vector3(0, 0.8, 0)


func _idle_process(delta: float, near: bool) -> void:
	if near:
		_bolt.rotation.y += delta * 2.5


func _on_windup_start() -> void:
	AudioManager.play("creak", -8.0, 0.6)


func _windup_process(delta: float, progress: float) -> void:
	_bolt.rotation.y += delta * (6.0 + 30.0 * progress)
	var s := 1.0 + 0.08 * progress + sin(phase_time * 50.0) * 0.015
	_body_vis.scale = Vector3(s, 1.0 + 0.05 * progress, s)
	_cap.position.z = -0.22 - 0.03 * progress


func _on_fake() -> void:
	_body_vis.scale = Vector3.ONE
	_drips.amount = 6


func _on_commit_start() -> void:
	AudioManager.play("gush", -3.0)
	_body_vis.scale = Vector3.ONE
	_jet.visible = true
	_jet.scale = Vector3(1, 1, 0.05)
	var tw := create_tween()
	tw.tween_property(_jet, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_spray.emitting = true
	_push_area.monitoring = true
	# Tutup outlet terlempar
	var ctw := create_tween()
	ctw.tween_property(_cap, "position", Vector3(0.4, 0.05, -1.4), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _commit_process(_delta: float, t: float) -> bool:
	var dir := -global_transform.basis.z
	dir.y = 0.0
	dir = dir.normalized()
	for b in _push_area.get_overlapping_bodies():
		if _is_player(b) and b.has_method("apply_push"):
			b.call("apply_push", dir * push_strength)
	_jet_mesh.scale.x = 1.0 + sin(t * 30.0) * 0.06
	return t >= (spray_time * 0.65 if is_followup else spray_time)


func _on_recovery_start() -> void:
	_push_area.monitoring = false
	_spray.emitting = false
	var tw := create_tween()
	tw.tween_property(_jet, "scale", Vector3(0.3, 0.3, 0.05), 0.15)
	tw.tween_callback(func() -> void: _jet.visible = false)
	_drips.amount = 14


func _recovery_process(_delta: float, t: float) -> void:
	_body_vis.rotation.z = sin(t * 18.0) * 0.03  # tergagap


func _on_reset() -> void:
	_push_area.monitoring = false
	_spray.emitting = false
	_jet.visible = false
	_body_vis.rotation.z = 0.0
	_body_vis.scale = Vector3.ONE
	_cap.position = Vector3(0, 0.6, -0.22)


func _on_kill_gag() -> void:
	AudioManager.play("smug", -6.0)


## Recovery palsu: kembali tenang seperti hidran biasa (tetesan kecil, tutup outlet terpasang)
func _on_fake_rest() -> void:
	_on_reset()
	_drips.amount = 6


## Pura-pura tuli: cuma muncrat kecil ke atas sebentar ("aku cuma bocor kok")
func _on_ignore_meow() -> void:
	_geyser.amount = 12
	_geyser.emitting = true
	AudioManager.play("fizzle", -8.0, 1.3)
	get_tree().create_timer(0.35).timeout.connect(func() -> void: _geyser.emitting = false)
