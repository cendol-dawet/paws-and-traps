shader_type spatial;
// Pemandangan luar di balik jendela Zone 3. Dipasang di sisi dalam kotak (flip_faces) di luar bukaan:
// warna dibaca dari arah pandang kamera, jadi panorama tampak "jauh tak terhingga" seperti dilihat lewat jendela.
// use_panorama=false → gradien sore prosedural (fallback tanpa file).
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform bool use_panorama = false;
uniform float exposure = 1.0;
uniform float yaw_offset = 0.0; // putar panorama (0..1)
uniform float max_value = 6.0; // batasi matahari di HDR agar tidak meledak lewat glow
uniform vec3 zenith_col : source_color = vec3(0.55, 0.68, 0.86);
uniform vec3 horizon_col : source_color = vec3(1.0, 0.86, 0.66);
uniform vec3 ground_col : source_color = vec3(0.36, 0.44, 0.26);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 dir = normalize(world_pos - CAMERA_POSITION_WORLD);
	vec3 col;
	if (use_panorama) {
		float u = atan(dir.x, -dir.z) / 6.2831853 + 0.5 + yaw_offset;
		float v = acos(clamp(dir.y, -1.0, 1.0)) / 3.1415927;
		col = min(textureLod(panorama, vec2(fract(u), v), 0.0).rgb, vec3(max_value)) * exposure;
	} else {
		float h = dir.y;
		vec3 sky = mix(horizon_col, zenith_col, smoothstep(0.0, 0.55, h));
		vec3 grd = mix(horizon_col * 0.7, ground_col, smoothstep(0.0, 0.25, -h));
		col = (h >= 0.0 ? sky : grd) * exposure;
	}
	ALBEDO = col;
}
