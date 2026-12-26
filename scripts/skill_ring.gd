class_name SkillRing
extends Control
## Lingkaran skill HUD (Tahap A+): ikon unik digambar prosedural, cooldown radial, denyut lembut saat siap.
## Tanpa teks panjang: hanya huruf tombol kecil di bawah lingkaran.

enum Kind { POUNCE, MEOW }

const RADIUS: float = 30.0
const INK := Color(1.0, 0.94, 0.78)
const INK_DIM := Color(0.62, 0.6, 0.56)
const FACE := Color(0.30, 0.17, 0.08, 0.86)
const FACE_DIM := Color(0.16, 0.15, 0.14, 0.86)
const RIM := Color(0.98, 0.78, 0.42)

var kind: Kind = Kind.POUNCE
var key_text: String = ""
## 0 = siap, 1 = baru dipakai
var cd_frac: float = 0.0

var _t: float = 0.0
var _ready_flash: float = 0.0
var _was_cooling: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(RADIUS * 2.0 + 16.0, RADIUS * 2.0 + 30.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_cooldown(frac: float) -> void:
	frac = clampf(frac, 0.0, 1.0)
	if _was_cooling and frac <= 0.0:
		_ready_flash = 1.0
	_was_cooling = frac > 0.0
	cd_frac = frac


func _process(delta: float) -> void:
	_t += delta
	_ready_flash = maxf(_ready_flash - delta * 2.5, 0.0)
	queue_redraw()


func _draw() -> void:
	var c := Vector2(size.x * 0.5, RADIUS + 8.0)
	var ready := cd_frac <= 0.0
	# Denyut lembut saat siap (napas 1,1 Hz) + kilat singkat ketika baru siap
	var breath := 0.5 + 0.5 * sin(_t * TAU * 0.55)
	var r := RADIUS * (1.0 + (0.035 * breath if ready else 0.0) + 0.08 * _ready_flash)
	if ready:
		var glow := RIM
		glow.a = 0.16 + 0.18 * breath + 0.5 * _ready_flash
		draw_circle(c, r + 5.0, glow)
	draw_circle(c, r + 2.5, Color(0.08, 0.04, 0.02, 0.75))
	draw_circle(c, r, FACE if ready else FACE_DIM)
	var ink := INK if ready else INK_DIM
	if kind == Kind.POUNCE:
		_draw_claw(c, r, ink)
	else:
		_draw_wave(c, r, ink)
	if not ready:
		# Sisa cooldown: sektor gelap menyusut searah jarum jam dari atas
		var pts := PackedVector2Array([c])
		var steps := 40
		var a0 := -PI * 0.5
		var span := TAU * cd_frac
		for i in range(steps + 1):
			var a := a0 + span * float(i) / float(steps)
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		if pts.size() >= 3:
			draw_colored_polygon(pts, Color(0.0, 0.0, 0.0, 0.5))
		# Busur progres terisi
		draw_arc(c, r + 1.0, a0 + span, a0 + TAU, 48, RIM * Color(1, 1, 1, 0.9), 3.0, true)
	else:
		draw_arc(c, r + 1.0, 0.0, TAU, 64, RIM, 2.5, true)
	if key_text != "":
		var font := get_theme_default_font()
		var fs := 13
		var tw := font.get_string_size(key_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		var pos := Vector2(c.x - tw * 0.5, c.y + r + 18.0)
		draw_string_outline(font, pos, key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0.12, 0.06, 0.02, 0.9))
		draw_string(font, pos, key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


## Tiga goresan cakar miring yang meruncing di kedua ujung (Terkam): "///" robek, beda dari gelombang
func _draw_claw(c: Vector2, r: float, ink: Color) -> void:
	var dir := Vector2(-0.5, 1.0).normalized()      # dari kanan-atas ke kiri-bawah
	var nrm := Vector2(dir.y, -dir.x)
	for i in range(3):
		var center := c + nrm * (float(i) - 1.0) * r * 0.36 + Vector2(0, (float(i) - 1.0) * -r * 0.06)
		var length := r * (1.15 if i == 1 else 0.95)
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		var n := 10
		for k in range(n + 1):
			var t := float(k) / float(n)
			var p := center + dir * (t - 0.5) * length + nrm * sin(t * PI) * r * 0.06
			var w := r * 0.11 * sin(t * PI) + 0.6
			left.append(p + nrm * w)
			right.append(p - nrm * w)
		right.reverse()
		left.append_array(right)
		draw_colored_polygon(left, ink)


## Mulut kecil + tiga gelombang suara (Meong)
func _draw_wave(c: Vector2, r: float, ink: Color) -> void:
	var src := c + Vector2(-r * 0.42, 0.0)
	draw_circle(src, r * 0.13, ink)
	for i in range(3):
		var rr := r * (0.32 + 0.22 * float(i))
		var w := 3.2 - float(i) * 0.5
		var a := ink
		a.a *= 1.0 - float(i) * 0.18
		draw_arc(src, rr, -0.85, 0.85, 18, a, w, true)
