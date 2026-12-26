shader_type spatial;
// Радуга: узкая дуга напротив солнца. Рисуется только сама полоса, без картинок, поэтому видеокарте почти ничего не стоит.
// Код — scripts/dungeon/07f9_rainbow.gd, настройки — config/day_cycle.tres → «Радуга».
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float power = 0.5;
uniform float second = 0.35;   // вторая, бледная дуга снаружи
varying float up;              // высота над глазами: у земли радуга тает

void vertex() {
	up = normalize((MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz).y;
}

float bump(float x, float c, float w) {
	float d = (x - c) / w;
	return exp(-d * d);
}

void fragment() {
	// UV.y: 0 — внутренний край (фиолетовый), 1 — внешний (красный); UV2.x: 1 — вторая дуга, цвета в ней наоборот
	float t = mix(UV.y, 1.0 - UV.y, UV2.x);
	vec3 c = vec3(bump(t, 0.76, 0.17) + 0.45 * bump(t, 0.13, 0.09), bump(t, 0.52, 0.17), bump(t, 0.26, 0.15));
	c *= smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.88, UV.y);
	ALBEDO = c * c * power * mix(1.0, second, UV2.x) * smoothstep(-0.02, 0.12, up);
}
