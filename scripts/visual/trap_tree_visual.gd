@tool
extends Node3D
## Visual pohon trap (murni visual). Dipasang sebagai anak dari pivot/carrier trap yang lama,
## sehingga pivot, hitbox, dan animasi gerak trap tetap memakai struktur lama (timing troll sama).
##
## - world_height: tinggi visual yang diinginkan di dunia (meter), dihitung dari bounding model.
## - Skala non-uniform milik parent (mis. FallPivot 1.12 x 1.48 x 1.12) dikompensasi agar model
##   tidak gepeng, kecuali compensate_parent_scale = false.
## - Bila GLB gagal dimuat, NatureKit otomatis memberi pohon prosedural.

const NatureKit = preload("res://scripts/visual/nature_kit.gd")

@export var model: String = "kay_Tree_1_A":
	set(v):
		model = v
		_rebuild()
@export var world_height: float = 4.8:
	set(v):
		world_height = v
		_rebuild()
@export var yaw_deg: float = 0.0:
	set(v):
		yaw_deg = v
		_rebuild()
@export var compensate_parent_scale: bool = true:
	set(v):
		compensate_parent_scale = v
		_rebuild()
@export var extra_models: Array[String] = []
@export var extra_offsets: Array[Vector3] = []
@export var extra_scales: Array[float] = []

var _built := false


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.has_meta("generated"):
			remove_child(c)
			c.queue_free()
	var mi := NatureKit.make_model(model, 1.0, deg_to_rad(yaw_deg), true)
	mi.set_meta("generated", true)
	mi.material_override = NatureKit.kaykit_trap_material() if model.begins_with("kay_") else null
	var h := maxf(mi.mesh.get_aabb().end.y, 0.1) if mi.mesh != null else 1.0
	var k := world_height / h
	var comp := Vector3.ONE
	if compensate_parent_scale:
		var p := get_parent() as Node3D
		if p != null:
			var ps := p.scale
			comp = Vector3(1.0 / maxf(ps.x, 0.01), 1.0 / maxf(ps.y, 0.01), 1.0 / maxf(ps.z, 0.01))
	mi.scale = comp * k
	add_child(mi)
	for i in range(extra_models.size()):
		var em := NatureKit.make_model(extra_models[i], 1.0, float(i) * 1.7, true)
		em.set_meta("generated", true)
		var es := extra_scales[i] if i < extra_scales.size() else 1.0
		em.scale = comp * es
		em.position = extra_offsets[i] if i < extra_offsets.size() else Vector3.ZERO
		add_child(em)
	_built = true
