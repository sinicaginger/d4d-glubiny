shader_type spatial;
// ТРАВИНКИ И ЦВЕТЫ гладкой земли. Меш — плитка 8×8 м; где стоит травинка, какой высоты и какого цвета,
// решает видеокарта по картам мира, поэтому при ходьбе ничего не пересобирается. Настройки — config/ground.tres.
render_mode cull_disabled, skip_vertex_transform;
#include "res://shaders/ground_common.gdshaderinc"
uniform sampler2D heights : filter_nearest, repeat_disable;   // высоты земли, шаг 0.5 м
uniform sampler2D no_grass : filter_linear, repeat_disable;   // 1 — пол домов и пещер
uniform float amount = 1.0;        // окно «Графика» → «Трава и цветы»
uniform float far_m = 56.0;
uniform float near_m = 9.0;        // до этого расстояния трава самая густая
uniform float height = 0.36;
uniform float height_random = 0.6;
uniform float width = 0.026;
uniform float bend = 0.55;
uniform float tip_light = 0.55;
uniform float root_dark = 0.5;
uniform float wind = 0.3;
uniform float wind_speed = 1.3;
uniform float push = 0.9;
uniform vec3 hero;
uniform float flower_size = 0.05;
uniform vec3 flower_1 : source_color;
uniform vec3 flower_2 : source_color;
varying vec3 tone;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float hh(ivec2 i) {
	return texelFetch(heights, clamp(i, ivec2(0), textureSize(heights, 0) - 1), 0).r;
}

