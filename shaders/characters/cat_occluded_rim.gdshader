shader_type spatial;
// Fresnel rim light tembus: hanya bagian kucing yang TERTUTUP benda lain (semak, mobil, pagar)
// digambar sebagai garis tepi hangat, supaya siluet kucing hitam tetap terbaca. Bagian yang
// terlihat langsung tidak tersentuh (dibuang lewat perbandingan kedalaman).
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 rim_color : source_color = vec4(1.0, 0.7, 0.36, 1.0);
uniform float strength = 0.45;
// Jarak minimum penghalang di depan kucing (abaikan kucing menutupi dirinya sendiri)
uniform float min_gap = 1.1;

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float scene_z = -view.z / view.w;
	float frag_z = -VERTEX.z;
	float occluded = step(min_gap, frag_z - scene_z);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	ALBEDO = rim_color.rgb;
	// Isi tipis + tepi terang: terbaca sebagai garis siluet, bukan kucing kuning
	ALPHA = occluded * (0.06 + 0.94 * fres) * strength;
}
