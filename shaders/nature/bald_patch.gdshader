shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Rumput botak melingkar halaman anjing rantai (Zone 1). Di luar lingkaran shader ini menghitung
// tanah rumput yang sama persis dengan ground_terrain.gdshader (ruang dunia XZ), jadi tepi
// bidang tidak terlihat. Di dalam: tanah gundul (procedural noise) dengan cincin aus paling gelap
// tepat di jangkauan rantai, sisa rumput injakan berbercak di tengah, tepi luar sobek tidak rata.

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_rough : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform float tile_size = 2.4;
uniform float tile_size_far = 6.7;
uniform float dirt_tile = 1.6;
uniform float macro_scale = 0.045;
uniform float dirt_amount : hint_range(0.0, 1.0) = 0.16;
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 lush_tint : source_color = vec3(0.92, 1.04, 0.92);
uniform vec3 dry_tint : source_color = vec3(1.14, 1.04, 0.78);
uniform float normal_strength = 1.0;

uniform vec2 center = vec2(0.0);
uniform float radius = 4.6;
uniform vec3 dirt_tint : source_color = vec3(1.0, 0.93, 0.82);
uniform vec3 worn_tint : source_color = vec3(0.6, 0.52, 0.46);

varying vec3 v_world;

mat2 rot(float a) { float c = cos(a); float s = sin(a); return mat2(vec2(c, s), vec2(-s, c)); }

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	// ---- tanah rumput (salinan ground_terrain agar menyatu)
	vec2 uv1 = p / tile_size;
	vec2 uv2 = rot(0.65) * p / tile_size_far + vec2(0.37, 0.11);
	vec3 m = texture(macro_noise, p * macro_scale).rgb;
	vec3 m2 = texture(macro_noise, p * macro_scale * 0.31 + 0.5).rgb;
	float blend = smoothstep(0.3, 0.7, m.g);
	vec3 gcol = mix(texture(grass_albedo, uv1).rgb, texture(grass_albedo, uv2).rgb, blend * 0.6);
	vec3 gn = mix(texture(grass_normal, uv1).xyz, texture(grass_normal, uv2).xyz, blend * 0.6);
	float gr = mix(texture(grass_rough, uv1).r, texture(grass_rough, uv2).r, blend * 0.6);
	float lush = smoothstep(0.25, 0.75, m2.r);
	gcol *= mix(dry_tint, lush_tint, lush) * (0.92 + 0.16 * m.b) * tint;
	float dmask = smoothstep(1.0 - dirt_amount, 1.0 - dirt_amount + 0.12, m.r * 0.7 + m2.g * 0.3);
	vec2 duv = p / dirt_tile;
	vec3 dcol = texture(dirt_albedo, duv).rgb;
	vec3 dn = texture(dirt_normal, duv).xyz;
	vec3 col = mix(gcol, dcol, dmask * 0.85);
	vec3 nm = mix(gn, dn, dmask);
	float rough = mix(gr, 0.94, dmask);

	// ---- lingkaran botak
	vec2 rel = p - center;
	float d = length(rel);
	float ang = atan(rel.y, rel.x);
	float n_edge = texture(macro_noise, vec2(ang * 0.55, 0.13)).r * 0.6 + texture(macro_noise, p * 0.55).g * 0.4;
	float n_fine = texture(macro_noise, p * 1.9 + 0.3).b;
	float n_mid = texture(macro_noise, p * 0.42 + 0.7).r;
	float edge = radius + 0.1 + (n_edge - 0.5) * 0.36;
	float inside = 1.0 - smoothstep(edge - 0.1, edge + 0.08 + n_fine * 0.1, d);
	// sisa rumput injakan di tengah (makin dekat cincin makin gundul)
	float keep = smoothstep(0.6, 0.78, n_mid * 0.7 + n_fine * 0.3) * (1.0 - smoothstep(radius - 2.2, radius - 1.3, d)) * 0.7;
	float bald = inside * (1.0 - keep);
	// cincin aus: tempat anjing mondar-mandir di ujung rantai, tanah padat paling gelap
	float ring = 1.0 - smoothstep(0.08, 0.5, abs(d - (radius - 0.28)));
	vec2 buv = rot(1.1) * p / (dirt_tile * 0.8);
	vec3 bcol = mix(texture(dirt_albedo, buv).rgb, texture(dirt_albedo, p / (dirt_tile * 2.3)).rgb, 0.4) * dirt_tint;
	bcol *= 0.92 + 0.16 * n_fine;
	// tanah injakan kering berdebu: lebih terang & pucat dari tanah gembur, kontras dengan cincin aus
	bcol = mix(bcol, vec3(dot(bcol, vec3(0.33))) * vec3(1.18, 1.04, 0.86), 0.35) * 1.35;
	bcol = mix(bcol, bcol * worn_tint, ring * inside);
	vec3 bn = mix(texture(dirt_normal, buv).xyz, vec3(0.5, 0.5, 1.0), ring * 0.45);
	// rumput tipis menguning di bibir lingkaran
	float lip = inside * (1.0 - bald) + smoothstep(edge - 0.1, edge + 0.3, d) * (1.0 - smoothstep(edge + 0.3, edge + 0.8, d));
	col = mix(col, col * vec3(1.12, 1.02, 0.76), clamp(lip, 0.0, 1.0) * 0.6);
	col = mix(col, bcol, bald);
	nm = mix(nm, bn, bald);
	rough = mix(rough, mix(0.96, 0.78, ring), bald);

	ALBEDO = col;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
