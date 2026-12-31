extends Node3D
## Bayangan matahari kucing yang selalu terbaca (visual saja, tanpa gameplay).
## Masalah: gang sempit bertembok ≥ 3 m + matahari 22° → kucing hampir selalu di area teduh, bayangan asli hilang.
## Solusi: siluet kucing dirender dari arah matahari (SubViewport ortografik, hanya lapisan kucing, tanpa cahaya)
## lalu diproyeksikan Decal searah sinar matahari. Hasilnya bayangan berbentuk pose kucing saat itu, panjang ±2,5×
## tinggi badan (1/tan 22°), menempel di kaki, mengikuti permukaan (aspal, kap mobil, tembok), dan saat melompat
## tetap jatuh di permukaan. Hanya aktif di area TEDUH (sinar ke matahari terhalang): di area terang bayangan asli
## yang tampil, jadi tidak dobel. Di teduh ditambah bayangan kontak lembut di bawah telapak.

## Lapisan render khusus kucing (bit 20): kamera siluet hanya melihat lapisan ini; decal tidak mengenai kucing.
const CAT_LAYER_BIT: int = 19
const TEX_SIZE: int = 160
const VIEW_SIZE: float = 1.7
const DEPTH: float = 9.0
const SHADE_ALPHA: float = 0.5
const CONTACT_ALPHA: float = 0.55

var _cat: CharacterBody3D
var _sun: DirectionalLight3D
var _vp: SubViewport
var _cam: Camera3D
var _proj: MeshInstance3D
var _proj_mat: ShaderMaterial
var _contact: Decal
var _shade: float = 0.0
var _ray_t: float = 0.0
var _layered: bool = false
## 0 = terang penuh (bayangan asli), 1 = teduh penuh (bayangan proyeksi); dibaca uji
var shade_amount: float = 0.0


func setup(cat: CharacterBody3D) -> void:
	_cat = cat


func _ready() -> void:
	top_level = true
	_vp = SubViewport.new()
	_vp.size = Vector2i(TEX_SIZE, TEX_SIZE)
	_vp.transparent_bg = true
	_vp.own_world_3d = false
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.positional_shadow_atlas_size = 0
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = VIEW_SIZE
	_cam.near = 0.05
	_cam.far = 6.0
	_cam.cull_mask = 1 << CAT_LAYER_BIT
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_cam.environment = env
	_vp.add_child(_cam)
	# Decal Godot tidak menerima ViewportTexture: proyeksi memakai kubus "decal layar" (shader kedalaman)
	_proj = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(VIEW_SIZE, DEPTH, VIEW_SIZE)
	_proj.mesh = bm
	_proj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_proj.extra_cull_margin = 1.0
	_proj_mat = ShaderMaterial.new()
	_proj_mat.shader = preload("res://shaders/cat_sun_shadow.gdshader")
	_proj_mat.set_shader_parameter("silhouette", _vp.get_texture())
	_proj_mat.set_shader_parameter("texel", 1.0 / float(TEX_SIZE))
	_proj.material_override = _proj_mat
	_proj.layers = 1
	add_child(_proj)
	_contact = Decal.new()
	_contact.texture_albedo = _blob_texture()
	_contact.modulate = Color(0.0, 0.0, 0.0, 0.0)
	_contact.size = Vector3(0.42, 1.2, 0.62)
	_contact.upper_fade = 0.0
	_contact.lower_fade = 0.3
	_contact.cull_mask = 0xFFFFF & ~(1 << CAT_LAYER_BIT)
	add_child(_contact)


static func _blob_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.add_point(0.45, Color(1, 1, 1, 0.55))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _find_sun() -> DirectionalLight3D:
	# cari di akar scene tempat kucing berada (tidak bergantung current_scene)
	var scene: Node = _cat.owner if _cat.owner != null else _cat.get_parent()
	if scene == null:
		return null
	for n in scene.find_children("*", "DirectionalLight3D", true, false):
		var l := n as DirectionalLight3D
		if l.visible and l.shadow_enabled:
			return l
	return null


## Pindahkan semua mesh kucing ke lapisan khusus (sekali, juga mesh yang dibuat belakangan oleh rig)
func _layer_cat() -> void:
	var vr := _cat.get_node_or_null("VisualRoot")
	if vr == null:
		return
	for g in vr.find_children("*", "VisualInstance3D", true, false):
		if g is Decal:
			continue
		(g as VisualInstance3D).layers = 1 << CAT_LAYER_BIT
	_layered = true


