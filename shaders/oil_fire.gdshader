shader_type spatial;
// языки пламени на мазуте: у каждого куста свой сдвиг (по месту), INSTANCE_CUSTOM не нужен
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying vec2 q;
varying float ph;
void vertex() {
	q = UV;
	ph = MODEL_MATRIX[3].x * 3.7 + MODEL_MATRIX[3].z * 5.3;
	VERTEX.x += sin(TIME * 7.0 + ph + UV.y * 3.0) * 0.12 * (1.0 - UV.y);
}
void fragment() {
	float y = 1.0 - q.y;
	float x = abs(q.x - 0.5) * 2.0;
	float n = 0.5 + 0.25 * sin(q.x * 14.0 + ph + TIME * 9.0) + 0.25 * sin(q.x * 23.0 - TIME * 13.0 + ph * 2.0);
	float f = smoothstep(0.0, 0.35, (1.0 - x * x) * (0.6 + 0.5 * n) - y);
	ALBEDO = mix(vec3(1.0, 0.25, 0.04), vec3(1.0, 0.8, 0.35), f * (1.0 - y)) * 1.5;
	ALPHA = clamp(f * 1.3, 0.0, 0.92);
}
