shader_type spatial;
// ГЛАДКАЯ ЗЕМЛЯ: трава, дорога, песок и камень на склонах. Настройки — config/ground.tres и группа «Гладкая земля» биомов.
#include "res://shaders/ground_common.gdshaderinc"
#include "res://shaders/texture_lay.gdshaderinc"
#include "res://shaders/far_haze.gdshaderinc"
// картинки земли и скал — стопками: у каждого биома свой номер слоя (layer_map: r — земля, g — скалы)
uniform sampler2DArray ground_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_nrm : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rock_nrm : filter_linear_mipmap, repeat_enable;
uniform sampler2D layer_map : filter_nearest, repeat_disable;
uniform vec4 ground_par[32];   // x — метров на картинку, y — свой цвет картинки, z — 1: луг (пятна), 0: голая земля, w — вытянута
uniform vec4 rock_par[32];     // x, y — так же, z — вытянута
uniform vec4 ground_lay[32];   // поворот и сдвиг картинки, м (texture_lay.gdshaderinc)
uniform vec4 rock_lay[32];     // то же, сдвиг — в долях картинки
uniform vec4 road_lay[16];
uniform vec4 sand_lay = vec4(1.0, 0.0, 0.0, 0.0);
uniform float sand_stretch = 1.0;
// картинки дорог — стопкой: слой = вид дороги
uniform sampler2DArray road_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray road_nrm : filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_nrm : filter_linear_mipmap, repeat_enable;
uniform bool bumpy = false;    // есть ли карты нормалей у травы, дороги или песка
uniform float sand_size = 3.0;
uniform float sand_own_color = 0.35;
uniform vec4 road_col[16];    // rgb — цвет, a — свой цвет картинки
uniform vec4 road_tints[16];   // a — трещины
uniform vec4 road_line[16];    // rgb — середина, a — насколько видна разметка
uniform vec4 road_line2[16];   // rgb — линии по краям, a — вытянута картинка
uniform vec3 sand_tint : source_color = vec3(1.0);
uniform vec3 rock_tint : source_color = vec3(1.0);
uniform sampler2D beach : source_color, filter_linear, repeat_disable;   // цвет берега по биомам
uniform float grass_mix = 0.45;
uniform float rock_edge_soft = 0.12;
uniform float rock_big = 0.7;
uniform float rock_layers = 0.4;
uniform float ground_bumps = 1.0;
uniform float rock_bumps = 1.0;
uniform float wet = 0.28;
uniform float gloss = 0.05;
uniform float ground_dark = 0.32;   // под травинками земля темнее
uniform float blade_far = 56.0;
// песок: рябь, искры, отлив (ground.tres → «Песок: рябь и блеск»)
uniform float ripples = 1.0;
uniform float ripple_size = 0.32;
uniform float ripple_waves = 0.7;
uniform float ripple_waves_size = 2.2;
uniform vec2 ripple_dir = vec2(0.7, 0.7);
uniform float ripple_curve = 0.7;
uniform float ripple_shore = 0.4;
uniform float glitter = 0.7;
uniform float glitter_size = 0.02;
uniform float sand_sheen = 0.35;
uniform float sand_rim = 0.4;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

// рисунок картинки поверх нужного цвета: средний цвет картинки — её самый мелкий мип
vec3 tint(vec3 px, vec3 mean, vec3 col, float own) {
	return mix(col * px / max(mean, vec3(0.01)), px, own);
}

// один ряд волн песка: высота (−0.5..0.5) и наклон поперёк. Пологая сторона длинная, крутая — короткая.
// px — сколько волн в пикселе: дальние волны тают, а не рябят
vec2 ripple_row(float ph, float px) {
	float t = fract(ph);
	float up = smoothstep(0.0, 0.68, t);
	float down = 1.0 - smoothstep(0.68, 1.0, t);
	float s = t < 0.68 ? t / 0.68 : (1.0 - t) / 0.32;
	float slope = 6.0 * s * (1.0 - s) * (t < 0.68 ? 1.0 / 0.68 : -1.0 / 0.32);
	return vec2(up * down - 0.5, slope) * (1.0 - smoothstep(0.18, 0.55, px));
}

