shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Mata untuk model rig: tekstur iris emas model (UV 0..1), warna dipekatkan dan pupil
// dihitamkan. Pantulan langit dibuat lemah dan agak buram supaya pupil tidak tampak abu-abu,
// sedangkan catchlight sudah dilukis di tekstur dan diberi sedikit pancaran.
uniform sampler2D iris_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float saturation = 1.35;
uniform float glow = 0.22;

void fragment() {
	vec3 c = texture(iris_tex, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 iris = max(mix(vec3(l), c, saturation), vec3(0.0));
	float pupil = 1.0 - smoothstep(0.03, 0.09, l);
	float catch_light = smoothstep(0.55, 0.8, min(c.r, min(c.g, c.b)));
	vec3 col = mix(iris, vec3(0.003), pupil);
	ALBEDO = col;
	ROUGHNESS = 0.22;
	SPECULAR = 0.18;
	EMISSION = iris * (1.0 - pupil) * (1.0 - catch_light) * glow + vec3(1.0, 0.98, 0.94) * catch_light * 0.6;
}
