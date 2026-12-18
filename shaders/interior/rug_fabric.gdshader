shader_type spatial;
render_mode cull_back;

// Karpet tenun prosedural di world-space (bidang XZ): anyaman halus + bulu karpet + sheen.
uniform vec3 rug_color : source_color = vec3(0.3, 0.6, 0.62);
uniform float weave_scale = 38.0;
uniform float bump_height = 0.0025;

// Setengah ukuran karpet (lokal X,Z) untuk garis tepi tenun; nilai besar = tanpa tepi.
uniform vec2 rug_half = vec2(10000.0, 10000.0);
varying vec3 wp;
varying vec2 lp;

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
	lp = VERTEX.xz;
}

void fragment() {
	vec2 p = wp.xz;
	vec2 q = p * weave_scale;
	// anyaman: benang lusi/pakan bergantian
	float checker = mod(floor(q.x) + floor(q.y), 2.0);
	float wx = sin(fract(q.x) * 3.14159);
	float wy = sin(fract(q.y) * 3.14159);
	float weave = mix(wx, wy, checker);
	float aa = fwidth(q.x) + fwidth(q.y);
	weave = mix(weave, 0.64, smoothstep(0.4, 1.2, aa));

	float fuzz = vnoise(p * 70.0) * 0.35 + vnoise(p * 9.0) * 0.3 + vnoise(p * 2.2) * 0.35;
	float macro = vnoise(p * 0.5);

	vec3 col = rug_color * (0.78 + weave * 0.14 + fuzz * 0.18) * (0.94 + macro * 0.08);
	// tepi: garis tenun ganda + tepi sedikit lebih gelap (tebal/aus)
	float edge = min(rug_half.x - abs(lp.x), rug_half.y - abs(lp.y));
	float ew = fwidth(edge) + 0.004;
	float band = smoothstep(0.16 - ew, 0.16 + ew, edge) * (1.0 - smoothstep(0.24 - ew, 0.24 + ew, edge));
	band += 0.6 * smoothstep(0.32 - ew, 0.32 + ew, edge) * (1.0 - smoothstep(0.35 - ew, 0.35 + ew, edge));
	col *= 1.0 - band * 0.2;
	col *= mix(0.8, 1.0, smoothstep(0.0, 0.07, edge));
	// motif belah ketupat samar di bagian dalam
	vec2 d = abs(fract(vec2(lp.x + lp.y, lp.x - lp.y) * 0.55) - 0.5);
	float lattice = 1.0 - smoothstep(0.0, 0.035 + fwidth(d.x) * 2.0, min(d.x, d.y));
	col *= 1.0 - lattice * 0.07 * smoothstep(0.4, 0.6, edge);
	ALBEDO = col;
	ROUGHNESS = 0.94;
	SPECULAR = 0.25;
	RIM = 0.25;
	RIM_TINT = 0.6;

	float bump = (weave * 0.7 + fuzz * 0.3) * bump_height;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);
}