// VERTEX: x, z — корень в плитке, y — доля высоты 0..1. UV.x — бок −1..1.
// UV2.x — очередь травинки (вдали остаются первые), UV2.y — 0 травинка, больше 0 — цветок (1 — стебель, 2 — лепесток)
void vertex() {
	vec2 org = MODEL_MATRIX[3].xz;
	vec2 p = VERTEX.xz + org;
	float t = VERTEX.y;
	float rank = UV2.x;
	vec2 cell = floor(p * 64.0);
	float r1 = hash(cell);
	float r2 = hash(cell + 71.7);
	float r3 = hash(cell + 191.3);
	vec2 g = p * 2.0;
	ivec2 gi = ivec2(floor(g));
	vec2 f = fract(g);
	float h00 = hh(gi);
	float h10 = hh(gi + ivec2(1, 0));
	float h01 = hh(gi + ivec2(0, 1));
	float h11 = hh(gi + ivec2(1, 1));
	float y = mix(mix(h00, h10, f.x), mix(h01, h11, f.x), f.y);
	vec3 n = normalize(vec3(-(mix(h10, h11, f.y) - mix(h00, h01, f.y)) * 2.0, 1.0, -(mix(h01, h11, f.x) - mix(h00, h10, f.x)) * 2.0));
	float d = distance(CAMERA_POSITION_WORLD, vec3(p.x, y, p.y));
	vec4 ba = textureLod(biome_a, p / map_m, 0.0);
	float fl = textureLod(biome_b, p / map_m, 0.0).a;
	// где трава не растёт: дорога, пляж, скала, дом, край карты
	float ok = 1.0 - smoothstep(0.25, 0.7, textureLod(roads, (p + 0.25) / road_px.x, 0.0).r + r3 * 0.2);
	ok *= smoothstep(0.1, 0.5, y - sand_y);
	ok *= smoothstep(rock_cos - 0.02, rock_cos + 0.08, n.y);
	ok *= step(textureLod(no_grass, (p + 0.25) / road_px.x, 0.0).r, 0.02);
	ok *= step(0.5, p.x) * step(0.5, p.y) * step(p.x, map_m - 0.5) * step(p.y, map_m - 0.5);
	float lush = texture(noise_t, p / 17.0).r;
	float edge = 1.0 - smoothstep(far_m * 0.72, far_m, d);
	float ang = r1 * 6.2832;
	vec2 dir = vec2(cos(ang), sin(ang));
	vec2 side = vec2(-dir.y, dir.x);
	// порывы бегут по полю волнами
	float tm = TIME * wind_speed;
	float gust = textureLod(noise_t, p / 31.0 - vec2(tm * 0.035, tm * 0.02), 0.0).r;
	vec2 sway = vec2(0.83, 0.55) * (gust * 1.5 - 0.35 + 0.18 * sin(tm * 2.3 + r2 * 6.28 + p.x)) * wind;
	vec2 away = p - hero.xz;
	float pd = length(away);
	float near_hero = push > 0.0 ? (1.0 - smoothstep(push * 0.35, push, pd)) * step(abs(hero.y - y), 1.5) : 0.0;
	vec2 shove = away / max(pd, 0.05) * near_hero * 0.9;
	vec3 pos;
	if (UV2.y < 0.5) {
		// густота плавно падает с расстоянием, оставшиеся травинки шире: издали луг не редеет
		float dens = clamp(pow(near_m / max(d, near_m), 1.25), 0.0, 1.0);
		float want = dens * amount * smoothstep(0.05, 0.6, ba.a);
		float keep = 1.0 - smoothstep(want * 0.85, want + 0.0001, rank);
		float k = ok * keep * edge;
		float hgt = height * mix(1.0, (0.45 + lush * 0.9) * (0.6 + 0.8 * r2), height_random) * k;
		float w = width * (0.7 + 0.6 * r3) / sqrt(dens) * step(0.01, k);
		vec2 lean = dir * bend * (0.3 + r3) + sway + shove;
		float c = t * t;
		pos = vec3(p.x, y - 0.03, p.y);
		pos.xz += side * UV.x * w * 0.5 * (1.0 - t * 0.35) + lean * hgt * c;
		pos.y += hgt * t * (1.0 - 0.28 * min(1.5, dot(lean, lean)) * t) - hgt * near_hero * 0.45 * c;
		vec3 base = meadow(p, ba.rgb) * (0.82 + 0.36 * r2);
		base = mix(base, dry_color, step(0.93, r3) * 0.5);
		// к краю видимости травинка сливается с землёй
		float fade = smoothstep(far_m * 0.35, far_m * 0.95, d);
		tone = base * mix(mix(1.0 - root_dark, 1.0 + tip_light, t), 1.0, fade);
	} else {
		float want = clamp(fl * 2.2 * smoothstep(0.35, 0.65, lush), 0.0, 1.0) * amount;
		float k = ok * step(rank, want) * edge * step(0.01, ba.a);
		// все точки одного цветка должны получить одни и те же случайные числа: они от очереди и плитки
		float s1 = hash(vec2(rank * 977.0, org.x + org.y * 3.0));
		float hgt = height * (0.75 + 0.5 * s1) * k;
		vec2 lean = sway * 0.8 + shove;
		pos = vec3(p.x, y, p.y);
		float big = flower_size * (0.8 + 0.5 * s1) * k * (1.0 + d / 30.0);
		vec2 off = UV;
		if (UV2.y < 1.5) {
			pos.xz += off * 0.006 * step(0.01, k) + lean * hgt * t * t;
			pos.y += hgt * t;
			tone = meadow(p, ba.rgb) * 0.7;
		} else {
			pos.xz += lean * hgt + off * big;
			pos.y += hgt + dot(off, off) * big * 0.35 - dot(off, lean) * big * 0.5;
			tone = UV2.y > 2.5 ? vec3(0.85, 0.55, 0.08) : (s1 > 0.8 ? flower_2 : flower_1) * (0.75 + 0.25 * dot(off, off));
		}
	}
	VERTEX = (VIEW_MATRIX * vec4(pos, 1.0)).xyz;
	// свет — как на земле под травинкой, с небольшим разбросом: поле не рябит
	vec3 bn = normalize(n + vec3(dir.x, 0.0, dir.y) * 0.25);
	NORMAL = normalize((VIEW_MATRIX * vec4(bn, 0.0)).xyz);
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 0.8;
	SPECULAR = 0.15;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;   // у изнанки движок переворачивает нормаль — возвращаем: обе стороны освещены одинаково
	}
}
