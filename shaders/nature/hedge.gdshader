shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Pagar semak: BoxMesh bersubdivisi dibulatkan di vertex shader (sudut & tepi atas membulat,
// pangkal tetap rata di tanah) lalu diberi gumpalan organik kecil. Collision TIDAK berubah:
// pembulatan hanya mengecilkan sudut, gumpalan keluar maksimal beberapa cm.

uniform sampler2D leaf_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 top_tint : source_color = vec3(1.12, 1.06, 0.80);
uniform vec3 bottom_tint : source_color = vec3(0.55, 0.66, 0.60);
uniform float tile_size = 1.15;
uniform float round_radius = 0.32;
uniform float lump_amount = 0.11;
uniform float lump_scale = 0.55;
uniform float translucency : hint_range(0.0, 1.0) = 0.25;
uniform float normal_strength = 1.2;
instance uniform vec3 half_size = vec3(1.0, 1.0, 1.0);

varying vec3 v_world;
varying vec3 v_wn;
varying float v_hrel;

void vertex() {
	vec3 h = half_size;
	float r = min(round_radius, min(h.x, min(h.y, h.z)) * 0.9);
	vec3 p = VERTEX;
	vec3 inner = vec3(clamp(p.x, -h.x + r, h.x - r), min(p.y, h.y - r), clamp(p.z, -h.z + r, h.z - r));
	vec3 dir = p - inner;
	float dl = length(dir);
	vec3 rn = dl > 1e-4 ? dir / dl : NORMAL;
	vec3 rp = dl > 1e-4 ? inner + rn * r : p;
	// gumpalan organik (dihitung dari posisi -> identik untuk vertex duplikat di tepi)
	vec3 wp = (MODEL_MATRIX * vec4(rp, 1.0)).xyz;
	float n1 = textureLod(macro_noise, wp.xz * lump_scale * 0.25 + wp.y * 0.13, 0.0).g;
	float n2 = textureLod(macro_noise, vec2(wp.x + wp.z, wp.y) * lump_scale * 0.6, 0.0).r;
	float lump = (n1 * 0.6 + n2 * 0.4 - 0.5) * 2.0;
	float ground_lock = smoothstep(0.0, 0.35, p.y + h.y);
	rp += rn * lump * lump_amount * ground_lock;
	VERTEX = rp;
	NORMAL = rn;
	v_world = (MODEL_MATRIX * vec4(rp, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * rn);
	v_hrel = clamp((p.y + h.y) / max(h.y * 2.0, 0.01), 0.0, 1.0);
}

vec3 udn(vec3 t, vec3 n, int axis) {
	t = t * 2.0 - 1.0;
	t.xy *= normal_strength;
	if (axis == 0) { return vec3(n.x, t.y + n.y, t.x + n.z); }
	if (axis == 1) { return vec3(t.x + n.x, n.y, t.y + n.z); }
	return vec3(t.x + n.x, t.y + n.y, n.z);
}

void fragment() {
	vec3 n = normalize(v_wn);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = v_world / tile_size;
	vec2 px = p.zy; vec2 py = p.xz; vec2 pz = p.xy;
	vec3 col = texture(leaf_albedo, px).rgb * w.x + texture(leaf_albedo, py).rgb * w.y + texture(leaf_albedo, pz).rgb * w.z;
	vec3 nm = normalize(udn(texture(leaf_normal, px).xyz, n, 0) * w.x + udn(texture(leaf_normal, py).xyz, n, 1) * w.y + udn(texture(leaf_normal, pz).xyz, n, 2) * w.z);
	vec3 m = texture(macro_noise, v_world.xz * 0.07 + v_world.y * 0.05).rgb;
	vec3 vt = mix(bottom_tint, vec3(1.0), smoothstep(0.0, 0.75, v_hrel));
	vt = mix(vt, top_tint, smoothstep(0.55, 0.95, n.y) * 0.8);
	col *= tint * vt * (0.9 + 0.2 * m.r);
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(nm, 0.0)).xyz);
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	BACKLIGHT = col * translucency;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = col * rim * 0.12;
}
