extends RefCounted
## Scatter alam otomatis per zona (rumput instanced, bunga, tanaman tepi, batu, daun gugur,
## pohon latar). Murni dekorasi: TANPA collision, tidak mengubah layout/trap.
##
## Cara kerja:
## 1. Rasterisasi jejak (footprint) collider & mesh statis ke grid 0.25 m:
##    lantai keras (jalan/trotoar/batu pijakan) vs dinding (pagar semak, tembok, rumah).
## 2. Area trap & checkpoint ditandai zona bebas-scatter supaya tanda bahaya tetap terlihat adil.
## 3. Flood-fill dari titik spawn -> area yang benar-benar bisa dijelajahi pemain.
##    Scatter rapat hanya di area itu (+ pita tipis di luar yang masih terlihat).
## 4. Hasil dibangun sebagai MultiMesh per chunk dengan visibility range (hemat draw call & GPU).

const NatureKit = preload("res://scripts/visual/nature_kit.gd")

const CELL := 0.25
const FREE := 0
const FLOOR := 1
const WALL := 2
const TRAP := 3

var _origin := Vector2.ZERO
var _w := 0
var _h := 0
var _grid := PackedByteArray()
var _wall_dist := PackedInt32Array()   # jarak (sel) ke dinding/rintangan
var _reach := PackedInt32Array()       # 0 = terjangkau, n = jarak sel ke area terjangkau, -1 = jauh
var _tree_spots: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()
var _chunks: Dictionary = {}           # key "model|cx|cz" -> Array[Transform3D]


static func scatter(scene_root: Node3D, out_parent: Node3D, cfg: Dictionary) -> Node3D:
	var s = load("res://scripts/visual/nature_scatter.gd").new()
	return s._run(scene_root, out_parent, cfg)


func _run(scene_root: Node3D, out_parent: Node3D, cfg: Dictionary) -> Node3D:
	var holder := Node3D.new()
	holder.name = "NatureScatter"
	out_parent.add_child(holder)
	_rng.seed = int(cfg.get("seed", 12345))
	var bounds: Rect2 = cfg["bounds"]
	_origin = bounds.position
	_w = int(ceil(bounds.size.x / CELL))
	_h = int(ceil(bounds.size.y / CELL))
	_grid.resize(_w * _h)
	_grid.fill(FREE)
	_scan(scene_root, holder, cfg)
	for r in cfg.get("extra_floor_rects", []):
		_mark_rect(r, FLOOR)
	for c in cfg.get("extra_clear_circles", []):
		# Vector3(x, radius, z)
		_mark_circle(Vector2(c.x, c.z), c.y, TRAP)
	_compute_wall_distance()
	_compute_reach(cfg.get("spawn", Vector3.ZERO), int(cfg.get("reach_band", 48)))

	_place_lawn(cfg)
	_place_verge_plants(cfg)
	_place_rocks(cfg)
	_place_leaf_litter(cfg)
	_place_far_trees(cfg)
	_build_multimeshes(holder, cfg)
	_place_falling_leaves(holder, cfg)
	return holder


# ------------------------------------------------------------------ grid helpers
func _idx(cx: int, cz: int) -> int:
	return cz * _w + cx


func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(int(floor((p.x - _origin.x) / CELL)), int(floor((p.y - _origin.y) / CELL)))


func _cell_center(cx: int, cz: int) -> Vector2:
	return _origin + Vector2((float(cx) + 0.5) * CELL, (float(cz) + 0.5) * CELL)


func _set_cell(cx: int, cz: int, v: int) -> void:
	if cx < 0 or cz < 0 or cx >= _w or cz >= _h:
		return
	var i := _idx(cx, cz)
	# prioritas: WALL > TRAP > FLOOR > FREE
	var cur := _grid[i]
	if v == WALL or (v == TRAP and cur != WALL) or (v == FLOOR and cur == FREE):
		_grid[i] = v


