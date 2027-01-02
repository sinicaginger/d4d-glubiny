shader_type spatial;
// СЛЕД НА ПЕСКЕ И СНЕГУ (13i_steps.gd): вмятина, освещённая солнцем. Земля под следом не перекрашивается, а умножается:
// стенка к солнцу светлее, от солнца — темнее. Поэтому след сам совпадает по цвету с любой землёй.
// INSTANCE_CUSTOM: x — какой след, y — случайное число (у колеи — длина, м), z — виден ли, w — когда оставлен.
// COLOR: r — снег (1) или песок (0), g — сколько держится, доля от life, b — глубина, a — ширина, м / 4.
render_mode unshaded, blend_mul, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float now = 0.0;
uniform float life = 90.0;
uniform float head = 0.0;       // сюда ляжет следующий след
uniform float many = 1500.0;
uniform float see = 50.0;
uniform float dark = 0.35;
uniform vec2 deep = vec2(0.8, 1.2);
uniform vec3 sand_shade : source_color = vec3(0.86, 0.66, 0.5);
uniform vec3 snow_shade : source_color = vec3(0.55, 0.7, 0.95);
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.4);
uniform float sun_k = 0.6;      // доля солнца в свете: ночью 0, след виден только тем, что внутри темнее
varying flat vec4 info;
varying flat vec2 look;         // снег, глубина
varying flat vec3 sun;          // солнце глазами следа: x — вправо, y — вверх, z — назад
varying flat float vis;
varying flat float wide;

