shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Lapisan "shell" bulu untuk model rig (next_pass): mesh skin digelembungkan beberapa mm
// sepanjang normal dan hanya helai terang yang digambar -> tepi badan berbulu halus.
uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 col_tip : source_color = vec3(0.13, 0.122, 0.128);
uniform float strand_scale = 1.0;
uniform float shell_offset = 0.0022;
uniform float cut = 0.55;
uniform float dark_threshold = 0.06;
uniform float rim_glow = 0.30;
uniform vec3 sheen_color : source_color = vec3(1.0, 0.82, 0.60);
varying float is_coat;

void vertex() {
	float vmax = max(COLOR.r, max(COLOR.g, COLOR.b));
	is_coat = 1.0 - smoothstep(dark_threshold, dark_threshold * 3.0, vmax);
	VERTEX += NORMAL * shell_offset * is_coat;
}

void fragment() {
	float s = texture(strands, UV * strand_scale * 1.07 + vec2(0.013, 0.021)).r;
	ALPHA = s * is_coat;
	ALPHA_SCISSOR_THRESHOLD = cut;
	ALBEDO = col_tip * (0.7 + 0.6 * s);
	ROUGHNESS = 0.72;
	SPECULAR = 0.3;
	ANISOTROPY = 0.5;
	ANISOTROPY_FLOW = vec2(0.0, 1.0);
	RIM = 0.65;
	RIM_TINT = 0.75;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	EMISSION = sheen_color * fres * rim_glow * 0.28;
}