// рябь: xy — наклон земли по x и z, z — высота: впадинки темнее, гребешки светлее
vec3 sand_waves(vec2 p, vec2 dx, vec2 dy) {
	float along = dot(p, vec2(-ripple_dir.y, ripple_dir.x));
	float across = dot(p, ripple_dir);
	float du = max(abs(dot(dx, ripple_dir)), abs(dot(dy, ripple_dir)));
	vec3 r = vec3(0.0);
	// линии изгибает шум: вдоль ряби он растянут, поэтому гребешки длинные, но то сходятся, то рвутся
	float bend = (texture(noise_t, vec2(along, across * 1.6) / 34.0).r - 0.5) * 4.5 + (texture(noise_t, vec2(along, across * 2.0) / 7.5 + 0.37).r - 0.5) * 0.35;
	bend *= ripple_curve;
	if (ripple_waves > 0.0 && du < ripple_waves_size) {
		vec2 w = ripple_row((across + bend * 1.2) / ripple_waves_size, du / ripple_waves_size) * ripple_waves;
		float patchy = smoothstep(0.35, 0.65, texture(noise_t, p / 47.0).r);
		w *= 0.35 + 0.65 * patchy;
		r += vec3(ripple_dir * w.y * 0.09, w.x * 0.6);
	}
	if (ripples > 0.0 && du < ripple_size) {
		vec2 w = ripple_row((across + bend * 0.55) / ripple_size, du / ripple_size) * ripples;
		float patchy = smoothstep(0.3, 0.6, texture(noise_t, p.yx / 23.0 + 0.6).r);
		w *= 0.4 + 0.6 * patchy;
		r += vec3(ripple_dir * w.y * 0.12, w.x);
	}
	return r;
}

vec3 road_layer(int k, vec2 p, vec2 dx, vec2 dy, out vec3 bump) {
	float size = road_rut_par[k].w;
	vec4 lay = road_lay[k];
	float st = road_line2[k].a;
	p = lay_at(p, lay, st);
	dx = lay_dir(dx, lay, st);
	dy = lay_dir(dy, lay, st);
	vec3 q = vec3(p / size, float(k));
	bump = bumpy ? textureGrad(road_nrm, q, dx / size, dy / size).xyz * 2.0 - 1.0 : vec3(0.0, 0.0, 1.0);
	bump.xy = lay_bump(bump.xy, lay * vec4(1.0, -1.0, 1.0, 1.0));
	return tint(textureGrad(road_tex, q, dx / size, dy / size).rgb, textureLod(road_tex, vec3(0.5, 0.5, float(k)), 12.0).rgb, road_col[k].rgb, road_col[k].a) * road_tints[k].rgb;
}

// земля биома: слой номер l. dx, dy — производные места: так мипы верны и внутри ветвлений
vec3 ground_layer(int l, vec2 p, vec2 dx, vec2 dy, vec3 base, float nz, out vec3 bump) {
	vec4 par = ground_par[l];
	vec4 lay = ground_lay[l];
	float f = float(l);
	vec2 wpos = p;   // пятна луга от картинки не зависят
	p = lay_at(p, lay, par.w);
	dx = lay_dir(dx, lay, par.w);
	dy = lay_dir(dy, lay, par.w);
	vec2 q = p / par.x;
	vec3 px = textureGrad(ground_tex, vec3(q, f), dx / par.x, dy / par.x).rgb;
	if (grass_mix > 0.0 && par.z > 0.5) {
		// та же картинка крупнее и под углом: не видно повтора
		mat2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
		float s = par.x * 2.7;
		vec3 b = textureGrad(ground_tex, vec3(r * p / s, f), r * dx / s, r * dy / s).rgb;
		px = mix(px, b, clamp(grass_mix + nz * 1.4, 0.0, 1.0));
	}
	bump = vec3(0.0, 0.0, 1.0);
	if (bumpy) {
		bump = textureGrad(ground_nrm, vec3(q, f), dx / par.x, dy / par.x).xyz * 2.0 - 1.0;
		bump.xy = lay_bump(bump.xy, lay * vec4(1.0, -1.0, 1.0, 1.0));
	}
	vec3 mean = textureLod(ground_tex, vec3(0.5, 0.5, f), 12.0).rgb;
	if (par.z > 0.5) {
		return tint(px, mean, meadow(wpos, base), par.y);
	}
	// голая земля (пустыня, снег): без своей доли цвета от картинки только рябь, иначе снег желтеет
	return mix(base * px.g / max(mean.g, 0.01), px, max(par.y, 0.0));
}

