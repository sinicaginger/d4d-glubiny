shader_type spatial;
// СЛЕД КЛИНКА («вшух»): полоса по дуге. UV.x — вдоль взмаха, UV.y — от руки (0) к кончику (1). Ставит scripts/common/strike_fx.gd.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform vec4 rim : source_color = vec4(0.1, 0.25, 0.6, 1.0);
uniform float glow = 1.4;
uniform float a0 = -2.0;      // откуда и докуда взмах, рад
uniform float a1 = 1.6;
uniform float radius = 2.2;
uniform float cup = 0.30;     // чаша: внутренний край ниже кромки, поэтому полоса видна широкой и сзади, с камеры
uniform float head = 1.0;     // где сейчас клинок, 0…1
uniform float tail = 0.0;     // откуда след уже растаял
uniform float thick = 0.4;    // ширина полосы, доля радиуса
uniform float melt = 0.0;     // 0 — свежий, 1 — растаял
uniform float seed = 0.0;
uniform float pixel = 0.0;    // сторона квадратика, м; 0 — гладко

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float a = mix(a0, a1, UV.x);
	float r = radius * mix(0.35, 1.0, UV.y);
	VERTEX = vec3(sin(a) * r, -cup * radius * (1.0 - UV.y), cos(a) * r);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 uv = UV;
	float len = abs(a1 - a0) * radius;
	if (pixel > 0.0) {
		vec2 n = max(vec2(1.0), floor(vec2(len, radius * 0.65) / pixel));
		uv = (floor(uv * n) + 0.5) / n;
	}
	float s = (uv.x - tail) / max(0.001, head - tail);
	if (s <= 0.0 || s >= 1.0) { discard; }
	float d = (1.0 - uv.y) * 0.65;                       // от кромки внутрь, доля радиуса
	float fine = noise(vec2(uv.x * 3.0 + seed, d * 46.0 + seed * 3.0));
	float wide = noise(vec2(uv.x * 5.0 - seed, d * 17.0 + seed));
	// хвост острый, у клинка полоса шире всего и обрывается косым носом
	float shape = pow(s, 0.75) * smoothstep(0.0, 0.10, 1.0 - s);
	float w = thick * shape * (1.0 - melt * 0.75);
	float e = d / max(0.0005, w) + (wide - 0.5) * 0.45 + (fine - 0.5) * 0.35;
	float eat = melt * 1.25 - s * 0.25;                  // тает рваными полосами, сначала хвост
	float keep = pixel > 0.0 ? step(eat, fine) : smoothstep(eat - 0.06, eat + 0.06, fine);
	float aa = pixel > 0.0 ? 0.001 : max(0.02, fwidth(e));
	float body = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, e);
	// тонкие линии скорости внутри дуги
	float line = step(0.80, fine) * step(e, 2.3) * smoothstep(0.15, 0.5, s) * (1.0 - melt);
	vec3 col = mix(vec3(1.0) * glow, tint.rgb * mix(1.0, glow, 0.5), smoothstep(0.34 - aa, 0.34 + aa, e));
	col = mix(col, rim.rgb, smoothstep(0.78 - aa, 0.78 + aa, e));
	col = mix(tint.rgb, col, step(0.01, body));
	ALBEDO = col;
	ALPHA = clamp(max(body, line * 0.7) * keep, 0.0, 1.0) * tint.a;
}