func _mark_obb(xf: Transform3D, half: Vector3, v: int, pad: float = 0.0) -> void:
	# footprint kotak berorientasi (proyeksi XZ)
	var corners: Array[Vector3] = []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			corners.append(xf * Vector3(half.x * sx, 0.0, half.z * sz))
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for c in corners:
		mn = mn.min(Vector2(c.x, c.z))
		mx = mx.max(Vector2(c.x, c.z))
	mn -= Vector2(pad, pad)
	mx += Vector2(pad, pad)
	var inv := xf.affine_inverse()
	var c0 := _cell_of(mn)
	var c1 := _cell_of(mx)
	for cz in range(maxi(c0.y, 0), mini(c1.y + 1, _h)):
		for cx in range(maxi(c0.x, 0), mini(c1.x + 1, _w)):
			var wp := _cell_center(cx, cz)
			var lp := inv * Vector3(wp.x, xf.origin.y, wp.y)
			if absf(lp.x) <= half.x + pad and absf(lp.z) <= half.z + pad:
				_set_cell(cx, cz, v)


func _mark_circle(c: Vector2, r: float, v: int) -> void:
	var c0 := _cell_of(c - Vector2(r, r))
	var c1 := _cell_of(c + Vector2(r, r))
	for cz in range(maxi(c0.y, 0), mini(c1.y + 1, _h)):
		for cx in range(maxi(c0.x, 0), mini(c1.x + 1, _w)):
			if _cell_center(cx, cz).distance_to(c) <= r:
				_set_cell(cx, cz, v)


func _mark_rect(r: Rect2, v: int) -> void:
	var c0 := _cell_of(r.position)
	var c1 := _cell_of(r.end)
	for cz in range(maxi(c0.y, 0), mini(c1.y + 1, _h)):
		for cx in range(maxi(c0.x, 0), mini(c1.x + 1, _w)):
			_set_cell(cx, cz, v)


# ------------------------------------------------------------------ scene scan
func _scan(root: Node, holder: Node, cfg: Dictionary) -> void:
	var trap_r: float = cfg.get("trap_clear_radius", 1.8)
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == holder or n is CanvasLayer or n.name == "PlayerCat" or n.name == "GroundBody" or n is Camera3D:
			continue
		if n.name == "Traps" or n.name == "Checkpoints":
			for t in n.get_children():
				if t is Node3D:
					var tp := (t as Node3D).global_position
					_mark_circle(Vector2(tp.x, tp.z), trap_r if n.name == "Traps" else 1.4, TRAP)
			continue
		if n is CollisionShape3D:
			_scan_shape(n as CollisionShape3D)
		elif n is MeshInstance3D:
			_scan_mesh(n as MeshInstance3D)
		elif n is MultiMeshInstance3D and n.has_meta("scatter_block_radius"):
			var mmi := n as MultiMeshInstance3D
			var rad: float = mmi.get_meta("scatter_block_radius")
			for i in range(mmi.multimesh.instance_count):
				var p := mmi.global_transform * mmi.multimesh.get_instance_transform(i).origin
				_mark_circle(Vector2(p.x, p.z), rad, FLOOR)
		for c in n.get_children():
			stack.append(c)


func _scan_shape(cs: CollisionShape3D) -> void:
	if cs.disabled or cs.shape == null:
		return
	var parent := cs.get_parent()
	if parent is Area3D or not (parent is PhysicsBody3D):
		return
	var xf := cs.global_transform
	var top := 0.0
	var bottom := 0.0
	var half := Vector3.ZERO
	var is_circle := false
	var radius := 0.0
	var sh := cs.shape
	if sh is BoxShape3D:
		half = (sh as BoxShape3D).size * 0.5 * xf.basis.get_scale()
		top = xf.origin.y + half.y
		bottom = xf.origin.y - half.y
	elif sh is CylinderShape3D:
		var cyl := sh as CylinderShape3D
		var sc := xf.basis.get_scale()
		radius = cyl.radius * maxf(sc.x, sc.z)
		top = xf.origin.y + cyl.height * 0.5 * sc.y
		bottom = xf.origin.y - cyl.height * 0.5 * sc.y
		is_circle = true
	elif sh is SphereShape3D:
		radius = (sh as SphereShape3D).radius
		top = xf.origin.y + radius
		bottom = xf.origin.y - radius
		is_circle = true
	else:
		return
	if bottom > 1.2 or top < -0.2:
		return
	var v := FLOOR if top < 0.2 else WALL
	if is_circle:
		_mark_circle(Vector2(xf.origin.x, xf.origin.z), radius + 0.05, v)
	else:
		var b := Basis(xf.basis.x.normalized(), xf.basis.y.normalized(), xf.basis.z.normalized())
		_mark_obb(Transform3D(b, xf.origin), half, v, 0.05)