func _physics_process(delta: float) -> void:
	if _cat == null or not is_instance_valid(_cat):
		return
	if not is_instance_valid(_sun):
		_sun = _find_sun()
		if _sun == null:
			_proj.visible = false
			_contact.visible = false
			return
	if not _layered or Engine.get_physics_frames() % 60 == 0:
		_layer_cat()
	var dead: bool = _cat.get("is_dead") == true
	var light_dir := -_sun.global_transform.basis.z.normalized()   # arah sinar (dari matahari ke tanah)
	var c := _cat.global_position + Vector3(0, 0.22, 0)
	# Teduh atau terang: 3 sinar ke arah matahari (kepala, badan, ekor)
	_ray_t -= delta
	if _ray_t <= 0.0:
		_ray_t = 0.05
		var space := _cat.get_world_3d().direct_space_state
		var fwd: Vector3 = -(_cat.get_node("VisualRoot") as Node3D).global_transform.basis.z
		var blocked := 0
		for off in [fwd * 0.22, Vector3.ZERO, -fwd * 0.25]:
			var a: Vector3 = c + off
			var q := PhysicsRayQueryParameters3D.create(a, a - light_dir * 45.0)
			q.collision_mask = 1
			q.exclude = [_cat.get_rid()]
			if not space.intersect_ray(q).is_empty():
				blocked += 1
		_shade = float(blocked) / 3.0
	shade_amount = lerpf(shade_amount, 0.0 if dead else _shade, clampf(delta * 8.0, 0.0, 1.0))
	# kamera siluet: dari arah matahari, memandang kucing
	var up := Vector3.UP if absf(light_dir.y) < 0.95 else Vector3.FORWARD
	_cam.global_transform = Transform3D(Basis.looking_at(light_dir, up), c - light_dir * 3.0)
	# decal: sumbu −Y lokal = arah sinar; X = kanan kamera, Z = −atas kamera (orientasi tekstur = gambar kamera)
	var cb := _cam.global_transform.basis
	var db := Basis(cb.x, cb.z, -cb.y)
	_proj.global_transform = Transform3D(db, c + light_dir * (DEPTH * 0.5 - 0.35))
	var a_sh := SHADE_ALPHA * shade_amount
	var ux := cb.x / VIEW_SIZE
	var vy := -cb.y / VIEW_SIZE
	var dz := light_dir / DEPTH
	_proj_mat.set_shader_parameter("ax_u", Vector4(ux.x, ux.y, ux.z, 0.5 - ux.dot(c)))
	_proj_mat.set_shader_parameter("ax_v", Vector4(vy.x, vy.y, vy.z, 0.5 - vy.dot(c)))
	_proj_mat.set_shader_parameter("ax_d", Vector4(dz.x, dz.y, dz.z, 0.35 / DEPTH - dz.dot(c)))
	_proj_mat.set_shader_parameter("strength", a_sh)
	_proj_mat.set_shader_parameter("cat_center", c)
	_proj_mat.set_shader_parameter("feet_y", _cat.global_position.y)
	_proj.visible = a_sh > 0.01
	# bayangan kontak: tepat di bawah kucing, memudar saat tinggi di atas permukaan
	var space2 := _cat.get_world_3d().direct_space_state
	var qd := PhysicsRayQueryParameters3D.create(_cat.global_position + Vector3(0, 0.2, 0), _cat.global_position + Vector3(0, -3.0, 0))
	qd.collision_mask = 1
	qd.exclude = [_cat.get_rid()]
	var hit := space2.intersect_ray(qd)
	var hgt := 3.0
	var gp := _cat.global_position
	if not hit.is_empty():
		gp = hit["position"]
		hgt = _cat.global_position.y - gp.y
	var yaw: float = (_cat.get_node("VisualRoot") as Node3D).global_rotation.y
	_contact.global_transform = Transform3D(Basis(Vector3.UP, yaw), gp + Vector3(0, 0.3, 0))
	var a_c := CONTACT_ALPHA * shade_amount * clampf(1.0 - hgt / 1.0, 0.0, 1.0)
	_contact.modulate = Color(0.03, 0.02, 0.03, a_c)
	_contact.visible = a_c > 0.01
