shader_type spatial;
// Луч над корнем кошмара (scripts/dungeon/12z2b_night_root.gd): внизу плотный, к небу и к краям тает, внутри медленно плывут пряди. Тумана не боится: виден издалека.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(0.8, 0.66, 1.0);
uniform float power = 1.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float up = 1.0 - UV.y;
	float body = pow(1.0 - up, 1.7) * smoothstep(0.0, 0.03, up);
	float a = atan(lp.x, lp.z);
	float strand = 0.72 + 0.28 * sin(a * 3.0 + lp.y * 0.22 - TIME * 0.7) * sin(a * 2.0 - lp.y * 0.13 + TIME * 0.4);
	ALBEDO = tint * edge * body * strand * power;
}