func _scan_mesh(mi: MeshInstance3D) -> void:
	if mi.mesh == null or not mi.is_visible_in_tree():
		return
	var nm := String(mi.name)
	if nm.begins_with("kay_") or nm.begins_with("quat_"):
		if nm.contains("Tree"):
			_tree_spots.append(mi.global_position)
		return
	var aabb := mi.global_transform * mi.get_aabb()
	if aabb.position.y > 0.6 or aabb.end.y < -0.2:
		return
	if aabb.size.x * aabb.size.z > 600.0:
		return
	var v := FLOOR if aabb.end.y < 0.25 else WALL
	_mark_rect(Rect2(Vector2(aabb.position.x, aabb.position.z), Vector2(aabb.size.x, aabb.size.z)), v)


# ------------------------------------------------------------------ fields
func _compute_wall_distance() -> void:
	var n := _w * _h
	_wall_dist.resize(n)
	var big := 1 << 20
	for i in range(n):
		_wall_dist[i] = 0 if _grid[i] == WALL else big
	# chamfer 2-pass (3-4 metric -> /3 = sel)
	for cz in range(_h):
		for cx in range(_w):
			var i := _idx(cx, cz)
			var d := _wall_dist[i]
			if d == 0:
				continue
			if cx > 0: d = mini(d, _wall_dist[i - 1] + 3)
			if cz > 0:
				d = mini(d, _wall_dist[i - _w] + 3)
				if cx > 0: d = mini(d, _wall_dist[i - _w - 1] + 4)
				if cx < _w - 1: d = mini(d, _wall_dist[i - _w + 1] + 4)
			_wall_dist[i] = d
	for cz in range(_h - 1, -1, -1):
		for cx in range(_w - 1, -1, -1):
			var i := _idx(cx, cz)
			var d := _wall_dist[i]
			if d == 0:
				continue
			if cx < _w - 1: d = mini(d, _wall_dist[i + 1] + 3)
			if cz < _h - 1:
				d = mini(d, _wall_dist[i + _w] + 3)
				if cx < _w - 1: d = mini(d, _wall_dist[i + _w + 1] + 4)
				if cx > 0: d = mini(d, _wall_dist[i + _w - 1] + 4)
			_wall_dist[i] = d


func _wall_m(cx: int, cz: int) -> float:
	return float(_wall_dist[_idx(cx, cz)]) / 3.0 * CELL


