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
uniform sampler2DArray rock_hgt : filter_linear_mipmap, repeat_enable;   // высота камня: светлое торчит
uniform vec4 rock_par[32];     // x, y — так же, z — вытянута, w — рельеф, м
uniform vec4 rock_par2[32];    // неровности, тёмные трещины, крупный рисунок (у породы — пятна), налёт сверху
uniform vec4 rock_par3[32];    // rgb — оттенок, a — большие выпуклости, м
uniform float rock_crumb[32];  // мелкая крошка вблизи
uniform vec4 rock_cover[32];   // rgb — цвет налёта, a — горизонтальные слои
uniform float relief_far = 40.0;     // дальше от камеры стены ровные: там и меши простые
uniform float rock_detail = 0.35;
uniform float cube = 0.15;           // скалы из кубиков: сторона кубика, м
uniform float cube_pic = 1.0;        // сколько цвета кубику даёт порода
uniform float cube_grass = 0.0;      // трава на уступах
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
uniform sampler2D beach : source_color, filter_linear, repeat_disable;   // цвет берега по биомам
uniform float grass_mix = 0.45;
uniform float rock_edge_soft = 0.12;
uniform float ground_bumps = 1.0;
uniform float wet = 0.28;
uniform float wet_height = 0.35;
uniform float water_y = -2.6;       // уровень воды
uniform float gloss = 0.05;
uniform float ground_dark = 0.32;   // под травинками земля темнее
uniform float blade_far = 56.0;
uniform float far_grass = 0.0;      // трава вдалеке, где травинок уже нет (world.tres → start_view_grass)
uniform float wind_speed = 1.3;     // ветер — тот же, что у травинок
uniform vec2 wind_dir = vec2(0.82, 0.57);
// рыхлая земля: [0] — песок, [1] — снег. Настройки одинаковые (ground.tres → «Песок: …» и «Снег: …»), кладёт их _sg_loose в 07g_smooth_ground.gd
uniform vec4 loose_wave[2];    // рябь: глубина, шаг, м; волны под ней: глубина, ширина, м
uniform vec4 loose_way[2];     // куда дул ветер, изгиб линий, насколько рябь лежит пятнами
uniform vec4 loose_shine[2];   // искры, размер искры, м; отлив, светлый край
uniform vec4 loose_look[2];    // впадинки темнее, где у волны гребешок (0.5 — посередине), зернистость, сколько видно картинку
uniform vec4 loose_spot[2];    // большие пятна, их ширина, м
uniform vec4 loose_shade[2];   // цвет впадин и крутых склонов, a — сколько его
uniform vec4 loose_top[2];     // цвет гребешков, a — сколько его
uniform float ripple_shore = 0.4;
varying vec3 wp;
varying vec3 wn;
varying vec3 flat_p;       // место до того, как рельеф его сдвинул: по нему лежат картинки скал
varying vec3 wall;         // наклон самой стены
varying float walled;      // есть ли он у этой точки
varying vec3 swell;        // поворот света от больших выпуклостей

// скала у точки: слой стопок (номер породы)
int rock_layer(vec2 p) {
	ivec2 cells = textureSize(layer_map, 0);
	return int(texelFetch(layer_map, clamp(ivec2(p / map_m * vec2(cells)), ivec2(0), cells - 1), 0).g * 255.0 + 0.5);
}

// камень кладётся с трёх сторон. a — место в метрах, делённое на размер картинки (или его производная)
struct Sides { vec4 lx; vec4 ly; vec4 lz; float st; };

Sides rock_sides(int l, vec3 n) {
	vec4 lay = rock_lay[l];
	return Sides(lay_wall(lay, n.x > 0.0 ? -1.0 : 1.0), lay * vec4(1.0, 1.0, 1.0, -1.0), lay_wall(lay, n.z > 0.0 ? 1.0 : -1.0), rock_par[l].z);
}

// какая сторона главнее. h — высота камня с каждой: на стыке побеждает то, что торчит, а не размытая смесь
vec3 rock_mix(vec3 n, vec3 h) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 k = w + h * 0.35 * smoothstep(0.0, 0.2, w);
	k = max(k - max(k.x, max(k.y, k.z)) + 0.2, 0.0);
	return k / (k.x + k.y + k.z);
}

// сторона, которую rock_mix всё равно отбросит, как бы высоко камень ни торчал: её картинку можно не читать
bvec3 rock_seen(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return greaterThan(w, vec3(0.05 * (w.x + w.y + w.z)));
}

