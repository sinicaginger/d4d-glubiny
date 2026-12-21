// Карта-силуэт (game_config map_style = «Силуэт суши»): суша с рельефом и белой обводкой прямо поверх игры.
// TEXTURE: rgb — цвет земли клетки. mask_tex: r — суша (не вода), g — дорога, b — открыто, a — высота (0..1).
// Данные — по клетке мира; гладкость даёт бикубическая выборка, мелкие детали (кроны леса, скалы, зерно)
// дорисовывает шум прямо в шейдере, поэтому при любом масштабе карта не мыльная и без ступенек.
shader_type canvas_item;

uniform sampler2D mask_tex : filter_linear;
uniform vec2 cells = vec2(184.0);
uniform vec4 reg = vec4(0.0, 0.0, 1.0, 1.0);   // видимая часть карты (для круглой мини-карты)
uniform float round = 0.0;                     // 1 — мини-карта: края растворяются по кругу
uniform float px = 4.0;                        // пикселей экрана на клетку
uniform float bright = 0.75;
uniform float outline = 1.5;
uniform vec4 outline_col : source_color = vec4(1.0, 1.0, 1.0, 0.95);
uniform float ragged = 0.5;
uniform float alpha = 0.92;
uniform float detail = 1.0;                    // мелкие детали (кроны, скалы, зерно)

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
	// рваный край мира и чуть неровный берег
	vec2 e = min(uv, 1.0 - uv);
	float ed = min(e.x, e.y);
	float n = vn(uv * 6.0) * 0.55 + vn(uv * 18.0) * 0.3 + vn(uv * 50.0) * 0.15;
	float edge = smoothstep(0.0, 0.015, ed - n * ragged * 0.26);
	float v = clamp(m.r + (fbm(cp * 0.9) - 0.5) * 0.25, 0.0, 1.0) * smoothstep(0.3, 0.7, m.b) * edge;
	float w = max(fwidth(v), 1e-4);
	float inside = smoothstep(0.5 - w * 0.5, 0.5 + w * 0.5, v);
	float ol = 1.0 - smoothstep(outline * 0.5 * w, (outline * 0.5 + 1.0) * w, abs(v - 0.5));
	// цвет земли: границы биомов размыты и изрезаны (выборка со сдвигом по шуму)
	vec2 warp = (vec2(fbm(cp * 0.35), fbm(cp * 0.35 + 17.3)) - 0.5) * 2.2 / cells;
	vec4 c = texture(TEXTURE, uv + warp);
	vec2 d = 1.0 / cells;
	// рельеф: гладкая высота + мелкие бугры шумом
	float hc = bicubic_m(uv).a;
	float hx = bicubic_m(uv + vec2(d.x, 0.0)).a - bicubic_m(uv - vec2(d.x, 0.0)).a;
	float hy = bicubic_m(uv + vec2(0.0, d.y)).a - bicubic_m(uv - vec2(0.0, d.y)).a;
	float slope = clamp(length(vec2(hx, hy)) * 25.0, 0.0, 1.0);
	float b0 = fbm(cp * 2.0);
	float bx = fbm(cp * 2.0 + vec2(0.05, 0.0)) - b0;
	float by = fbm(cp * 2.0 + vec2(0.0, 0.05)) - b0;
	float rough = (0.25 + slope * 1.5) * detail;
	vec3 nrm = normalize(vec3(-hx * 16.0 - bx * rough * 6.0, -hy * 16.0 - by * rough * 6.0, 1.0));
	float sh = clamp(dot(nrm, normalize(vec3(-0.6, -0.6, 0.55))), 0.0, 1.0);
	vec3 col = c.rgb;
	float g = dot(col, vec3(0.33));
	col = clamp(mix(vec3(g), col, 1.15), 0.0, 1.0);               // чуть сочнее
	col *= mix(0.85, 1.15, hc);                                   // низины темнее, высоты светлее
	// лес: на зелёной равнине — круглые кроны с бликом сверху-слева и тенью снизу-справа
	float green = clamp((c.g - max(c.r, c.b)) * 4.0, 0.0, 1.0) * (1.0 - slope) * detail;
	float wood = smoothstep(0.42, 0.52, fbm(cp * 0.25 + 3.1));
	float cf = clamp(px / 7.0, 0.35, 2.0);                        // крона ≈ 7 пикселей экрана
	vec2 wr = worley(cp * cf);
	float cw = max(fwidth(wr.x), 1e-3);
	float crown = 1.0 - smoothstep(0.36 - cw, 0.36 + cw, wr.x);
	float lit = worley(cp * cf + vec2(0.09, 0.09)).x;            // сдвиг к свету: где кроны «ближе» — блик
	float shade_c = worley(cp * cf - vec2(0.12, 0.12)).x;
	float cast = (1.0 - smoothstep(0.34, 0.40, shade_c)) * (1.0 - crown);   // тень кроны на траву
	float k = green * wood;
	col = mix(col, col * 0.62, cast * k);
	col = mix(col, col * vec3(0.72, 0.9, 0.7) * (0.85 + 0.35 * smoothstep(0.36, 0.1, lit)), crown * k);
	// скалы на крутых склонах, снег на вершинах
	col = mix(col, vec3(0.58, 0.55, 0.5) * (0.85 + 0.3 * b0), smoothstep(0.4, 0.85, slope) * 0.65);
	col = mix(col, vec3(0.95, 0.96, 0.99), smoothstep(0.8, 0.88, hc + (b0 - 0.5) * 0.12));
	col *= bright * (0.62 + 0.75 * sh);                           // мягкий свет сверху-слева
	col *= 0.97 + 0.06 * vn(cp * 7.0) * detail;                    // лёгкое зерно
	// дороги: серые с белой каймой, края чуть неровные
	float r = m.g + (vn(cp * 3.0) - 0.5) * 0.08;
	col = mix(col, vec3(0.95), smoothstep(0.28, 0.38, r) * m.b);
	col = mix(col, vec3(0.52), smoothstep(0.42, 0.52, r) * m.b);
	float a = inside * alpha;
	vec3 outc = mix(col, outline_col.rgb, ol);
	a = max(a, ol * outline_col.a);
	if (round > 0.5) {
		vec2 lc = (uv - reg.xy) / reg.zw - 0.5;
		a *= 1.0 - smoothstep(0.38, 0.5, length(lc));
	}
	COLOR = vec4(outc, a);
}
