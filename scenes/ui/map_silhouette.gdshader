// Карта-силуэт (game_config map_style = «Силуэт суши»): суша с рельефом и белой обводкой прямо поверх игры.
// TEXTURE: rgb — цвет земли клетки, a — высота (0..1). mask_tex: r — суша (не вода), g — дорога, b — открыто.
// Пиксель картинки = клетка мира; всё сглаживает линейная выборка, поэтому берег — плавная линия, а не ступеньки.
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

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	vec4 m = texture(mask_tex, uv);
	// рваный край мира: чем ближе к краю, тем больше «откусывает» шум
	vec2 e = min(uv, 1.0 - uv);
	float ed = min(e.x, e.y);
	float n = vn(uv * 6.0) * 0.55 + vn(uv * 18.0) * 0.3 + vn(uv * 50.0) * 0.15;
	float edge = smoothstep(0.0, 0.015, ed - n * ragged * 0.26);
	float v = m.r * m.b * edge;
	float w = max(fwidth(v), 1e-4);
	float inside = smoothstep(0.5 - w * 0.5, 0.5 + w * 0.5, v);
	float ol = 1.0 - smoothstep(outline * 0.5 * w, (outline * 0.5 + 1.0) * w, abs(v - 0.5));
	// рельеф: тень по наклону высоты
	vec2 d = 1.0 / cells;
	vec4 c = texture(TEXTURE, uv);
	float hx = texture(TEXTURE, uv + vec2(d.x, 0.0)).a - texture(TEXTURE, uv - vec2(d.x, 0.0)).a;
	float hy = texture(TEXTURE, uv + vec2(0.0, d.y)).a - texture(TEXTURE, uv - vec2(0.0, d.y)).a;
	vec3 nrm = normalize(vec3(-hx * 14.0, -hy * 14.0, 1.0));
	float sh = clamp(dot(nrm, normalize(vec3(-0.6, -0.6, 0.55))), 0.0, 1.0);
	vec3 col = c.rgb;
	float g = dot(col, vec3(0.33));
	col = mix(col, vec3(g), 0.3);                                   // приглушённо, как на тёмных картах MMO
	col = mix(col, vec3(0.93, 0.94, 0.97), smoothstep(0.82, 0.95, c.a));   // снег на вершинах
	col *= bright * (0.45 + 0.85 * sh);
	col *= 0.9 + 0.2 * vn(uv * cells * 2.0);                       // зернистость леса
	// дороги: серые с белой каймой
	float r = m.g;
	col = mix(col, vec3(0.95), smoothstep(0.25, 0.4, r) * m.b);
	col = mix(col, vec3(0.55), smoothstep(0.45, 0.6, r) * m.b);
	float a = inside * alpha;
	vec3 outc = mix(col, outline_col.rgb, ol);
	a = max(a, ol * outline_col.a);
	if (round > 0.5) {
		vec2 lc = (uv - reg.xy) / reg.zw - 0.5;
		a *= 1.0 - smoothstep(0.38, 0.5, length(lc));
	}
	COLOR = vec4(outc, a);
}
