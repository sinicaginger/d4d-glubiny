// КРОШКИ И ПЫЛЬ ПЕРЕХОДА в страшную ночь (scripts/dungeon/12z1_dread_wave.gd). Вечером цвет отслаивается от земли и крон там, где прошёл край волны,
// и его уносит ветер, утром опускаются пылинки света. Где чья крошка и когда ей лететь, решает видеокарта: процессор только двигает время.
// Общий код двух шейдеров: dread_cubes — крошки, на них падают свет и тени мира; dread_motes (MOTES) — пылинки, искры и дымка.
#include "res://shaders/ground_common.gdshaderinc"
uniform sampler2D heights : filter_nearest, repeat_disable;   // высоты земли, шаг 0.5 м
uniform sampler2D no_grass : filter_linear, repeat_disable;
uniform sampler2D blade_map : source_color, filter_linear, repeat_disable;
uniform vec3 flower_1 : source_color;
uniform vec3 flower_2 : source_color;
uniform float mist = 0.5;         // сколько дымки за краем волны
uniform bool dust = false;        // вид «Пыль»: цвет уходит тонкой пылью, крошек почти нет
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
varying vec3 loc;                 // место внутри крошки, −1..1
varying vec4 mood;                // тление, сколько уже осыпалось, жребий, прозрачность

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
	loc = vec3(0.0);
	mood = vec4(0.0);
	vec2 p;
	float s;
	float r1;
	float r2;
	bool on = true;
	bool fog = false;
	bool gap = true;
	if (crown) {
		p = INSTANCE_CUSTOM.xz + centre;
		s = 0.24;
		r1 = INSTANCE_CUSTOM.w;
		r2 = hash(vec2(float(INSTANCE_ID), 7.7));
	} else {
		// три сетки: чем дальше, тем реже и крупнее. У пылинок дальняя сетка — клочья дымки
		int i = INSTANCE_ID;
		int n = 144;
		float cell = 0.4;
		s = 0.13;
		float skip = 0.0;
		if (i >= 28480) {
			i -= 28480; n = 48; cell = 8.0; s = 0.9; skip = 57.0;
#ifdef MOTES
			cell = 5.0; s = 7.0; skip = 0.0; fog = true;
#endif
		} else if (i >= 20736) {
			i -= 20736; n = 88; cell = 1.3; s = 0.26; skip = 28.0;
		}
		vec2 id = floor(eye.xz / cell) + vec2(float(i % n), float(i / n)) - float(n / 2);
		r1 = hash(id + cell * 13.0);
		r2 = hash(id + 51.3);
		p = (id + vec2(r2, hash(id + 117.9))) * cell;
		vec2 off = abs(p - eye.xz);
		gap = max(off.x, off.y) >= skip;
	}
	float r3 = fract(r1 * 7.13 + r2 * 3.7);
	float r4 = fract(r1 * 57.31 + r2 * 23.9);
#ifdef MOTES
	// вечером в «Пепле» пылинки — только редкие искры
	on = on && (fog || dir < 0.0 || r4 < (dust ? 1.0 : 0.12));
#else
	on = on && dir > 0.0 && r4 < (dust ? 0.14 : 1.0);
