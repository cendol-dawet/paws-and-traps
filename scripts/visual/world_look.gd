extends RefCounted
## Satu sumber pencahayaan & atmosfer untuk seluruh game (main menu, Zone 1-3).
## Dipanggil dari _ready() tiap scene: WorldLook.apply_outdoor(world_env, sun)
## Murni visual: tidak menyentuh physics, collision, maupun gameplay.

const SKY_SHADER = preload("res://shaders/sky_afternoon.gdshader")
const MACRO_NOISE_PATH := "res://assets/textures/common/macro_noise.png"

## Arah matahari sore yang sama di semua zona (rendah & dari samping-belakang kamera).
## Sesi sore oranye: elevasi 34° -> 22° (bayangan rumah/mobil/pohon/kucing panjang), warna lebih oranye.
## Yaw sama dengan interior Zone 3 agar arah & warna satu keluarga.
const SUN_ROTATION_DEG := Vector3(-22.0, 62.0, 0.0)
const SUN_COLOR := Color(1.0, 0.68, 0.42)
const SUN_ENERGY := 1.55
const OUTDOOR_SUN_ENERGY := 2.3
## Warna kabut / haze sore (dipakai juga oleh shader untuk aerial perspective)
const HAZE_COLOR := Color(0.96, 0.74, 0.52)
## Langit golden hour: horizon oranye, zenit biru lebih dalam, halo matahari lebih lebar
const SKY_PARAMS := {
	"zenith_color": Color(0.27, 0.42, 0.66),
	"mid_color": Color(0.66, 0.66, 0.70),
	"horizon_color": Color(1.0, 0.68, 0.42),
	"ground_color": Color(0.34, 0.30, 0.20),
	"sun_glow_color": Color(1.0, 0.58, 0.28),
	"cloud_lit_color": Color(1.0, 0.78, 0.56),
	"cloud_shade_color": Color(0.62, 0.52, 0.58),
	"sun_glow_strength": 0.9,
	"sun_glow_power": 4.5,
}

static var _outdoor_env: Environment = null
static var _indoor_envs: Dictionary = {}


static func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func _make_sky() -> Sky:
	var mat := ShaderMaterial.new()
	mat.shader = SKY_SHADER
	for k in SKY_PARAMS:
		mat.set_shader_parameter(k, SKY_PARAMS[k])
	var noise := _load_tex(MACRO_NOISE_PATH)
	if noise != null:
		mat.set_shader_parameter("cloud_noise", noise)
	else:
		mat.set_shader_parameter("cloud_coverage", 0.0)
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	return sky


static func get_outdoor_environment() -> Environment:
	if _outdoor_env != null:
		return _outdoor_env
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = _make_sky()
	# Ambient lebih rendah & cokelat hangat: area teduh jadi hijau-cokelat gelap, kontras dengan sinar oranye
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_color = Color(0.70, 0.56, 0.42)
	e.ambient_light_sky_contribution = 0.45
	e.ambient_light_energy = 0.66
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Tonemap filmic: highlight lembut, hijau tetap segar (tidak pucat seperti AgX)
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.0
	e.tonemap_white = 6.0
	# SSAO ringan untuk kedalaman celah daun, kaki pagar, & kontak kucing dengan tanah
	e.ssao_enabled = true
	e.ssao_radius = 1.1
	e.ssao_intensity = 1.9
	e.ssao_power = 1.4
	e.ssao_detail = 0.5
	e.ssao_light_affect = 0.15
	e.ssao_ao_channel_affect = 0.4
	# Glow halus untuk cahaya matahari di tepi daun & lampu jalan
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.glow_strength = 0.9
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.05
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Kabut tipis untuk kedalaman, dicampur warna langit (aerial perspective)
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_light_color = HAZE_COLOR
	e.fog_light_energy = 1.0
	e.fog_sun_scatter = 0.3
	e.fog_density = 0.0065
	e.fog_aerial_perspective = 0.55
	e.fog_sky_affect = 0.0
	e.fog_height = 6.0
	e.fog_height_density = 0.0
	# Grading akhir: sedikit kontras & saturasi supaya warna terbaca bersih
	e.adjustment_enabled = true
	e.adjustment_brightness = 1.0
	e.adjustment_contrast = 1.1
	e.adjustment_saturation = 1.02
	_outdoor_env = e
	return e


