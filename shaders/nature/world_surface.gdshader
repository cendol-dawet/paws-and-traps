shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Permukaan statis (aspal, paving, batu, tanah) dengan pemetaan triplanar DUNIA.
// Sampel kedua berskala & berotasi lain dicampur noise makro -> pengulangan tidak mencolok,
// sisi vertikal tidak meregang.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tile_size = 3.0;
uniform float second_scale = 2.35;
uniform float second_mix : hint_range(0.0, 1.0) = 0.45;
uniform float macro_scale = 0.05;
uniform float macro_contrast : hint_range(0.0, 1.0) = 0.18;
uniform float normal_strength = 1.0;
uniform float roughness_mul = 1.0;
uniform float specular_amount = 0.4;
uniform float tri_sharpness = 6.0;
uniform bool second_sample = true;

varying vec3 v_world;
varying vec3 v_wn;

mat2 rot(float a) { float c = cos(a); float s = sin(a); return mat2(vec2(c, s), vec2(-s, c)); }

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec3 udn(vec3 t, vec3 n, int axis) {
	t = t * 2.0 - 1.0;
	t.xy *= normal_strength;
	if (axis == 0) { return vec3(n.x, t.y + n.y, t.x + n.z); }
	if (axis == 1) { return vec3(t.x + n.x, n.y, t.y + n.z); }
	return vec3(t.x + n.x, t.y + n.y, n.z);
}

void fragment() {
	vec3 n = normalize(v_wn);
	vec3 w = pow(abs(n), vec3(tri_sharpness));
	w /= (w.x + w.y + w.z);
	vec3 p = v_world / tile_size;
	vec2 px = p.zy; vec2 py = p.xz; vec2 pz = p.xy;
	vec3 m = texture(macro_noise, v_world.xz * macro_scale + v_world.y * 0.02).rgb;

	vec3 col = texture(albedo_tex, px).rgb * w.x + texture(albedo_tex, py).rgb * w.y + texture(albedo_tex, pz).rgb * w.z;
	vec3 nm = normalize(udn(texture(normal_tex, px).xyz, n, 0) * w.x + udn(texture(normal_tex, py).xyz, n, 1) * w.y + udn(texture(normal_tex, pz).xyz, n, 2) * w.z);
	float r = texture(rough_tex, px).r * w.x + texture(rough_tex, py).r * w.y + texture(rough_tex, pz).r * w.z;

	if (second_sample) {
		// sampel kedua hanya untuk bidang atas (paling terlihat dari kamera)
		vec2 q = rot(1.1) * py / second_scale + vec2(0.21, 0.63);
		float bm = smoothstep(0.35, 0.65, m.g) * second_mix * w.y;
		col = mix(col, texture(albedo_tex, q).rgb, bm);
		r = mix(r, texture(rough_tex, q).r, bm);
	}
	col *= tint * (1.0 - macro_contrast * 0.5 + macro_contrast * m.r);
	ALBEDO = col;
	ROUGHNESS = clamp(r * roughness_mul, 0.0, 1.0);
	SPECULAR = specular_amount;
	NORMAL = normalize((VIEW_MATRIX * vec4(nm, 0.0)).xyz);
}
