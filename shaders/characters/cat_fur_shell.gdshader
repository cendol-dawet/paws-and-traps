shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Lapisan "shell" bulu (next_pass): mesh digelembungkan beberapa mm sepanjang normal,
// hanya helai terang dari tekstur yang digambar -> tepi badan tampak berbulu halus, bukan plastik.

uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 col_tip : source_color = vec3(0.14, 0.13, 0.13);
uniform float tile_m = 0.085;
uniform float shell_offset = 0.0045;
uniform float cut = 0.5;
uniform float rim_glow = 0.30;
uniform vec3 sheen_color : source_color = vec3(1.0, 0.80, 0.58);

void vertex() {
	VERTEX += NORMAL * shell_offset;
}

void fragment() {
	vec2 uv = UV / tile_m;
	float s = texture(strands, uv * 1.03 + vec2(0.011, 0.007)).r;
	ALPHA = s;
	ALPHA_SCISSOR_THRESHOLD = cut;
	ALBEDO = col_tip * (0.7 + 0.6 * s);
	ROUGHNESS = 0.7;
	SPECULAR = 0.3;
	ANISOTROPY = 0.5;
	ANISOTROPY_FLOW = vec2(0.0, 1.0);
	RIM = 0.7;
	RIM_TINT = 0.75;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	EMISSION = sheen_color * fres * rim_glow * 0.3;
}
