shader_type spatial;
// Аниме-вещи героя (AnimeGear): та же рисовка, что у героя из файла (vrm_toon), плюс металл с нарисованным отражением неба и земли.
// Цвет вершины — тень в углублениях; его прозрачность 0 — место светится само. Маска: R — ткань, G — блеск, B — металл.
render_mode cull_disabled, specular_disabled;
#include "res://shaders/sun_cast.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D mask : filter_linear_mipmap_anisotropic, hint_default_black;
uniform vec4 steel : source_color = vec4(1.0);      // оттенок стали (редкость вещи)
uniform vec4 dye : source_color = vec4(0.0);         // краска вещи (зелье, светящаяся палочка); прозрачность 0 — своя
uniform float soft = 0.06;
uniform float rim = 0.35;
uniform float border = 1.0;         // светлый край со стороны солнца: у широких складок плаща слабее
uniform float lift = 0.06;
uniform int look = 0;               // тот же выбор, что у героя: 0 как было, 1 аниме, 2 рисованный свет, 3 студийный глянец
instance uniform vec4 mod = vec4(1.0);
instance uniform float glow = 0.0;

varying vec2 gloss;
varying vec3 dark;                  // тень своей краской: во сколько раз темнее и куда уходит цвет
varying float fold;                 // нарисованные складки: по ним рвётся граница тени
varying float deep;                 // углубления: в них тень ложится раньше

void fragment() {
	vec3 t = texture(tex, UV).rgb;
	vec3 k = texture(mask, UV).rgb;
	gloss = k.gb;
	if (dye.a > 0.5 && k.r > 0.8) {      // светлота остаётся с картинки: блики белые, тени темнее краски
		float br = max(t.r, max(t.g, t.b));
		float lo = min(t.r, min(t.g, t.b));
		t = mix(dye.rgb * clamp(br * 1.15, 0.0, 1.2), vec3(1.0), smoothstep(0.80, 0.97, lo) * 0.8);
	}
	float sat = max(t.r, max(t.g, t.b)) - min(t.r, min(t.g, t.b));
	float iron = k.b * (1.0 - smoothstep(0.16, 0.34, sat));
	t *= mix(vec3(1.0), steel.rgb, iron);
	float ao = COLOR.r;
	deep = 1.0 - smoothstep(0.25, 0.90, ao);
	if (look == 0) {
		t *= mix(vec3(0.42, 0.34, 0.46), vec3(1.0), smoothstep(0.15, 0.95, ao));
	} else {
		vec3 own = t / max(max(t.r, max(t.g, t.b)), 0.02);
		dark = mix(vec3(0.66, 0.54, 0.76), own * vec3(0.86, 0.62, 0.78), 0.55 * smoothstep(0.08, 0.4, sat));
		// швы и щели: тонкая тёмная черта своей краской вместо серого налёта
		t *= mix(vec3(1.0), dark * 0.62, look == 1 ? smoothstep(0.52, 0.64, deep) : smoothstep(0.2, 1.0, deep));
		// складки с картинки: средние пятна светлее и темнее общего цвета
		vec3 mid = textureLod(tex, UV, 2.5).rgb;
		vec3 wide = textureLod(tex, UV, 6.0).rgb;
		fold = clamp(dot(mid - wide, vec3(0.3, 0.59, 0.11)) / (dot(wide, vec3(0.3, 0.59, 0.11)) + 0.06), -0.5, 0.5) * (1.0 - k.b);
		float high = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
		t *= mix(mix(vec3(0.80, 0.76, 0.96), vec3(1.05, 1.02, 0.96), smoothstep(-0.55, 0.65, high)), vec3(1.0), k.b * 0.7);      // низ прохладнее, верх теплее
		if (look == 1) {
			t = mix(t, t * clamp(dot(wide, vec3(0.34)) / max(dot(mid, vec3(0.34)), 0.02), 0.7, 1.4), 0.55 * (1.0 - k.b) * (1.0 - smoothstep(0.35, 0.5, abs(fold))));      // пятна ровнее: их рисует тень
			t = clamp(mix(vec3(dot(t, vec3(0.3, 0.59, 0.11))), t, 1.16), 0.0, 1.0);
		} else if (look == 2) {
			vec3 blur = textureLod(tex, UV, 4.5).rgb;
			t = clamp(t + (texture(tex, UV).rgb - blur) * 0.5, 0.0, 1.0);
			t *= mix(mix(vec3(0.60, 0.48, 0.66), vec3(1.0), 0.25), vec3(1.0), smoothstep(0.05, 0.75, abs(dot(normalize(NORMAL), VIEW))));
		}
	}
	vec3 n = normalize(NORMAL);
	// отражение: небо сверху, тёмная полоса у горизонта, тёплая земля снизу
	vec3 r = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz);
	float up = r.y;
	vec3 env = mix(vec3(0.62, 0.55, 0.50), vec3(0.30, 0.30, 0.38), smoothstep(-0.60, -0.08, up));
	env = mix(env, vec3(1.14, 1.12, 1.10), smoothstep(-0.03, 0.12, up));
	env = mix(env, vec3(0.70, 0.75, 0.86), smoothstep(0.25, 0.90, up));
	if (look == 1) {        // металл плоскими полосами с чёткой границей
		env = mix(vec3(0.62, 0.54, 0.58), vec3(0.36, 0.35, 0.48), smoothstep(-0.36, -0.32, up));
		env = mix(env, vec3(0.98, 0.97, 0.97), smoothstep(0.00, 0.03, up));
		env = mix(env, vec3(0.66, 0.73, 0.90), smoothstep(0.42, 0.46, up));
	}
	t *= mix(vec3(1.0), env * 1.10, k.b * 0.85);
	ALBEDO = t * mod.rgb * 0.86;
	float fr = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	EMISSION = ALBEDO * (lift + glow) + ALBEDO * smoothstep(0.35, 0.6, fr) * rim * mix(0.5, 0.9, k.b) * (look == 0 ? 1.0 : 0.3) + t * (1.0 - COLOR.a) * 0.9;
	ROUGHNESS = 1.0;
	LIGHT_VERTEX = VERTEX + cast_step(VIEW_MATRIX, 0.7, 1.9);
}

