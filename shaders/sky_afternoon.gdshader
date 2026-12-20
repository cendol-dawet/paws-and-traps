shader_type sky;
// Langit sore keemasan: gradien hangat, halo matahari rendah, awan lembut statis.
// Tidak memakai TIME supaya radiance map hanya dihitung ulang saat parameter berubah (murah).

uniform vec3 zenith_color : source_color = vec3(0.30, 0.50, 0.76);
uniform vec3 mid_color : source_color = vec3(0.58, 0.72, 0.86);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.84, 0.62);
uniform vec3 ground_color : source_color = vec3(0.42, 0.44, 0.30);
uniform vec3 sun_glow_color : source_color = vec3(1.0, 0.72, 0.40);
uniform vec3 cloud_lit_color : source_color = vec3(1.0, 0.93, 0.82);
uniform vec3 cloud_shade_color : source_color = vec3(0.78, 0.70, 0.74);
uniform float sun_disc_size = 0.9995;
uniform float sun_glow_power = 6.0;
uniform float sun_glow_strength = 0.55;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.46;
uniform float cloud_softness : hint_range(0.01, 0.5) = 0.22;
uniform float energy = 1.0;
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 sun_dir = LIGHT0_DIRECTION;
	float sun_dot = max(dot(d, sun_dir), 0.0);

	// Gradien langit 3 warna + sedikit kehangatan di sisi matahari
	float t_up = smoothstep(0.0, 0.55, h);
	vec3 sky = mix(horizon_color, mid_color, smoothstep(0.0, 0.22, h));
	sky = mix(sky, zenith_color, smoothstep(0.18, 0.85, h));
	float side_warm = pow(max(dot(normalize(vec3(d.x, 0.0, d.z) + 1e-4), normalize(vec3(sun_dir.x, 0.0, sun_dir.z) + 1e-4)), 0.0), 2.0);
	sky = mix(sky, horizon_color * vec3(1.02, 0.92, 0.82), (1.0 - t_up) * side_warm * 0.45);

	// Halo & cakram matahari
	float glow = pow(sun_dot, sun_glow_power) * sun_glow_strength + pow(sun_dot, 64.0) * 0.6;
	sky += sun_glow_color * glow;
	float disc = smoothstep(sun_disc_size, sun_disc_size + 0.0003, sun_dot);
	sky = mix(sky, vec3(1.0, 0.95, 0.82) * 6.0, disc * step(0.0, h));

	// Awan lembut (proyeksi bidang datar), terang di sisi matahari
	if (h > 0.0) {
		vec2 cuv = d.xz / (h + 0.18) * 0.22;
		float n = texture(cloud_noise, cuv).r * 0.65 + texture(cloud_noise, cuv * 2.7 + vec2(0.31, 0.17)).g * 0.35;
		float c = smoothstep(1.0 - cloud_coverage, 1.0 - cloud_coverage + cloud_softness, n);
		c *= smoothstep(0.0, 0.12, h) * (1.0 - smoothstep(0.55, 0.95, h) * 0.6);
		float lit = clamp(0.45 + 0.55 * pow(sun_dot, 3.0) + (n - 0.5) * 0.6, 0.0, 1.0);
		vec3 cc = mix(cloud_shade_color, cloud_lit_color, lit) + sun_glow_color * pow(sun_dot, 8.0) * 0.35;
		sky = mix(sky, cc, c * 0.85);
	}

	// Bawah horizon: tanah berkabut hangat
	vec3 below = mix(horizon_color * 0.92, ground_color, smoothstep(0.0, -0.35, h));
	sky = mix(below, sky, smoothstep(-0.02, 0.01, h));

	COLOR = sky * energy;
}
