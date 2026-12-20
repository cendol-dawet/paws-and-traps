extends RefCounted
## Satu sumber pencahayaan & atmosfer untuk seluruh game (main menu, Zone 1-3).
## Dipanggil dari _ready() tiap scene: WorldLook.apply_outdoor(world_env, sun)
## Murni visual: tidak menyentuh physics, collision, maupun gameplay.

const SKY_SHADER = preload("res://shaders/sky_afternoon.gdshader")
const MACRO_NOISE_PATH := "res://assets/textures/common/macro_noise.png"

## Arah matahari sore yang sama di semua zona (rendah & dari samping-belakang kamera)
const SUN_ROTATION_DEG := Vector3(-34.0, 62.0, 0.0)
const SUN_COLOR := Color(1.0, 0.86, 0.66)
const SUN_ENERGY := 1.55
## Warna kabut / haze sore (dipakai juga oleh shader untuk aerial perspective)
const HAZE_COLOR := Color(0.93, 0.83, 0.68)

static var _outdoor_env: Environment = null
static var _indoor_envs: Dictionary = {}


static func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func _make_sky() -> Sky:
	var mat := ShaderMaterial.new()
	mat.shader = SKY_SHADER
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
	# Ambient hangat dari langit + sedikit warna krem agar bayangan tidak biru/dingin
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_color = Color(0.95, 0.86, 0.74)
	e.ambient_light_sky_contribution = 0.78
	e.ambient_light_energy = 1.05
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Tonemap filmic: highlight lembut, hijau tetap segar (tidak pucat seperti AgX)
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.04
	e.tonemap_white = 6.0
	# SSAO ringan untuk kedalaman celah daun, kaki pagar, & kontak kucing dengan tanah
	e.ssao_enabled = true
	e.ssao_radius = 1.1
	e.ssao_intensity = 1.6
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
	e.fog_sun_scatter = 0.18
	e.fog_density = 0.0065
	e.fog_aerial_perspective = 0.55
	e.fog_sky_affect = 0.0
	e.fog_height = 6.0
	e.fog_height_density = 0.0
	# Grading akhir: sedikit kontras & saturasi supaya warna terbaca bersih
	e.adjustment_enabled = true
	e.adjustment_brightness = 1.0
	e.adjustment_contrast = 1.06
	e.adjustment_saturation = 1.06
	_outdoor_env = e
	return e


## Eksposur tetap per preset (K11): disetel agar luminans kucing di spawn Zone 3 ±15% dari akhir Zone 2.
const INDOOR_EXPOSURE := {QualityPreset.Preset.HIGH: 2.0, QualityPreset.Preset.FALLBACK: 2.0}
const INDOOR_AMBIENT := {QualityPreset.Preset.HIGH: 0.45, QualityPreset.Preset.FALLBACK: 0.7}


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
	e.ambient_light_color = Color(0.98, 0.86, 0.70)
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
		e.volumetric_fog_albedo = Color(1.0, 0.93, 0.82)
		e.volumetric_fog_anisotropy = 0.55
		e.volumetric_fog_length = 48.0
		e.volumetric_fog_sky_affect = 0.0
		e.volumetric_fog_gi_inject = 0.0 # tanpa ini SDFGI ikut menerangi kabut → selubung putih di seluruh ruangan
	e.glow_enabled = true
	e.glow_intensity = 0.32
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.05
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.04
	e.adjustment_saturation = 1.04
	_indoor_envs[preset] = e
	return e


static func setup_sun(sun: DirectionalLight3D, indoor: bool = false) -> void:
	if sun == null:
		return
	sun.rotation_degrees = SUN_ROTATION_DEG
	sun.light_color = SUN_COLOR
	# Indoor (Zone 3): matahari hanya masuk lewat jendela; dinaikkan agar kolam sinar jauh lebih terang
	# dari cahaya pengisi (ambient + lampu), seperti sinar sore sungguhan di dalam rumah
	sun.light_energy = SUN_ENERGY * (1.9 if indoor else 1.0)
	sun.light_indirect_energy = 1.0
	sun.light_specular = 0.6
	sun.shadow_enabled = true
	# Indoor (Zone 3) kini tertutup plafon: bayangan pekat agar kolam sinar jendela terbaca
	sun.shadow_opacity = 0.86 if not indoor else 0.97
	sun.shadow_blur = 1.6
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
