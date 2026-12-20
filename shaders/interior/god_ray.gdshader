shader_type spatial;
// Berkas cahaya palsu (preset FALLBACK) berupa kotak memanjang searah sinar matahari.
// Additive, tanpa depth write; memudar di tepi penampang dan di kedua ujung (posisi vertex lokal).
// Sumbu lokal: X/Y = penampang (half_size), -Z = arah sinar, panjang = beam_length.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.86, 0.62);
uniform float intensity = 0.12;
uniform vec2 half_size = vec2(2.0, 1.5);
uniform float beam_length = 10.0;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec2 e = 1.0 - abs(lp.xy) / half_size;
	float edge = smoothstep(0.0, 0.45, e.x) * smoothstep(0.0, 0.45, e.y);
	// BoxMesh terpusat: lp.z = +L/2 di jendela (t = 0), -L/2 di lantai (t = 1)
	float t = clamp(0.5 - lp.z / beam_length, 0.0, 1.0);
	float along = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.55, 1.0, t));
	// Lebih tipis saat dilihat menyamping ke permukaan (mengurangi sambungan sisi kotak)
	float facing = abs(dot(NORMAL, VIEW));
	ALBEDO = tint * intensity * edge * along * mix(0.35, 1.0, facing);
}
