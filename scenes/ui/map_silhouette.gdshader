// Карта-силуэт (game_config map_style = «Силуэт суши»): суша с рельефом и белой обводкой прямо поверх игры.
// Стили (game_config map_style): силуэт, акварель, чернила, пергамент, тёмная MMO — общая основа, разная раскраска.
// TEXTURE: rgb — цвет земли клетки, a — расстояние до океана (0.5 — линия берега, см. coast_range). mask_tex: r — суша (не вода), g — дорога, b — открыто, a — высота (0..1).
// Данные — по клетке мира; гладкость даёт бикубическая выборка, мелкие детали (кроны леса, скалы, зерно)
// дорисовывает шум прямо в шейдере, поэтому при любом масштабе карта не мыльная и без ступенек.
shader_type canvas_item;

uniform sampler2D mask_tex : filter_linear;
uniform vec2 cells = vec2(184.0);
uniform vec4 reg = vec4(0.0, 0.0, 1.0, 1.0);   // видимая часть карты (для круглой мини-карты)
uniform float round_soft = 0.12;                 // мини-карта: ширина растворения края (0 — резкий край)
uniform float round = 0.0;                     // 1 — мини-карта: края растворяются по кругу
uniform float px = 4.0;                        // пикселей экрана на клетку
uniform float bright = 0.75;
uniform float outline = 1.5;
uniform vec4 outline_col : source_color = vec4(1.0, 1.0, 1.0, 0.95);
uniform float coast_px = 0.0;                  // контур всей суши поверх тумана войны: толщина, пикселей (0 — нет)
uniform vec4 coast_col : source_color = vec4(1.0, 1.0, 1.0, 0.95);
uniform float coast_range = 16.0;              // сколько клеток от берега помещается в альфу TEXTURE в каждую сторону
uniform float calm = 0.0;                      // карта целиком: убрать рябь (линии высот, мелкий рельеф, обводку озёр)
uniform vec4 water_col : source_color = vec4(0.0);   // озёра на карте целиком
uniform float ragged = 0.5;
uniform float alpha = 0.92;
uniform float detail = 1.0;                    // мелкие детали (кроны, скалы, зерно)
uniform int style = 1;                         // 1 силуэт, 2 акварель, 3 чернила, 4 пергамент, 5 тёмная
uniform float saturation = 1.0;
uniform float relief = 1.0;
uniform vec2 light_dir = vec2(-0.707, -0.707);  // откуда свет (в координатах экрана, y вниз)
uniform float forest = 1.0;
uniform float snow = 1.0;
uniform float contours = 0.0;
uniform float contour_step = 14.0;
uniform float paper = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 ink : source_color = vec4(0.02, 0.02, 0.04, 0.6);
uniform vec3 road_col : source_color = vec3(0.52);
uniform vec3 road_edge : source_color = vec3(0.95);

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h22(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return vn(p) * 0.5 + vn(p * 2.03) * 0.25 + vn(p * 4.01) * 0.125 + vn(p * 8.03) * 0.0625; }
// расстояние до ближайшей «кроны» (ячеистый шум)
vec2 worley(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	float d1 = 9.0; float d2 = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = h22(i + g) * 0.8 + 0.1;
		float d = length(g + o - f);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
	}
	return vec2(d1, d2);
}
// бикубическая (B-сплайн) выборка из 4 линейных: гладко, без ромбиков билинейной
vec4 bicubic_m(vec2 uv) {
	vec2 st = uv * cells - 0.5;
	vec2 i = floor(st); vec2 f = fract(st);
	vec2 w0 = (1.0 / 6.0) * (-f * f * f + 3.0 * f * f - 3.0 * f + 1.0);
	vec2 w1 = (1.0 / 6.0) * (3.0 * f * f * f - 6.0 * f * f + 4.0);
	vec2 w2 = (1.0 / 6.0) * (-3.0 * f * f * f + 3.0 * f * f + 3.0 * f + 1.0);
	vec2 w3 = (1.0 / 6.0) * (f * f * f);
	vec2 g0 = w0 + w1; vec2 g1 = w2 + w3;
	vec2 h0 = (w1 / g0 - 1.0 + i + 0.5) / cells;
	vec2 h1 = (w3 / g1 + 1.0 + i + 0.5) / cells;
	return g0.y * (g0.x * texture(mask_tex, vec2(h0.x, h0.y)) + g1.x * texture(mask_tex, vec2(h1.x, h0.y)))
		+ g1.y * (g0.x * texture(mask_tex, vec2(h0.x, h1.y)) + g1.x * texture(mask_tex, vec2(h1.x, h1.y)));
}

