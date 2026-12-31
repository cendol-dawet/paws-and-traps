extends TrapRhythm
## Tanaman Karnivora Chomper / Venus Flytrap Realistis (Zone 2, Babak 2).
## Kebohongan: "tanaman hias eksotis dalam pot batu di tepi jalur."
## Tell (0,72 dtk, khas): tangkai lentur melengkung mundur tegang, 2 kelopak kerang terbuka lebar
## memperlihatkan bagian dalam merah-magenta & silia tepi bergetar halus.
## Commit: menerkam melesat & mengatup SUPER CEPAT (0,08 dtk!) dengan squash-and-stretch + partikel daun.
## Sebab-Akibat 1: `jam_with_durian(3.0)` mengganjal kelopak tetap terbuka aman selama 3 detik!

const NatureKit := preload("res://scripts/visual/nature_kit.gd")

var _neck: Node3D
var _head: Node3D
var _upper_lobe: Node3D
var _lower_lobe: Node3D
var _wedged_durian: Node3D
var _hazard: Area3D
var _snap_burst: CPUParticles3D
var _jam_timer: float = 0.0
var _snapped: bool = false
var _breath_t: float = 0.0


func _build() -> void:
	windup_time = maxf(windup_time, 0.72)
	recovery_time = 1.25
	cooldown_time = 0.55
	lure_mode = Lure.LATE
	lure_delay = 0.75
	if punchline == "":
		punchline = "SNAP! Hampir ke-caplok!"
	if death_caption == "":
		death_caption = "Venus Flytrap kebun ternyata cepat banget."
	say_height = 2.0

	var pot_stone := TrapMesh.noise_mat("vft_pot", Color(0.5, 0.45, 0.39), Color(0.64, 0.59, 0.52),
		Color(0.75, 0.7, 0.62), 1.6, 2.4, 0.88, 2.4, 0.55)
	var soil := TrapMesh.mat("vft_soil", Color(0.22, 0.14, 0.09), 0.96)
	var stem_mat := TrapMesh.noise_mat("vft_stem", Color(0.15, 0.38, 0.12), Color(0.25, 0.54, 0.17),
		Color(0.38, 0.65, 0.22), 2.4, 3.6, 0.74, 2.0, 0.45)
	var outer_lobe := TrapMesh.noise_mat("vft_outer", Color(0.13, 0.36, 0.13), Color(0.22, 0.52, 0.17),
		Color(0.38, 0.66, 0.21), 3.0, 4.2, 0.68, 2.4, 0.55, true)
	var inner_lobe := TrapMesh.noise_mat("vft_inner", Color(0.46, 0.06, 0.16), Color(0.68, 0.12, 0.24),
		Color(0.84, 0.24, 0.34), 2.6, 3.6, 0.42, 1.8, 0.35)
	var rim_mat := TrapMesh.mat("vft_rim", Color(0.44, 0.68, 0.2), 0.62)
	var cilia_mat := TrapMesh.mat("vft_cilia", Color(0.66, 0.78, 0.28), 0.58)
	var d_shell := TrapMesh.noise_mat("durian_shell", Color(0.34, 0.42, 0.12), Color(0.56, 0.6, 0.18),
		Color(0.76, 0.72, 0.24), 3.4, 4.4, 0.76, 3.0, 0.7, true)
	var d_spike := TrapMesh.mat("durian_spike", Color(0.52, 0.56, 0.17), 0.72)

	# 1. Pot batu berbibir + tanah + roset daun organik asli dari NatureKit (Plant_7 & Plant_1)
	TrapMesh.cyl(self, Vector3(0.0, 0.19, 0.0), 0.52, 0.43, 0.38, pot_stone, Vector3.ZERO, 14)
	TrapMesh.cyl(self, Vector3(0.0, 0.38, 0.0), 0.58, 0.55, 0.07, pot_stone, Vector3.ZERO, 14)
	TrapMesh.cyl(self, Vector3(0.0, 0.39, 0.0), 0.46, 0.46, 0.04, soil, Vector3.ZERO, 12)
	var rosette_h: float = maxf(NatureKit.mesh_height("quat_Plant_7"), 0.2)
	var rosette := NatureKit.make_model("quat_Plant_7", 0.58 / rosette_h, 0.3, true)
	rosette.position = Vector3(0.0, 0.37, 0.0)
	add_child(rosette)
	var sub_h: float = maxf(NatureKit.mesh_height("quat_Plant_1"), 0.2)
	var sub_r := NatureKit.make_model("quat_Plant_1", 0.42 / sub_h, 2.2, false)
	sub_r.position = Vector3(0.0, 0.37, 0.06)
	add_child(sub_r)

	# 2. Tangkai lentur berruas 3 segmen ramping (terlihat organik seperti tangkai Dionaea)
	_neck = TrapMesh.pivot(self, Vector3(0.0, 0.38, 0.0), "FlytrapStem")
	TrapMesh.cyl(_neck, Vector3(0.0, 0.24, -0.02), 0.055, 0.085, 0.5, stem_mat, Vector3(-0.08, 0.0, 0.0), 10)
	TrapMesh.cyl(_neck, Vector3(0.0, 0.62, 0.05), 0.048, 0.058, 0.42, stem_mat, Vector3(0.32, 0.0, 0.0), 10)
	TrapMesh.cyl(_neck, Vector3(0.0, 0.88, 0.22), 0.044, 0.05, 0.34, stem_mat, Vector3(0.72, 0.0, 0.0), 10)
	# Daun sayap tipis (petiole wings) di sisi tangkai
	TrapMesh.box(_neck, Vector3(-0.075, 0.42, 0.02), Vector3(0.11, 0.34, 0.018), rim_mat, Vector3(0.12, 0.2, 0.14))
	TrapMesh.box(_neck, Vector3(0.075, 0.42, 0.02), Vector3(0.11, 0.34, 0.018), rim_mat, Vector3(0.12, -0.2, -0.14))

	# 3. Kepala Venus Flytrap ramping (2 kelopak kerang daun tipis + silia melengkung ke dalam)
	_head = TrapMesh.pivot(_neck, Vector3(0.0, 0.96, 0.36), "FlytrapHead")
	var lobe_outer_mesh := _build_clamshell_mesh(true)
	var lobe_inner_mesh := _build_clamshell_mesh(false)

	# Kelopak Bawah
	_lower_lobe = TrapMesh.pivot(_head, Vector3(0.0, -0.01, 0.0), "LowerLobe")
	_add_lobe_meshes(_lower_lobe, lobe_outer_mesh, lobe_inner_mesh, outer_lobe, inner_lobe, rim_mat, cilia_mat, false)
	add_tell_glow(_lower_lobe, Vector3(0.0, 0.04, 0.34), 0.09, Color(1.0, 0.22, 0.38), Vector3(1.5, 0.35, 1.5))

	# Kelopak Atas (berengsel di pangkal kepala, mengatup rapat seperti kerang!)
	_upper_lobe = TrapMesh.pivot(_head, Vector3(0.0, 0.01, 0.0), "UpperLobe")
	_add_lobe_meshes(_upper_lobe, lobe_outer_mesh, lobe_inner_mesh, outer_lobe, inner_lobe, rim_mat, cilia_mat, true)

	# Durian 28 duri pengganjal (Sebab-Akibat 1)
	_wedged_durian = TrapMesh.pivot(_head, Vector3(0.0, 0.08, 0.4), "WedgedDurian")
	_wedged_durian.visible = false
	TrapMesh.sphere(_wedged_durian, Vector3.ZERO, 0.26, d_shell, Vector3(0.88, 1.12, 0.88), 12)
	for i in range(28):
		var phi: float = acos(1.0 - 2.0 * (float(i) + 0.5) / 28.0)
		var theta: float = PI * (1.0 + sqrt(5.0)) * float(i)
		var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta)).normalized()
		var sp := TrapMesh.cyl(_wedged_durian, Vector3(dir.x * 0.22, dir.y * 0.28, dir.z * 0.22) + dir * 0.035, 0.005, 0.048, 0.1, d_spike, Vector3.ZERO, 4)
		sp.quaternion = Quaternion(Vector3.UP, dir)

	# Partikel serbuk/daun saat snap super cepat
	_snap_burst = CPUParticles3D.new()
	_snap_burst.position = Vector3(0.0, 0.04, 0.44)
	_snap_burst.emitting = false
	_snap_burst.one_shot = true
	_snap_burst.explosiveness = 0.92
	_snap_burst.amount = 14
	_snap_burst.lifetime = 0.42
	var pm := BoxMesh.new()
	pm.size = Vector3(0.07, 0.02, 0.05)
	pm.material = rim_mat
	_snap_burst.mesh = pm
	_snap_burst.direction = Vector3(0.0, 0.5, 1.0)
	_snap_burst.spread = 65.0
	_snap_burst.initial_velocity_min = 2.0
	_snap_burst.initial_velocity_max = 4.4
	_snap_burst.gravity = Vector3(0.0, -7.5, 0.0)
	_head.add_child(_snap_burst)

	# Hitbox proporsional dengan kepala Venus Flytrap (hanya aktif saat COMMIT snap)
	_hazard = make_hazard(Vector3(0.86, 0.64, 1.02), Vector3(0.0, 0.04, 0.42), _head)
	make_trigger(Vector3(2.8, 1.8, 3.0), Vector3(0.0, 0.8, 1.35))