func _compute_reach(spawn: Vector3, band_cells: int) -> void:
	var n := _w * _h
	_reach.resize(n)
	_reach.fill(-1)
	var start := _cell_of(Vector2(spawn.x, spawn.z))
	if start.x < 0 or start.y < 0 or start.x >= _w or start.y >= _h:
		return
	var queue := PackedInt32Array()
	var si := _idx(start.x, start.y)
	_reach[si] = 0
	queue.append(si)
	var head := 0
	var frontier := PackedInt32Array()
	while head < queue.size():
		var i := queue[head]
		head += 1
		var cx := i % _w
		var cz := i / _w
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + o.x
			var nz: int = cz + o.y
			if nx < 0 or nz < 0 or nx >= _w or nz >= _h:
				continue
			var j := _idx(nx, nz)
			if _reach[j] != -1:
				continue
			if _grid[j] == WALL:
				frontier.append(j)
				continue
			_reach[j] = 0
			queue.append(j)
	# pita di luar area terjangkau (melewati dinding) untuk dekorasi yang masih terlihat
	var q2 := PackedInt32Array()
	for i in range(n):
		if _reach[i] == 0:
			q2.append(i)
	head = 0
	while head < q2.size():
		var i := q2[head]
		head += 1
		var d := _reach[i]
		if d >= band_cells:
			continue
		var cx := i % _w
		var cz := i / _w
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + o.x
			var nz: int = cz + o.y
			if nx < 0 or nz < 0 or nx >= _w or nz >= _h:
				continue
			var j := _idx(nx, nz)
			if _reach[j] != -1:
				continue
			_reach[j] = d + 1
			q2.append(j)


# ------------------------------------------------------------------ placement
func _add(model: String, pos: Vector3, yaw: float, scale_v: Vector3, chunk_size: float = 12.0) -> void:
	var cx := int(floor(pos.x / chunk_size))
	var cz := int(floor(pos.z / chunk_size))
	var key := "%s|%d|%d|%d" % [model, cx, cz, int(chunk_size)]
	if not _chunks.has(key):
		_chunks[key] = []
	var b := Basis(Vector3.UP, yaw).scaled(scale_v)
	(_chunks[key] as Array).append(Transform3D(b, pos))


func _jitter(cx: int, cz: int) -> Vector3:
	var c := _cell_center(cx, cz)
	return Vector3(c.x + _rng.randf_range(-0.5, 0.5) * CELL, 0.0, c.y + _rng.randf_range(-0.5, 0.5) * CELL)


func _macro(p: Vector3) -> float:
	# noise murah deterministik untuk kerapatan bergelombang
	return 0.5 + 0.25 * sin(p.x * 0.37 + sin(p.z * 0.23) * 2.0) + 0.25 * sin(p.z * 0.41 + sin(p.x * 0.19) * 2.3)


func _place_lawn(cfg: Dictionary) -> void:
	var dens: float = cfg.get("lawn_density", 0.12)        # peluang per sel di area terjangkau
	var far_dens: float = cfg.get("lawn_far_density", 0.05)
	var band: int = int(cfg.get("lawn_band", 40))
	var path_h: Vector2 = cfg.get("lawn_open_height", Vector2(0.10, 0.18))
	var edge_h: Vector2 = cfg.get("lawn_edge_height", Vector2(0.24, 0.42))
	if dens <= 0.0:
		return
	for cz in range(_h):
		for cx in range(_w):
			var i := _idx(cx, cz)
			if _grid[i] != FREE:
				continue
			var r := _reach[i]
			if r < 0 or r > band:
				continue
			var wm := _wall_m(cx, cz)
			var p := _jitter(cx, cz)
			var m := _macro(p)
			var edge := 1.0 - clampf((wm - 0.15) / 0.9, 0.0, 1.0)
			var prob := (dens if r == 0 else far_dens) * (0.55 + 0.9 * m) * (1.0 + edge * 1.4)
			if _rng.randf() > prob:
				continue
			var hh := lerpf(_rng.randf_range(path_h.x, path_h.y), _rng.randf_range(edge_h.x, edge_h.y), edge)
			if r > 0:
				hh = _rng.randf_range(edge_h.x, edge_h.y)
			var tall := edge > 0.5 and _rng.randf() < 0.6
			var wsc := _rng.randf_range(0.8, 1.25)
			_add("grass_tall" if tall else "grass_lawn", p, _rng.randf() * TAU, Vector3(wsc, hh, wsc), 12.0)