void vertex() {
	info = INSTANCE_CUSTOM;
	look = vec2(COLOR.r, mix(deep.x, deep.y, COLOR.r) * COLOR.b);
	wide = COLOR.a * 4.0;
	float age = mod(now - info.w + 512.0, 512.0) / max(life * COLOR.g, 1.0);
	float old = mod(head - float(INSTANCE_ID) - 1.0 + many, many) / many;      // скоро место займёт новый след: тает заранее
	float far = distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz);
	vis = info.z * (1.0 - smoothstep(0.66, 1.0, age)) * (1.0 - smoothstep(0.85, 0.98, old)) * (1.0 - smoothstep(see * 0.7, see, far));
	sun = vec3(dot(sun_dir, normalize(MODEL_MATRIX[0].xyz)), dot(sun_dir, normalize(MODEL_MATRIX[1].xyz)), dot(sun_dir, normalize(MODEL_MATRIX[2].xyz)));
	if (vis < 0.01) {
		POSITION = vec4(0.0, 0.0, -1.0, 1.0);      // не виден: точка вместо квадрата
	} else {
		// чуть ближе к глазу по тому же лучу: на экране место то же, но неровная земля след не режет
		vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		v *= 1.0 - min((info.x > 7.5 ? 0.3 : 0.1) / max(length(v), 0.5), 0.3);
		POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
	}
}
float h2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
float oval(vec2 p, vec2 c, vec2 r) {
	return (length((p - c) / r) - 1.0) * min(r.x, r.y);
}
float stick(vec2 p, vec2 a, vec2 b, float r) {
	vec2 v = b - a;
	return length(p - a - v * clamp(dot(p - a, v) / dot(v, v), 0.0, 1.0)) - r;
}
// расстояние до края следа: меньше нуля — внутри. −y — вперёд
float shape(int kind, vec2 p) {
	if (kind == 0) {           // подошва: носок и каблук
		return min(oval(p, vec2(0.04, -0.3), vec2(0.34, 0.58)), oval(p, vec2(-0.02, 0.58), vec2(0.26, 0.3)));
	} else if (kind == 1) {    // лапка
		float d = oval(p, vec2(0.0, 0.28), vec2(0.44, 0.36));
		d = min(d, oval(p, vec2(-0.56, -0.16), vec2(0.16, 0.22)));
		d = min(d, oval(p, vec2(0.56, -0.16), vec2(0.16, 0.22)));
		return min(d, oval(vec2(abs(p.x), p.y), vec2(0.2, -0.5), vec2(0.17, 0.24)));
	} else if (kind == 2) {    // длинная лапка
		return min(oval(p, vec2(0.0, 0.2), vec2(0.3, 0.62)), oval(vec2(abs(p.x), p.y), vec2(0.25, -0.58), vec2(0.14, 0.2)));
	} else if (kind == 3) {    // копытце
		return max(oval(p, vec2(0.0), vec2(0.58, 0.74)), 0.09 - abs(p.x) + 0.05 * p.y);
	} else if (kind == 4) {    // ласта
		float a = atan(p.x, 0.8 - p.y);
		return max(length(p - vec2(0.0, 0.8)) - 1.3 - 0.13 * cos(a * 9.0), abs(a) - 0.62);
	} else if (kind == 5) {    // круглый
		return length(p) - 0.72;
	} else if (kind == 6) {    // птичья лапа
		float d = stick(p, vec2(0.0, 0.25), vec2(0.0, -0.85), 0.13);
		d = min(d, stick(vec2(abs(p.x), p.y), vec2(0.0, 0.25), vec2(0.58, -0.5), 0.12));
		return min(d, stick(p, vec2(0.0, 0.25), vec2(0.0, 0.75), 0.1));
	}
	return length(p) - 0.3;    // 7: точка
}
// высота земли в следе: 0 — ровно, −1 — дно, чуть выше нуля — валик по краю. px — размер пикселя: вдали мягче
float ground(int kind, vec2 p, float px, vec2 m) {
	if (kind >= 8) {           // колея и борозда: тянутся вдоль, m — место в метрах
		float d = abs(p.x) - 0.72;
		float h = -(1.0 - smoothstep(-0.14 - px, 0.1 + px, d)) + 0.3 * exp(-pow((d - 0.14) / 0.1, 2.0));
		if (kind == 8) {       // протектор: ёлочка, шаг ровно 1/4 отрезка в 0.5 м — на стыках не рвётся
			float t = abs(fract(m.y / 0.125 + abs(p.x) * 0.6) - 0.5) * 2.0;
			h += 0.3 * smoothstep(0.35, 0.65, t) * (1.0 - smoothstep(-0.2, 0.0, d)) * (1.0 - smoothstep(0.02, 0.07, fwidth(m.y)));
		}
		return h;
	}
	float d = shape(kind, p) + (n2(p * 4.0 + info.y * 40.0) - 0.5) * 0.1;
	return -(1.0 - smoothstep(-0.13 - px, 0.05 + px, d)) + 0.28 * exp(-pow((d - 0.13) / 0.11, 2.0));
}
void fragment() {
	int kind = int(info.x + 0.5);
	vec2 p = (UV * 2.0 - 1.0) * (kind >= 8 ? vec2(1.1, 1.0) : vec2(1.3));
	vec2 m = vec2(0.0, UV.y * info.y);
	float px = min(length(fwidth(p)) * 0.4, 0.5);
	float e = 0.05;
	float h = ground(kind, p, px, m);
	vec2 g = vec2(ground(kind, p + vec2(e, 0.0), px, m) - h, kind >= 8 ? 0.0 : ground(kind, p + vec2(0.0, e), px, m) - h) / e;
	if (kind == 8) {
		g.y = (ground(kind, p, px, m + vec2(0.0, 0.02)) - h) / 0.02 * wide * 0.5;
	}
	// к краям квадрата сходит на нет
	float edge = kind >= 8 ? 1.0 - smoothstep(1.0, 1.1, abs(p.x)) : 1.0 - smoothstep(1.0, 1.28, max(abs(p.x), abs(p.y)));
	float k = vis * edge;
	vec3 n = normalize(vec3(-g.x * 0.2 * look.y, 1.0, -g.y * 0.2 * look.y));
	float flat_l = max(sun.y, 0.12);
	float lit = mix(1.0, clamp(dot(n, sun), 0.0, 1.6) / flat_l, sun_k);
	lit = clamp(lit, 0.4, 1.28);
	float hole = clamp(-h, 0.0, 1.0) * dark * min(look.y, 1.5);
	vec3 shade = mix(sand_shade, snow_shade, look.x);
	// чем темнее место, тем сильнее в нём оттенок тени
	float dim = clamp(lit, 0.0, 1.0) * (1.0 - hole);
	vec3 c = mix(shade * 0.68, vec3(1.0), smoothstep(0.25, 1.0, dim)) + max(lit - 1.0, 0.0);
	ALBEDO = mix(vec3(1.0), c, k);
}
