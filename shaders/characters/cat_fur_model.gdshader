shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Bulu kucing hitam untuk model rig (assets/characters/cat/black_cat.glb).
// UV model mengikuti aliran bulu (v sepanjang helai). Warna dasar dari vertex color model
// (hitam di badan, merah muda di dalam telinga) diangkat ke arang gelap supaya detail tetap
// terbaca, lalu diberi helai terang, kilau anisotropik lembut, dan rim hangat.
uniform sampler2D fur_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fur_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 coat_root : source_color = vec3(0.028, 0.028, 0.033);
uniform vec3 coat_tip : source_color = vec3(0.150, 0.148, 0.160);
uniform vec3 coat_warm : source_color = vec3(0.080, 0.062, 0.052);
uniform float dark_threshold = 0.06;   // vertex color di bawah ini dianggap bulu hitam
uniform float strand_scale = 1.0;
uniform float normal_depth = 1.3;
uniform float anisotropy = 0.55;
uniform float rim_glow = 0.40;
uniform vec3 sheen_color : source_color = vec3(0.92, 0.84, 0.74);
varying vec3 vcol;

void vertex() {
	vcol = COLOR.rgb;
}

void fragment() {
	float f = texture(fur_tex, UV).r;
	float s = texture(strands, UV * strand_scale).r;
	float big = texture(strands, UV * 0.17 + vec2(0.31, 0.67)).r;
	float lum = clamp(smoothstep(0.70, 1.0, f) * 0.65 + smoothstep(0.35, 0.95, s) * 0.45, 0.0, 1.0);
	vec3 coat = mix(coat_root, coat_tip, lum);
	coat = mix(coat, coat_warm, smoothstep(0.45, 0.95, big) * 0.2);
	// sela helai lebih gelap (oklusi mikro) -> permukaan terbaca sebagai bulu, bukan beludru
	coat *= mix(0.62, 1.0, smoothstep(0.25, 0.75, f));
	float vmax = max(vcol.r, max(vcol.g, vcol.b));
	vec3 skin = vcol * mix(0.75, 1.05, f);
	ALBEDO = mix(coat, skin, smoothstep(dark_threshold, dark_threshold * 3.0, vmax));
	NORMAL_MAP = texture(fur_normal, UV).xyz;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = mix(0.86, 0.62, lum);
	SPECULAR = 0.32;
	ANISOTROPY = anisotropy;
	ANISOTROPY_FLOW = vec2(0.0, 1.0);
	RIM = 0.55;
	RIM_TINT = 0.7;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	EMISSION = sheen_color * fres * rim_glow * 0.2;
}
