extends TrapRhythm
## Merpati (Zone 1, Tahap A+, NON-FATAL). Kebohongan: "kawanan ini mau menyerang!".
## Umpan: merpati mematuk remah roti di jalan. Tell (≥ 0,45 dtk, ganda): semua kepala tegak serempak,
## sayap sedikit terbuka + "kruu" dan kepak pendek. Wind-up 0,55 dtk.
## Commit: kawanan terbang serempak ke arah kucing/kamera. Tidak melukai; pandangan tertutup sayap
## translusen ≤ 0,8 dtk. Trap di baliknya tetap terbaca lewat audio (suara merpati sengaja tidak keras).
## Tipuan (varian): kepala tegak + kruu, lalu kembali mematuk. Varian lain: terbang lebih telat.

const COVER_TIME: float = 0.8
const COVER_ALPHA: float = 0.5
const COVER_RADIUS: float = 4.5
const OFFSETS := [Vector3(0.0, 0, 0.0), Vector3(0.55, 0, 0.35), Vector3(-0.5, 0, 0.25), Vector3(0.25, 0, -0.55),
	Vector3(-0.35, 0, -0.45), Vector3(0.9, 0, -0.2), Vector3(-0.85, 0, -0.1)]
const COVER_SHADER := """
shader_type canvas_item;
uniform float k = 0.0;
uniform float t = 0.0;
uniform float max_alpha = 0.5;
float wing(vec2 p, vec2 c, float s, float a) {
	vec2 q = p - c;
	float cs = cos(a), sn = sin(a);
	q = vec2(cs * q.x - sn * q.y, sn * q.x + cs * q.y) / s;
	// sayap: elips memanjang dengan tepi bulu bergerigi
	float feather = 0.08 * sin(atan(q.y, q.x) * 9.0);
	float d = length(q * vec2(0.55, 1.6)) - (0.5 + feather);
	return 1.0 - smoothstep(-0.12, 0.05, d);
}
void fragment() {
	vec2 p = UV * vec2(1.7778, 1.0);
	float a = 0.0;
	for (int i = 0; i < 9; i++) {
		float fi = float(i);
		vec2 c = vec2(fract(fi * 0.381 + 0.13) * 1.7778, 1.25 - fract(fi * 0.617) * 0.3 - t * (1.3 + 0.25 * fract(fi * 0.73)));
		float flap = sin(t * 26.0 + fi * 1.7);
		a = max(a, wing(p, c + vec2(-0.12, 0.0), 0.32 + 0.1 * fract(fi * 0.29), 0.9 + flap * 0.6));
		a = max(a, wing(p, c + vec2(0.12, 0.0), 0.32 + 0.1 * fract(fi * 0.29), -0.9 - flap * 0.6));
	}
	vec3 col = mix(vec3(0.33, 0.35, 0.4), vec3(0.55, 0.57, 0.62), UV.y);
	COLOR = vec4(col, a * max_alpha * k);
}
"""

var _birds: Array = []   # [{root, head, wl, wr, home, dir, phase}]
var _fly_t: float = 0.0
var _flying: bool = false


