shader_type spatial;
// ТРАВИНКИ И ЦВЕТЫ гладкой земли. Меш — плитка 8×8 м; где стоит травинка, какой высоты и какого цвета,
// решает видеокарта по картам мира, поэтому при ходьбе ничего не пересобирается. Настройки — config/ground.tres.
render_mode cull_disabled, skip_vertex_transform;
//PICTURES
#include "res://shaders/ground_common.gdshaderinc"
global uniform vec4 far_lift;   // w — с какой высоты лежит снег (far_haze.gdshaderinc)
uniform sampler2D heights : filter_nearest, repeat_disable;   // высоты земли, шаг 0.5 м
uniform sampler2D no_grass : filter_linear, repeat_disable;   // 1 — пол домов и пещер
uniform sampler2D burn_t : filter_linear, repeat_disable, hint_default_black;   // выгоревшая трава (12z9n_mix.gd): квадрат земли вокруг пожара
uniform sampler2D trail_t : filter_linear, repeat_disable, hint_default_black;   // примятая зверем трава (13h_tracks.gd): квадрат вокруг героя
uniform vec4 trail_at = vec4(0.0);                            // его угол, сторона (0 — следов нет) и насколько трава ниже
uniform float trail_light = 0.0;                              // насколько светлее травинки по краям следов: с них сбита роса
uniform vec3 burn_at = vec3(0.0);                             // его угол и сторона, м; сторона 0 — ничего не горело
uniform sampler2D blade_map : source_color, filter_linear, repeat_disable;   // цвет травинок биома, a — высота / 4
uniform float amount = 1.0;        // окно «Настройки» → «Трава и цветы»
uniform float far_m = 56.0;
uniform float full_distance = 9.0;
uniform float thinning = 1.25;
uniform float height = 0.36;
uniform float height_random = 0.6;
uniform float height_patch = 17.0;
uniform float width = 0.026;
uniform float width_random = 0.45;
uniform float sharp = 0.35;
uniform float fluff = 0.0;
uniform float tufts = 0.0;
uniform float tuft_size = 0.5;
uniform float bend = 0.55;
uniform float light_soft = 0.25;
uniform vec4 tip_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float tip_light = 0.55;
uniform float root_dark = 0.5;
uniform float color_random = 0.36;
uniform float dry_blades = 0.07;
uniform float wind = 0.3;
uniform float wind_speed = 1.3;
uniform vec2 wind_dir = vec2(0.82, 0.57);
uniform float wind_wave = 31.0;
uniform float wind_shiver = 0.18;
uniform float push = 0.9;
uniform float push_power = 0.9;
uniform vec3 hero;
uniform int critter_n = 0;           // существа в траве (12n_creatures.gd): вокруг каждого она примята
uniform vec4 critters[8];            // где и радиус
uniform float critter_cut = 0.8;      // на сколько ниже там трава
uniform vec3 eye;                  // камера игрока (в проходе теней CAMERA_POSITION_WORLD — не она)
uniform float blade_gloss = 0.2;
uniform float flower_amount = 2.2;
uniform float flower_size = 0.065;
uniform float flower_height = 1.0;
uniform float flower_clumps = 1.0;
uniform float flower_second = 0.2;
uniform vec3 flower_1 : source_color;
uniform vec3 flower_2 : source_color;
uniform vec3 flower_center : source_color;
// свои картинки: травинка и цветок
uniform sampler2D blade_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D flower_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool blade_pic = false;
uniform float blade_tex_width = 0.35;
uniform float blade_tex_tint = 0.0;
uniform float flower_tex_height = 0.5;
uniform float flower_tex_ratio = 1.0;   // ширина картинки цветка / её высота
varying float ember;      // тлеющий кончик травинки у огня
varying vec3 tone;
varying vec2 puv;
varying flat int pic;   // 0 — без картинки, 1 — травинка, 2 — цветок

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float hh(ivec2 i) {
	return texelFetch(heights, clamp(i, ivec2(0), textureSize(heights, 0) - 1), 0).r;
}
// середина ближайшего кустика: по одной точке в каждой клетке tuft_size
vec2 tuft_at(vec2 p) {
	vec2 c = floor(p / tuft_size);
	vec2 best = p;
	float bd = 1e9;
	for (int k = 0; k < 9; k++) {
		vec2 cc = c + vec2(float(k % 3) - 1.0, float(k / 3) - 1.0);
		vec2 q = (cc + 0.15 + 0.7 * vec2(hash(cc + 5.3), hash(cc + 47.1))) * tuft_size;
		float d = dot(q - p, q - p);
		if (d < bd) {
			bd = d;
			best = q;
		}
	}
	return best;
}

