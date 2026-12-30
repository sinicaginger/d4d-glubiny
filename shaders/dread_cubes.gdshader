shader_type spatial;
// КУБИКИ ПЕРЕХОДА в страшную ночь (scripts/dungeon/12z1_dread_wave.gd). Вечером отрываются от земли и крон там, где прошёл край волны, и улетают,
// утром опускаются светом и возвращают цвет. Где чей кубик и когда ему лететь, решает видеокарта: процессор только двигает время.
render_mode skip_vertex_transform, shadows_disabled;
#include "res://shaders/ground_common.gdshaderinc"
uniform sampler2D heights : filter_nearest, repeat_disable;   // высоты земли, шаг 0.5 м
uniform sampler2D no_grass : filter_linear, repeat_disable;
uniform sampler2D blade_map : source_color, filter_linear, repeat_disable;
uniform vec3 flower_1 : source_color;
uniform vec3 flower_2 : source_color;
uniform bool crown = false;       // кроны: место и цвет каждого кубика готовы
uniform float now = 0.0;          // секунд от начала волны
uniform float dir = 1.0;          // 1 — вечер, −1 — утро
uniform float secs = 10.0;
uniform float reach = 300.0;
uniform vec2 centre;
uniform vec3 eye;
uniform float amount = 0.7;
uniform float size = 1.0;
uniform float life = 6.0;
uniform float lift = 16.0;
uniform float glow = 1.0;
uniform float light = 1.0;        // на экране свет кубика не зависит от яркости кадра
uniform vec3 dawn_color : source_color = vec3(1.0, 0.8, 0.45);
varying vec3 tone;
varying vec3 shine;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float hh(ivec2 i) {
	return texelFetch(heights, clamp(i, ivec2(0), textureSize(heights, 0) - 1), 0).r;
}

