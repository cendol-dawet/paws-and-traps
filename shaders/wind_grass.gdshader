shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, world_vertex_coords;
// Helai rumput instanced (MultiMesh). UV.y: 0 = pangkal, 1 = ujung. UV.x: melintang helai.
// COLOR.r = acak per helai, COLOR.g = variasi kering/segar.
// world_vertex_coords: angin dihitung langsung di ruang dunia (tanpa inverse matrix; aman di D3D12).
// Helai mengecil masuk tanah di kejauhan sehingga tidak ada popping saat chunk di-cull.

uniform vec3 color_bottom : source_color = vec3(0.13, 0.24, 0.07);
uniform vec3 color_top : source_color = vec3(0.47, 0.68, 0.22);
uniform vec3 color_dry : source_color = vec3(0.70, 0.66, 0.30);
uniform vec3 color_tip_sun : source_color = vec3(0.80, 0.84, 0.36);
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform float macro_scale = 0.045;
uniform float dry_amount : hint_range(0.0, 1.0) = 0.22;
uniform float wind_speed : hint_range(0.2, 6.0) = 1.7;
uniform float wind_strength : hint_range(0.0, 0.5) = 0.10;
uniform float fade_start = 22.0;
uniform float fade_end = 34.0;
uniform float translucency : hint_range(0.0, 1.0) = 0.45;

varying float v_t;
varying float v_rand;
varying float v_dry;
varying float v_uvx;
varying vec3 v_world;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float t = UV.y;
	v_t = t;
	v_rand = fract(COLOR.r + fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453) * 0.5);
	v_dry = COLOR.g;
	v_uvx = UV.x;

	// Mengecil ke tanah di kejauhan (VERTEX sudah di ruang dunia)
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float d = distance(cam.xz, origin.xz);
	float keep = 1.0 - smoothstep(fade_start, fade_end, d);
	VERTEX.y = mix(origin.y, VERTEX.y, keep);

	// Hembusan angin menjalar + getar kecil per helai
	float gust = sin(TIME * wind_speed + VERTEX.x * 0.35 + VERTEX.z * 0.22) * 0.6
		+ sin(TIME * wind_speed * 2.3 + VERTEX.x * 1.3 - VERTEX.z * 0.9 + v_rand * 6.0) * 0.4;
	float bend = t * t * keep;
	vec3 wdir = normalize(vec3(1.0, 0.0, 0.45));
	VERTEX += wdir * gust * wind_strength * bend;
	VERTEX.y -= abs(gust) * wind_strength * 0.25 * bend;
	v_world = VERTEX;
	// Normal condong ke atas agar padang rumput ber-shading lembut, tidak silau
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.62));
}

void fragment() {
	float macro = texture(macro_noise, v_world.xz * macro_scale).r;
	float macro2 = texture(macro_noise, v_world.xz * macro_scale * 3.1).g;
	float dry = clamp(v_dry * dry_amount * 2.0 + (macro - 0.55) * 0.8, 0.0, 1.0);
	vec3 top = mix(color_top, color_dry, dry);
	top = mix(top, color_tip_sun, smoothstep(0.75, 1.0, v_t) * 0.35);
	vec3 col = mix(color_bottom, top, pow(v_t, 0.75));
	col *= 0.86 + 0.28 * v_rand;
	col *= 0.92 + 0.16 * macro2;
	// tulang helai lebih terang di tengah
	float mid = 1.0 - abs(v_uvx * 2.0 - 1.0);
	col *= 0.9 + 0.14 * mid;
	// pangkal lebih gelap (AO palsu, tanpa output AO terpisah)
	col *= mix(0.55, 1.0, smoothstep(0.0, 0.55, v_t));
	ALBEDO = col;
	ROUGHNESS = 0.78;
	SPECULAR = 0.28;
	BACKLIGHT = col * translucency;
}
