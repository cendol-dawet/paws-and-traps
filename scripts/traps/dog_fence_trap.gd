extends TrapRhythm
## Anjing Pagar (Zone 1, Tahap A+, NON-FATAL). Kebohongan: "pagar = sisi jalan yang aman & teduh".
## Di balik pagar kayu ada anjing. Tell (≥ 0,45 dtk, ganda): hidung hitam menyembul dari celah papan
## yang hilang + kuping mengintip di celah, bunyi endus dan geram rendah. Wind-up 0,6 dtk.
## Commit: "GUK!" — kucing yang < 1,5 m dari pagar kaget dan lompat kecil (≤ 0,3 m). Tidak melukai,
## tapi lompatan kaget bisa merusak waktu menghindar trap berikutnya. Recovery: anjing terengah lalu mundur.
## Tipuan (varian): endus tanpa geram, lalu diam. Recovery palsu (varian): gonggongan kedua menyusul.
## Lokal: pagar sepanjang X, menghadap +Z (jalan); anjing di -Z.

const LevelPropKit = preload("res://scripts/level_prop_kit.gd")

@export var fence_length: float = 2.6
@export var startle_dist: float = 1.5

const FENCE_H: float = 1.1
const GAP_X: float = 0.25

var _dog: Node3D
var _snout: Node3D
var _jaw: Node3D
var _ears: Array[Node3D] = []
var _pickets: Array[Node3D] = []
var _barked: bool = false


func _build() -> void:
	if fake_text == "Bercanda~":
		fake_text = "Endus-endus~"
	ignore_text = "...zzz."
	say_height = 1.6
	commit_shake = true
	windup_time = maxf(windup_time, 0.6)
	recovery_time = maxf(recovery_time, 0.6)
	cooldown_time = maxf(cooldown_time, 1.2)
	var wood := LevelPropKit.get_wood_plank_material(Color(0.86, 0.82, 0.74))
	var post := LevelPropKit.get_wood_plank_material(Color(0.6, 0.45, 0.3))
	# Pagar kayu cat putih kusam: dua palang + papan berujung runcing, satu papan hilang (celah)
	TrapMesh.box(self, Vector3(0, 0.3, -0.02), Vector3(fence_length, 0.08, 0.05), post)
	TrapMesh.box(self, Vector3(0, 0.85, -0.02), Vector3(fence_length, 0.08, 0.05), post)
	var n := int(fence_length / 0.16)
	for i in range(n):
		var x := -fence_length * 0.5 + 0.08 + float(i) * 0.16
		if absf(x - GAP_X) < 0.1:
			continue
		var p := TrapMesh.pivot(self, Vector3(x, 0.0, 0.02))
		TrapMesh.box(p, Vector3(0, FENCE_H * 0.47, 0), Vector3(0.11, FENCE_H * 0.94, 0.025), wood)
		var tip := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.11, 0.08, 0.025)
		tip.mesh = pm
		tip.material_override = wood
		tip.position = Vector3(0, FENCE_H * 0.94 + 0.04, 0)
		p.add_child(tip)
		_pickets.append(p)
	TrapMesh.static_box(self, Vector3(0, FENCE_H * 0.5, 0.0), Vector3(fence_length, FENCE_H, 0.1))
	# Anjing cokelat di balik celah (tersembunyi saat diam)
	var fur := TrapMesh.noise_mat("dog_fur", Color(0.36, 0.22, 0.11), Color(0.52, 0.34, 0.18),
		Color(0.62, 0.43, 0.24), 0.6, 6.0, 0.9, 3.0, 0.5)
	var fur_dark := TrapMesh.mat("dog_ear", Color(0.26, 0.15, 0.08), 0.9)
	var nose := TrapMesh.mat("dog_nose", Color(0.04, 0.035, 0.035), 0.18, 0.0, 0.6)
	var eye := TrapMesh.mat("dog_eye", Color(0.03, 0.02, 0.02), 0.1, 0.0, 0.8)
	var mouth := TrapMesh.mat("dog_mouth", Color(0.55, 0.16, 0.18), 0.5)
	_dog = TrapMesh.pivot(self, Vector3(GAP_X, 0.42, -0.42), "Dog")
	TrapMesh.sphere(_dog, Vector3.ZERO, 0.17, fur, Vector3(1.0, 0.95, 1.1), 20)
	_snout = TrapMesh.pivot(_dog, Vector3(0, -0.04, 0.14))
	# Mata anjing berkilat di celah papan (hanya ancaman nyata)
	for sx in [-1.0, 1.0]:
		add_tell_glow(_dog, Vector3(0.045 * sx, 0.08, 0.1), 0.016, Color(1.0, 0.7, 0.25))
	TrapMesh.capsule(_snout, Vector3(0, 0, 0.08), 0.065, 0.2, fur, Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, 0.85))
	TrapMesh.sphere(_snout, Vector3(0, 0.03, 0.18), 0.035, nose, Vector3(1.2, 0.9, 1.0))
	_jaw = TrapMesh.pivot(_snout, Vector3(0, -0.035, 0.02))
	TrapMesh.box(_jaw, Vector3(0, -0.012, 0.07), Vector3(0.09, 0.025, 0.13), mouth)
	for sx in [-1.0, 1.0]:
		TrapMesh.sphere(_dog, Vector3(0.07 * sx, 0.06, 0.14), 0.02, eye)
		var ear := TrapMesh.pivot(_dog, Vector3(0.14 * sx, 0.1, -0.02))
		TrapMesh.sphere(ear, Vector3(0.02 * sx, -0.08, 0), 0.06, fur_dark, Vector3(0.45, 1.4, 0.9))
		_ears.append(ear)
	_dog.visible = false
	make_trigger(Vector3(fence_length + 1.0, 2.0, 2.4), Vector3(0, 1.0, 1.2))