func _place_verge_plants(cfg: Dictionary) -> void:
	var dens: float = cfg.get("verge_density", 0.035)
	var models: Array = cfg.get("verge_models", [
		["quat_Flower_3_Group", 0.22, 0.32], ["quat_Flower_4_Group", 0.18, 0.26], ["quat_Clover_1", 0.35, 0.5],
		["quat_Plant_7", 0.45, 0.6], ["kay_Bush_1_B", 0.55, 0.75], ["quat_Flower_3_Single", 0.22, 0.3],
		["kay_Grass_2_B", 0.4, 0.55], ["quat_Fern_1", 0.06, 0.08], ["quat_Bush_Common_Flowers", 0.26, 0.34],
		["quat_Mushroom_Common", 0.35, 0.5]])
	var weights: Array = cfg.get("verge_weights", [3, 3, 2, 2, 2, 2, 3, 1, 1, 0.4])
	if dens <= 0.0:
		return
	var total := 0.0
	for wgt in weights:
		total += float(wgt)
	var min_wall: float = cfg.get("verge_min", 0.05)
	var max_wall: float = cfg.get("verge_max", 0.7)
	var on_floor: bool = cfg.get("verge_on_floor", false)
	var floor_max: float = cfg.get("verge_floor_max", 0.3)
	for cz in range(_h):
		for cx in range(_w):
			var i := _idx(cx, cz)
			if _reach[i] != 0:
				continue
			var g := _grid[i]
			var wm := _wall_m(cx, cz)
			if g == FLOOR and on_floor:
				if wm > floor_max:
					continue
			elif g != FREE:
				continue
			if wm < min_wall or wm > max_wall:
				continue
			var p := _jitter(cx, cz)
			if _rng.randf() > dens * (0.4 + 1.2 * _macro(p * 1.7)):
				continue
			var pick := _rng.randf() * total
			var k := 0
			while k < weights.size() - 1 and pick > float(weights[k]):
				pick -= float(weights[k])
				k += 1
			var md: Array = models[k]
			var sc := _rng.randf_range(float(md[1]), float(md[2]))
			_add(md[0], p, _rng.randf() * TAU, Vector3.ONE * sc, 24.0)


func _place_rocks(cfg: Dictionary) -> void:
	var dens: float = cfg.get("rock_density", 0.004)
	if dens <= 0.0:
		return
	var rocks := [["quat_Pebble_Round_1", 0.7, 1.1], ["quat_Pebble_Round_2", 0.7, 1.1], ["quat_Pebble_Round_3", 0.6, 1.0],
		["kay_Rock_2_B", 0.25, 0.4], ["kay_Rock_3_A", 0.3, 0.45]]
	for cz in range(_h):
		for cx in range(_w):
			var i := _idx(cx, cz)
			if _grid[i] != FREE or _reach[i] < 0 or _reach[i] > 20:
				continue
			if _wall_m(cx, cz) > 1.2:
				continue
			if _rng.randf() > dens:
				continue
			var md: Array = rocks[_rng.randi() % rocks.size()]
			var sc := _rng.randf_range(float(md[1]), float(md[2]))
			_add(md[0], _jitter(cx, cz) + Vector3(0, -0.02, 0), _rng.randf() * TAU, Vector3.ONE * sc, 24.0)


func _place_leaf_litter(cfg: Dictionary) -> void:
	var per_tree: int = int(cfg.get("litter_per_tree", 18))
	for t in _tree_spots:
		for k in range(per_tree):
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * 2.6
			var p := Vector3(t.x + cos(a) * r, 0.03, t.z + sin(a) * r)
			var c := _cell_of(Vector2(p.x, p.z))
			if c.x < 0 or c.y < 0 or c.x >= _w or c.y >= _h:
				continue
			var g := _grid[_idx(c.x, c.y)]
			if g == WALL or g == TRAP:
				continue
			_add("leaf_litter", p, _rng.randf() * TAU, Vector3.ONE * _rng.randf_range(0.7, 1.3), 24.0)


