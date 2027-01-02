shader_type spatial;
// Флаг на поляне топотунов: полотнище и две ленты вьются на ветру. Сетка лежит вдоль X от древка, по ветру (scripts/birds/field_look.gd).
// UV — картинка; UV2.x — сколько метров от древка, UV2.y — длина полотнища или ленты; COLOR.a = 0 — лента, её цвет в вершинах
#include "res://shaders/sun_cast.gdshaderinc"
render_mode cull_disabled, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 dye = vec3(1.0);       // синий цвет вида птиц
uniform float wind = 1.0;
varying vec3 dark;

// куда ушла ткань: x — вдоль, h — высота на полотнище, s — доля длины, ph — у каждого флага своё
vec3 wave(float x, float h, float s, float len, float ph) {
	float gust = 0.55 + 0.3 * sin(TIME * 0.5 + ph) + 0.15 * sin(TIME * 1.3 + ph * 2.0);      // порывы
	float t = TIME * (3.1 + 0.6 * wind);
	float side = sin(x * 2.7 - t + h * 0.9 + ph) * 0.17 + sin(x * 5.3 - t * 1.7 + h * 1.7 + ph) * 0.06 + sin(TIME * 0.45 + ph) * 0.22 * s;
	float drop = (1.0 - gust * 0.75) * 0.34 * s * s * len + sin(x * 2.1 - t * 0.8 + ph) * 0.05 * s;
	return vec3(-0.05 * s * s * len * (1.2 - gust), -drop, side * smoothstep(0.0, 0.8, s) * (0.5 + 0.6 * gust)) * vec3(1.0, wind * 0.5 + 0.5, wind);
}

void vertex() {
	float ph = MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.23 + (1.0 - COLOR.a) * COLOR.r * 5.0;
	float s = UV2.x / UV2.y;
	vec3 a = wave(UV2.x, VERTEX.y, s, UV2.y, ph);
	vec3 b = wave(UV2.x + 0.05, VERTEX.y, s + 0.05 / UV2.y, UV2.y, ph);
	vec3 c = wave(UV2.x, VERTEX.y + 0.05, s, UV2.y, ph);
	NORMAL = normalize(cross(vec3(0.05, 0.0, 0.0) + b - a, vec3(0.0, 0.05, 0.0) + c - a));
	VERTEX += a;
}

void fragment() {
	vec4 q = texture(tex, UV);
	if (COLOR.a > 0.5) {
		ALPHA = q.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		q.rgb *= mix(vec3(1.0), dye, smoothstep(0.0, 0.25, q.b - q.r));
	} else {
		q.rgb = pow(COLOR.rgb, vec3(2.2));
		ALPHA = 1.0;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = min(q.rgb, vec3(1.0)) * 0.92;
	EMISSION = ALBEDO * 0.05;
	dark = mix(vec3(0.55, 0.50, 0.80), sqrt(max(q.rgb, vec3(0.0))) * vec3(0.9, 0.72, 0.9), 0.6);
	ROUGHNESS = 1.0;
	LIGHT_VERTEX = VERTEX + cast_step(VIEW_MATRIX, 0.6, 1.0);
}

void light() {
	vec3 sunny = LIGHT_COLOR * cast_left(ATTENUATION, LIGHT, VIEW_MATRIX, LIGHT_IS_DIRECTIONAL);
	float d = dot(NORMAL, LIGHT);
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	float v = smoothstep(-0.08, 0.14, d) * a;
	float through = smoothstep(0.1, 0.8, -d) * a * 0.45;      // солнце просвечивает ткань
	DIFFUSE_LIGHT += sunny / PI * mix(dark * (LIGHT_IS_DIRECTIONAL ? 0.66 : 0.0), vec3(0.95), max(v, through)) * 0.86;
}