void fragment() {
	vec2 uv = UV;
	vec2 cp = uv * cells;                              // координата в клетках
	vec4 m = bicubic_m(uv);
	if (calm > 0.0) {   // лужи в пару клеток на карте целиком — рябь: берег сглажен
		vec2 q = 2.5 / cells;
		float wide = (bicubic_m(uv + q).r + bicubic_m(uv - q).r + bicubic_m(uv + vec2(q.x, -q.y)).r + bicubic_m(uv + vec2(-q.x, q.y)).r) * 0.25;
		m.r = mix(m.r, mix(m.r, wide, 0.75), calm);
	}
	// рваный край мира и чуть неровный берег
	vec2 e = min(uv, 1.0 - uv);
	float ed = min(e.x, e.y);
	float n = vn(uv * 6.0) * 0.55 + vn(uv * 18.0) * 0.3 + vn(uv * 50.0) * 0.15;
	float edge = smoothstep(0.0, 0.015, ed - n * ragged * 0.26);
	float v = clamp(m.r + (fbm(cp * 0.9) - 0.5) * 0.25, 0.0, 1.0) * smoothstep(0.3, 0.7, m.b) * edge;
	float w = max(fwidth(v), 1e-4);
	float inside = smoothstep(0.5 - w * 0.5, 0.5 + w * 0.5, v);
	float ol = 1.0 - smoothstep(outline * 0.5 * w, (outline * 0.5 + 1.0) * w, abs(v - 0.5));
	ol *= mix(1.0, clamp(outline, 0.0, 1.0), calm);
	// цвет земли: границы биомов размыты и изрезаны (выборка со сдвигом по шуму)
	vec2 warp = (vec2(fbm(cp * 0.35), fbm(cp * 0.35 + 17.3)) - 0.5) * 2.2 / cells;
	vec4 c = texture(TEXTURE, uv + warp);
	vec2 d = 1.0 / cells;
	// рельеф: гладкая высота + мелкие бугры шумом
	float hc = bicubic_m(uv).a;
	float hx = bicubic_m(uv + vec2(d.x, 0.0)).a - bicubic_m(uv - vec2(d.x, 0.0)).a;
	float hy = bicubic_m(uv + vec2(0.0, d.y)).a - bicubic_m(uv - vec2(0.0, d.y)).a;
	hx *= 1.0 - 0.6 * calm;
	hy *= 1.0 - 0.6 * calm;
	float slope = clamp(length(vec2(hx, hy)) * 25.0, 0.0, 1.0);
	float b0 = fbm(cp * 2.0);
	float bx = fbm(cp * 2.0 + vec2(0.05, 0.0)) - b0;
	float by = fbm(cp * 2.0 + vec2(0.0, 0.05)) - b0;
	float rough = (0.25 + slope * 1.5) * detail;
	vec3 nrm = normalize(vec3((-hx * 16.0 - bx * rough * 6.0) * relief, (-hy * 16.0 - by * rough * 6.0) * relief, 1.0));
	vec3 L = normalize(vec3(light_dir * 0.85, 0.55));
	float sh = clamp(dot(nrm, L), 0.0, 1.0);
	float shd = sh - L.z;                                          // относительно ровной земли: + к свету, − в тень
	vec3 col = c.rgb;
	float g = dot(col, vec3(0.33));
	col = clamp(mix(vec3(g), col, 1.15 * saturation), 0.0, 1.0);
	col *= mix(1.0, mix(0.85, 1.15, hc), min(relief, 1.0));       // низины темнее, высоты светлее
	// лес: на зелёной равнине — круглые кроны с бликом со стороны света и тенью от него
	float green = clamp((c.g - max(c.r, c.b)) * 4.0, 0.0, 1.0) * (1.0 - slope);
	float wood = smoothstep(0.42, 0.52, fbm(cp * 0.25 + 3.1));
	float cf = clamp(px / 7.0, 0.35, 2.0);                        // крона ≈ 7 пикселей экрана
	vec2 wr = worley(cp * cf);
	float cw = max(fwidth(wr.x), 1e-3);
	float crown = 1.0 - smoothstep(0.36 - cw, 0.36 + cw, wr.x);
	float lit = worley(cp * cf - light_dir * 0.13).x;
	float shade_c = worley(cp * cf + light_dir * 0.17).x;
	float cast = (1.0 - smoothstep(0.34, 0.40, shade_c)) * (1.0 - crown);   // тень кроны на траву
	float k = green * wood * forest;
	col = mix(col, col * 0.62, clamp(cast * k, 0.0, 1.0));
	col = mix(col, col * vec3(0.72, 0.9, 0.7) * (0.85 + 0.35 * smoothstep(0.36, 0.1, lit)), clamp(crown * k, 0.0, 1.0));
	// скалы на крутых склонах, снег на вершинах
	col = mix(col, vec3(0.58, 0.55, 0.5) * (0.85 + 0.3 * b0), smoothstep(0.4, 0.85, slope) * 0.65 * min(detail, 1.0));
	col = mix(col, vec3(0.95, 0.96, 0.99), smoothstep(0.8, 0.88, hc + (b0 - 0.5) * 0.12) * snow);
	col = mix(col, tint.rgb * (0.35 + g * 1.3), tint.a);
	// линии высот
	float hz = hc * contour_step + (b0 - 0.5) * 0.15;
	float cfw = max(fwidth(hz), 1e-4);
	float cfr = abs(fract(hz) - 0.5);
	float cline = smoothstep(0.5 - cfw * 1.3, 0.5, cfr) * smoothstep(0.02, 0.06, hc);
	cline *= 1.0 - calm * smoothstep(0.04, 0.12, cfw);            // линии гуще, чем через 8 пикселей, сливаются в грязь
	float cont = contours;
	float pap = paper;
	float coast = smoothstep(0.78, 0.52, v);                     // полоса у берега (внутри суши)
	float a = inside * alpha;
	vec3 sp = vec3(cp * px, 0.0);                                  // пиксели экрана — для штриховки
	if (style == 2) {
		// акварель: пастельная заливка пятнами, пигмент темнеет у берегов и на границах цветов, бумага
		vec3 pal = mix(col, vec3(1.0), 0.28) * (0.88 + 0.24 * fbm(cp * 0.12 + 7.7));
		vec3 c2 = texture(TEXTURE, uv + warp + vec2(d.x * 0.7, 0.0)).rgb;
		vec3 c3 = texture(TEXTURE, uv + warp + vec2(0.0, d.y * 0.7)).rgb;
		float bnd = clamp((length(c2 - c.rgb) + length(c3 - c.rgb)) * 3.0, 0.0, 1.0);
		pal *= 1.0 - 0.28 * coast - 0.22 * bnd;
		col = pal * bright * 1.25 * (0.82 + 0.45 * sh);
		pap = max(pap, 0.7);
	} else if (style == 3) {
		// чернила: полупрозрачная тёмная клякса, свет — светлее, тень — гуще и со штриховкой
		float hatch = smoothstep(0.55, 0.85, abs(fract(dot(sp.xy, vec2(0.7071, 0.7071)) / 4.0) - 0.5) * 2.0);
		float dark = clamp(-shd * 3.0 + slope * 0.4, 0.0, 1.0);
		col = ink.rgb + vec3(0.22) * clamp(shd * 3.0, 0.0, 1.0) * relief + vec3(0.1) * crown * k;
		a = inside * alpha * clamp(ink.a * (1.0 + dark * 0.6) + hatch * dark * 0.25 - coast * 0.1, 0.0, 1.0);
		col = mix(col, vec3(0.85), cline * max(cont, 0.45) * 0.5);
		cont = 0.0;
	} else if (style == 4) {
		// пергамент: сепия с намёком на цвет, коричневые линии высот, темнее у берега
		vec3 sep = vec3(0.88, 0.77, 0.58) * (0.7 + 0.45 * g);
		col = mix(sep, col, 0.22 * saturation) * bright * 1.2 * (0.78 + 0.4 * sh);
		col *= 1.0 - 0.3 * coast;
		col = mix(col, vec3(0.42, 0.28, 0.16), cline * max(cont, 0.55) * 0.7);
		cont = 0.0;
		pap = max(pap, 0.8);
	} else if (style == 5) {
		// тёмная MMO: приглушённо, холодно, сильные тени
		col = mix(vec3(g), col, 0.4 * saturation) * vec3(0.78, 0.88, 1.08) * bright * 0.75 * pow(0.55 + 0.75 * sh, 1.4);
		col *= 1.0 - 0.25 * coast;
	} else {
		col *= bright * (0.62 + 0.75 * sh);                       // мягкий свет со стороны light_dir
	}
	col = mix(col, col * 0.55, cline * cont);
	col *= 0.97 + 0.06 * vn(cp * 7.0) * detail;                    // лёгкое зерно
	if (pap > 0.0) {
		float pf = fbm(uv * vec2(230.0, 210.0)) * 0.6 + vn(uv * vec2(900.0, 70.0)) * 0.4;
		col *= 1.0 + pap * 0.22 * (pf - 0.5);
		col = mix(col, col * vec3(1.04, 1.0, 0.92), pap * 0.4);
	}
	// дороги: цвет и кайма, края чуть неровные
	float r = m.g + (vn(cp * 3.0) - 0.5) * 0.08;
	float re = smoothstep(0.28, 0.38, r) * m.b;
	col = mix(col, road_edge, re);
	col = mix(col, road_col, smoothstep(0.42, 0.52, r) * m.b);
	if (style == 3) { a = max(a, re * inside * alpha * 0.9); }
	if (style == 5) { col += road_edge * smoothstep(0.12, 0.34, r) * (1.0 - re) * 0.25 * m.b; }   // свечение у дорог
	vec3 outc = mix(col, outline_col.rgb, ol);
	a = max(a, ol * outline_col.a);
	if (water_col.a > 0.0) {
		float lake = smoothstep(0.3, 0.7, m.b) * edge * smoothstep(0.5, 0.53, texture(TEXTURE, uv).a) * (1.0 - inside) * water_col.a;
		outc = mix(outc, water_col.rgb, lake * (1.0 - ol));
		a = max(a, lake);
	}
	if (coast_px > 0.0) {
		// до края суши в пикселях экрана: берег океана или рваный край мира — что ближе; линия одной толщины при любом масштабе
		float sea = (texture(TEXTURE, uv).a - 0.5) * 2.0 * coast_range + (fbm(cp * 0.9) - 0.5) * 0.5;
		float rim = ed - n * ragged * 0.26 - 0.0075;
		float far = min(sea * px, rim / max(length(vec2(dFdx(rim), dFdy(rim))), 1e-6));
		float line = 1.0 - smoothstep(coast_px * 0.5 - 0.5, coast_px * 0.5 + 0.5, abs(far));
		float halo = (1.0 - smoothstep(coast_px * 0.5, coast_px * 0.5 + 2.5, abs(far))) * 0.35 * coast_col.a;   // тень, чтобы белое читалось на светлом
		float la = line * coast_col.a;
		outc = mix(outc, vec3(0.0), halo * (1.0 - inside));
		a = max(a, halo);
		outc = mix(outc, coast_col.rgb, la);
		a = max(a, la);
	}
	if (round > 0.5) {
		vec2 lc = (uv - reg.xy) / reg.zw - 0.5;
		a *= 1.0 - smoothstep(0.5 - max(round_soft, 0.004), 0.5, length(lc));
	}
	COLOR = vec4(outc, a);
}
