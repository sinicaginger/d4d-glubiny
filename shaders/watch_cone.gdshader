shader_type spatial;
// Луч наблюдателя на земле (12e2_captured.gd): цвет — насколько он встревожен, яркая часть — сколько успел разглядеть.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.7, 0.95, 1.0);
uniform float fill = 0.0;
uniform float far_m = 11.0;
varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float r = length(lp.xz) / far_m;
	float a = 0.3 * (1.0 - r * 0.65) + 0.45 * smoothstep(0.96, 0.99, r) + 0.12 * (0.5 + 0.5 * sin(r * 40.0 - TIME * 5.0));
	a += 0.35 * (1.0 - step(fill, r));
	ALBEDO = tint;
	ALPHA = clamp(a, 0.0, 1.0) * 0.75;
}