// большие выпуклости стены, −0.5..0.5
float swell_at(vec3 q) {
	return textureLod(noise_t, vec2(q.x + q.z * 0.37, q.y * 1.4 + q.z * 0.21) / 23.0, 2.0).r * 0.5
		+ textureLod(noise_t, vec2(q.z - q.x * 0.43, q.y * 1.2 - q.x * 0.17) / 17.0 + 0.4, 2.0).r * 0.5 - 0.5;
}

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flat_p = at;
	wn = NORMAL;
	walled = UV.y;
	wall = vec3(UV2.x, sqrt(max(1.0 - dot(UV2, UV2), 0.0)), UV2.y);
	swell = vec3(0.0);
	float far = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, at);
	walled = UV.y > 1.5 ? 2.0 : walled;
	float k = UV.x * (1.0 - smoothstep(relief_far * 0.7, relief_far, far));
	if (k > 0.0) {
		int l = rock_layer(at.xz);
		vec4 par = rock_par[l];
		float push = 0.0;
		if (par.w > 0.0) {
			float f = float(l);
			Sides s = rock_sides(l, wall);
			vec3 q = at / par.x;
			float lod = max(log2(rock_detail * (1.0 + smoothstep(12.0, 24.0, far)) / par.x * float(textureSize(rock_hgt, 0).x)) + 1.7, 0.0);      // мягче сетки: SG_SOFT в 07g_smooth_ground.gd
			bvec3 see = rock_seen(wall);
			vec3 h = vec3(0.0);
			if (see.x) {
				h.x = textureLod(rock_hgt, vec3(lay_at(q.zy, s.lx, s.st), f), lod).r;
			}
			if (see.y) {
				h.y = textureLod(rock_hgt, vec3(lay_at(q.xz, s.ly, s.st), f), lod).r;
			}
			if (see.z) {
				h.z = textureLod(rock_hgt, vec3(lay_at(q.xy, s.lz, s.st), f), lod).r;
			}
			push = (dot(h, rock_mix(wall, h)) - 0.6) * par.w;
		}
		float big = rock_par3[l].w;
		if (big > 0.0) {
			float b = swell_at(at);
			push += (b - 0.05) * 1.6 * big;
			vec3 g = vec3(swell_at(at + vec3(0.5, 0.0, 0.0)), swell_at(at + vec3(0.0, 0.5, 0.0)), swell_at(at + vec3(0.0, 0.0, 0.5))) - b;
			g *= 3.2 * big * k;
			swell = g - wall * dot(g, wall);
		}
		at += wall * push * k;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	}
	wp = at;
}

// рисунок картинки поверх нужного цвета: средний цвет картинки — её самый мелкий мип
vec3 tint(vec3 px, vec3 mean, vec3 col, float own) {
	return mix(col * px / max(mean, vec3(0.01)), px, own);
}

// один ряд волн песка: высота (−0.5..0.5) и наклон поперёк. Пологая сторона длинная, крутая — короткая.
// px — сколько волн в пикселе: дальние волны тают, а не рябят
vec2 ripple_row(float ph, float px, float top) {
	float t = fract(ph);
	float up = smoothstep(0.0, top, t);
	float down = 1.0 - smoothstep(top, 1.0, t);
	float s = t < top ? t / top : (1.0 - t) / (1.0 - top);
	float slope = 6.0 * s * (1.0 - s) * (t < top ? 1.0 / top : -1.0 / (1.0 - top));
	return vec2(up * down - 0.5, slope) * (1.0 - smoothstep(0.18, 0.55, px));
}

// рябь: xy — наклон земли по x и z, z — высота: впадинки темнее, гребешки светлее
vec3 sand_waves(int k, vec2 p, vec2 dx, vec2 dy) {
	vec4 wave = loose_wave[k];
	vec2 ripple_dir = loose_way[k].xy;
	float top = loose_look[k].y;
	float spotty = loose_way[k].w;
	float along = dot(p, vec2(-ripple_dir.y, ripple_dir.x));
	float across = dot(p, ripple_dir);
	float du = max(abs(dot(dx, ripple_dir)), abs(dot(dy, ripple_dir)));
	vec3 r = vec3(0.0);
	// линии изгибает шум: вдоль ряби он растянут, поэтому гребешки длинные, но то сходятся, то рвутся
	float bend = (texture(noise_t, vec2(along, across * 1.6) / 34.0).r - 0.5) * 4.5 + (texture(noise_t, vec2(along, across * 2.0) / 7.5 + 0.37).r - 0.5) * 0.35;
	bend *= loose_way[k].z;
	if (wave.z > 0.0 && du < wave.w) {
		vec2 w = ripple_row((across + bend * 1.2) / wave.w, du / wave.w, top) * wave.z;
		float patchy = smoothstep(0.35, 0.65, texture(noise_t, p / 47.0).r);
		w *= 1.0 - spotty * (1.0 - patchy);
		r += vec3(ripple_dir * w.y * 0.09, w.x * 0.6);
	}
	if (wave.x > 0.0 && du < wave.y) {
		vec2 w = ripple_row((across + bend * 0.55) / wave.y, du / wave.y, top) * wave.x;
		float patchy = smoothstep(0.3, 0.6, texture(noise_t, p.yx / 23.0 + 0.6).r);
		w *= 1.0 - spotty * 0.923 * (1.0 - patchy);
		r += vec3(ripple_dir * w.y * 0.12, w.x);
	}
	return r;
}

