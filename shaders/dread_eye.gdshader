shader_type spatial;
// ГЛАЗ В НЕБЕ страшной ночи (scripts/dungeon/12z1b_dread_eye.gd): веки из туч, радужка тлеет, зрачок следит за героем.
// Стоит за горами и деревьями, поверх неба и облаков. Весь рисунок считается здесь, картинок нет.
render_mode unshaded, blend_mix, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;
uniform float open = 1.0;          // насколько открыт, 0..1
uniform float show = 1.0;          // насколько проступил вместе с тучами
uniform vec2 gaze = vec2(0.0);     // куда смотрит, −1..1
uniform float wide = 0.4;          // зрачок: 0 — точка, 1 — во всю радужку
uniform float light = 1.0;
uniform vec3 color : source_color = vec3(1.0, 0.78, 0.5);
uniform vec3 rim_color : source_color = vec3(0.75, 0.08, 0.05);
uniform vec3 white_color : source_color = vec3(0.62, 0.58, 0.6);   // белок
uniform vec3 cloud_color : source_color = vec3(0.1, 0.02, 0.03);

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float puff(vec2 p) { return n2(p) * 0.5 + n2(p * 2.1 + 3.7) * 0.28 + n2(p * 4.3 + 9.1) * 0.15 + n2(p * 9.0) * 0.07; }

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.75, -1.15);
	float t = TIME * 0.05;
	// тучи тянутся вдоль век и медленно ползут
	float r0 = length(p * vec2(0.8, 1.5));
	float an = atan(p.y * 1.7, p.x);
	float c1 = puff(vec2(an * 1.6 - t * 0.8, r0 * 3.4 + t));
	c1 = mix(c1, puff(p * 3.2 + vec2(t, -t * 0.6)), smoothstep(2.2, 3.1, abs(an)));   // шов за спиной угла не виден
	float c2 = puff(p * vec2(2.2, 4.5) - vec2(t * 1.4, 0.0));
	float rag = (c1 - 0.5) * 0.16 + (c2 - 0.5) * 0.1;
	// разрез
	float bow = max(0.0, 1.0 - p.x * p.x);
	float up = open * 0.60 * pow(bow, 0.75) + 0.02 * p.x;
	float low = -open * 0.40 * pow(bow, 0.95) + 0.02 * p.x;
	float d = min(up - p.y, p.y - low) + rag * (0.35 + 0.65 * open);   // больше нуля — внутри
	float in_eye = smoothstep(-0.015, 0.03, d) * smoothstep(0.0, 0.06, open) * step(abs(p.x), 1.02);
	// глазное яблоко: шар, поэтому к краям темнее и радужка чуть сплющена
	vec2 g = gaze * vec2(0.42, 0.20);
	vec2 q = (p - g) * vec2(1.0 + 0.35 * abs(gaze.x), 1.0);
	float r = length(q) / 0.36;
	float a = atan(q.y, q.x);
	float ball = clamp(1.0 - dot(p * vec2(0.8, 1.3), p * vec2(0.8, 1.3)), 0.0, 1.0);
	vec3 white = white_color * mix(0.10, 0.62, ball * ball) * (0.75 + 0.5 * c2);
	white = mix(white, rim_color * 0.35, smoothstep(0.45, 1.0, abs(p.x)) * 0.6);   // в уголках краснее
	// волокна радужки тянутся к зрачку и медленно дышат
	float fib = n2(vec2(a * 9.0 + 40.0, r * 2.0 - t * 3.0)) * 0.55 + n2(vec2(a * 26.0 + 90.0, r * 4.0 - t * 5.0)) * 0.45;
	float seam = smoothstep(2.6, 3.1, abs(a));
	fib = mix(fib, n2(q * 34.0) * 0.6 + 0.2, seam * 0.7);
	float pup = mix(0.16, 0.72, wide) * (1.0 + (fib - 0.5) * 0.12);
	float k = clamp((r - pup) / (1.0 - pup), 0.0, 1.0);
	vec3 iris = mix(color, rim_color, smoothstep(0.1, 0.85, k)) * (0.35 + 1.1 * fib) * mix(1.35, 0.55, k);
	iris *= 1.0 - 0.75 * smoothstep(0.86, 1.0, r);   // тёмная кайма
	iris *= smoothstep(pup - 0.03, pup + 0.05, r);
	vec3 eye = mix(iris, white, smoothstep(0.98, 1.04, r));
	eye += rim_color * exp(-max(0.0, r - 1.0) * 5.0) * 0.18 * step(1.0, r);
	eye *= mix(0.12, 1.0, smoothstep(0.0, 0.26, d + min(0.0, (low + up) * 0.5 - p.y) * 0.25));   // тень от век
	// вокруг: тучи, подсвеченные изнутри
	float far = length(p * vec2(0.62, 1.0));
	float body = smoothstep(1.0, 0.35, far + (c1 - 0.5) * 0.9);
	float lit = exp(-max(0.0, -d) * 6.0) * open;
	vec3 veil = cloud_color * (0.35 + 1.3 * c1) + mix(rim_color, white_color, 0.25) * lit * (0.05 + 0.55 * c1 * c1);
	veil *= mix(1.0, 0.15, smoothstep(0.07, 0.0, -d) * open);   // тёмный край века
	float fold = smoothstep(0.05, 0.0, abs(-d - 0.13 - 0.05 * c2)) * step(d, 0.0) * smoothstep(1.05, 0.5, abs(p.x));
	veil *= 1.0 - 0.45 * fold;
	ALBEDO = mix(veil, eye, in_eye) * light;
	float edge = smoothstep(1.0, 0.75, abs(UV.x * 2.0 - 1.0)) * smoothstep(1.0, 0.7, abs(UV.y * 2.0 - 1.0));
	ALPHA = max(body * 0.92 * edge, in_eye) * show;
}
