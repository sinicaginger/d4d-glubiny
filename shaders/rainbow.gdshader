shader_type spatial;
// Радуга: узкая дуга напротив солнца. Рисуется только сама полоса, без картинок, поэтому видеокарте почти ничего не стоит.
// Код — scripts/dungeon/07f9_rainbow.gd, настройки — config/day_cycle.tres → «Радуга».
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float power = 0.5;
uniform float second = 0.35;   // вторая, бледная дуга снаружи
uniform float edge = 0.12;     // мягкость краёв
uniform float saturation = 1.0;
uniform bool own = false;      // свои цвета полос, снаружи внутрь
uniform int stripes = 7;
uniform float cover = 0.6;      // свои цвета: насколько плотная дуга
uniform float light = 1.0;      // и какой яркости нужен цвет, чтобы на экране он вышел как выбран
uniform float sharp = 0.0;
uniform vec3 cols[7];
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
	c *= c;
	if (own) {
		float x = clamp((1.0 - t) * float(stripes) - 0.5, 0.0, float(stripes - 1));
		int i = min(int(x), stripes - 2);
		float h = 0.5 * (1.0 - sharp) + 0.02;
		c = mix(cols[i], cols[i + 1], smoothstep(0.5 - h, 0.5 + h, x - float(i)));
	}
	c = max(mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, saturation), vec3(0.0));
	float e = max(edge, 0.001);
	float rim = smoothstep(0.0, e, UV.y) * smoothstep(1.0, 1.0 - e, UV.y);
	float a = rim * mix(1.0, second, UV2.x) * smoothstep(-0.02, 0.12, up);
	if (own) {
		// свои цвета ложатся краской, а не прибавляются к небу: иначе днём всё ушло бы в белый
		ALPHA = clamp(a * cover, 0.0, 1.0);
		ALBEDO = c * light * ALPHA;
	} else {
		ALPHA = 0.0;   // настоящая радуга — чистый свет поверх неба
		ALBEDO = c * rim * a * power;
	}
}
