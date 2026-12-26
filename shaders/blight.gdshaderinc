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
vec3 blighted(vec3 c, vec2 p) {
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 r = mix(c, vec3(1.0, 0.95, 0.9) * g * 0.78, blight_at(p) * 0.9) + vec3(1.0, 0.72, 0.25) * blight_edge(p) * 0.8;
	float o = oil_at(p);
	return o > 0.0 ? mix(r, oil_tint.rgb + r * 0.12, smoothstep(0.1, 0.7, o) * 0.93) : r;
}
