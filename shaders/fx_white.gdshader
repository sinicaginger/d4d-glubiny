shader_type spatial;
// Побеждённый на миг белеет, прежде чем растаять: ложится поверх своего материала (material_overlay).
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, blend_mix;

uniform float k = 0.0;     // 0 — не видно, 1 — весь белый
uniform vec4 tint : source_color = vec4(0.72, 0.86, 1.0, 1.0);

void vertex() {
	POSITION = PROJECTION_MATRIX * vec4((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.998, 1.0);
}

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	ALBEDO = mix(tint.rgb, vec3(1.0), 0.6 + 0.4 * rim) * 1.5;
	ALPHA = clamp(k * (0.8 + 0.4 * rim), 0.0, 1.0);
}