#endif
	on = on && gap && fract(r1 * 31.7) < (fog ? mist : amount) && min(p.x, p.y) > 0.5 && max(p.x, p.y) < map_m - 0.5;
	// когда волна здесь
	float d = sqrt(clamp(distance(p, centre) / reach, 0.0, 1.0));
	float a = now - secs * (dir > 0.0 ? 1.0 - d : d);
	float len = life * (0.65 + 0.6 * r2);
	float u;      // какая доля полёта позади (утром — впереди)
	float big;
	if (dir > 0.0) {
		a -= r3 * r3 * 1.6;
		u = clamp(a / len, 0.0, 1.0);
		big = smoothstep(-0.5, 0.0, a);
		on = on && a > -0.5 && u < 1.0;
	} else {
		u = clamp(-a / len, 0.0, 1.0);
		big = 1.0;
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
		// отслаивается, приподнимается и замирает, а потом его подхватывает ветер
		float peel = dir > 0.0 ? smoothstep(-0.4, 0.5, a) : 1.0 - smoothstep(0.0, 0.05, 1.0 - u) * (1.0 - u);
		float go = smoothstep(0.05, 0.3, u) * pow(u, 0.8);
		if (dir < 0.0) go = u * (0.4 + 0.6 * u);
		at.y += peel * (0.35 + 0.9 * r3) * (dir > 0.0 ? 1.0 : u) + lift * go * (0.15 + 0.85 * r1 * r1) * (crown ? 0.6 : 1.0);
		// соседи летят вместе, поэтому выходят струи и завитки, а не каша
		vec2 w1 = p * 0.13 + vec2(now * 0.5, -now * 0.4);
		vec2 w2 = p.yx * 0.31 + vec2(-now * 0.8, now * 0.65) + u * 3.0;
		vec3 curl = vec3(sin(w1.y) + 0.5 * sin(w2.x), 0.45 * sin(w1.x + w1.y) + 0.35 * cos(w2.y), cos(w1.x) + 0.5 * cos(w2.y));
		at += curl * go * (dust ? 5.0 : 3.4);
		at.xz += vec2(0.82, 0.57) * go * (dust ? 13.0 : 9.0) * (0.5 + 0.7 * r2) * dir;
		at.xz += vec2(sin(now * 1.7 + r1 * 40.0), cos(now * 1.4 + r2 * 40.0)) * 0.25 * go;
		float far = distance(at, eye);
		float near = smoothstep(1.0, 4.5, far);   // у самой камеры не заслоняют
		loc = corner * 2.0;
		float grey = dot(c, vec3(0.3, 0.55, 0.15));
#ifdef MOTES
		float sz;
		vec3 col;
		float al;
		float cover;
		if (fog) {
			// дымка ползёт низко следом за краем волны
			sz = s * (0.6 + 0.8 * r2) * (0.6 + u);
			at.y = at.y - lift * go * 0.9 + sz * 0.22;
			al = smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.3, 0.8, u)) * smoothstep(5.0, 16.0, far) * 0.34;
			col = dir > 0.0 ? mix(vec3(0.20, 0.19, 0.24), dread_glow.rgb * 0.4, 0.22 * (1.0 - smoothstep(0.0, 0.35, u))) : mix(dawn_color, vec3(1.0, 0.9, 0.78), 0.45) * 0.3;
			cover = dir > 0.0 ? 0.8 : 0.35;
			if (dust && dir > 0.0) {
				// краска уходит цветным дымом: у земли своя, выше сереет
				at.y += lift * go * (0.3 + 0.6 * r3);
				sz *= 0.75;
				vec3 paint = mix(vec3(grey), c, 0.5) * vec3(1.25, 0.95, 0.85) * 0.75 + 0.02;
				col = mix(paint, vec3(0.17, 0.16, 0.2), smoothstep(0.12, 0.6, u));
				al *= 1.5;
				cover = 0.85;
			}
			mood = vec4(1.0, 0.0, r1, al);
		} else {
			// мелкой пыли много, крупная редка; вдали не тоньше точки
			sz = max(size * mix(0.03, dir > 0.0 ? 0.075 : 0.11, pow(r4 * (dust || dir < 0.0 ? 1.0 : 8.0), 5.0)) * (1.0 + s), far * 0.0011);
			float tw = 0.65 + 0.35 * sin(now * (1.5 + 3.0 * r1) + r2 * 40.0);
			if (dir < 0.0) {
				al = smoothstep(0.0, 0.10, u) * (1.0 - smoothstep(0.5, 1.0, u)) * tw * 0.8;   // тают у самой земли
				col = mix(dawn_color, vec3(1.0, 0.95, 0.85), 0.35 + 0.4 * r2) * glow;
				cover = 0.0;
			} else if (dust) {
				al = big * (1.0 - smoothstep(0.45, 1.0, u)) * (0.65 + 0.35 * r1);
				vec3 soft = mix(vec3(grey), c, 0.5) / max(1.0, grey * 4.0) * vec3(1.25, 0.95, 0.82) * 1.7 + 0.05;
				col = mix(soft, vec3(0.42, 0.39, 0.42), smoothstep(0.25, 0.8, u));
				float hot = step(0.93, r3);
				col = mix(col, mix(dread_glow.rgb, vec3(1.0, 0.55, 0.25), 0.6) * glow, hot * tw);
				cover = 0.75 * (1.0 - hot);
			} else {
				al = smoothstep(0.05, 0.2, u) * (1.0 - smoothstep(0.4, 1.0, u)) * tw;
				col = mix(dread_glow.rgb, vec3(1.0, 0.55, 0.25), 0.5) * glow;
				cover = 0.0;
			}
			al *= near * exp(-far * 0.006);
			mood = vec4(0.0, 0.0, r1, al);
		}
		tone = col * light;
		shine = vec3(cover);
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(corner.xy, 0.0) * sz * 2.0;
#else
		// крошек и чешуек много мелких, крупный кусочек редок
		float sz = s * size * mix(0.34, 1.25, pow(fract(r2 * 91.7), 10.0)) * big * near * (1.0 - 0.5 * smoothstep(0.5, 1.0, u));
		sz = max(sz, far * 0.0013 * step(0.001, sz));
		vec3 ax = normalize(vec3(r1 - 0.5, r2 - 0.5, r3 - 0.5) + vec3(0.001, 0.0, 0.0));
		float w = peel * (0.5 + r1) + go * (3.0 + 7.0 * r2);
		vec3 q = corner * sz * vec3(1.0, mix(0.18, 1.0, r3 * r3), 0.6 + 0.4 * r1);
		q = q * cos(w) + cross(ax, q) * sin(w) + ax * dot(ax, q) * (1.0 - cos(w));
		VERTEX = (VIEW_MATRIX * vec4(at + q, 1.0)).xyz;
		// цвет того места, откуда оторвался, но приглушённый и у каждого свой; в полёте выцветает в пепел
		c /= max(1.0, grey * 4.5);   // светлые лепестки не слепят
		grey = min(grey, 0.222);
		vec3 own = mix(vec3(grey), c, 0.5) * mix(vec3(1.18, 0.95, 0.78), vec3(0.88, 0.98, 1.08), r4) * (0.8 + 0.7 * r1);
		tone = mix(own, vec3(0.13, 0.125, 0.14) * (0.6 + 0.9 * r2), smoothstep(0.1, 0.45, u + 0.3 * (r4 - 0.5)));
		shine = tone * 0.44 * light;
		float ember = smoothstep(0.08, 0.3, u) * (1.0 - smoothstep(0.45, 0.85, u)) * step(0.35, r3) * (0.6 + 0.4 * sin(now * (3.0 + 4.0 * r1) + r2 * 40.0));
		mood = vec4(ember * glow * light, smoothstep(0.45, 1.0, u), r1, 1.0);
