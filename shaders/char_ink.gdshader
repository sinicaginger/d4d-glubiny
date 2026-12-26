shader_type spatial;
// Обводка персонажей: вывернутая копия фигуры, раздутая на width метров, — из-за края выглядывает тёмная кромка.
// Толщина в метрах мира: масштаб самой фигуры (рост существа, приседание, вещь в «пикселях») её не меняет.
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 color : source_color = vec4(0.02, 0.018, 0.02, 1.0);
uniform float width = 0.012;

void vertex() {
	vec3 k = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	VERTEX += NORMAL * width / max(k, vec3(0.0001));
}

void fragment() {
	ALBEDO = color.rgb;
}