func _build() -> void:
	if fake_text == "Bercanda~":
		fake_text = "...kruu?"
	ignore_text = "Kruu. (sibuk makan)"
	say_height = 1.4
	windup_time = maxf(windup_time, 0.55)
	recovery_time = maxf(recovery_time, 0.8)
	cooldown_time = maxf(cooldown_time, 2.4)
	tell_radius = 9.0
	var body := TrapMesh.noise_mat("pigeon_body", Color(0.2, 0.21, 0.25), Color(0.3, 0.32, 0.37),
		Color(0.38, 0.4, 0.46), 1.2, 9.0, 0.8, 2.0, 0.35)
	var wing := TrapMesh.mat("pigeon_wing", Color(0.34, 0.36, 0.42), 0.82)
	var bar := TrapMesh.mat("pigeon_bar", Color(0.16, 0.17, 0.2), 0.8)
	var neck := TrapMesh.mat("pigeon_neck", Color(0.22, 0.42, 0.36), 0.32, 0.5, 0.5)
	var beak := TrapMesh.mat("pigeon_beak", Color(0.35, 0.3, 0.3), 0.5)
	var eye := TrapMesh.mat("pigeon_eye", Color(0.95, 0.45, 0.08), 0.2)
	var foot := TrapMesh.mat("pigeon_foot", Color(0.85, 0.3, 0.3), 0.6)
	var crumb := TrapMesh.mat("bread_crumb", Color(0.86, 0.72, 0.48), 0.9)
	for i in range(OFFSETS.size()):
		var home: Vector3 = OFFSETS[i]
		var root := TrapMesh.pivot(self, home, "Pigeon%d" % i)
		root.rotation.y = float(i) * 2.3
		TrapMesh.sphere(root, Vector3(0, 0.1, 0), 0.08, body, Vector3(0.95, 0.9, 1.45))
		TrapMesh.sphere(root, Vector3(0, 0.12, -0.06), 0.065, neck, Vector3(1.0, 1.05, 0.9))
		TrapMesh.box(root, Vector3(0, 0.1, 0.15), Vector3(0.09, 0.018, 0.1), bar, Vector3(-0.2, 0, 0))
		var head := TrapMesh.pivot(root, Vector3(0, 0.17, -0.09), "Head")
		TrapMesh.sphere(head, Vector3(0, 0.02, -0.02), 0.042, body)
		TrapMesh.cyl(head, Vector3(0, 0.015, -0.07), 0.004, 0.011, 0.04, beak, Vector3(-PI * 0.5, 0, 0), 6)
		for sx in [-1.0, 1.0]:
			TrapMesh.sphere(head, Vector3(0.03 * sx, 0.03, -0.035), 0.009, eye, Vector3.ONE, 6)
		var wl := TrapMesh.pivot(root, Vector3(0.06, 0.13, 0.0))
		var wr := TrapMesh.pivot(root, Vector3(-0.06, 0.13, 0.0))
		TrapMesh.sphere(wl, Vector3(0.02, 0, 0.03), 0.06, wing, Vector3(0.45, 0.35, 1.9))
		TrapMesh.box(wl, Vector3(0.025, 0.01, 0.06), Vector3(0.02, 0.01, 0.06), bar)
		TrapMesh.sphere(wr, Vector3(-0.02, 0, 0.03), 0.06, wing, Vector3(0.45, 0.35, 1.9))
		TrapMesh.box(wr, Vector3(-0.025, 0.01, 0.06), Vector3(0.02, 0.01, 0.06), bar)
		for sx in [-1.0, 1.0]:
			TrapMesh.cyl(root, Vector3(0.03 * sx, 0.025, 0.0), 0.006, 0.006, 0.05, foot, Vector3.ZERO, 5)
		var out := Vector3(home.x, 0, home.z)
		if out.length_squared() < 0.01:
			out = Vector3(0.3, 0, -0.6)
		_birds.append({"root": root, "head": head, "wl": wl, "wr": wr, "home": home,
			"out": out.normalized(), "phase": float(i) * 0.83, "yaw": root.rotation.y})
	# Remah roti (umpan yang membuat mereka tampak damai)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in range(14):
		var a := rng.randf() * TAU
		var r := rng.randf() * 1.1
		TrapMesh.box(self, Vector3(cos(a) * r, 0.012, sin(a) * r), Vector3(0.03, 0.02, 0.025), crumb, Vector3(0, a, 0))
	make_trigger(Vector3(4.4, 2.0, 4.4), Vector3(0, 1.0, 0))


func _variant_setup(v: int) -> void:
	super._variant_setup(v)
	fake_recovery = false
	_cycle_fake = v == 1
	if v == 2:
		windup_time = _base_windup + 0.35


func _idle_process(_delta: float, _near: bool) -> void:
	if _flying:
		return
	# Mematuk dengan fase berbeda tiap burung (deterministik)
	var t := Time.get_ticks_msec() / 1000.0
	for b in _birds:
		var ph: float = t * 2.2 + float(b["phase"])
		var peck := maxf(sin(ph * 2.4), 0.0)
		(b["head"] as Node3D).rotation.x = -0.15 + 0.9 * pow(peck, 3.0)
		(b["head"] as Node3D).position.y = 0.17 - 0.05 * pow(peck, 3.0)
		(b["root"] as Node3D).rotation.y = float(b["yaw"]) + sin(ph * 0.35) * 0.5
		(b["wl"] as Node3D).rotation.z = 0.0
		(b["wr"] as Node3D).rotation.z = 0.0


func _on_windup_start() -> void:
	AudioManager.play("coo", -7.0)
	if not is_fake_run:
		AudioManager.play("flutter", -16.0, 1.4)