vec2 tuft_hash(vec2 c) {
	vec3 q = fract(c.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

// нарисованные кустики травы: стоят на своих местах в мире, но всегда повёрнуты к камере, как настоящие издали.
// rt — вправо от взгляда, up — вверх по экрану (на земле), size — шаг, м. x — светлота, y — есть ли травинка, z — цветок
vec3 far_tufts(vec2 p, float size, vec2 rt, vec2 up, float lean) {
	vec3 r = vec3(0.0);
	float front = 1e9;
	vec2 c = floor(p / size);
	for (int k = 0; k < 9; k++) {
		vec2 id = c + vec2(float(k % 3 - 1), float(k / 3 - 1));
		vec2 h = tuft_hash(id);
		vec2 q = p / size - id - 0.5 - (h - 0.5) * 0.9;
		float y = dot(q, up) / (0.7 + 0.5 * h.y);
		if (y < 0.0 || y > 1.0) {
			continue;
		}
		float x = dot(q, rt) - lean * y * y * 0.45;
		float blade = clamp(round(x / (0.34 * y + 0.02)), -1.0, 1.0);
		float s = 1.0 - smoothstep(0.0, 0.2, abs(x - blade * 0.34 * y) - 0.1 * (1.0 - y));
		float at = dot(id + h, up);
		if (s > 0.3 && at < front) {   // ближний кустик закрывает дальний
			front = at;
			r = vec3(y + (h.x - 0.5) * 0.35, s, step(0.94, h.x) * step(0.7, y) * step(abs(blade), 0.5));
		}
	}
	return r;
}

vec3 far_meadow(vec3 col, vec2 p, vec3 n, vec3 cam) {
	vec3 eye = cam - wp;
	float d = length(eye);
	float k = far_grass * smoothstep(blade_far * 0.55, blade_far * 1.05, d) * smoothstep(0.75, 0.88, n.y);
	if (k < 0.01) {
		return col;
	}
	vec2 fw = -normalize(eye.xz + vec2(1e-5));
	vec2 rt = vec2(-fw.y, fw.x);
	vec2 up = fw * clamp(dot(n, eye) / (d * n.y), 0.3, 1.0);   // склон лежит под углом: кустик вытянут вдоль него
	// порыв ветра: широкие светлые волны
	float tm = TIME * wind_speed;
	float gust = texture(noise_t, p / 190.0 - wind_dir * tm * 0.012).r * 0.6 + texture(noise_t, p.yx / 83.0 - wind_dir.yx * tm * 0.03).r * 0.4;
	gust = smoothstep(0.42, 0.68, gust);
	float lean = (gust - 0.3) * 1.3 * sign(dot(wind_dir, rt));
	// чем дальше, тем крупнее кустики: на экране они одинаковые. Между размерами — плавная смена
	float l = log2(d * 0.017);
	float f = smoothstep(0.35, 0.65, fract(l));
	vec3 a = f < 1.0 ? far_tufts(p, exp2(floor(l)), rt, up, lean) : vec3(0.0);
	vec3 b = f > 0.0 ? far_tufts(p + 37.0, exp2(floor(l) + 1.0), rt, up, lean) : vec3(0.0);
	float shade = mix((a.x - 0.35) * a.y, (b.x - 0.35) * b.y, f);
	float bare = 1.0 - mix(a.y, b.y, f);
	float bloom = mix(a.z * a.y, b.z * b.y, f) * (1.0 - smoothstep(120.0, 260.0, d));
	vec3 c = col * (1.0 + shade * 1.0 - bare * 0.28 + (gust - 0.35) * 0.26);
	c = mix(c, c * vec3(1.12, 1.06, 0.8), clamp(shade, 0.0, 1.0));   // кончики теплее
	c = mix(c, vec3(0.93, 0.92, 0.82), bloom * 0.7);
	return mix(col, c, k);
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
	vec2 wpos = wp.xz;   // пятна луга от картинки не зависят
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

// на крутом картинка земли ложится сбоку, а не сверху: иначе трава тянулась бы полосами вниз
vec3 ground_side(int l, vec2 p, vec2 dx, vec2 dy, vec3 base, float nz, vec3 n, out vec3 bump) {
	float side = 1.0 - smoothstep(0.62, 0.76, n.y + nz * 0.1);
	vec3 g = vec3(0.0);
	bump = vec3(0.0, 0.0, 1.0);
	if (side < 0.99) {
		g = ground_layer(l, p, dx, dy, base, nz, bump);
	}
	if (side > 0.01) {
		bool x = abs(n.x) + nz * 0.3 > abs(n.z);
		vec3 wx = dFdx(wp);
		vec3 wy = dFdy(wp);
		vec3 no;
		g = mix(g, ground_layer(l, x ? wp.zy : wp.xy, x ? wx.zy : wx.xy, x ? wy.zy : wy.xy, base, nz, no), side);
		bump = mix(bump, vec3(0.0, 0.0, 1.0), side);
	}
	return g;
}

// скала из кубиков: у каждого кубика свой оттенок. top — камень ли верх столбика, down — сколько метров до верха
vec3 cube_color(vec3 n, vec3 grass, vec3 stone, float top, float down, float px) {
	vec3 id = floor((wp - n * cube * 0.5) / cube + 0.001);
	vec3 h = fract(id * vec3(0.1031, 0.1130, 0.0973));
	h += dot(h, h.zyx + 31.32);
	float tone = mix(fract((h.x + h.y) * h.z), 0.5, smoothstep(0.3, 1.0, px / cube));   // вдали кубики мельче пикселя — не рябят
	bool side = abs(n.y) < 0.5;
	vec3 col = stone;
	int l = rock_layer((id.xz + 0.5) * cube);
	if (cube_pic > 0.0) {
		float size = rock_par[l].x;
		vec3 q = (id + 0.5) * cube / size;
		Sides s = rock_sides(l, n);
		vec2 u = !side ? lay_at(q.xz, s.ly, s.st) : (abs(n.x) > 0.5 ? lay_at(q.zy, s.lx, s.st) : lay_at(q.xy, s.lz, s.st));
		float lod = log2(max(cube, px) / size * float(textureSize(rock_tex, 0).x));
		vec3 pic = textureLod(rock_tex, vec3(u, float(l)), lod).rgb;
		vec3 mean = textureLod(rock_tex, vec3(0.5, 0.5, float(l)), 12.0).rgb;
		col = mix(stone, tint(pic, mean, stone, rock_par[l].y) * rock_par3[l].rgb, cube_pic);
	}
	if (side) {
		col *= 1.0 - 0.45 * clamp(down / 12.0, 0.0, 0.35);   // к подножию темнее
	}
	// мох или снег породы: целыми кубиками, больше сверху
	float over = rock_par2[l].w;
	if (over > 0.0) {
		vec3 c = (id + 0.5) * cube;
		float up = (side ? 0.45 : 0.85) + (swell_at(c * 3.1) + 0.5 * swell_at(c.zyx * 11.0)) * 1.3;
		col = mix(col, rock_cover[l].rgb, step(1.12 - over, up) * 0.92);
	}
	float green = (1.0 - top * (1.0 - cube_grass)) * (side ? 1.0 - step(cube * 2.0, down) : 1.0);
	col = mix(col, grass * (side ? 0.7 : 1.0), green);
	return col * mix(0.72, 1.0, tone);
}

void fragment() {
	vec3 n = normalize(wn);
	vec2 p = wp.xz;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	float nz = texture(noise_t, p / 5.0).r - 0.5;
	vec4 ba = texture(biome_a, p / map_m);
	vec4 bb = texture(biome_b, p / map_m);
	vec4 shore = texture(beach, p / map_m);   // цвет берега; a — песок ли сама земля
	float stone = mix(rock_cos, rock_cos_sand, shore.a) - 0.14 * shore.a;   // песок держится и на склонах покруче, чем трава
	float rock = 1.0 - smoothstep(stone - rock_edge_soft * 0.58, stone + rock_edge_soft * 0.42 + 0.001, n.y + nz * rock_edge_soft * 1.17);
	vec3 col = vec3(0.0);
	float rough = 1.0 - gloss;
	vec3 nn = n;
	float dust[2] = {0.0, 0.0};   // сколько здесь песка и снега
	ivec2 cells = textureSize(layer_map, 0);
	bool cubes = walled > 1.5;
	if (cubes) {
		vec3 ground = mix(ba.rgb, shore.rgb, sand_at(wp.y, p));
		col = cube_color(n, shore.a > 0.5 ? ground : meadow(p, ground), bb.rgb, UV2.x, UV2.y, max(length(dFdx(wp)), length(dFdy(wp))));
		rough = 0.95;
	}
	if (rock < 0.995 && !cubes) {
		float sand = sand_at(wp.y, p);
		dust[0] = mix(shore.a, ripple_shore, sand) * (1.0 - rock);
		vec3 g = vec3(0.0);
		vec3 bump = vec3(0.0, 0.0, 1.0);
		if (sand < 0.99) {
			// граница биомов: четыре соседние клетки, края сдвинуты шумом. Внутри биома слой один
			vec2 q = p / map_m * vec2(cells) - 0.5 + nz * 0.9;
			ivec2 b = ivec2(floor(q));
			vec2 f = smoothstep(0.1, 0.9, fract(q));
			int id[4];
			float snowy = 0.0;
			float w[4] = {(1.0 - f.x) * (1.0 - f.y), f.x * (1.0 - f.y), (1.0 - f.x) * f.y, f.x * f.y};
			for (int k = 0; k < 4; k++) {
				vec4 lm = texelFetch(layer_map, clamp(b + ivec2(k & 1, k >> 1), ivec2(0), cells - 1), 0);
				id[k] = int(lm.r * 255.0 + 0.5);
				snowy += lm.b * w[k];
			}
			if (id[0] == id[1] && id[0] == id[2] && id[0] == id[3]) {
				g = ground_side(id[0], p, dx, dy, ba.rgb, nz, n, bump);
			} else {
				bump = vec3(0.0);
				for (int k = 0; k < 4; k++) {
					if (w[k] > 0.01) {
						vec3 bk;
						g += ground_side(id[k], p, dx, dy, ba.rgb, nz, n, bk) * w[k];
						bump += bk * w[k];
					}
				}
			}
			dust[1] = snowy * (1.0 - sand) * (1.0 - rock);
			// картинка под песком и снегом: видна не вся, а сколько выбрано
			g = mix(g, ba.rgb, shore.a * (1.0 - loose_look[0].w) + snowy * (1.0 - loose_look[1].w));
			float under = ground_dark * smoothstep(0.1, 0.6, ba.a);
			g *= 1.0 - under * (1.0 - smoothstep(0.0, blade_far, distance(CAMERA_POSITION_WORLD.xz, p)));
			if (far_grass > 0.0) {
				g = mix(g, far_meadow(g, p, n, CAMERA_POSITION_WORLD), smoothstep(0.15, 0.5, ba.a) * (1.0 - shore.a));
			}
			float bl = bloom_at(p);   // расцветшая земля: вблизи цветут сами цветы, издали видно их ковёр
			if (bl > 0.0) {
				float far_k = smoothstep(18.0, 75.0, distance(CAMERA_POSITION_WORLD.xz, p));
				// пятнами в несколько метров: мелкая россыпь издали слилась бы с зеленью в бурое
				float speck = smoothstep(0.5, 0.57, texture(noise_t, p / 31.0).r * 0.7 + texture(noise_t, p.yx / 7.0).r * 0.3);
				g = mix(g, mix(bloom_1.rgb, bloom_2.rgb, 0.15 + 0.5 * texture(noise_t, p.yx / 5.0).r), bl * speck * mix(0.0, 0.85, far_k));
			}
		}
		if (sand > 0.01) {
			vec2 sp = lay_at(p, sand_lay, sand_stretch) / sand_size;
			vec2 sdx = lay_dir(dx, sand_lay, sand_stretch) / sand_size;
			vec2 sdy = lay_dir(dy, sand_lay, sand_stretch) / sand_size;
			vec3 s = textureGrad(sand_tex, sp, sdx, sdy).rgb;
			float side = 1.0 - smoothstep(0.62, 0.76, n.y + nz * 0.1);      // крутой берег: картинка сбоку, не тянется вниз
			if (side > 0.01) {
				bool x = abs(n.x) + nz * 0.3 > abs(n.z);
				vec3 wx = dFdx(wp);
				vec3 wy = dFdy(wp);
				s = mix(s, textureGrad(sand_tex, lay_at(x ? wp.zy : wp.xy, sand_lay, sand_stretch) / sand_size, lay_dir(x ? wx.zy : wx.xy, sand_lay, sand_stretch) / sand_size,
					lay_dir(x ? wy.zy : wy.xy, sand_lay, sand_stretch) / sand_size).rgb, side);
			}
			vec3 sc = tint(s, textureLod(sand_tex, vec2(0.5), 12.0).rgb, shore.rgb, sand_own_color) * sand_tint;
			// мокрая кромка у воды
			sc *= 1.0 - wet * (1.0 - smoothstep(0.0, max(wet_height, 0.01), wp.y - water_y));
			g = mix(g, sc, sand);
			if (bumpy) {
				vec3 sb = textureGrad(sand_nrm, sp, sdx, sdy).xyz * 2.0 - 1.0;
				sb.xy = lay_bump(sb.xy, sand_lay * vec4(1.0, -1.0, 1.0, 1.0));
				bump = mix(bump, mix(sb, vec3(0.0, 0.0, 1.0), side), sand);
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
			dust[0] *= 1.0 - road;
			dust[1] *= 1.0 - road;
			bump = mix(bump, rb, road);
		}
		col = g;
		nn = normalize(n + vec3(bump.x, 0.0, -bump.y) * ground_bumps * (1.0 - rock));
		for (int k = 0; k < 2; k++) {
			if (dust[k] < 0.01) {
				continue;
			}
			vec4 look = loose_look[k];
			// на крутом осыпающемся склоне ряби нет
			vec3 w = sand_waves(k, p, dx, dy) * dust[k] * smoothstep(0.8, 0.9, n.y);
			nn = normalize(nn - vec3(w.x, 0.0, w.y));
			col *= 1.0 + w.z * look.x;
			vec4 spot = loose_spot[k];
			if (spot.x > 0.0) {
				col *= 1.0 + spot.x * dust[k] * 1.6 * (texture(noise_t, p / (spot.y * 4.0)).r - 0.5);
			}
			if (look.z > 0.0) {   // комочки: вдали их сглаживают мипы
				col *= 1.0 + look.z * dust[k] * 1.8 * (texture(noise_t, p / 0.6).r - 0.5);
			}
			vec4 c = loose_shade[k];
			if (c.a > 0.0) {
				col = mix(col, c.rgb, c.a * dust[k] * clamp(max(-w.z * 1.4, smoothstep(0.01, 0.16, 1.0 - n.y) * 0.8), 0.0, 1.0));
			}
			c = loose_top[k];
			if (c.a > 0.0) {
				col = mix(col, c.rgb, c.a * clamp(w.z * 1.4, 0.0, 1.0));
			}
		}
	}
	if (rock > 0.005 && !cubes) {
		ivec2 rc = clamp(ivec2(p / map_m * vec2(cells) + nz * 1.5), ivec2(0), cells - 1);
		int rl = int(texelFetch(layer_map, rc, 0).g * 255.0 + 0.5);
		float f = float(rl);
		vec4 par = rock_par[rl];
		vec4 par2 = rock_par2[rl];
		vec4 cover = rock_cover[rl];
		float size = par.x;
		vec3 fdx = dFdx(flat_p);
		vec3 fdy = dFdy(flat_p);
		// с какой стороны класть картинку — по наклону самой стены, а где он не посчитан — по грани: иначе на обрывах она растягивается
		vec3 fn = normalize(cross(fdx, fdy) + vec3(0.0, 1e-9, 0.0));
		fn *= dot(fn, n) < 0.0 ? -1.0 : 1.0;
		fn = walled > 0.99 ? normalize(wall) : fn;
		vec3 q = flat_p / size;
		vec3 gx = fdx / size;
		vec3 gy = fdy / size;
		// три стороны: место на картинке и его производные с поворотом, сдвигом и вытянутостью
		Sides s = rock_sides(rl, fn);
		vec2 ux = lay_at(q.zy, s.lx, s.st);
		vec2 uy = lay_at(q.xz, s.ly, s.st);
		vec2 uz = lay_at(q.xy, s.lz, s.st);
		vec2 uxx = lay_dir(gx.zy, s.lx, s.st);
		vec2 uxy = lay_dir(gy.zy, s.lx, s.st);
		vec2 uyx = lay_dir(gx.xz, s.ly, s.st);
		vec2 uyy = lay_dir(gy.xz, s.ly, s.st);
		vec2 uzx = lay_dir(gx.xy, s.lz, s.st);
		vec2 uzy = lay_dir(gy.xy, s.lz, s.st);
		bool deep = par.w > 0.0 || par2.y > 0.0;
		vec3 hs = vec3(0.5);
		if (deep) {
			bvec3 see = rock_seen(fn);
			if (see.x) {
				hs.x = textureGrad(rock_hgt, vec3(ux, f), uxx, uxy).r;
			}
			if (see.y) {
				hs.y = textureGrad(rock_hgt, vec3(uy, f), uyx, uyy).r;
			}
			if (see.z) {
				hs.z = textureGrad(rock_hgt, vec3(uz, f), uzx, uzy).r;
			}
		}
		vec3 w = rock_mix(fn, hs);
		vec3 px = vec3(0.0);
		vec3 d = vec3(0.0);
		// с той стороны, что не видна, картинку и не читаем
		if (w.x > 0.01) {
			px += textureGrad(rock_tex, vec3(ux, f), uxx, uxy).rgb * w.x;
			vec2 t = lay_bump(textureGrad(rock_nrm, vec3(ux, f), uxx, uxy).xy * 2.0 - 1.0, s.lx);
			d += vec3(0.0, t.y, t.x) * w.x;
		}
		if (w.y > 0.01) {
			px += textureGrad(rock_tex, vec3(uy, f), uyx, uyy).rgb * w.y;
			vec2 t = lay_bump(textureGrad(rock_nrm, vec3(uy, f), uyx, uyy).xy * 2.0 - 1.0, s.ly);
			d += vec3(t.x, 0.0, t.y) * w.y;
		}
		if (w.z > 0.01) {
			px += textureGrad(rock_tex, vec3(uz, f), uzx, uzy).rgb * w.z;
			vec2 t = lay_bump(textureGrad(rock_nrm, vec3(uz, f), uzx, uzy).xy * 2.0 - 1.0, s.lz);
			d += vec3(t.x, t.y, 0.0) * w.z;
		}
		vec3 mean = max(textureLod(rock_tex, vec3(0.5, 0.5, f), 12.0).rgb, vec3(0.01));
		vec3 r = px;
		if (deep) {
			// порода: пятна посветлее и потемнее и чёрные щели
			float h = dot(hs, w);
			float sp = swell_at(flat_p.zyx * 1.7) + 0.6 * swell_at(flat_p * 5.3);
			r = tint(px, mean, bb.rgb, par.y) * (1.0 + par2.z * 2.2 * sp);
			r *= 1.0 - par2.y * (1.0 - smoothstep(0.0, 0.45, h));
			// вблизи — ещё и мелкая крошка: та же высота, но в семь раз мельче
			float near = rock_crumb[rl] * (1.0 - smoothstep(6.0, 22.0, distance(CAMERA_POSITION_WORLD, wp)));
			if (near > 0.0) {
				bool sx = w.x > w.z && w.x > w.y;
				bool sz = !sx && w.z > w.y;
				vec2 fu = sx ? ux : (sz ? uz : uy);
				vec2 fx = sx ? uxx : (sz ? uzx : uyx);
				vec2 fy = sx ? uxy : (sz ? uzy : uyy);
				float g = textureGrad(rock_hgt, vec3(fu * 7.0 + 0.2, f), fx * 7.0, fy * 7.0).r;
				r *= 1.0 + (g - 0.5) * 0.55 * near;
			}
		} else if (par2.z > 0.0) {
			// тот же камень крупнее; где-то главнее мелкий рисунок, где-то крупный: стена не выглядит обоями
			vec2 k = vec2(0.23, 0.299);
			vec3 big = vec3(0.0);
			big += w.x > 0.01 ? textureGrad(rock_tex, vec3(ux * k + 0.37, f), uxx * k, uxy * k).rgb * w.x : vec3(0.0);
			big += w.y > 0.01 ? textureGrad(rock_tex, vec3(uy * k + 0.37, f), uyx * k, uyy * k).rgb * w.y : vec3(0.0);
			big += w.z > 0.01 ? textureGrad(rock_tex, vec3(uz * k + 0.37, f), uzx * k, uzy * k).rgb * w.z : vec3(0.0);
			float big_k = smoothstep(0.35, 0.65, swell_at(flat_p * 2.0) + 0.5);
			r = tint(mix(px, big, big_k * min(par2.z * 1.07, 1.0)), mean, bb.rgb, par.y) * mix(vec3(1.0), big / mean, par2.z);
		} else {
			r = tint(px, mean, bb.rgb, par.y);
		}
		r *= rock_par3[rl].rgb;
		if (cover.a > 0.0) {
			r *= 1.0 + cover.a * (texture(noise_t, vec2((q.x + q.z * 0.6) * 0.06, q.y * 0.7)).r - 0.5);
		}
		vec3 rn = normalize(nn - swell * rock + d * par2.x * rock);
		if (par2.w > 0.0) {
			// налёт лежит там, где камень смотрит вверх, рваными пятнами
			float up = rn.y + (swell_at(flat_p * 3.1) + 0.5 * swell_at(flat_p.zyx * 11.0)) * mix(0.5, 1.3, rock_crumb[rl]);   // у рисованного камня налёт лежит по граням
			float c = smoothstep(1.02 - par2.w, 1.22 - par2.w, up);
			r = mix(r, cover.rgb * (0.75 + 0.5 * px.g / mean.g * 0.5), c * 0.92);
		}
		col = mix(col, r, rock);
		rough = mix(rough, max(rough - 0.07, 0.0), rock);
		nn = rn;
	}
	float shine = 0.25;
	for (int k = 0; k < 2; k++) {
		float du = dust[k];
		if (du < 0.01) {
			continue;
		}
		du *= 1.0 - blight_at(p);
		vec4 sh = loose_shine[k];
		vec3 eye = normalize(CAMERA_POSITION_WORLD - wp);
		float rim = 1.0 - clamp(dot(nn, eye), 0.0, 1.0);
		rim *= rim;
		col *= 1.0 + sh.w * rim * rim * du;
		rough = mix(rough, 0.55, sh.z * du);
		shine = mix(shine, 0.6, sh.z * du);
		// искры: отдельные песчинки повёрнуты как попало и ловят солнце. Зерно не мельче пикселя, дальше тает
		float px = max(length(dx), length(dy));
		float grain = sh.y * exp2(max(ceil(log2(px * 1.6 / sh.y)), 0.0));
		if (sh.x > 0.0 && grain < 0.5) {
			vec2 q = p / grain;
			vec3 h = fract(vec3(dot(floor(q), vec2(0.1031, 0.1713)), dot(floor(q), vec2(0.2217, 0.0973)), dot(floor(q), vec2(0.0719, 0.2939))));
			h += dot(h, h.yzx + 33.33);
			h = fract((h.xxy + h.yzz) * h.zyx);
			float dot_k = 1.0 - smoothstep(0.25, 0.5, length(fract(q) - 0.5));
			float spark = dot_k * step(1.0 - 0.05 * min(sh.x, 1.0), h.z) * du * (1.0 - smoothstep(0.12, 0.5, grain));
			nn = normalize(nn + vec3(h.x - 0.5, 0.0, h.y - 0.5) * (k == 0 ? 1.6 : 0.4) * spark);
			col *= 1.0 + (k == 0 ? 0.35 : 0.8) * spark;   // повёрнутая от солнца песчинка не чернеет, а на белом снегу тёмных искр нет совсем
			rough = mix(rough, 0.2, spark);
			shine = mix(shine, min(0.7 * max(sh.x, 1.0), 1.0), spark);
		}
	}
	// снег на вершинах высоких гор: на уступах лежит, на отвесных стенах — нет
	float snow = smoothstep(far_lift.w - 3.0, far_lift.w + 5.0, wp.y + nz * 6.0) * smoothstep(0.55, 0.8, n.y + nz * 0.2);
	col = mix(col, vec3(0.84, 0.9, 1.0), snow);
	nn = normalize(mix(nn, n, snow * 0.7));
	ALBEDO = blighted_only(bedded(col, wp), wp.xz);
	if (dread.x > 0.0) {
		vec4 dr = dread_at(wp.xz);
		ALBEDO = dread_paint(ALBEDO, dr);
		EMISSION = dread_edge(wp.xz);
		float near = 1.0 - smoothstep(25.0, 60.0, distance(wp, CAMERA_POSITION_WORLD));
		if (near > 0.0 && dread.z > 0.0) {   // корни выпуклые, сама земля остаётся как была
			float e = 0.09;
			vec2 up = vec2(dread_at(wp.xz + vec2(e, 0.0)).y - dr.y, dread_at(wp.xz + vec2(0.0, e)).y - dr.y) * 0.1;
			nn = normalize(nn - vec3(up.x, 0.0, up.y) / e * 0.8 * near);
		}
		rough = mix(rough, 1.0, max(dr.x, dr.y));   // сухо, ничего не блестит
		shine = mix(shine, 0.0, max(dr.x, dr.y));
	}
	FOG = far_haze(wp, CAMERA_POSITION_WORLD);
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	ROUGHNESS = mix(rough, 0.3, oil_at(wp.xz));   // мазут блестит
	SPECULAR = shine;
}
