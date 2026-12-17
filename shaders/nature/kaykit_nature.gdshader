shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Material alam terpadu untuk model KayKit (atlas gradien) + mesh fallback prosedural.
// Kelas material dibaca dari UV atlas KayKit:
//   v 0.00-0.25 = daun/rumput, v 0.25-0.50 = kulit kayu, v 0.50-0.75 = batu.
// Gradien vertikal di tiap pita atlas dipakai sebagai AO bawaan (atas terang, bawah gelap).
// Tekstur detail diproyeksikan triplanar di OBJECT SPACE (ikut bergerak bersama pohon trap,
// tidak "berenang" saat pohon jatuh / melompat).

uniform int force_class : hint_range(-1, 2) = -1; // -1 = otomatis dari UV
uniform sampler2D leaf_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_rough : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_rough : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;

uniform vec3 leaf_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 leaf_sun_tint : source_color = vec3(1.10, 1.04, 0.80);
uniform vec3 leaf_shade_tint : source_color = vec3(0.62, 0.78, 0.74);
uniform vec3 bark_tint : source_color = vec3(0.86, 0.78, 0.74);
uniform vec3 rock_tint : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 moss_color : source_color = vec3(0.36, 0.50, 0.18);
uniform float leaf_tex_scale = 0.85;   // pengulangan per meter
uniform float bark_tex_scale = 1.1;
uniform float rock_tex_scale = 0.45;
uniform float leaf_normal_strength = 1.0;
uniform float hue_variation : hint_range(0.0, 1.0) = 0.55;
uniform float translucency : hint_range(0.0, 1.0) = 0.42;
uniform float moss_amount : hint_range(0.0, 1.0) = 0.45;
uniform float atlas_ao_strength : hint_range(0.0, 1.0) = 0.55;
uniform float wind_strength = 0.06;    // ayunan maksimum (m) di puncak pohon setinggi wind_ref_height
uniform float wind_speed = 1.15;
uniform float wind_ref_height = 6.0;
uniform float flutter_strength = 0.012;
uniform float rim_strength = 0.22;

varying vec3 v_obj_pos;
varying vec3 v_obj_nrm;
varying flat float v_class;
varying float v_atlas_shade;
varying float v_seed;
varying mat3 v_obj_to_view;
varying float v_world_up;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	float cls = float(force_class);
	float band = UV.y * 4.0;
	float grad = fract(clamp(band, 0.0, 3.999));
	if (force_class < 0) {
		cls = floor(clamp(band, 0.0, 3.0));
		if (cls > 2.0) { cls = 2.0; }
	}
	v_class = cls;
	v_atlas_shade = 1.0 - grad;

	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 origin = MODEL_MATRIX[3].xyz;
	v_seed = hash21(origin.xz * 0.173 + vec2(origin.y * 0.31, 0.0));

	// Angin: lengkung halus seluruh pohon (batang + tajuk ikut, tidak terpisah) + getar daun kecil.
	// Amplitudo dibatasi beberapa cm supaya visual trap tetap sejajar hitbox.
	if (cls < 1.5) {
		float h = max(VERTEX.y * scale.y, 0.0);
		float bend = pow(h / wind_ref_height, 2.0);
		float ph = dot(origin.xz, vec2(0.21, 0.17));
		float sway = sin(TIME * wind_speed + ph) * 0.7 + sin(TIME * wind_speed * 2.3 + ph * 1.7) * 0.3;
		vec3 wind_dir = normalize(vec3(1.0, 0.0, 0.45));
		vec3 offs = wind_dir * sway * wind_strength * bend;
		if (cls < 0.5) {
			float fl = sin(TIME * 3.7 + dot(VERTEX, vec3(3.1, 2.3, 2.9)) + ph * 3.0);
			offs += NORMAL * fl * flutter_strength * clamp(h, 0.0, 1.0);
		}
		// offs dalam ruang dunia -> ubah ke ruang objek
		// basis model = rotasi * skala -> inverse = transpose / skala^2 (tanpa inverse(), aman D3D12)
		mat3 mb = mat3(MODEL_MATRIX);
		VERTEX += vec3(dot(mb[0], offs) / (scale.x * scale.x), dot(mb[1], offs) / (scale.y * scale.y), dot(mb[2], offs) / (scale.z * scale.z));
	}
	v_obj_pos = VERTEX * scale;
	v_obj_nrm = NORMAL;
	v_obj_to_view = MODELVIEW_NORMAL_MATRIX;
	v_world_up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

vec3 tri_weights(vec3 n, float sharp) {
	vec3 w = pow(abs(n), vec3(sharp));
	return w / max(w.x + w.y + w.z, 1e-4);
}

vec4 tri_sample(sampler2D tex, vec3 p, vec3 w) {
	vec4 x = texture(tex, p.zy);
	vec4 y = texture(tex, p.xz);
	vec4 z = texture(tex, p.xy);
	return x * w.x + y * w.y + z * w.z;
}

