shader_type spatial;
render_mode cull_back;

// Keramik lantai prosedural di world-space (bidang XZ), nat sejajar grid world 1 m.
uniform vec3 tile_color : source_color = vec3(0.80, 0.77, 0.70);
uniform vec3 grout_color : source_color = vec3(0.52, 0.49, 0.44);
uniform float tile_size = 1.0;
uniform float grout_width = 0.018;
uniform float bump_height = 0.004;

varying vec3 wp;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz / tile_size;
	vec2 id = floor(p);
	vec2 f = fract(p);
	float h = hash(id);

	// nat: jarak ke tepi ubin, dilebarkan sesuai jarak supaya tidak aliasing
	float aa = (fwidth(p.x) + fwidth(p.y)) * tile_size;
	vec2 e = min(f, 1.0 - f) * tile_size;
	float d = min(e.x, e.y);
	float grout = 1.0 - smoothstep(grout_width * 0.5, grout_width + aa, d);
	grout *= 1.0 - smoothstep(0.05, 0.14, aa);
	// tepi ubin sedikit membulat
	float bevel = 1.0 - smoothstep(grout_width, grout_width * 3.0, d);

	// glasir: variasi warna per ubin + bercak halus
	float speck = vnoise(p * 9.0 + id * 5.0) * 0.6 + vnoise(p * 31.0) * 0.4;
	vec3 tile = tile_color * (0.94 + h * 0.08) * (0.96 + speck * 0.06);
	float macro = vnoise(wp.xz * 0.11);
	tile *= 0.93 + macro * 0.1;

	ALBEDO = mix(tile, grout_color * (0.9 + speck * 0.2), grout);
	ROUGHNESS = mix(0.2 + speck * 0.12 + macro * 0.08, 0.85, grout);
	SPECULAR = mix(0.55, 0.2, grout);

	float bump = (-bevel * 0.5 - grout * 0.5 + speck * 0.04) * bump_height;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);
}
