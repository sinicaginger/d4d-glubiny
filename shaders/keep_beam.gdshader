shader_type spatial;
// Столб дневного света из отдушины подземелья: плотнее вверху, тает к полу и к краям, внутри плывёт пыль.
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(0.62, 0.76, 1.0);
uniform float power = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	float down = mix(1.0, 0.12, smoothstep(0.0, 0.5, UV.y));
	float dust = 0.85 + 0.15 * sin(wp.y * 2.1 + TIME * 0.35 + wp.x * 1.7) * sin(wp.x * 3.0 - TIME * 0.22 + wp.z * 2.3);
	ALBEDO = tint * edge * down * dust * power * 0.22;
}
