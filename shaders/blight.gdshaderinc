// Мёртвая земля вокруг работающих вышек (scripts/dungeon/12e2_captured.gd): трава, деревья, камни и постройки там серые.
// x, z — середина, z — радиус, w — волна света от погашенной вышки: внутри неё цвет уже вернулся.
global uniform vec4 blight_a;
global uniform vec4 blight_b;
// светлая волна от освобождённой поляны (scripts/dungeon/12n6_purpose.gd): x, z — откуда, z — докуда, w — где сейчас
global uniform vec4 joy_wave;
// Мазут у озера (scripts/dungeon/12j_oil.gd): oil_mask — где он лежит; oil_box — середина x, z, половина стороны, высота воды. Одно озеро, ближнее к герою
global uniform sampler2D oil_mask : filter_linear, repeat_disable;
global uniform vec4 oil_box;
global uniform vec4 oil_tint;

float oil_at(vec2 p) {
	if (oil_box.z <= 0.0) {
		return 0.0;
	}
	vec2 u = (p - oil_box.xy) / (2.0 * oil_box.z) + 0.5;
	if (u.x <= 0.0 || u.y <= 0.0 || u.x >= 1.0 || u.y >= 1.0) {
		return 0.0;
	}
	return textureLod(oil_mask, u, 0.0).r;
}
// 1 — дно озера: ниже его воды
float oil_bed(vec3 w) {
	return oil_box.z > 0.0 && max(abs(w.x - oil_box.x), abs(w.z - oil_box.y)) < oil_box.z ? 1.0 - smoothstep(-0.05, 0.12, w.y - oil_box.w) : 0.0;
}
vec3 bedded(vec3 c, vec3 w) {
	return mix(c, vec3(0.4, 0.36, 0.25) * (0.75 + 0.5 * dot(c, vec3(0.33))), oil_bed(w) * 0.9);
}

// СТРАШНАЯ НОЧЬ (scripts/dungeon/12z_dread.gd, config/dread.tres): мясо и жилы расползаются по земле, траве, деревьям и камням, у дома и огня их нет.
global uniform vec4 dread;        // насколько наступила 0..1, доля земли под мясом, ширина жил, насколько тускнеет остальное
global uniform vec4 dread_skin;   // цвет мяса, a — мокрый блеск
global uniform vec4 dread_deep;   // цвет в складках, a — насколько ниже трава на мясе
global uniform vec4 dread_vein;   // цвет жил, a — их свечение
global uniform vec4 dread_wave;   // ударов в секунду, размер пятен, м; размер складок, м; размер сети жил, м
global uniform vec4 dread_water;  // цвет воды, a — сколько его
global uniform vec4 dread_calm_a; // спокойные места: x, z, радиус
global uniform vec4 dread_calm_b;
global uniform vec4 dread_calm_c;
global uniform vec4 dread_calm_d;
global uniform sampler2D dread_tex : filter_linear_mipmap, repeat_enable;   // r — где пятно вырастет раньше, g — жилы, b — складки

float dread_calm(vec4 c, vec2 p) {
	return c.z > 0.0 ? smoothstep(c.z * 0.7, c.z, distance(c.xy, p)) : 1.0;
}
// насколько страшно в этой точке
float dread_k(vec2 p) {
	return dread.x * dread_calm(dread_calm_a, p) * dread_calm(dread_calm_b, p) * dread_calm(dread_calm_c, p) * dread_calm(dread_calm_d, p);
}
// мясо, жила, складка (0 — глубина, 1 — бугор), насколько страшно
vec4 dread_at(vec2 p) {
	float k = dread_k(p);
	vec3 a = texture(dread_tex, p / dread_wave.y).rgb;
	vec3 b = texture(dread_tex, p.yx / dread_wave.z + a.rg * 0.12).rgb;
	float v = texture(dread_tex, p / dread_wave.w + b.rb * 0.03).g;
	float n = a.r * 0.86 + b.r * 0.14;
	float grown = k * dread.y * 1.08;
	float skin = smoothstep(n, n + 0.07, grown);
	// жилы ползут впереди мяса
	float reach = smoothstep(n * 0.55 - 0.02, n * 0.55 + 0.1, k) * step(0.001, dread.z);
	float w = dread.z * 0.5 * reach;
	float vein = smoothstep(1.0 - w, 1.0 - w * 0.55, v) * step(0.001, w);
	return vec4(skin, vein, b.b, k);
}
// удар сердца: два толчка и пауза
float dread_beat(vec2 p) {
	float t = fract(TIME * dread_wave.x - length(p) * 0.004);
	return exp(-pow((t - 0.12) / 0.07, 2.0)) + 0.6 * exp(-pow((t - 0.34) / 0.09, 2.0));
}
vec3 dread_paint(vec3 c, vec4 d) {
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(1.0, 0.92, 0.9) * g * 0.6, dread.w * d.w);
	// в складках темно, бугры светлее и бледнее, самые верхушки с жирком
	vec3 meat = mix(dread_deep.rgb, dread_skin.rgb, smoothstep(0.05, 0.6, d.z));
	meat = mix(meat, dread_skin.rgb * 1.5 + dot(dread_skin.rgb, vec3(0.3)) * 0.5, smoothstep(0.6, 1.0, d.z) * 0.6) * (0.8 + min(g, 0.5) * 0.8);
	c = mix(c, meat, d.x * 0.96);
	return mix(c, dread_vein.rgb, d.y * 0.94);
}
vec3 dreaded(vec3 c, vec2 p) {
	return dread.x > 0.0 ? dread_paint(c, dread_at(p)) : c;
}

float blight_one(vec4 b, vec2 p) {
	if (b.z <= 0.0) {
		return 0.0;
	}
	float d = distance(b.xy, p);
	return (1.0 - smoothstep(b.z * 0.65, b.z, d)) * (b.w > 0.0 ? smoothstep(b.w - 4.0, b.w, d) : 1.0);
}
float blight_at(vec2 p) {
	return max(blight_one(blight_a, p), blight_one(blight_b, p));
}
// край волны: светлая полоса
float blight_edge(vec2 p) {
	float a = blight_a.w > 0.0 ? exp(-pow((distance(blight_a.xy, p) - blight_a.w + 2.0) / 1.6, 2.0)) : 0.0;
	float b = blight_b.w > 0.0 ? exp(-pow((distance(blight_b.xy, p) - blight_b.w + 2.0) / 1.6, 2.0)) : 0.0;
	float j = joy_wave.w > 0.0 ? exp(-pow((distance(joy_wave.xy, p) - joy_wave.w + 2.0) / 1.6, 2.0)) * (1.0 - smoothstep(0.6, 1.0, joy_wave.w / joy_wave.z)) : 0.0;
	return max(max(a, b), j);
}
vec3 blighted_only(vec3 c, vec2 p) {
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 r = mix(c, vec3(1.0, 0.95, 0.9) * g * 0.78, blight_at(p) * 0.9) + vec3(1.0, 0.72, 0.25) * blight_edge(p) * 0.8;
	float o = oil_at(p);
	return o > 0.0 ? mix(r, oil_tint.rgb + r * 0.12, smoothstep(0.1, 0.7, o) * 0.93) : r;
}
vec3 blighted(vec3 c, vec2 p) {
	return dreaded(blighted_only(c, p), p);
}
