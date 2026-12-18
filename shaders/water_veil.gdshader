shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Tirai air jatuh (CylinderMesh tanpa tutup): alur air bergaris yang turun, bening di tengah, buih di bawah.
uniform vec3 water_color : source_color = vec3(0.30, 0.52, 0.54);
uniform vec3 streak_color : source_color = vec3(0.82, 0.90, 0.92);
uniform float fall_speed = 1.6;
uniform float streaks = 46.0; // harus bilangan bulat

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// noise yang berulang tiap `period` di sumbu x, supaya tidak ada sambungan di keliling silinder
float vnoise(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, period);
	float x1 = mod(i.x + 1.0, period);
	return mix(mix(hash(vec2(x0, i.y)), hash(vec2(x1, i.y)), u.x), mix(hash(vec2(x0, i.y + 1.0)), hash(vec2(x1, i.y + 1.0)), u.x), u.y);
}

uniform float veil_height = 1.26;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	// u mengelilingi silinder, v dari atas (0) ke bawah (1), dari posisi lokal (UV CylinderMesh berbagi atlas dengan tutup)
	float u = (atan(lp.z, lp.x) / 6.28318 + 0.5) * streaks;
	float v = clamp(0.5 - lp.y / veil_height, 0.0, 1.0);
	float s1 = vnoise(vec2(u, v * 3.0 - TIME * fall_speed * 2.2), streaks);
	float s2 = vnoise(vec2(u * 2.0, v * 5.0 - TIME * fall_speed * 3.1), streaks * 2.0);
	float streak = smoothstep(0.55, 0.9, s1 * 0.6 + s2 * 0.4);
	// tirai makin pecah ke bawah, buih di garis jatuh
	float thin = mix(0.85, 0.45, v);
	float foam = smoothstep(0.78, 1.0, v) * (0.5 + 0.5 * s2);
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);

	ALBEDO = mix(water_color, streak_color, clamp(streak * 0.7 + foam, 0.0, 1.0));
	ALPHA = clamp((0.3 + streak * 0.5 + foam * 0.5 + fres * 0.3) * thin, 0.0, 0.88);
	ROUGHNESS = 0.08;
	SPECULAR = 0.5;
}
