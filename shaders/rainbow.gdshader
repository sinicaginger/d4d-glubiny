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
uniform float glow = 1.0;       // 1 — чистый свет поверх неба, 0 — лежит краской (отдельно для обычных и своих цветов)
uniform float pale = 0.0;       // сколько белого в цветах
uniform vec3 sun_tint = vec3(1.0);
uniform vec3 fog = vec3(0.6);   // цвет дымки, уже с поправкой на яркость экрана
uniform float haze = 0.0;
uniform float ground = 0.12;    // на какой высоте (синус угла) дуга уже видна целиком
uniform float patchy = 0.0;     // неровность вдоль дуги
uniform float inner = 0.0;      // светлое небо внутри дуги
varying float up;              // высота над глазами: у земли радуга тает

void vertex() {
	up = normalize((MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz).y;
}

float bump(float x, float c, float w) {
	float d = (x - c) / w;
	return exp(-d * d);
}

float h1(float x) {
	return fract(sin(mod(x, 64.0) * 127.1) * 43758.5453);
}

float noise(float x) {
	float i = floor(x);
	float f = x - i;
	return mix(h1(i), h1(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	float low = smoothstep(-0.02, max(ground, 0.0), up);
	if (UV2.x > 1.5) {
		// сияние внутри: к дуге светлее, к середине сходит на нет
		ALPHA = 0.0;
		ALBEDO = sun_tint * low * inner * UV.y * UV.y * smoothstep(1.0, 0.86, UV.y) * power * 0.4;
	} else {
		// UV.y: 0 — внутренний край (фиолетовый), 1 — внешний (красный); UV2.x: 1 — вторая дуга, цвета в ней наоборот, 2 — сияние внутри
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
		c = mix(c, vec3(own ? 1.0 : 0.6), pale) * sun_tint;
		float e = max(edge, 0.001);
		float rim = smoothstep(0.0, e, UV.y) * smoothstep(1.0, 1.0 - e, UV.y);
		float a = rim * mix(1.0, second, UV2.x) * low;
		a *= mix(1.0, smoothstep(0.1, 0.85, noise(UV.x * 32.0 + UV2.x * 7.0) * 0.7 + noise(UV.x * 64.0 + 11.0) * 0.3), patchy);
		float far = haze * (1.0 - 0.6 * clamp(up * 2.0, 0.0, 1.0));   // у земли дымка гуще
		if (own) {
			// свои цвета ложатся краской, а не прибавляются к небу: иначе днём всё ушло бы в белый
			float k = clamp(a * cover, 0.0, 1.0);
			ALPHA = k * (1.0 - glow);
			ALBEDO = mix(c * light, fog, far) * k;
		} else {
			// настоящая радуга — чистый свет поверх неба; чем меньше glow, тем больше она краска: ярче неба уже не станет
			float k = clamp(a * cover, 0.0, 1.0);
			vec3 paint = mix(c / max(max(c.r, max(c.g, c.b)), 0.6) * light * 0.8, fog, far) * k;
			ALPHA = k * (1.0 - glow);
			ALBEDO = mix(paint, c * rim * a * power * (1.0 - far), glow);
		}
	}
}
