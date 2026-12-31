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

// СТРАШНАЯ НОЧЬ (scripts/dungeon/12z_dread.gd, config/dread.tres): земля, трава, деревья и камни сохнут и сереют, по ним ползут чёрные корни. У дома и огня этого нет.
global uniform vec4 dread;        // насколько наступила 0..1, доля мёртвой земли, толщина корней, насколько тускнеет остальное
global uniform vec4 dread_dead;   // цвет мёртвой земли, a — насколько ниже там трава
global uniform vec4 dread_stain;  // цвет пятен на ней, a — сколько пятен
global uniform vec4 dread_vine;   // цвет корней и лиан
global uniform vec4 dread_size;   // размер участков, м; размер пятен, м; размер сети корней, м
global uniform vec4 dread_water;  // цвет воды, a — сколько его
global uniform vec4 dread_calm_a; // спокойные места: x, z, радиус
global uniform vec4 dread_calm_b;
global uniform vec4 dread_calm_c;
global uniform vec4 dread_calm_d;
global uniform vec4 dread_wave;   // волна перехода (12z1_dread_wave.gd): x, z — середина, z — где сейчас край, м (меньше 0 — волны нет), w — как всё замерло
global uniform vec4 dread_glow;   // цвет её края, a — сила
global uniform sampler2D dread_tex : filter_linear_mipmap, repeat_enable;   // r — где земля умрёт раньше, g — корни, b — пятна

float dread_calm(vec4 c, vec2 p) {
	return c.z > 0.0 ? smoothstep(c.z * 0.7, c.z, distance(c.xy, p)) : 1.0;
}
float dread_open(vec2 p) {
	return dread_calm(dread_calm_a, p) * dread_calm(dread_calm_b, p) * dread_calm(dread_calm_c, p) * dread_calm(dread_calm_d, p);
}
// сколько метров от края волны, рваного по кубикам: больше 0 — ночь уже здесь
float dread_past(vec2 p) {
	vec2 c = floor(p * 2.5);
	vec3 q = fract(vec3(c.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return distance((c + 0.5) * 0.4, dread_wave.xy) + (fract((q.x + q.y) * q.z) - 0.5) * min(5.0, dread_wave.z * 0.2) - dread_wave.z;
}
// насколько страшно в этой точке
float dread_k(vec2 p) {
	float k = dread.x * dread_open(p);
	return dread_wave.z >= 0.0 && k > 0.0 ? k * step(0.0, dread_past(p)) : k;
}
// мёртвая земля, корень, пятно, насколько страшно
vec4 dread_at(vec2 p) {
	float k = dread_k(p);
	vec2 a = texture(dread_tex, p / dread_size.x).rb;
	float b = texture(dread_tex, p.yx / dread_size.y).b;
	float v = texture(dread_tex, p / dread_size.z + a * 0.03).g;
	float n = a.x * 0.8 + b * 0.2;
	float dead = smoothstep(n - 0.06, n + 0.14, k * dread.y * 1.2 - 0.06);
	// корни ползут впереди
	float w = dread.z * 0.5 * smoothstep(n * 0.55 - 0.02, n * 0.55 + 0.1, k) * step(0.001, dread.z);
	float vine = smoothstep(1.0 - w, 1.0 - w * 0.55, v) * step(0.001, w);
	return vec4(dead, vine, smoothstep(0.85 - dread_stain.a, 1.3 - dread_stain.a, b), k);
}
vec3 dread_paint(vec3 c, vec4 d) {
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(0.95, 0.97, 1.0) * g * 0.6, dread.w * d.w);
	// свой рисунок земли, коры и камня остаётся, меняется только цвет
	c = mix(c, mix(dread_dead.rgb, dread_stain.rgb, d.z) * (0.45 + 2.2 * min(g, 0.5)), d.x * 0.92);
	return mix(c, dread_vine.rgb * (0.7 + 1.2 * min(g, 0.5)), d.y * 0.94);
}
// край волны тлеет
vec3 dread_edge(vec2 p) {
	if (dread_wave.z < 0.0 || dread_glow.a <= 0.0) {
		return vec3(0.0);
	}
	float d = dread_past(p);
	return dread_glow.rgb * dread_glow.a * step(0.0, d) * exp(-d / (0.6 + dread_wave.z * 0.02)) * dread_open(p) * dread.x;
}
vec3 dreaded(vec3 c, vec2 p) {
	return dread.x > 0.0 ? dread_paint(c, dread_at(p)) + dread_edge(p) : c;
}

// РАСЦВЕТШАЯ ЗЕМЛЯ, где уснул корень кошмара (scripts/dungeon/12z2b_night_root.gd): две ближние. x, z — середина, z — радиус, w — сколько цветов
global uniform vec4 bloom_a;
global uniform vec4 bloom_b;
global uniform vec4 bloom_1;      // цвета лепестков
global uniform vec4 bloom_2;
float bloom_one(vec4 b, vec2 p) {
	return b.z > 0.0 ? b.w * (1.0 - smoothstep(b.z * 0.55, b.z, distance(b.xy, p))) : 0.0;
}
float bloom_at(vec2 p) {
	return max(bloom_one(bloom_a, p), bloom_one(bloom_b, p));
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
