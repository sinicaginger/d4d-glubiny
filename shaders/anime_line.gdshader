shader_type spatial;
// Тонкая цветная линия вокруг гладких фигур: вывернутая сетка чуть шире самой фигуры, цвет — та же краска, только тёмная
render_mode cull_front, unshaded, shadows_disabled;
uniform vec4 pal[16] : source_color;
uniform float width = 1.3;           // толщина, точек экрана на высоту 1080
instance uniform vec4 mod = vec4(1.0);
varying flat int role;
void vertex() {
	role = int(UV2.x + 0.5);
	vec4 p = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 n = normalize((PROJECTION_MATRIX * vec4(MODELVIEW_NORMAL_MATRIX * NORMAL, 0.0)).xy + vec2(1e-6));
	// вблизи толще не становится, вдали не толще 4 мм
	float w = min(width / 540.0 * p.w, 0.0045 * PROJECTION_MATRIX[1][1]);
	p.xy += n * w * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0);
	p.z -= 0.00002 * p.w;
	POSITION = p;
}
void fragment() {
	ALBEDO = pal[role].rgb * vec3(0.22, 0.15, 0.17) * mod.rgb;
}
