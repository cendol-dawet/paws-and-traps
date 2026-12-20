shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Bulu kucing hitam: helai searah aliran badan (UV.v mengikuti tubuh, satuan meter),
// variasi rona hitam / cokelat sangat gelap / abu gelap, tabby samar, kilau anisotropik
// lembut, dan rim hangat supaya siluet terbaca di atas rumput maupun aspal.

uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fur_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 col_black : source_color = vec3(0.028, 0.026, 0.030);
uniform vec3 col_brown : source_color = vec3(0.085, 0.058, 0.040);
uniform vec3 col_gray : source_color = vec3(0.20, 0.19, 0.20);
uniform float tile_m = 0.085;         // ukuran satu ulangan tekstur bulu (meter)
uniform float tabby = 0.35;
uniform float tabby_period_m = 0.045;
uniform vec3 sheen_color : source_color = vec3(1.0, 0.80, 0.58);
uniform float rim_glow = 0.30;
uniform float normal_depth = 2.2;
uniform float anisotropy = 0.6;

void fragment() {
	vec2 uv = UV / tile_m;
	float s = texture(strands, uv).r;
	float s2 = texture(strands, uv * 0.31 + vec2(0.37, 0.61)).r;
	vec3 base = mix(col_black, col_brown, smoothstep(0.30, 0.85, s2) * 0.65);
	// helai terang (ujung bulu abu gelap) vs sela helai hampir hitam -> tekstur bulu terlihat
	base = mix(base, col_gray, smoothstep(0.45, 1.0, s) * 0.85);
	base *= mix(0.55, 1.0, smoothstep(0.15, 0.5, s));
	float stripe = sin(UV.y * 6.2831 / tabby_period_m + sin(UV.x * 31.4) * 0.9) * 0.5 + 0.5;
	base = mix(base, col_brown * 0.85, smoothstep(0.62, 1.0, stripe) * tabby * 0.6);
	ALBEDO = base;
	NORMAL_MAP = texture(fur_normal, uv).xyz;
	NORMAL_MAP_DEPTH = normal_depth;
	// bulu sehat: kilau lembut anisotropik, bukan pantulan plastik
	ROUGHNESS = mix(0.86, 0.6, s);
	SPECULAR = 0.3;
	ANISOTROPY = anisotropy;
	ANISOTROPY_FLOW = vec2(0.0, 1.0);
	RIM = 0.6;
	RIM_TINT = 0.7;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	EMISSION = sheen_color * fres * rim_glow * 0.22;
}
