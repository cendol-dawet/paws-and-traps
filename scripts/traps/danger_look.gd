class_name DangerLook
extends RefCounted
## Tampilan bahaya bersama untuk trap Zone 3: merah jenuh + emissive yang berdenyut.
## Merah jenuh khusus bagian berbahaya (dekorasi interior tidak memakai warna ini).
## Denyut hanya visual: makin cepat selama jendela telegraph yang sudah ada, tidak menambah delay.

const DANGER_COLOR := Color(1.0, 0.09, 0.06)
const IDLE_HZ: float = 0.8
const ALERT_HZ: float = 7.0


## Material bahaya baru (per instance, karena energi emisinya dianimasikan)
static func make_material(roughness: float = 0.35) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = DANGER_COLOR
	m.roughness = roughness
	m.emission_enabled = true
	m.emission = DANGER_COLOR
	m.emission_energy_multiplier = 0.6
	return m


## Material plastik/logam untuk bodi trap (bukan bagian bahaya)
static func body_material(color: Color, roughness: float = 0.38, metallic: float = 0.0, clearcoat: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if clearcoat > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = clearcoat
		m.clearcoat_roughness = 0.25
	return m


## Majukan fase denyut. urgency 0 = idle (lambat, redup), 1 = puncak telegraph/aksi (cepat, terang).
## Mengembalikan fase baru; pemanggil menyimpan fase per instance.
static func pulse(mat: StandardMaterial3D, phase: float, delta: float, urgency: float) -> float:
	var u := clampf(urgency, 0.0, 1.0)
	var hz := lerpf(IDLE_HZ, ALERT_HZ, u * u)
	phase = fmod(phase + delta * hz * TAU, TAU)
	var wave := 0.5 + 0.5 * sin(phase)
	mat.emission_energy_multiplier = lerpf(0.35, 1.2, u) + wave * lerpf(0.35, 2.4, u)
	return phase
