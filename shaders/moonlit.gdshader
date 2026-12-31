shader_type spatial;
render_mode blend_add, unshaded, shadows_disabled, depth_draw_never;
// Лунный свет на ночных врагах: накладка (material_overlay), ярче к краям. Ставит 12z9d_calm_night.gd
uniform vec3 col : source_color = vec3(0.5, 0.75, 1.0);
uniform float k = 1.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	float up = 0.5 + 0.5 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;   // сверху светлее: свет с неба
	ALBEDO = col * k * (rim * (0.35 + 0.65 * up) + 0.025 + 0.075 * up) * (0.9 + 0.1 * sin(TIME * 1.7));
}