void fragment() {
	vec3 n = normalize(wn);
	vec2 p = wp.xz;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	vec3 wdx = dFdx(wp);
	vec3 wdy = dFdy(wp);
	float nz = texture(noise_t, p / 5.0).r - 0.5;
	vec4 ba = texture(biome_a, p / map_m);
	vec4 bb = texture(biome_b, p / map_m);
	vec4 shore = texture(beach, p / map_m);   // цвет берега; a — песок ли сама земля
	float stone = rock_cos - 0.14 * shore.a;   // песок держится и на склонах покруче, чем трава
	float rock = 1.0 - smoothstep(stone - rock_edge_soft * 0.58, stone + rock_edge_soft * 0.42 + 0.001, n.y + nz * rock_edge_soft * 1.17);
	vec3 col = vec3(0.0);
	float rough = 1.0 - gloss;
	vec3 nn = n;
	float dust = 0.0;       // сколько здесь песка
	ivec2 cells = textureSize(layer_map, 0);
	if (rock < 0.995) {
		float sand = sand_at(wp.y, p);
		dust = mix(shore.a, ripple_shore, sand) * (1.0 - rock);
		vec3 g = vec3(0.0);
		vec3 bump = vec3(0.0, 0.0, 1.0);
		if (sand < 0.99) {
			// граница биомов: четыре соседние клетки, края сдвинуты шумом. Внутри биома слой один
			vec2 q = p / map_m * vec2(cells) - 0.5 + nz * 0.9;
			ivec2 b = ivec2(floor(q));
			vec2 f = smoothstep(0.1, 0.9, fract(q));
			int id[4];
			float w[4] = {(1.0 - f.x) * (1.0 - f.y), f.x * (1.0 - f.y), (1.0 - f.x) * f.y, f.x * f.y};
			for (int k = 0; k < 4; k++) {
				id[k] = int(texelFetch(layer_map, clamp(b + ivec2(k & 1, k >> 1), ivec2(0), cells - 1), 0).r * 255.0 + 0.5);
			}
			if (id[0] == id[1] && id[0] == id[2] && id[0] == id[3]) {
				g = ground_layer(id[0], p, dx, dy, ba.rgb, nz, bump);
			} else {
				bump = vec3(0.0);
				for (int k = 0; k < 4; k++) {
					if (w[k] > 0.01) {
						vec3 bk;
						g += ground_layer(id[k], p, dx, dy, ba.rgb, nz, bk) * w[k];
						bump += bk * w[k];
					}
				}
			}
			float under = ground_dark * smoothstep(0.1, 0.6, ba.a);
			g *= 1.0 - under * (1.0 - smoothstep(0.0, blade_far, distance(CAMERA_POSITION_WORLD.xz, p)));
		}
		if (sand > 0.01) {
			vec2 sp = lay_at(p, sand_lay, sand_stretch) / sand_size;
			vec2 sdx = lay_dir(dx, sand_lay, sand_stretch) / sand_size;
			vec2 sdy = lay_dir(dy, sand_lay, sand_stretch) / sand_size;
			vec3 s = textureGrad(sand_tex, sp, sdx, sdy).rgb;
			vec3 sc = tint(s, textureLod(sand_tex, vec2(0.5), 12.0).rgb, shore.rgb, sand_own_color) * sand_tint;
			// мокрая кромка у воды
			sc *= 1.0 - wet * (1.0 - smoothstep(0.0, 0.35, wp.y - sand_y + 0.6));
			g = mix(g, sc, sand);
			if (bumpy) {
				vec3 sb = textureGrad(sand_nrm, sp, sdx, sdy).xyz * 2.0 - 1.0;
				sb.xy = lay_bump(sb.xy, sand_lay * vec4(1.0, -1.0, 1.0, 1.0));
				bump = mix(bump, sb, sand);
			}
		}
		// вид дороги меняется пятнами: место чуть сдвинуто шумом
		int rk = road_kind(p + nz * 0.8);
		float rut;
		float road = road_bare(p, rk, texture(noise_t, p / 7.0).r - 0.5, texture(noise_t, p / 1.9).r - 0.5, rut) * (1.0 - sand);
		if (road > 0.01) {
			vec3 rb;
			vec3 r = road_layer(rk, p, dx, dy, rb);
			r *= 1.0 - 0.5 * rut;
			float cr = road_tints[rk].a;
			float ln = road_line[rk].a;
			if (cr > 0.0 || ln > 0.0) {
				vec4 rm = textureLod(roads, (p + 0.25) / road_px.x, 0.0);
				float side = (rm.r * 255.0 - 128.0) / 32.0;
				float mid = rm.b * 255.0 / 32.0 - 4.0;
				float px = max(length(dx), length(dy));
				float worn = texture(noise_t, p / 1.3).r;
				float fade = 1.0 / (1.0 + px * 6.0);
				// заплаты и пятна, потом трещины: тонкие изломанные линии по шуму
				r *= 1.0 + 0.45 * cr * (texture(noise_t, p / 19.0).r - 0.5);
				float c1 = abs(texture(noise_t, p / 13.0).r - 0.5 + (worn - 0.5) * 0.05);
				float c2 = abs(texture(noise_t, p.yx / 6.0 + 0.3).r - 0.47);
				float ck = (1.0 - smoothstep(0.0, 0.012 + px * 0.05, c1)) + (1.0 - smoothstep(0.0, 0.014 + px * 0.05, c2)) * smoothstep(0.45, 0.6, texture(noise_t, p / 31.0).r);
				r *= 1.0 - 0.75 * min(ck, 1.0) * cr * fade;
				float keep = ln * smoothstep(0.62 - ln * 0.5, 0.78 - ln * 0.5, worn);
				float w = 0.07 + px * 0.5;
				float center = (1.0 - smoothstep(w, w + 0.03 + px, abs(mid))) * smoothstep(0.5, 0.56, rm.a) * step(2.0, side);
				float brim = 1.0 - smoothstep(0.05 + px * 0.3, 0.09 + px, abs(side - 0.45));
				r = mix(r, road_line[rk].rgb, center * keep * 0.07 / w);
				r = mix(r, road_line2[rk].rgb, brim * keep * 0.8);
			}
			g = mix(g, r, road);
			dust *= 1.0 - road;
			bump = mix(bump, rb, road);
		}
		col = g;
		nn = normalize(n + vec3(bump.x, 0.0, -bump.y) * ground_bumps * (1.0 - rock));
		if (dust > 0.01) {
			// на крутом осыпающемся склоне ряби нет
			vec3 w = sand_waves(p, dx, dy) * dust * smoothstep(0.8, 0.9, n.y);
			nn = normalize(nn - vec3(w.x, 0.0, w.y));
			col *= 1.0 + w.z * 0.24;
		}
	}
	if (rock > 0.005) {
		ivec2 rc = clamp(ivec2(p / map_m * vec2(cells) + nz * 1.5), ivec2(0), cells - 1);
		int rl = int(texelFetch(layer_map, rc, 0).g * 255.0 + 0.5);
		float f = float(rl);
		float size = rock_par[rl].x;
		// с какой стороны класть картинку — по настоящему наклону грани: иначе на обрывах она растягивается
		vec3 fn = normalize(cross(wdx, wdy));
		fn *= dot(fn, n) < 0.0 ? -1.0 : 1.0;
		vec3 w = pow(abs(fn), vec3(4.0));
		w /= w.x + w.y + w.z;
		vec3 q = wp / size;
		vec3 gx = wdx / size;
		vec3 gy = wdy / size;
		// три стороны: место на картинке и его производные с поворотом, сдвигом и вытянутостью
		float st = rock_par[rl].z;
		vec4 lx = lay_wall(rock_lay[rl], fn.x > 0.0 ? -1.0 : 1.0);
		vec4 ly = rock_lay[rl] * vec4(1.0, 1.0, 1.0, -1.0);   // сверху «вверх» — это на север
		vec4 lz = lay_wall(rock_lay[rl], fn.z > 0.0 ? 1.0 : -1.0);
		vec2 ux = lay_at(q.zy, lx, st);
		vec2 uy = lay_at(q.xz, ly, st);
		vec2 uz = lay_at(q.xy, lz, st);
		vec2 uxx = lay_dir(gx.zy, lx, st);
		vec2 uxy = lay_dir(gy.zy, lx, st);
		vec2 uyx = lay_dir(gx.xz, ly, st);
		vec2 uyy = lay_dir(gy.xz, ly, st);
		vec2 uzx = lay_dir(gx.xy, lz, st);
		vec2 uzy = lay_dir(gy.xy, lz, st);
		vec3 px = textureGrad(rock_tex, vec3(ux, f), uxx, uxy).rgb * w.x + textureGrad(rock_tex, vec3(uy, f), uyx, uyy).rgb * w.y
			+ textureGrad(rock_tex, vec3(uz, f), uzx, uzy).rgb * w.z;
		vec3 mean = max(textureLod(rock_tex, vec3(0.5, 0.5, f), 12.0).rgb, vec3(0.01));
		vec3 r;
		if (rock_big > 0.0) {
			// тот же камень крупнее; где-то главнее мелкий рисунок, где-то крупный: стена не выглядит обоями
			vec4 lb = lay_wall(rock_lay[rl], fn.z > fn.x ? 1.0 : -1.0);
			vec2 k = vec2(0.23, 0.299);
			vec2 bq = lay_at(vec2(q.x + q.z, q.y), lb, st) * k;
			vec3 big = textureGrad(rock_tex, vec3(bq + 0.37, f), lay_dir(vec2(gx.x + gx.z, gx.y), lb, st) * k, lay_dir(vec2(gy.x + gy.z, gy.y), lb, st) * k).rgb;
			float big_k = smoothstep(0.35, 0.65, texture(noise_t, vec2(q.x + q.z, q.y) * 0.31).r);
			r = tint(mix(px, big, big_k * min(rock_big * 1.07, 1.0)), mean, bb.rgb, rock_par[rl].y) * mix(vec3(1.0), big / mean, rock_big);
		} else {
			r = tint(px, mean, bb.rgb, rock_par[rl].y);
		}
		r *= rock_tint * (1.0 + rock_layers * (texture(noise_t, vec2((q.x + q.z) * 0.06, q.y * 0.7)).r - 0.5));
		col = mix(col, r, rock);
		rough = mix(rough, max(rough - 0.07, 0.0), rock);
		vec2 tx = lay_bump(textureGrad(rock_nrm, vec3(ux, f), uxx, uxy).xy * 2.0 - 1.0, lx);
		vec2 ty = lay_bump(textureGrad(rock_nrm, vec3(uy, f), uyx, uyy).xy * 2.0 - 1.0, ly);
		vec2 tz = lay_bump(textureGrad(rock_nrm, vec3(uz, f), uzx, uzy).xy * 2.0 - 1.0, lz);
		vec3 d = vec3(0.0, tx.y, tx.x) * w.x + vec3(ty.x, 0.0, ty.y) * w.y + vec3(tz.x, tz.y, 0.0) * w.z;
		nn = normalize(nn + d * rock_bumps * rock);
	}
	float shine = 0.25;
	if (dust > 0.01) {
		dust *= 1.0 - blight_at(p);
		vec3 eye = normalize(CAMERA_POSITION_WORLD - wp);
		float rim = 1.0 - clamp(dot(nn, eye), 0.0, 1.0);
		rim *= rim;
		col *= 1.0 + sand_rim * rim * rim * dust;
		rough = mix(rough, 0.55, sand_sheen * dust);
		shine = mix(shine, 0.6, sand_sheen * dust);
		// искры: отдельные песчинки повёрнуты как попало и ловят солнце. Зерно не мельче пикселя, дальше тает
		float px = max(length(dx), length(dy));
		float grain = glitter_size * exp2(max(ceil(log2(px * 1.6 / glitter_size)), 0.0));
		if (glitter > 0.0 && grain < 0.5) {
			vec2 q = p / grain;
			vec3 h = fract(vec3(dot(floor(q), vec2(0.1031, 0.1713)), dot(floor(q), vec2(0.2217, 0.0973)), dot(floor(q), vec2(0.0719, 0.2939))));
			h += dot(h, h.yzx + 33.33);
			h = fract((h.xxy + h.yzz) * h.zyx);
			float dot_k = 1.0 - smoothstep(0.25, 0.5, length(fract(q) - 0.5));
			float spark = dot_k * step(1.0 - 0.05 * min(glitter, 1.0), h.z) * dust * (1.0 - smoothstep(0.12, 0.5, grain));
			nn = normalize(nn + vec3(h.x - 0.5, 0.0, h.y - 0.5) * 1.6 * spark);
			col *= 1.0 + 0.35 * spark;   // повёрнутая от солнца песчинка не чернеет
			rough = mix(rough, 0.2, spark);
			shine = mix(shine, min(0.7 * max(glitter, 1.0), 1.0), spark);
		}
	}
	// снег на вершинах высоких гор: на уступах лежит, на отвесных стенах — нет
	float snow = smoothstep(far_lift.w - 3.0, far_lift.w + 5.0, wp.y + nz * 6.0) * smoothstep(0.55, 0.8, n.y + nz * 0.2);
	col = mix(col, vec3(0.84, 0.9, 1.0), snow);
	nn = normalize(mix(nn, n, snow * 0.7));
	ALBEDO = blighted(bedded(col, wp), wp.xz);
	FOG = far_haze(wp, CAMERA_POSITION_WORLD);
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	ROUGHNESS = mix(rough, 0.3, oil_at(wp.xz));   // мазут блестит
	SPECULAR = shine;
}
