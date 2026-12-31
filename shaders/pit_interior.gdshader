shader_type spatial;
// Lubang got: interior mapping silinder (tanpa memotong tanah). Tiap fragmen di cakram atas menembakkan sinar
// pandang ke dalam sumur virtual (jari-jari `radius`, dalam `depth`): dinding bata/beton makin gelap ke bawah,
// cincin sambungan, dasar air gelap berkilau tipis. Murni visual.
render_mode unshaded, cull_back;

uniform float radius = 0.6;
uniform float depth = 1.6;
uniform vec3 wall_color : source_color = vec3(0.34, 0.31, 0.28);
uniform vec3 lip_color : source_color = vec3(0.86, 0.74, 0.56);
uniform vec3 water_color : source_color = vec3(0.03, 0.035, 0.04);
uniform float light_k = 0.9;

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 c = NODE_POSITION_WORLD;
	vec3 p = w_pos;
	vec3 d = normalize(p - CAMERA_POSITION_WORLD);
	vec2 o = p.xz - c.xz;
	vec3 col = water_color;
	if (d.y < -0.001) {
		// dinding: |o + d.xz t| = radius
		float a = dot(d.xz, d.xz);
		float b = 2.0 * dot(o, d.xz);
		float cc = dot(o, o) - radius * radius;
		float disc = b * b - 4.0 * a * cc;
		float t_wall = 1e6;
		if (a > 1e-6 && disc >= 0.0) {
			t_wall = (-b + sqrt(disc)) / (2.0 * a);
		}
		float t_bot = depth / -d.y;
		if (t_wall < t_bot) {
			vec3 h = p + d * t_wall;
			float dh = p.y - h.y;
			vec2 r = h.xz - c.xz;
			float ang = atan(r.y, r.x);
			// bata melingkar: baris 0,12 m, kolom berselang
			float row = floor(dh / 0.12);
			float colu = floor((ang * radius + mod(row, 2.0) * 0.09) / 0.18);
			float mortar = step(0.9, fract(dh / 0.12)) + step(0.92, fract((ang * radius + mod(row, 2.0) * 0.09) / 0.18));
			vec3 brick = wall_color * (0.8 + 0.35 * hash(vec2(row, colu)));
			brick = mix(brick, wall_color * 0.55, clamp(mortar, 0.0, 1.0));
			// bibir atas tersinari (0–6 cm), lalu gelap eksponensial ke dalam
			float lit = exp(-dh * 2.6);
			col = mix(brick * lit * light_k, lip_color * 0.7, smoothstep(0.06, 0.0, dh));
			// lumut/basah di bawah
			col = mix(col, col * vec3(0.6, 0.75, 0.55), smoothstep(0.6, 1.4, dh) * 0.6);
		} else {
			vec3 h = p + d * t_bot;
			vec2 r = (h.xz - c.xz) / radius;
			float ripple = sin(length(r) * 34.0 - TIME * 2.0) * 0.5 + 0.5;
			col = water_color + vec3(0.05, 0.045, 0.035) * ripple * smoothstep(1.0, 0.2, length(r)) * 0.5;
		}
	}
	ALBEDO = col;
}
