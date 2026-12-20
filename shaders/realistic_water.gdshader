shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Air kolam/danau/air mancur. Semua pola di world-space (UV BoxMesh/CylinderMesh tidak 0..1 di permukaan atas).
// Warna dasar teal gelap, pantulan langit lewat fresnel, riak dari gelombang arah (normal analitik).
uniform vec3 deep_color : source_color = vec3(0.030, 0.150, 0.165);
uniform vec3 shallow_color : source_color = vec3(0.075, 0.290, 0.270);
uniform vec3 sky_tint : source_color = vec3(0.34, 0.46, 0.54);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.88;
uniform float wave_speed : hint_range(0.1, 3.0) = 0.85;
uniform float wave_height : hint_range(0.0, 0.05) = 0.012;
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.035;

varying vec3 wp;

// 4 gelombang arah: xy = arah, z = frekuensi, w = kecepatan
const vec4 W0 = vec4(0.88, 0.47, 2.3, 1.10);
const vec4 W1 = vec4(-0.52, 0.85, 3.7, 1.45);
const vec4 W2 = vec4(0.21, -0.98, 6.1, 1.90);
const vec4 W3 = vec4(-0.95, -0.31, 9.4, 2.40);

vec3 wave(vec2 p, vec4 w, float amp, float t) {
	float ph = dot(w.xy, p) * w.z + t * w.w * wave_speed;
	// x = tinggi, yz = gradien
	return vec3(sin(ph) * amp, w.xy * (cos(ph) * amp * w.z));
}

vec3 waves(vec2 p, float t) {
	return wave(p, W0, 1.0, t) + wave(p, W1, 0.6, t) + wave(p, W2, 0.33, t) + wave(p, W3, 0.18, t);
}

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
	if (NORMAL.y > 0.5) {
		VERTEX.y += waves(wp.xz * 0.6, TIME).x * wave_height;
	}
}

void fragment() {
	vec2 p = wp.xz;
	vec3 w = waves(p, TIME) * 0.5 + waves(p * 2.7 + vec2(3.1, 7.4), TIME * 1.3) * 0.22;
	// riak kecil acak supaya pola sinus tidak terlihat berulang
	float n1 = vnoise(p * 4.0 + vec2(TIME * 0.35, TIME * 0.22));
	float n2 = vnoise(p * 4.0 + vec2(0.13, 0.0) + vec2(TIME * 0.35, TIME * 0.22));
	float n3 = vnoise(p * 4.0 + vec2(0.0, 0.13) + vec2(TIME * 0.35, TIME * 0.22));
	vec2 g = w.yz * ripple_strength + vec2(n2 - n1, n3 - n1) * 0.14;
	vec3 n_world = normalize(vec3(-g.x, 1.0, -g.y));
	vec3 n_view = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	// sisi samping mesh (tepi tebal air) tetap memakai normal geometri
	float top = step(0.5, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	NORMAL = mix(NORMAL, n_view, top);

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	float macro = vnoise(p * 0.18) * 0.65 + vnoise(p * 0.55) * 0.35;
	vec3 col = mix(deep_color, shallow_color, smoothstep(0.25, 0.85, macro));
	col = mix(col, sky_tint, clamp(fres * 0.6, 0.0, 0.6));

	// sisi tebal air (terlihat di sela batu tepi) dibuat lebih terang dan tembus supaya tidak jadi garis gelap
	ALBEDO = mix(shallow_color * 1.4, col, top);
	ALPHA = mix(0.4, clamp(mix(base_alpha, 0.98, fres), 0.0, 1.0), top);
	ROUGHNESS = 0.045;
	SPECULAR = 0.36;
	METALLIC = 0.0;
}