func _place_far_trees(cfg: Dictionary) -> void:
	var count: int = int(cfg.get("far_tree_count", 0))
	if count <= 0:
		return
	var min_band: int = int(cfg.get("far_tree_min_band", 14))
	var max_band: int = int(cfg.get("far_tree_max_band", 48))
	var models: Array = cfg.get("far_tree_models", ["kay_Tree_1_A", "kay_Tree_1_B", "kay_Tree_1_C", "kay_Tree_4_B", "quat_CommonTree_1"])
	var placed: Array[Vector2] = []
	var tries := count * 40
	while tries > 0 and placed.size() < count:
		tries -= 1
		var cx := _rng.randi() % _w
		var cz := _rng.randi() % _h
		var i := _idx(cx, cz)
		if _grid[i] != FREE:
			continue
		var r := _reach[i]
		if r < min_band or r > max_band:
			continue
		if _wall_m(cx, cz) < 1.6:
			continue
		var p2 := _cell_center(cx, cz)
		var ok := true
		for q in placed:
			if q.distance_to(p2) < 4.2:
				ok = false
				break
		if not ok:
			continue
		placed.append(p2)
		var model: String = models[_rng.randi() % models.size()]
		var sc := _rng.randf_range(0.95, 1.35)
		if model.begins_with("quat_"):
			sc *= 0.8
		var yaw := _rng.randf() * TAU
		var builder = cfg.get("far_tree_builder", null)
		if builder is Callable:
			(builder as Callable).call(Vector3(p2.x, 0.0, p2.y), yaw, sc)
		else:
			_add(model, Vector3(p2.x, 0.0, p2.y), yaw, Vector3.ONE * sc, 40.0)
		_tree_spots.append(Vector3(p2.x, 0, p2.y))


# ------------------------------------------------------------------ build
func _build_multimeshes(holder: Node3D, cfg: Dictionary) -> void:
	var grass_range: float = cfg.get("grass_visibility", 38.0)
	for key in _chunks.keys():
		var parts: PackedStringArray = String(key).split("|")
		var model := parts[0]
		var xfs: Array = _chunks[key]
		if xfs.is_empty():
			continue
		var mesh := NatureKit.get_mesh(model)
		if mesh == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		for i in range(xfs.size()):
			mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "MM_%s_%s_%s" % [model, parts[1], parts[2]]
		mmi.multimesh = mm
		var is_grass := model.begins_with("grass_")
		var is_tree := model.contains("Tree")
		if is_grass or model == "leaf_litter":
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = grass_range
			mmi.visibility_range_end_margin = 2.0
		elif is_tree:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		else:
			var small := not (model.contains("Bush") or model.contains("Rock_Medium") or model.contains("Fern"))
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if small else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mmi.visibility_range_end = 46.0 if small else 70.0
			mmi.visibility_range_end_margin = 3.0
		holder.add_child(mmi)


func _place_falling_leaves(holder: Node3D, cfg: Dictionary) -> void:
	var max_emitters: int = int(cfg.get("falling_leaf_emitters", 10))
	if max_emitters <= 0 or _tree_spots.is_empty():
		return
	var mesh := NatureKit.get_mesh("leaf_litter")
	var spots := _tree_spots.duplicate()
	var placed := 0
	for t in spots:
		if placed >= max_emitters:
			break
		var c := _cell_of(Vector2(t.x, t.z))
		if c.x < 0 or c.y < 0 or c.x >= _w or c.y >= _h:
			continue
		var r := _reach[_idx(c.x, c.y)]
		if r < 0 or r > 24:
			continue
		var p := CPUParticles3D.new()
		p.name = "FallingLeaves"
		p.position = Vector3(t.x, 3.6, t.z)
		p.amount = 5
		p.lifetime = 6.0
		p.preprocess = 6.0
		p.mesh = mesh
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 1.6
		p.direction = Vector3(0.6, -1.0, 0.3)
		p.spread = 25.0
		p.gravity = Vector3(0.25, -0.45, 0.1)
		p.initial_velocity_min = 0.1
		p.initial_velocity_max = 0.35
		p.angular_velocity_min = -90.0
		p.angular_velocity_max = 90.0
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.1
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_range_end = 32.0
		holder.add_child(p)
		placed += 1
