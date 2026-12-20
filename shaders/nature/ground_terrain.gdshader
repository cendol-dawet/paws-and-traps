shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Tanah rumput dunia: tekstur rumput detail dipetakan di ruang dunia (XZ) pada dua skala +
// rotasi berbeda, dicampur noise makro supaya tidak ada pola berulang dari kamera gameplay.
// Bercak tanah/tanah kering tipis muncul acak.

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_rough : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform float tile_size = 2.4;         // meter per ulangan tekstur rumput
uniform float tile_size_far = 6.7;
uniform float dirt_tile = 1.6;
uniform float macro_scale = 0.045;
uniform float dirt_amount : hint_range(0.0, 1.0) = 0.16;
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 lush_tint : source_color = vec3(0.92, 1.04, 0.92);
uniform vec3 dry_tint : source_color = vec3(1.14, 1.04, 0.78);
uniform float normal_strength = 1.0;

varying vec3 v_world;
varying vec3 v_wnormal;

mat2 rot(float a) { float c = cos(a); float s = sin(a); return mat2(vec2(c, s), vec2(-s, c)); }

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 p = v_world.xz;
	if (abs(v_wnormal.y) < 0.5) {
		p = vec2(v_world.x + v_world.z, v_world.y);
	}
	vec2 uv1 = p / tile_size;
	vec2 uv2 = rot(0.65) * p / tile_size_far + vec2(0.37, 0.11);
	vec3 m = texture(macro_noise, p * macro_scale).rgb;
	vec3 m2 = texture(macro_noise, p * macro_scale * 0.31 + 0.5).rgb;
	float blend = smoothstep(0.3, 0.7, m.g);

	vec3 g1 = texture(grass_albedo, uv1).rgb;
	vec3 g2 = texture(grass_albedo, uv2).rgb;
	vec3 gcol = mix(g1, g2, blend * 0.6);
	vec3 n1 = texture(grass_normal, uv1).xyz;
	vec3 n2 = texture(grass_normal, uv2).xyz;
	vec3 gn = mix(n1, n2, blend * 0.6);
	float gr = mix(texture(grass_rough, uv1).r, texture(grass_rough, uv2).r, blend * 0.6);

	// variasi warna makro: area subur kebiruan vs area hangat kering
	float lush = smoothstep(0.25, 0.75, m2.r);
	vec3 var_t = mix(dry_tint, lush_tint, lush) * (0.92 + 0.16 * m.b);
	gcol *= var_t * tint;

	// bercak tanah halus (jarang)
	float dmask = smoothstep(1.0 - dirt_amount, 1.0 - dirt_amount + 0.12, m.r * 0.7 + m2.g * 0.3);
	vec2 duv = p / dirt_tile;
	vec3 dcol = texture(dirt_albedo, duv).rgb;
	vec3 dn = texture(dirt_normal, duv).xyz;
	vec3 col = mix(gcol, dcol, dmask * 0.85);
	vec3 nm = mix(gn, dn, dmask);

	ALBEDO = col;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = mix(gr, 0.94, dmask);
	SPECULAR = 0.3;
}
