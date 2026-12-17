shader_type spatial;
render_mode cull_disabled;

uniform vec3 color_bottom : source_color = vec3(0.18, 0.353, 0.11); // #2E5A1C
uniform vec3 color_top : source_color = vec3(0.42, 0.639, 0.176);   // #6BA32D
uniform float wind_speed : hint_range(0.5, 6.0) = 2.6;
uniform float wind_strength : hint_range(0.0, 0.35) = 0.14;
uniform float blade_height : hint_range(0.1, 1.5) = 0.46;

varying float v_height;

void vertex() {
	float h = clamp((VERTEX.y + blade_height * 0.5) / blade_height, 0.0, 1.0);
	v_height = h;

	vec3 world_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float wave = sin(TIME * wind_speed + world_pos.x * 1.4 + world_pos.z * 1.4);
	float gust = wave + 0.3 * sin(TIME * (wind_speed * 1.65) + world_pos.x * 0.9 - world_pos.z * 1.1);

	float uv_mask = h * h;
	VERTEX.x += gust * wind_strength * uv_mask;
	VERTEX.z += cos(TIME * (wind_speed * 0.85) + world_pos.z * 1.2) * (wind_strength * 0.55) * uv_mask;

	// Normal menghadap ke atas agar tidak silau putih terkena matahari sore
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = mix(color_bottom, color_top, v_height);
	ROUGHNESS = 0.86;
	SPECULAR = 0.12;
}
