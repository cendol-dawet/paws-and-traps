shader_type spatial;
// Bayangan kucing "decal layar": kubus proyeksi searah matahari. Tiap piksel di dalam kubus membaca kedalaman layar,
// merekonstruksi posisi dunia permukaan, memproyeksikannya ke ruang matahari, lalu mengambil alfa siluet kucing
// (SubViewport ortografik dari arah matahari). Mengikuti permukaan apa pun (aspal, kap mobil, tembok). Visual saja.
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, blend_mix, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D silhouette : filter_linear;
uniform vec4 ax_u;   // uv.x = dot(p, ax_u.xyz) + ax_u.w
uniform vec4 ax_v;   // uv.y
uniform vec4 ax_d;   // kedalaman 0..1 sepanjang sinar
uniform vec3 tint : source_color = vec3(0.04, 0.03, 0.05);
uniform float strength = 0.5;
uniform vec3 cat_center;
uniform float feet_y;
uniform float texel = 0.00625;

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, d);
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view.xyz /= view.w;
	vec3 w = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	vec3 s = vec3(dot(w, ax_u.xyz) + ax_u.w, dot(w, ax_v.xyz) + ax_v.w, dot(w, ax_d.xyz) + ax_d.w);
	if (s.x < 0.0 || s.x > 1.0 || s.y < 0.0 || s.y > 1.0 || s.z < 0.0 || s.z > 1.0) {
		discard;
	}
	// badan kucing sendiri tidak menerima (hanya permukaan di bawah telapak / di luar badan)
	if (distance(w, cat_center) < 0.3 && w.y > feet_y + 0.05) {
		discard;
	}
	float a = 0.0;
	a += texture(silhouette, s.xy).a * 0.4;
	a += texture(silhouette, s.xy + vec2(texel, 0.0)).a * 0.15;
	a += texture(silhouette, s.xy - vec2(texel, 0.0)).a * 0.15;
	a += texture(silhouette, s.xy + vec2(0.0, texel)).a * 0.15;
	a += texture(silhouette, s.xy - vec2(0.0, texel)).a * 0.15;
	// memudar di ujung jauh sinar (bayangan panjang melemah)
	float fade = 1.0 - smoothstep(0.55, 1.0, s.z);
	ALBEDO = tint;
	ALPHA = clamp(a, 0.0, 1.0) * strength * fade;
}
