shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Kartu daun / bunga / rumput ber-alpha (model Quaternius). Satu palet dengan KayKit:
// warna tekstur dikali tint palet sore + variasi rona per instance, angin halus, tembus cahaya.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float saturation = 1.0;
uniform float brightness = 1.0;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.45;
uniform float hue_variation : hint_range(0.0, 1.0) = 0.4;
uniform float translucency : hint_range(0.0, 1.0) = 0.5;
uniform float wind_strength = 0.035;
uniform float wind_speed = 1.6;
uniform float wind_ref_height = 1.2;
uniform float detail_strength = 0.35;
uniform float root_darken = 0.35;
uniform float up_normal_blend = 0.45; // normal condong ke atas = shading daun/bunga lebih lembut

varying float v_seed;
varying float v_h;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	v_seed = hash21(origin.xz * 0.37 + origin.y);
	mat3 mb = mat3(MODEL_MATRIX);
	vec3 sc = vec3(length(mb[0]), length(mb[1]), length(mb[2]));
	float h = max(VERTEX.y * sc.y, 0.0);
	v_h = clamp(h / max(wind_ref_height, 0.01), 0.0, 1.0);
	float ph = dot(origin.xz, vec2(0.33, 0.27));
	float sway = sin(TIME * wind_speed + ph) * 0.7 + sin(TIME * wind_speed * 2.7 + ph * 2.1 + VERTEX.x * 2.0) * 0.3;
	vec3 offs = normalize(vec3(1.0, 0.0, 0.45)) * sway * wind_strength * pow(clamp(h / wind_ref_height, 0.0, 1.5), 1.6);
	// dunia -> objek: basis = rotasi * skala -> transpose / skala^2
	VERTEX += vec3(dot(mb[0], offs) / (sc.x * sc.x), dot(mb[1], offs) / (sc.y * sc.y), dot(mb[2], offs) / (sc.z * sc.z));
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), up_normal_blend));
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	vec3 col = c.rgb;
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l), col, saturation) * brightness * tint;
	float hv = (v_seed - 0.5) * hue_variation;
	col *= vec3(1.0 + hv * 0.3, 1.0, 1.0 - hv * 0.5);
	col *= mix(1.0 - root_darken, 1.0, smoothstep(0.0, 0.6, v_h));
	ALBEDO = col;
	vec3 dn = texture(detail_normal, UV * 3.0 + v_seed).xyz * 2.0 - 1.0;
	NORMAL_MAP = normalize(vec3(dn.xy * detail_strength, 1.0)) * 0.5 + 0.5;
	ROUGHNESS = 0.72;
	SPECULAR = 0.3;
	BACKLIGHT = col * translucency;
}