func get_meow_point() -> Vector3:
	return to_global(Vector3(GAP_X, 0.0, 0.6))


func get_kill_focus() -> Vector3:
	return to_global(Vector3(GAP_X, 0.5, 0.2))


func _set_peek(k: float) -> void:
	# k 0 = tersembunyi, 1 = hidung menyembul dari celah, 1.25 = moncong maju menggonggong
	_dog.visible = k > 0.01
	_dog.position.z = lerpf(-0.42, -0.08, clampf(k, 0.0, 1.0)) + 0.1 * maxf(k - 1.0, 0.0) * 4.0


func _on_windup_start() -> void:
	_barked = false
	AudioManager.play_at(get_kill_focus(), "sniff", -4.0, 1.0, 14.0)
	if not is_fake_run:
		AudioManager.play_at(get_kill_focus(), "growl", -9.0, 1.0, 14.0)


func _windup_process(_delta: float, progress: float) -> void:
	_set_peek(clampf(progress * 2.5, 0.0, 1.0))
	# Endus: hidung maju-mundur cepat; kuping mengintip (tegak) hanya pada ancaman nyata
	_snout.position.z = 0.14 + sin(phase_time * 38.0) * 0.012
	var ear_up := 0.0 if is_fake_run else clampf(progress * 2.0, 0.0, 1.0)
	for i in range(_ears.size()):
		_ears[i].rotation.z = (0.9 - 1.3 * ear_up) * (-1.0 if i == 0 else 1.0)
	for i in range(_pickets.size()):
		_pickets[i].rotation.x = sin(phase_time * 30.0 + float(i)) * 0.01 * progress


func _on_fake() -> void:
	var tw := create_tween()
	tw.tween_method(_set_peek, 1.0, 0.0, 0.3)


func _on_commit_start() -> void:
	_bark()


func _bark() -> void:
	AudioManager.play_at(get_kill_focus(), "bark", -1.0, 1.0, 14.0)
	_jaw.rotation.x = 0.55
	_set_peek(1.25)
	var p := get_player()
	if p == null or p.get("is_dead") == true:
		return
	var lp := to_local(p.global_position)
	if lp.z > -0.3 and lp.z < startle_dist and absf(lp.x) < fence_length * 0.5 + 0.6 and p.has_method("startle"):
		p.call("startle")


func _commit_process(_delta: float, t: float) -> bool:
	for i in range(_pickets.size()):
		_pickets[i].rotation.x = sin(t * 60.0 + float(i) * 1.7) * 0.05 * (1.0 - t / 0.3)
	if t > 0.12:
		_jaw.rotation.x = 0.0
		_set_peek(1.0)
	return t >= 0.3


func _recovery_process(_delta: float, t: float) -> void:
	# Terengah: rahang bergetar kecil
	_jaw.rotation.x = 0.15 + sin(t * 24.0) * 0.1


## Recovery palsu: anjing mundur seolah selesai, lalu endus & gonggong susulan
func _on_fake_rest() -> void:
	_jaw.rotation.x = 0.0
	var tw := create_tween()
	tw.tween_method(_set_peek, 1.0, 0.3, 0.2)


func _on_reset() -> void:
	_jaw.rotation.x = 0.0
	for pk in _pickets:
		pk.rotation = Vector3.ZERO
	var tw := create_tween()
	tw.tween_method(_set_peek, maxf(_dog.position.z + 0.42, 0.0) / 0.34, 0.0, 0.35)


func _on_ignore_meow() -> void:
	AudioManager.play_at(get_kill_focus(), "sniff", -12.0, 0.8, 14.0)