void light() {
	vec3 sunny = LIGHT_COLOR * cast_left(ATTENUATION, LIGHT, VIEW_MATRIX, LIGHT_IS_DIRECTIONAL);
	float d = dot(NORMAL, LIGHT);
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	if (look > 0) {
		float sun = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.0;
		float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float hh = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
		vec3 sh = dark * sun * 0.60;
		float dd = d - deep * 0.35 + fold * (look == 1 ? 0.8 : 0.5);
		vec3 q;
		float lit;
		if (look == 1) {            // чёткая граница, тёплая кромка и второй, самый светлый тон
			lit = smoothstep(-0.02, 0.02, dd - 0.24) * a;
			q = mix(sh * 0.95, vec3(0.92), lit) + vec3(0.12) * (1.0 - gloss.y) * smoothstep(-0.03, 0.03, dd - 0.70) * a;
			q += vec3(0.30, 0.07, 0.05) * 0.45 * smoothstep(-0.07, 0.0, dd - 0.24) * (1.0 - smoothstep(0.0, 0.08, dd - 0.24)) * a;
		} else if (look == 2) {     // мягкая граница с тёплой каймой
			lit = smoothstep(-0.12, 0.55, dd) * a;
			q = mix(sh, vec3(1.0), lit) + vec3(0.20, 0.04, 0.08) * 3.0 * lit * (1.0 - lit) + vec3(0.10, 0.07, 0.02) * smoothstep(0.55, 0.95, dd) * a;
		} else {                    // мягкий объём под лампами
			lit = clamp((dd + 0.25) / 1.25, 0.0, 1.0);
			lit = lit * lit * (3.0 - 2.0 * lit) * a;
			q = mix(sh * 0.87, vec3(1.0), lit);
		}
		DIFFUSE_LIGHT += sunny / PI * q * 0.76;
		vec3 tone = mix(vec3(0.45), ALBEDO * 2.0 + 0.12, gloss.y);
		float sp = look == 1 ? smoothstep(mix(0.965, 0.90, gloss.y), mix(0.972, 0.915, gloss.y), hh) * 0.6 : pow(hh, mix(12.0, 130.0, gloss.x)) * (look == 3 ? 1.4 : 0.9);
		SPECULAR_LIGHT += sunny / PI * sp * gloss.x * lit * tone;
		// светлый край со стороны солнца
		float edge = (1.0 - nv) * smoothstep(-0.6, 0.3, d);
		float k = look == 1 ? smoothstep(0.54, 0.60, edge) * 0.60 + smoothstep(0.70, 0.76, 1.0 - nv) * 0.14 : (look == 2 ? smoothstep(0.45, 0.85, edge) * 0.50 : pow(1.0 - nv, 4.0) * 0.40);
		SPECULAR_LIGHT += sunny / PI * sun * k * border * mix(vec3(1.0, 0.90, 0.74), ALBEDO * 1.6, 0.45) * mix(0.35, 1.0, a) * (1.0 - deep);
	} else {
	float e = smoothstep(-soft, soft, d - 0.02) * a;
	vec3 c = mix(LIGHT_IS_DIRECTIONAL ? vec3(0.60, 0.53, 0.68) * 0.72 : vec3(0.0), vec3(1.0), e);
	DIFFUSE_LIGHT += sunny / PI * c * 0.74;
	vec3 h = normalize(LIGHT + VIEW);
	float s = pow(max(dot(NORMAL, h), 0.0), mix(12.0, 130.0, gloss.x));
	s = mix(s, smoothstep(0.35, 0.55, s), 0.6) * gloss.x * e;
	SPECULAR_LIGHT += sunny / PI * s * mix(vec3(0.35), ALBEDO * 1.9 + 0.12, gloss.y);
	}
}