## Membuat mesh kelopak kerang daun melengkung tipis (realistis seperti daun Venus Flytrap, bukan bola gemuk!)
static func _build_clamshell_mesh(is_outer: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 10
	var segs := 14
	var length: float = 0.78 if is_outer else 0.73
	var half_w: float = 0.37 if is_outer else 0.33
	var cup_depth: float = 0.17 if is_outer else 0.135
	var y_off: float = -0.015 if is_outer else 0.015

	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	for r in range(rings + 1):
		var v: float = float(r) / float(rings)
		var z: float = v * length
		var width_profile: float = sin(v * PI)
		width_profile = pow(maxf(width_profile, 0.0), 0.72)
		for s in range(segs + 1):
			var u: float = float(s) / float(segs)
			var ang: float = (u - 0.5) * PI
			var x: float = sin(ang) * half_w * width_profile
			var cup: float = -cos(ang) * cup_depth * width_profile
			var arch: float = sin(v * PI) * 0.035
			verts.append(Vector3(x, cup + arch + y_off, z))
			uvs.append(Vector2(u, v))

	var stride: int = segs + 1
	for r in range(rings):
		for s in range(segs):
			var i0: int = r * stride + s
			var i1: int = i0 + 1
			var i2: int = (r + 1) * stride + s
			var i3: int = i2 + 1
			if is_outer:
				for idx in [i0, i2, i1, i1, i2, i3]:
					st.set_uv(uvs[idx])
					st.add_vertex(verts[idx])
			else:
				for idx in [i0, i1, i2, i1, i3, i2]:
					st.set_uv(uvs[idx])
					st.add_vertex(verts[idx])
	st.generate_normals()
	return st.commit()


func _add_lobe_meshes(
	parent: Node3D,
	outer_mesh: ArrayMesh,
	inner_mesh: ArrayMesh,
	outer_mat: Material,
	inner_mat: Material,
	rim_mat: Material,
	cilia_mat: Material,
	is_upper: bool
) -> void:
	var holder := Node3D.new()
	if is_upper:
		holder.scale = Vector3(1.0, -1.0, 1.0)
	parent.add_child(holder)

	var mi_out := MeshInstance3D.new()
	mi_out.mesh = outer_mesh
	mi_out.material_override = outer_mat
	holder.add_child(mi_out)

	var mi_in := MeshInstance3D.new()
	mi_in.mesh = inner_mesh
	mi_in.material_override = inner_mat
	mi_in.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi_in)

	# Tulang daun tengah (midrib) tipis di punggung kelopak
	TrapMesh.cyl(holder, Vector3(0.0, -0.15, 0.36), 0.014, 0.032, 0.68, rim_mat, Vector3(PI * 0.5, 0.0, 0.0), 6)

	# 12 silia/duri tepi ramping melengkung ke dalam (bukan gigi balok tebal!)
	for side in [-1.0, 1.0]:
		for i in range(6):
			var v: float = lerpf(0.18, 0.86, float(i) / 5.0)
			var w: float = pow(sin(v * PI), 0.72) * 0.365
			var px: float = float(side) * w
			var pz: float = v * 0.77
			var sp := TrapMesh.cyl(
				holder,
				Vector3(px - float(side) * 0.02, 0.065, pz),
				0.004,
				0.018,
				0.18,
				cilia_mat,
				Vector3(0.12 * (v - 0.5), 0.0, float(side) * 0.36),
				5
			)
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _physics_process(delta: float) -> void:
	if _jam_timer > 0.0:
		_jam_timer = maxf(0.0, _jam_timer - delta)
		_neck.rotation.x = lerpf(_neck.rotation.x, 0.14, clampf(delta * 9.0, 0.0, 1.0))
		_upper_lobe.rotation.x = lerpf(_upper_lobe.rotation.x, -deg_to_rad(58.0), clampf(delta * 11.0, 0.0, 1.0))
		_lower_lobe.rotation.x = lerpf(_lower_lobe.rotation.x, deg_to_rad(18.0), clampf(delta * 11.0, 0.0, 1.0))
		_head.scale = _head.scale.lerp(Vector3.ONE, clampf(delta * 10.0, 0.0, 1.0))
		_wedged_durian.rotation.z = sin(_jam_timer * 14.0) * 0.08
		if _jam_timer <= 0.0:
			_wedged_durian.visible = false
			_upper_lobe.rotation.x = 0.0
			_lower_lobe.rotation.x = 0.0
			_neck.rotation.x = 0.0
			_enter(Phase.COOLDOWN)
		return
	if phase == Phase.IDLE or phase == Phase.TELL:
		_breath_t += delta
		_neck.rotation.z = sin(_breath_t * 2.1) * 0.055
		_neck.rotation.x = sin(_breath_t * 1.45) * 0.045
		_upper_lobe.rotation.x = -deg_to_rad(7.0 + sin(_breath_t * 2.6) * 4.5)
		_lower_lobe.rotation.x = deg_to_rad(3.0 + sin(_breath_t * 2.6) * 2.0)
	super._physics_process(delta)