// VERTEX: x, z — корень в плитке, y — доля высоты 0..1. UV.x — бок −1..1.
// UV2.x — очередь травинки (вдали остаются первые), UV2.y — 0 травинка, 1 — стебель, 2 — лепесток, 3 — серединка, 4 — картинка цветка
void vertex() {
	vec2 org = MODEL_MATRIX[3].xz;
	vec2 p = VERTEX.xz + org;
	float t = VERTEX.y;
	float rank = UV2.x;
	vec2 cell = floor(p * 64.0);
	float r1 = hash(cell);
	float r2 = hash(cell + 71.7);
	float r3 = hash(cell + 191.3);
	pic = 0;
	puv = vec2(UV.x * 0.5 + 0.5, 1.0 - t);
	vec2 out_dir = vec2(0.0);   // от середины кустика наружу, длина 0..1
	// кустик сдвигает травинку не дальше полутора своих размеров: ту, что и так не видна, не ищем
	float flat_0 = max(distance(eye.xz, p) - tuft_size * 1.5, 0.0);
	bool maybe = flat_0 < far_m && rank <= clamp(pow(full_distance / max(flat_0, full_distance), thinning), 0.0, 1.0) * amount + 0.0001;
	if (UV2.y < 0.5 && maybe && (tufts > 0.0 || fluff > 0.0)) {
		vec2 c = tuft_at(p);
		out_dir = (p - c) / (tuft_size * 0.6);
		out_dir /= max(1.0, length(out_dir));
		p = mix(p, c + out_dir * tuft_size * 0.18, tufts);
	}
	// Травинки за краем видимости и те, что на этом расстоянии всё равно проредились, дальше не считаем: их больше половины.
	// Расстояние здесь без высоты, то есть не больше настоящего, — ни одна видимая травинка не пропадёт
	float flat_d = distance(eye.xz, p);
	bool seen = flat_d < far_m;
	if (UV2.y < 0.5) {
		seen = seen && rank <= clamp(pow(full_distance / max(flat_d, full_distance), thinning), 0.0, 1.0) * amount + 0.0001;
	} else if (seen) {
		// цветок не вырастет — не считаем и его: таких большинство
		float most = textureLod(biome_b, p / map_m, 0.0).a * flower_amount * mix(0.5, smoothstep(0.35, 0.65, textureLod(noise_t, p / 17.0, 0.0).r), flower_clumps);
		most = max(most, bloom_at(p));
		seen = rank <= clamp(most, 0.0, 1.0) * amount;
		// и на дороге цветы не растут, даже где она заросла травой (0.5 — край, 0.47 — чуть за ним)
		seen = seen && textureLod(roads, (p + 0.25) / road_px.x, 0.0).r < 0.47;
	}
	// страшной ночью, когда смотришь в небо снизу, травинки у самой камеры расступаются: иначе не видно спящих на проводах
	float look_up = smoothstep(0.12, 0.40, -INV_VIEW_MATRIX[2].y) * dread.x;
	seen = seen && r1 >= look_up * smoothstep(4.6, 3.0, flat_d);
	if (seen) {
		vec2 g = p * 2.0;
		ivec2 gi = ivec2(floor(g));
		vec2 f = fract(g);
		float h00 = hh(gi);
		float h10 = hh(gi + ivec2(1, 0));
		float h01 = hh(gi + ivec2(0, 1));
		float h11 = hh(gi + ivec2(1, 1));
		float y = mix(mix(h00, h10, f.x), mix(h01, h11, f.x), f.y);
		vec3 n = normalize(vec3(-(mix(h10, h11, f.y) - mix(h00, h01, f.y)) * 2.0, 1.0, -(mix(h01, h11, f.x) - mix(h00, h10, f.x)) * 2.0));
		float d = distance(eye, vec3(p.x, y, p.y));
		vec4 ba = textureLod(biome_a, p / map_m, 0.0);
		vec4 bm = textureLod(blade_map, p / map_m, 0.0);
		float fl = textureLod(biome_b, p / map_m, 0.0).a;
		// где трава не растёт: дорога, пляж, скала, дом, край карты
		float rut;
		float bare = road_bare(p, road_kind(p), textureLod(noise_t, p / 7.0, 0.0).r - 0.5, textureLod(noise_t, p / 1.9, 0.0).r - 0.5, rut);
		float ok = 1.0 - smoothstep(0.25, 0.7, bare + r3 * 0.2);
		ok *= smoothstep(0.1, 0.5, y - sand_y);
		ok *= 1.0 - smoothstep(far_lift.w - 4.0, far_lift.w, y);
		ok *= smoothstep(rock_cos - 0.02, rock_cos + 0.08, n.y);
		ok *= step(textureLod(no_grass, (p + 0.25) / road_px.x, 0.0).r, 0.02);
		float burn = 0.0;
		ember = 0.0;
		if (burn_at.z > 0.0) {
			vec2 bq = (p - burn_at.xy) / burn_at.z;
			vec2 bt = textureLod(burn_t, bq, 0.0).rg * step(0.0, bq.x) * step(0.0, bq.y) * step(bq.x, 1.0) * step(bq.y, 1.0);
			burn = bt.r;
			ember = bt.g * (0.35 + 0.65 * r3) * (0.7 + 0.3 * sin(TIME * (3.0 + 5.0 * r2) + r1 * 40.0)) * t;
			ok *= 1.0 - smoothstep(0.45, 0.8, burn + r3 * 0.2);
		}
		ok *= step(0.5, p.x) * step(0.5, p.y) * step(p.x, map_m - 0.5) * step(p.y, map_m - 0.5);
		float lush = textureLod(noise_t, p / height_patch, 0.0).r;
		float clump = textureLod(noise_t, p / 17.0, 0.0).r;
		float edge = 1.0 - smoothstep(far_m * 0.72, far_m, d);
		ok *= 1.0 - step(0.5, oil_bed(vec3(p.x, y, p.y)));   // не на дне озера
		float dead = max(max(blight_at(p), oil_at(p)), smoothstep(0.1, 0.45, burn));   // мёртвая земля: трава пожухла
		float tall = height * bm.a * 4.0 * (1.0 - 0.72 * dead);
		fl *= 1.0 - dead;
		if (dread.x > 0.0) {
			vec4 dr = dread_at(p);
			tall *= 1.0 - dread_dead.a * max(dr.x, dr.y) * (r2 > 0.9 ? 0.4 : 1.0);   // кое-где торчат сухие былинки
			fl *= 1.0 - dr.w;   // цветы на ночь прячутся
		}
		// на самой дороге трава низкая: её топчут
		tall *= mix(1.0, 0.4, smoothstep(0.5, 0.52, textureLod(roads, (p + 0.25) / road_px.x, 0.0).r));
		for (int i = 0; i < critter_n; i++) {
			float cd = distance(p, critters[i].xz);
			tall *= 1.0 - critter_cut * (1.0 - smoothstep(critters[i].w * 0.5, critters[i].w, cd)) * step(abs(critters[i].y - y), 1.5);
		}
		float trod = 0.0;
		if (trail_at.z > 0.0) {
			vec2 tq = (p - trail_at.xy) / trail_at.z;
			trod = textureLod(trail_t, tq, 0.0).r * step(0.0, tq.x) * step(0.0, tq.y) * step(tq.x, 1.0) * step(tq.y, 1.0);
			tall *= 1.0 - trail_at.w * smoothstep(0.25, 0.6, trod);
		}
		float ang = r1 * 6.2832;
		vec2 dir = vec2(cos(ang), sin(ang));
		vec2 side = vec2(-dir.y, dir.x);
		// порывы бегут по полю волнами
		float tm = TIME * wind_speed;
		float gust = textureLod(noise_t, p / wind_wave - wind_dir * tm * 0.04, 0.0).r;
		vec2 sway = wind_dir * (gust * 1.5 - 0.35 + wind_shiver * sin(tm * 2.3 + r2 * 6.28 + p.x)) * wind * (1.0 - dread_wave.w);
		vec2 away = p - hero.xz;
		float pd = length(away);
		float near_hero = push > 0.0 ? (1.0 - smoothstep(push * 0.35, push, pd)) * step(abs(hero.y - y), 1.5) : 0.0;
		vec2 shove = away / max(pd, 0.05) * near_hero * push_power;
		vec3 pos;
		if (UV2.y < 0.5) {
			// густота плавно падает с расстоянием, оставшиеся травинки шире: издали луг не редеет
			float dens = clamp(pow(full_distance / max(d, full_distance), thinning), 0.0, 1.0);
			float want = dens * amount * smoothstep(0.05, 0.6, ba.a);
			float keep = 1.0 - smoothstep(want * 0.85, want + 0.0001, rank);
			float k = ok * keep * edge;
			float hgt = tall * mix(1.0, (0.45 + lush * 0.9) * (0.6 + 0.8 * r2), height_random) * k;
			// у кустика середина выше краёв
			hgt *= 1.0 - max(fluff * 0.2, tufts * 0.45) * dot(out_dir, out_dir);
			float w = width * (1.0 - 0.3 * fluff) * (1.0 + width_random * (2.0 * r3 - 1.0) * 0.67) / sqrt(dens) * step(0.01, k);
			vec2 lean = dir * bend * (0.3 + r3) * (1.0 - 0.6 * fluff) + out_dir * fluff * 0.8 + sway + shove;
			float c = t * t;
			if (blade_pic) {
				pic = 1;
				w = blade_tex_width * (0.8 + 0.4 * r3) / sqrt(dens) * step(0.01, k);
				lean = lean * 0.5;
			} else {
				w *= 1.0 - t * sharp;
			}
			pos = vec3(p.x, y - 0.03, p.y);
			pos.xz += side * UV.x * w * 0.5 + lean * hgt * c;
			pos.y += hgt * t * (1.0 - 0.28 * min(1.5, dot(lean, lean)) * t) - hgt * near_hero * 0.5 * push_power * c;
			vec3 base = meadow(p, bm.rgb) * (1.0 + color_random * (r2 - 0.5));
			base = mix(base, dry_color, step(1.0 - dry_blades, r3) * 0.5);
			// к краю видимости травинка сливается с землёй
			float fade = smoothstep(far_m * 0.35, far_m * 0.95, d);
			tone = base * mix(mix(1.0 - root_dark, 1.0 + tip_light, t), 1.0, fade);
			tone = mix(tone, tip_color.rgb, tip_color.a * c);
			tone = mix(tone, tone * 1.5 + 0.1, trail_light * smoothstep(0.02, 0.3, trod));
		} else {
			float own = fl * flower_amount * mix(0.5, smoothstep(0.35, 0.65, clump), flower_clumps);
			float bl = bloom_at(p) * (1.0 - (dread.x > 0.0 ? dread_k(p) : 0.0));   // расцветшая земля
			float want = clamp(max(own, bl * mix(0.45, 1.0, smoothstep(0.3, 0.6, clump))), 0.0, 1.0) * amount;
			float k = ok * step(rank, want) * edge * step(0.01, ba.a) * (1.0 - trail_at.w * step(0.2, trod));
			// все точки одного цветка должны получить одни и те же случайные числа: они от очереди и плитки
			float s1 = hash(vec2(rank * 977.0, org.x + org.y * 3.0));
			float hgt = tall * flower_height * (0.75 + 0.5 * s1) * k;
			vec2 lean = sway * 0.8 + shove;
			pos = vec3(p.x, y, p.y);
			float big = flower_size * (0.8 + 0.5 * s1) * k * (1.0 + d / 30.0) * (1.0 + 0.35 * step(0.02, bl));
			vec2 off = UV;
			if (UV2.y < 1.5) {
				pos.xz += off * 0.006 * step(0.01, k) + lean * hgt * t * t;
				pos.y += hgt * t;
				tone = meadow(p, ba.rgb) * 0.7;
			} else if (UV2.y < 3.5) {
				pos.xz += lean * hgt + off * big;
				pos.y += hgt + dot(off, off) * big * 0.35 - dot(off, lean) * big * 0.5;
				tone = UV2.y > 2.5 ? flower_center : mix(s1 > 1.0 - flower_second ? flower_2 : flower_1, fract(s1 * 7.0) > 0.6 ? bloom_2.rgb : bloom_1.rgb, step(0.02, bl) * step(own, bl)) * (0.75 + 0.25 * dot(off, off));
			} else {
				// картинка цветка: две плоскости крест-накрест; UV — направление плоскости и бок
				pic = 2;
				float fh = flower_tex_height * (0.8 + 0.4 * s1) * k;
				float s = UV.x + UV.y > 0.0 ? 1.0 : -1.0;
				puv = vec2(s * 0.5 + 0.5, 1.0 - t);
				pos.xz += off * fh * flower_tex_ratio * 0.5 + lean * fh * t * t * 0.5;
				pos.y += fh * t - 0.02;
				tone = vec3(1.0);
			}
		}
		tone = blighted(tone, p);
		VERTEX = (VIEW_MATRIX * vec4(pos, 1.0)).xyz;
		// свет — как на земле под травинкой, с небольшим разбросом: поле не рябит
		vec3 bn = normalize(n + vec3(dir.x, 0.0, dir.y) * light_soft + vec3(out_dir.x, 0.0, out_dir.y) * fluff * 0.6);
		NORMAL = normalize((VIEW_MATRIX * vec4(bn, 0.0)).xyz);
	} else {
		VERTEX = vec3(0.0);   // все точки травинки в одном месте — рисовать нечего
		NORMAL = vec3(0.0, 1.0, 0.0);
		tone = vec3(0.0);
	}
}

void fragment() {
	ALBEDO = tone * (1.0 - 0.6 * ember);
	EMISSION = vec3(1.0, 0.26, 0.04) * ember * ember * 1.6;
#ifdef PICTURES
	if (pic > 0) {
		vec4 c = pic == 1 ? texture(blade_tex, puv) : texture(flower_tex, puv);
		if (c.a < 0.5) {
			discard;
		}
		ALBEDO = c.rgb * (pic == 1 ? mix(vec3(1.0), tone * 2.0, blade_tex_tint) : vec3(1.0));
	}
#endif
	ROUGHNESS = 1.0 - blade_gloss;
	SPECULAR = 0.15;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;   // у изнанки движок переворачивает нормаль — возвращаем: обе стороны освещены одинаково
	}
}