float tri_rough(sampler2D tex, vec3 p, vec3 w) {
	return texture(tex, p.zy).r * w.x + texture(tex, p.xz).r * w.y + texture(tex, p.xy).r * w.z;
}

// UDN triplanar normal blend (hasil dalam object space)
vec3 tri_normal(sampler2D tex, vec3 p, vec3 n, vec3 w, float strength) {
	vec3 tx = texture(tex, p.zy).xyz * 2.0 - 1.0;
	vec3 ty = texture(tex, p.xz).xyz * 2.0 - 1.0;
	vec3 tz = texture(tex, p.xy).xyz * 2.0 - 1.0;
	tx.xy *= strength; ty.xy *= strength; tz.xy *= strength;
	vec3 nx = vec3(n.x, tx.y + n.y, tx.x + n.z);
	vec3 ny = vec3(ty.x + n.x, n.y, ty.y + n.z);
	vec3 nz = vec3(tz.x + n.x, tz.y + n.y, n.z);
	return normalize(nx * w.x + ny * w.y + nz * w.z);
}

void fragment() {
	vec3 n = normalize(v_obj_nrm);
	vec3 p = v_obj_pos;
	float macro = texture(macro_noise, p.xz * 0.06 + p.y * 0.03 + v_seed).r;
	vec3 albedo;
	vec3 obj_n;
	float rough;
	float spec = 0.4;

	if (v_class < 0.5) {
		// ---------------- DAUN
		vec3 w = tri_weights(n, 3.0);
		vec3 lp = p * leaf_tex_scale + v_seed * 7.0;
		vec3 tex = tri_sample(leaf_albedo, lp, w).rgb;
		// variasi rona per pohon (seed dari posisi) + noise makro dalam tajuk
		float hv = (v_seed - 0.5) * hue_variation;
		vec3 var_tint = vec3(1.0 + hv * 0.35, 1.0 + hv * 0.05, 1.0 - hv * 0.55) * (0.94 + 0.12 * macro);
		float up = clamp(v_world_up * 0.5 + 0.5, 0.0, 1.0);
		vec3 sun_shade = mix(leaf_shade_tint, leaf_sun_tint, smoothstep(0.15, 0.95, up));
		float ao = mix(1.0, 0.55 + 0.45 * v_atlas_shade, atlas_ao_strength);
		albedo = tex * leaf_tint * var_tint * sun_shade * ao;
		obj_n = tri_normal(leaf_normal, lp, n, w, leaf_normal_strength);
		rough = tri_rough(leaf_rough, lp, w) * 0.9;
		spec = 0.32;
		BACKLIGHT = albedo * translucency * vec3(1.0, 0.95, 0.6);
	} else if (v_class < 1.5) {
		// ---------------- KULIT KAYU
		vec3 w = tri_weights(n, 4.0);
		vec3 bp = p * bark_tex_scale + vec3(v_seed * 3.0, 0.0, v_seed * 5.0);
		vec3 tex = tri_sample(bark_albedo, bp, w).rgb;
		float ao = mix(1.0, 0.6 + 0.4 * v_atlas_shade, atlas_ao_strength);
		// lumut tipis di pangkal batang
		float base_moss = (1.0 - smoothstep(0.0, 0.55, p.y)) * moss_amount * 0.6 * (0.6 + 0.4 * macro);
		albedo = mix(tex * bark_tint, moss_color * 0.8, base_moss) * ao;
		obj_n = tri_normal(bark_normal, bp, n, w, 1.25);
		rough = 0.86;
		spec = 0.3;
	} else {
		// ---------------- BATU
		vec3 w = tri_weights(n, 4.0);
		vec3 rp = p * rock_tex_scale + v_seed * 11.0;
		vec3 tex = tri_sample(rock_albedo, rp, w).rgb;
		float ao = mix(1.0, 0.65 + 0.35 * v_atlas_shade, atlas_ao_strength * 0.6);
		vec3 rn = tri_normal(rock_normal, rp, n, w, 1.2);
		float moss = smoothstep(0.55, 0.95, v_world_up + (macro - 0.5) * 0.6) * moss_amount;
		vec3 moss_tex = tri_sample(leaf_albedo, p * 2.2, w).rgb * vec3(0.95, 1.0, 0.8);
		albedo = mix(tex * rock_tint, moss_color * moss_tex * 2.2, moss) * ao;
		obj_n = rn;
		rough = mix(tri_rough(rock_rough, rp, w), 0.92, moss);
		spec = 0.35;
	}

	ALBEDO = albedo;
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL = normalize(v_obj_to_view * obj_n);
	// Rim lembut hangat supaya siluet tajuk terbaca dari kamera third-person
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = albedo * rim * rim_strength * vec3(1.0, 0.9, 0.7);
}
