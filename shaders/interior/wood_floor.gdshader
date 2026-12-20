shader_type spatial;
render_mode cull_back;

// Lantai papan kayu prosedural di world-space (bidang XZ, papan memanjang di sumbu Z).
uniform vec3 wood_light : source_color = vec3(0.56, 0.41, 0.27);
uniform vec3 wood_dark : source_color = vec3(0.34, 0.23, 0.14);
uniform float plank_width = 0.46;
uniform float plank_length = 3.4;
uniform float grain_scale = 7.0;
uniform float bump_height = 0.0035;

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

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float col_i = floor(p.x / plank_width);
	float off = hash(vec2(col_i, 7.0)) * plank_length;
	float row_i = floor((p.y + off) / plank_length);
	vec2 id = vec2(col_i, row_i);
	vec2 f = vec2(fract(p.x / plank_width), fract((p.y + off) / plank_length));
	float h = hash(id);
	float h2 = hash(id + vec2(3.1, 5.7));

	// serat kayu: noise ditarik panjang searah papan + cincin tahun halus
	vec2 gp = vec2(p.x * grain_scale, p.y * grain_scale * 0.07) + id * 13.1;
	float g = fbm(gp);
	float rings = sin((g * 5.0 + f.x * 2.2 + h * 6.0) * 3.14159) * 0.5 + 0.5;
	float fine = vnoise(vec2(p.x * grain_scale * 9.0, p.y * 0.9) + id * 3.3);
	float grain = clamp(g * 0.55 + rings * 0.3 + fine * 0.15, 0.0, 1.0);

	vec3 base = mix(wood_dark, wood_light, clamp(0.28 + h * 0.5 + (grain - 0.5) * 0.65, 0.0, 1.0));
	base *= mix(vec3(1.0), vec3(1.05, 0.98, 0.9), h2);

	// celah antar papan, dilebarkan sesuai jarak supaya tidak aliasing
	float aa = fwidth(p.x) + fwidth(p.y);
	float ex = min(f.x, 1.0 - f.x) * plank_width;
	float ez = min(f.y, 1.0 - f.y) * plank_length;
	float seam = 1.0 - smoothstep(0.004, 0.012 + aa, min(ex, ez));
	seam *= 1.0 - smoothstep(0.03, 0.09, aa);
	base *= 1.0 - seam * 0.45;

	// variasi makro (keausan, cahaya tidak rata)
	float macro = fbm(p * 0.07 + vec2(4.0, 1.0));
	base *= 0.88 + macro * 0.24;

	ALBEDO = base;
	ROUGHNESS = clamp(mix(0.36, 0.6, grain) + macro * 0.1 + seam * 0.3, 0.0, 1.0);
	SPECULAR = 0.42;

	// bump dari serat + celah (bump mapping berbasis turunan layar)
	float bump = (grain * 0.5 - seam) * bump_height;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);
}