## Eksposur tetap per preset (K11): disetel agar luminans kucing di spawn Zone 3 ±15% dari akhir Zone 2.
## Sesi cahaya sore: eksposur & ambient diturunkan, terang kini datang dari matahari rendah + lampu hangat
## (kontras disengaja: kolam sinar terang, sudut cokelat hangat).
const INDOOR_EXPOSURE := {QualityPreset.Preset.HIGH: 1.6, QualityPreset.Preset.FALLBACK: 1.6}
const INDOOR_AMBIENT := {QualityPreset.Preset.HIGH: 0.2, QualityPreset.Preset.FALLBACK: 0.36}
## Matahari indoor lebih rendah & oranye dari luar: bayangan kisi/perabot/kucing panjang khas sore.
## Elevasi 28°: tepi dekat kolam sinar jendela depan tetap jatuh di spawn (0, 4) sehingga kucing terbaca.
const INDOOR_SUN_ROTATION_DEG := Vector3(-28.0, 62.0, 0.0)
const INDOOR_SUN_COLOR := Color(1.0, 0.70, 0.45)
## Bayangan cokelat netral (bukan oranye) agar kontras suhu dengan kolam sinar tetap ada
const INDOOR_AMBIENT_COLOR := Color(0.66, 0.53, 0.42)
const INDOOR_FOG_COLOR := Color(0.24, 0.16, 0.11)


static func get_indoor_environment(preset: QualityPreset.Preset = QualityPreset.Preset.FALLBACK) -> Environment:
	# Interior Zone 3 (satu-satunya pemakai): suhu warna diselaraskan dengan sore di luar.
	# Satu Environment per preset, di-cache. Tonemap Filmic + white point sama dengan Zone 1–2 (K4).
	if _indoor_envs.has(preset):
		return _indoor_envs[preset]
	var high := preset == QualityPreset.Preset.HIGH
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = _make_sky()
	# Ambient warna (bukan sky) agar biru langit tidak merembes ke dalam; pantulan dari ReflectionProbe
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = INDOOR_AMBIENT_COLOR
	e.ambient_light_energy = INDOOR_AMBIENT[preset]
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = INDOOR_EXPOSURE[preset]
	e.tonemap_white = 6.0
	e.ssao_enabled = true
	e.ssao_radius = 1.2
	e.ssao_intensity = 1.4
	e.ssao_power = 1.3
	if high:
		# SDFGI untuk geometri runtime (K6); anti-bocor: occlusion on, tanpa cahaya langit
		e.sdfgi_enabled = true
		e.sdfgi_use_occlusion = true
		e.sdfgi_read_sky_light = false
		e.sdfgi_bounce_feedback = 0.5
		e.sdfgi_energy = 0.5
		e.ssil_enabled = true
		e.ssil_radius = 4.0
		e.ssil_intensity = 0.6
		# Volumetric fog global nol; kepadatan hanya dari FogVolume di berkas jendela (god rays)
		e.volumetric_fog_enabled = true
		e.volumetric_fog_density = 0.0
		e.volumetric_fog_albedo = Color(1.0, 0.78, 0.56)
		e.volumetric_fog_anisotropy = 0.55
		e.volumetric_fog_length = 48.0
		e.volumetric_fog_sky_affect = 0.0
		e.volumetric_fog_gi_inject = 0.0 # tanpa ini SDFGI ikut menerangi kabut → selubung putih di seluruh ruangan
	e.glow_enabled = true
	e.glow_intensity = 0.32
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.05
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Kabut jarak cokelat hangat (dua preset): area jauh & dinding seberang meredup ke cokelat,
	# sun scatter memberi semburat oranye saat menatap ke arah jendela
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_light_color = INDOOR_FOG_COLOR
	e.fog_light_energy = 1.0
	e.fog_sun_scatter = 0.1
	e.fog_density = 0.007
	e.fog_sky_affect = 0.0
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.1
	e.adjustment_saturation = 0.98
	_indoor_envs[preset] = e
	return e


static func setup_sun(sun: DirectionalLight3D, indoor: bool = false) -> void:
	if sun == null:
		return
	sun.rotation_degrees = INDOOR_SUN_ROTATION_DEG if indoor else SUN_ROTATION_DEG
	sun.light_color = INDOOR_SUN_COLOR if indoor else SUN_COLOR
	# Indoor (Zone 3): matahari hanya masuk lewat jendela; dinaikkan agar kolam sinar jauh lebih terang
	# dari cahaya pengisi (ambient + lampu), seperti sinar sore sungguhan di dalam rumah
	sun.light_energy = SUN_ENERGY * 2.6 if indoor else OUTDOOR_SUN_ENERGY
	sun.light_indirect_energy = 1.0
	sun.light_specular = 0.6
	sun.shadow_enabled = true
	# Indoor (Zone 3) kini tertutup plafon: bayangan pekat agar kolam sinar jendela terbaca
	sun.shadow_opacity = 0.92 if not indoor else 0.97
	sun.shadow_blur = 0.9 if indoor else 1.2 # indoor: kisi jendela tajam
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.85
	sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_pancake_size = 20.0


static func apply_outdoor(world_env: WorldEnvironment, sun: DirectionalLight3D) -> void:
	if world_env != null:
		world_env.environment = get_outdoor_environment()
	setup_sun(sun, false)


static func apply_indoor(world_env: WorldEnvironment, sun: DirectionalLight3D, preset: QualityPreset.Preset = QualityPreset.Preset.FALLBACK) -> void:
	if world_env != null:
		world_env.environment = get_indoor_environment(preset)
	setup_sun(sun, true)
