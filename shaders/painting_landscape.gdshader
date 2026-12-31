shader_type spatial;
// Lukisan minyak lanskap prosedural untuk bingkai dinding Zone 3: langit gradien, matahari
// berpendar, tiga lapis bukit berfbm, dan sapuan kuas halus. Palet dari uniform per lukisan.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 sky_top : source_color = vec3(0.45, 0.6, 0.72);
uniform vec3 sky_low : source_color = vec3(0.92, 0.8, 0.62);
uniform vec3 hill_far : source_color = vec3(0.5, 0.58, 0.6);
uniform vec3 hill_mid : source_color = vec3(0.4, 0.5, 0.32);
uniform vec3 hill_near : source_color = vec3(0.26, 0.34, 0.18);
uniform vec2 sun_pos = vec2(0.7, 0.32);
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	// Sapuan kuas: distorsi halus searah horizontal
	float stroke = fbm(vec2(uv.x * 7.0 + seed, uv.y * 38.0));
	vec2 suv = uv + vec2(0.0, (stroke - 0.5) * 0.012);
	vec3 col = mix(sky_top, sky_low, smoothstep(0.0, 0.62, suv.y));
	float sun = length((suv - sun_pos) * vec2(1.4, 1.0));
	col = mix(col, vec3(1.0, 0.9, 0.66), smoothstep(0.09, 0.05, sun));
	col += vec3(0.25, 0.16, 0.05) * smoothstep(0.35, 0.0, sun) * 0.5;
	// Awan tipis
	float cloud = smoothstep(0.55, 0.8, fbm(vec2(suv.x * 3.0 + seed, suv.y * 9.0)));
	col = mix(col, vec3(0.97, 0.92, 0.84), cloud * (1.0 - smoothstep(0.2, 0.5, suv.y)) * 0.6);
	// Bukit berlapis (y ke bawah = depan)
	float h1 = 0.5 + (fbm(vec2(suv.x * 2.2 + seed, 1.0)) - 0.5) * 0.22;
	float h2 = 0.62 + (fbm(vec2(suv.x * 3.1 + seed * 2.0, 5.0)) - 0.5) * 0.2;
	float h3 = 0.78 + (fbm(vec2(suv.x * 4.0 + seed * 3.0, 9.0)) - 0.5) * 0.16;
	col = mix(col, hill_far, smoothstep(h1 - 0.004, h1 + 0.004, suv.y));
	col = mix(col, hill_mid * (0.9 + 0.2 * fbm(suv * 14.0)), smoothstep(h2 - 0.004, h2 + 0.004, suv.y));
	col = mix(col, hill_near * (0.85 + 0.3 * fbm(suv * 20.0 + seed)), smoothstep(h3 - 0.004, h3 + 0.004, suv.y));
	// Tekstur kanvas & varnis tua
	float canvas = noise(uv * vec2(420.0, 300.0)) * 0.06;
	col = col * (0.94 + canvas) * vec3(1.0, 0.97, 0.9);
	ALBEDO = col;
	ROUGHNESS = 0.55 + stroke * 0.2;
	SPECULAR = 0.35;
	NORMAL_MAP = vec3(0.5 + (stroke - 0.5) * 0.25, 0.5 + (noise(uv * vec2(60.0, 220.0)) - 0.5) * 0.2, 1.0);
}