func _windup_process(_delta: float, progress: float) -> void:
	var up := clampf(progress * 3.0, 0.0, 1.0)
	for b in _birds:
		var h := b["head"] as Node3D
		h.rotation.x = lerpf(h.rotation.x, -0.45, up)
		h.position.y = 0.17 + 0.02 * up
		if not is_fake_run:
			# Sayap sedikit terbuka (siap terbang) hanya pada ancaman nyata
			(b["wl"] as Node3D).rotation.z = -0.5 * up
			(b["wr"] as Node3D).rotation.z = 0.5 * up


func _on_commit_start() -> void:
	_flying = true
	_fly_t = 0.0
	AudioManager.play("flutter", -9.0)
	var p := get_player()
	var to_p := Vector3.ZERO
	if p != null:
		to_p = p.global_position - global_position
		to_p.y = 0.0
		if to_p.length() < COVER_RADIUS and p.get("is_dead") != true:
			_cover_view()
	for b in _birds:
		var d: Vector3 = b["out"] * 0.7
		if to_p.length_squared() > 0.01:
			d += global_transform.basis.inverse() * to_p.normalized() * 0.9
		b["dir"] = d.normalized() if d.length_squared() > 0.01 else Vector3.FORWARD
		(b["root"] as Node3D).rotation.y = atan2(-float((b["dir"] as Vector3).x), -float((b["dir"] as Vector3).z))


func _fly_pose(t: float) -> void:
	for b in _birds:
		var r := b["root"] as Node3D
		var d: Vector3 = b["dir"]
		var ph: float = float(b["phase"])
		r.position = (b["home"] as Vector3) + d * (t * 3.4) + Vector3(0, 1.0, 0) * (t * 3.0 + t * t * 1.5) \
			+ Vector3(0, 0.08 * sin(t * 20.0 + ph), 0)
		var flap := sin(t * 32.0 + ph) * 1.1
		(b["wl"] as Node3D).rotation.z = -0.3 - flap
		(b["wr"] as Node3D).rotation.z = 0.3 + flap
		(b["head"] as Node3D).rotation.x = -0.3


func _commit_process(delta: float, _t: float) -> bool:
	_fly_t += delta
	_fly_pose(_fly_t)
	return _fly_t >= COVER_TIME


func _recovery_process(delta: float, _t: float) -> void:
	_fly_t += delta
	_fly_pose(_fly_t)
	if _fly_t > 1.4:
		for b in _birds:
			(b["root"] as Node3D).visible = false


func _on_reset() -> void:
	# Kembali mendarat pelan ke remah roti
	for b in _birds:
		var r := b["root"] as Node3D
		r.visible = true
		var home: Vector3 = b["home"]
		if not _flying:
			r.position = home
			continue
		var from := home + Vector3(0, 3.2, 0) - (b["out"] as Vector3) * 2.5
		r.position = from
		r.rotation.y = atan2(float((b["out"] as Vector3).x), float((b["out"] as Vector3).z))
		var tw := r.create_tween()
		tw.tween_property(r, "position", home, 1.1 + float(b["phase"]) * 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_method(func(x: float) -> void:
			(b["wl"] as Node3D).rotation.z = -0.4 - sin(x * 28.0) * 0.8 * (1.0 - x / 1.2)
			(b["wr"] as Node3D).rotation.z = 0.4 + sin(x * 28.0) * 0.8 * (1.0 - x / 1.2), 0.0, 1.2, 1.2)
		tw.tween_callback(func() -> void:
			r.rotation.y = float(b["yaw"])
			(b["wl"] as Node3D).rotation.z = 0.0
			(b["wr"] as Node3D).rotation.z = 0.0)
	_flying = false


## Sayap translusen menutup pandangan ≤ 0,8 dtk (alfa ≤ 0,5: dunia tetap terlihat samar)
func _cover_view() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 8
	scene.add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = COVER_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("max_alpha", COVER_ALPHA)
	rect.material = m
	layer.add_child(rect)
	var tw := layer.create_tween()
	tw.tween_method(func(x: float) -> void:
		m.set_shader_parameter("t", x)
		m.set_shader_parameter("k", clampf(x / 0.1, 0.0, 1.0) * clampf((COVER_TIME - x) / 0.3, 0.0, 1.0)), 0.0, COVER_TIME, COVER_TIME)
	tw.tween_callback(layer.queue_free)


func _on_ignore_meow() -> void:
	AudioManager.play("coo", -14.0, 1.2)