void vertex() {
	vec3 corner = VERTEX;
	VERTEX = vec3(0.0);
	NORMAL = vec3(0.0, 1.0, 0.0);
	tone = vec3(0.0);
	shine = vec3(0.0);
	vec2 p;
	float s;
	float r1;
	float r2;
	bool on = true;
	if (crown) {
		p = INSTANCE_CUSTOM.xz + centre;
		s = 0.24;
		r1 = INSTANCE_CUSTOM.w;
		r2 = hash(vec2(float(INSTANCE_ID), 7.7));
	} else {
		// три сетки: чем дальше, тем реже и крупнее
		int i = INSTANCE_ID;
		int n = 96;
		float cell = 0.55;
		s = 0.13;
		float skip = 0.0;
		if (i >= 13312) {
			i -= 13312; n = 48; cell = 8.0; s = 1.25; skip = 64.0;
		} else if (i >= 9216) {
			i -= 9216; n = 64; cell = 2.0; s = 0.38; skip = 26.4;
		}
		vec2 id = floor(eye.xz / cell) + vec2(float(i % n), float(i / n)) - float(n / 2);
		r1 = hash(id + cell * 13.0);
		r2 = hash(id + 51.3);
		p = (id + vec2(r2, hash(id + 117.9))) * cell;
		vec2 off = abs(p - eye.xz);
		on = max(off.x, off.y) >= skip;
	}
	float r3 = fract(r1 * 7.13 + r2 * 3.7);
	on = on && fract(r1 * 31.7) < amount && min(p.x, p.y) > 0.5 && max(p.x, p.y) < map_m - 0.5;
	// когда волна здесь
	float d = sqrt(clamp(distance(p, centre) / reach, 0.0, 1.0));
	float a = now - secs * (dir > 0.0 ? 1.0 - d : d);
	float len = life * (0.65 + 0.6 * r2);
	float u;      // какая доля полёта позади (утром — впереди)
	float big;
	float y0 = 0.0;
	if (dir > 0.0) {
		a -= r3 * r3 * 1.6;
		u = clamp(a / len, 0.0, 1.0);
		big = smoothstep(-0.5, 0.0, a) * (1.0 - smoothstep(0.4, 1.0, u));
		y0 = smoothstep(-0.5, 0.0, a) * 0.15;
		on = on && a > -0.5 && u < 1.0;
	} else {
		u = clamp(-a / len, 0.0, 1.0);
		big = (1.0 - smoothstep(0.55, 1.0, u)) * (1.0 - smoothstep(0.0, 0.5, a));
		on = on && a < 0.5 && u < 1.0;
	}
	on = on && dread_open(p) > 0.5;
	if (on) {
		vec3 at;
		vec3 c;
		if (crown) {
			at = vec3(p.x, (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).y, p.y);
			c = COLOR.rgb * (0.8 + 0.5 * r2);
		} else {
			vec2 g = p * 2.0;
			ivec2 gi = ivec2(floor(g));
			vec2 f = fract(g);
			float h00 = hh(gi);
			float h10 = hh(gi + ivec2(1, 0));
			float h01 = hh(gi + ivec2(0, 1));
			float h11 = hh(gi + ivec2(1, 1));
			at = vec3(p.x, mix(mix(h00, h10, f.x), mix(h01, h11, f.x), f.y), p.y);
			vec3 gn = normalize(vec3((h00 - h10) * 2.0, 1.0, (h00 - h01) * 2.0));
			vec4 bm = textureLod(blade_map, p / map_m, 0.0);
			vec4 bb = textureLod(biome_b, p / map_m, 0.0);
			float rut;
			float road = road_bare(p, road_kind(p), 0.0, 0.0, rut);
			c = mix(meadow(p, bm.rgb) * (0.7 + 0.7 * r2), bb.rgb * (0.7 + 0.5 * r2), max(1.0 - smoothstep(rock_cos - 0.02, rock_cos + 0.08, gn.y), road));
			float petal = step(1.0 - bb.a * 0.3, fract(r2 * 17.3)) * step(road, 0.3);
			c = mix(c, vec3(0.16, 0.1, 0.06) * (0.7 + r1), step(r3, 0.16));   // комочки земли
			c = mix(c, r3 > 0.5 ? flower_1 : flower_2, petal);
			big *= step(textureLod(no_grass, (p + 0.25) / road_px.x, 0.0).r, 0.02) * step(sand_y - 3.0, at.y);
		}
		// сперва дрожит на месте, потом всё смелее вверх, и его сносит
		at.y += y0 + lift * (0.4 + 0.8 * r1) * (0.35 * u + 0.65 * u * u) * (crown ? 0.7 : 1.0) * (1.0 + s);
		float turn = r3 * 6.283 + u * (2.0 + 3.0 * r1);
		at.xz += vec2(cos(turn), sin(turn)) * u * (0.6 + 2.2 * r2) + vec2(0.82, 0.57) * u * u * 5.0;
		at.xz += vec2(sin(now * 31.0 + r1 * 40.0), cos(now * 27.0 + r2 * 40.0)) * 0.025 * step(u, 0.0);
		vec3 ax = normalize(vec3(r1 - 0.5, r2 - 0.5, r3 - 0.5) + vec3(0.001, 0.0, 0.0));
		float w = u * (4.0 + 7.0 * r2);
		vec3 q = corner * s * size * (0.55 + 0.9 * r1) * big * smoothstep(1.2, 4.0, distance(at, eye));   // у самой камеры не заслоняют
		q = q * cos(w) + cross(ax, q) * sin(w) + ax * dot(ax, q) * (1.0 - cos(w));
		VERTEX = (VIEW_MATRIX * vec4(at + q, 1.0)).xyz;
		tone = c;
		if (dir > 0.0) {
			// свой цвет держится, пока внизу уже ночь; перед концом тлеет и гаснет
			shine = mix(mix(vec3(dot(c, vec3(0.33))), c, 0.85) * 0.75, dread_glow.rgb * 0.9, smoothstep(0.45, 0.85, u)) * smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.75, 1.0, u)) * glow * light;
		} else {
			shine = mix(c * 0.6, dawn_color * 0.85, smoothstep(0.0, 0.25, u)) * glow * light;
		}
	}
}

void fragment() {
	vec3 n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL = n;
	ALBEDO = tone;
	// грани светятся по-разному, иначе кубик кажется плоским
	vec3 wn = abs((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = shine * (0.45 + 0.6 * wn.y + 0.2 * wn.x);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