## Sebab-Akibat 1: durian mengganjal kelopak Venus Flytrap tetap menganga aman selama `duration` detik
func jam_with_durian(duration: float = 3.0) -> void:
	end_tell(self)
	_set_all_hazards(false)
	_jam_timer = duration
	_wedged_durian.visible = true
	_neck.rotation.x = 0.14
	_upper_lobe.rotation.x = -deg_to_rad(58.0)
	_lower_lobe.rotation.x = deg_to_rad(18.0)
	_head.scale = Vector3.ONE
	AudioManager.play_at(global_position + Vector3(0, 0.9, 0), "chomp", -1.5, 0.85)
	say("Mmph! Kena duren!", Color(0.95, 0.9, 0.45), 2.4)


func _should_trigger() -> bool:
	return _jam_timer <= 0.0 and predicted_in_box(windup_time, Vector3(0.0, 0.4, 1.35), Vector3(1.35, 1.0, 1.45), 7.5)


func _on_windup_start() -> void:
	_snapped = false
	AudioManager.play_at(global_position + Vector3(0, 0.9, 0), "rustle", -2.5, 1.1)


func _windup_process(_delta: float, progress: float) -> void:
	# Tangkai melengkung mundur tegang & kelopak membuka lebar bergetar halus
	var ease_p: float = sin(progress * PI * 0.5)
	_neck.rotation.x = lerpf(0.0, -0.44, ease_p)
	_neck.rotation.z = sin(progress * 54.0) * (0.03 + 0.05 * progress)
	_upper_lobe.rotation.x = -deg_to_rad(lerpf(12.0, 62.0, ease_p))
	_lower_lobe.rotation.x = deg_to_rad(lerpf(4.0, 22.0, ease_p))
	# Sedikit memipih tegang menjelang terkaman
	_head.scale = Vector3(1.0 + progress * 0.08, 1.0 - progress * 0.08, 1.0 - progress * 0.06)