#endif
	}
}

void fragment() {
#ifdef MOTES
	float r = length(loc.xy);
	float k = smoothstep(1.0, 0.0, r);
	k *= mix(k, 1.0, mood.x);
	if (mood.x > 0.5) {
		vec2 uv = loc.xy * 0.11 + vec2(mood.z * 7.0, mood.z * 3.0 + now * 0.012);
		k *= smoothstep(0.25, 0.8, textureLod(noise_t, uv, 1.0).r * 0.6 + textureLod(noise_t, uv * 2.3, 1.0).r * 0.4);
	}
	k *= mood.w;
	if (k < 0.003) discard;
	ALBEDO = tone * k;
	ALPHA = k * shine.x;
#else
	// рассыпается зерном
	vec3 grain = floor(loc * 2.5 + 7.0);
	if (hash(grain.xy + grain.z * 3.7 + mood.z * 50.0) < mood.y) discard;
	vec3 n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL = n;
	ALBEDO = tone;
	// тлеет пятнами, зерно к зерну, и перед концом жар разбегается
	vec3 spark = floor(loc * 1.5 + 9.0);
	float heat = smoothstep(0.62, 0.95, hash(spark.xz + spark.y * 5.1 + mood.z * 90.0) + mood.y * 0.25);
	vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	EMISSION = shine * (0.45 + 0.4 * wn.y + 0.25 * wn.x) + mix(dread_glow.rgb, vec3(1.0, 0.42, 0.12), 0.6) * mood.x * (heat * 0.9 + 0.1);
	BACKLIGHT = tone * 0.5;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
#endif
}
