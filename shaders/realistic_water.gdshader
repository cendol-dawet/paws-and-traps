shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 shallow_color : source_color = vec4(0.20, 0.68, 0.74, 0.74);
uniform vec4 deep_color : source_color = vec4(0.07, 0.38, 0.52, 0.88);
uniform vec3 foam_color : source_color = vec3(0.92, 0.97, 0.99);
uniform float wave_speed : hint_range(0.1, 3.0) = 0.85;
uniform float wave_scale : hint_range(1.0, 16.0) = 6.2;
uniform float wave_height : hint_range(0.0, 0.08) = 0.02;

varying vec2 v_uv;

float ripple(vec2 p, float t) {
	float w1 = sin(p.x * wave_scale + t * wave_speed * 2.1) * cos(p.y * wave_scale * 0.9 - t * wave_speed * 1.7);
	float w2 = sin((p.x - p.y) * wave_scale * 1.45 + t * wave_speed * 2.5);
	return (w1 + w2 * 0.55) * 0.5;
}

void vertex() {
	v_uv = UV;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float r = ripple(wp.xz * 0.4, TIME);
	VERTEX.y += r * wave_height;
}

void fragment() {
	vec2 uv1 = v_uv * 2.8 + vec2(TIME * 0.055, TIME * 0.036);
	vec2 uv2 = v_uv * 3.4 + vec2(-TIME * 0.044, TIME * 0.048);
	float r1 = ripple(uv1, TIME);
	float r2 = ripple(uv2, TIME * 1.2);
	float combined = clamp((r1 + r2) * 0.5 + 0.5, 0.0, 1.0);

	// Transparansi kedalaman & buih putih tipis di tepian batu
	float edge = clamp(length(v_uv - vec2(0.5)) * 2.0, 0.0, 1.0);
	vec4 col = mix(deep_color, shallow_color, clamp(edge * 0.52 + combined * 0.48, 0.0, 1.0));
	float edge_foam = smoothstep(0.84, 0.98, edge + r1 * 0.06) * 0.62;
	float sparkle = smoothstep(0.78, 0.95, combined) * 0.24;

	ALBEDO = mix(col.rgb + vec3(sparkle * 0.9, sparkle * 0.95, sparkle), foam_color, edge_foam);
	ALPHA = clamp(col.a + edge_foam * 0.25, 0.0, 0.96);
	ROUGHNESS = 0.08;
	SPECULAR = 0.85;
	METALLIC = 0.05;
	NORMAL_MAP = vec3(0.5 + r1 * 0.11, 0.5 + r2 * 0.11, 1.0);
}