func _on_fake() -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_neck, "rotation:x", 0.0, 0.18)
	tw.tween_property(_upper_lobe, "rotation:x", 0.0, 0.18)
	tw.tween_property(_lower_lobe, "rotation:x", 0.0, 0.18)
	tw.tween_property(_head, "scale", Vector3.ONE, 0.18)


func _on_commit_start() -> void:
	_neck.rotation.z = 0.0
	set_hazard(_hazard, true)
	# Menerkam melesat & SNAP super cepat elastis dalam 0,08 detik + squash-and-stretch!
	var tw := create_tween()
	tw.tween_property(_neck, "rotation:x", 0.82, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_head, "scale", Vector3(0.84, 1.18, 1.24), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_upper_lobe, "rotation:x", -deg_to_rad(3.0), 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_lower_lobe, "rotation:x", deg_to_rad(3.0), 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if not _snapped and _jam_timer <= 0.0:
			_snapped = true
			_snap_burst.restart()
			_snap_burst.emitting = true
			AudioManager.play_at(_head.global_position, "chomp", -0.8, 1.12)
	)
	tw.tween_property(_head, "scale", Vector3(1.14, 0.88, 0.92), 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_head, "scale", Vector3.ONE, 0.1).set_trans(Tween.TRANS_SINE)


func _commit_process(_delta: float, t: float) -> bool:
	return t >= 0.28


func _on_recovery_start() -> void:
	set_hazard(_hazard, false)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_neck, "rotation:x", 0.2, 0.26).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_head, "scale", Vector3.ONE, 0.2)


func _on_reset() -> void:
	_jam_timer = 0.0
	_wedged_durian.visible = false
	_neck.rotation = Vector3.ZERO
	_head.scale = Vector3.ONE
	_upper_lobe.rotation.x = 0.0
	_lower_lobe.rotation.x = 0.0


func get_kill_focus() -> Vector3:
	return _head.global_position
