shader_type spatial;
// Блеск на вершине утёса: четырёхлучевая звезда всегда лицом к камере, виден сквозь дымку и издалека не мельчает.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.84, 0.45);
void vertex() {
	vec3 o = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float s = max(3.5, length(o) * 0.16);
	POSITION = PROJECTION_MATRIX * vec4(o + vec3(VERTEX.xy * s, 0.0), 1.0);
}
void fragment() {
	vec2 p = (UV * 2.0 - 1.0);
	float beat = 0.55 + 0.45 * pow(0.5 + 0.5 * sin(TIME * 1.7), 2.0);
	p /= mix(0.6, 1.0, beat);
	float in_ = smoothstep(1.0, 0.7, length(p));
	float rays = 0.02 / (abs(p.x * p.y) * 5.0 + 0.02) * pow(max(0.0, 1.0 - length(p)), 1.6);
	float core = pow(max(0.0, 1.0 - length(p) * 2.6), 2.0);
	ALBEDO = (tint * rays * 1.6 + vec3(1.0, 0.97, 0.88) * core * 1.8) * in_ * beat;
}
