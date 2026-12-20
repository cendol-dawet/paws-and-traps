shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Mata kucing: iris kuning-amber berserat radial, pupil vertikal (celah), cincin limbal gelap,
// lapisan kornea mengilap (clearcoat) + catchlight. Mesh = bola satuan (depan = -Z lokal).

uniform vec3 iris_outer : source_color = vec3(0.99, 0.82, 0.14);
uniform vec3 iris_inner : source_color = vec3(0.92, 0.52, 0.06);
uniform vec3 limbal : source_color = vec3(0.30, 0.20, 0.03);
uniform float pupil_width = 0.15;
uniform float glow = 0.4;

varying vec3 v_p;

void vertex() {
	v_p = VERTEX;
}

void fragment() {
	vec2 q = v_p.xy;
	float r = length(q);
	float ang = atan(q.y, q.x);
	float streak = mix(sin(ang * 23.0) * 0.5 + 0.5, sin(ang * 41.0 + 1.3) * 0.5 + 0.5, 0.5);
	vec3 iris = mix(iris_inner, iris_outer, smoothstep(0.08, 0.72, r));
	iris *= 0.84 + 0.28 * streak * smoothstep(0.12, 0.8, r);
	iris = mix(iris, limbal, smoothstep(0.80, 0.98, r));
	float half_w = pupil_width * sqrt(max(0.0, 1.0 - pow(q.y / 0.9, 2.0)));
	float pupil = (1.0 - smoothstep(half_w - 0.025, half_w + 0.025, abs(q.x))) * (1.0 - smoothstep(0.86, 0.92, abs(q.y)));
	vec3 col = mix(iris, vec3(0.004), pupil);
	float front = 1.0 - smoothstep(-0.25, 0.15, v_p.z);
	col = mix(vec3(0.02), col, front);
	ALBEDO = col;
	ROUGHNESS = 0.08;
	SPECULAR = 0.85;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
	float c1 = 1.0 - smoothstep(0.07, 0.115, length(q - vec2(-0.30, 0.36)));
	float c2 = 1.0 - smoothstep(0.025, 0.05, length(q - vec2(0.26, -0.30)));
	EMISSION = (iris * (1.0 - pupil) * glow * 0.35 + vec3(1.0, 0.98, 0.94) * (c1 * 1.7 + c2 * 0.8)) * front;
}
