shader_type spatial;
// ГЛАЗ В НЕБЕ страшной ночи (scripts/dungeon/12z1b_dread_eye.gd): веки из туч, радужка тлеет, зрачок следит за героем.
// Какой он — look: 0 в тучах, 1 красная луна, 2 затмение, 3 разлом неба, 4 из звёзд. Новый вид — ещё одна функция и строка в fragment.
// Стоит за горами и деревьями, поверх неба и облаков. Весь рисунок считается здесь, картинок нет.
render_mode unshaded, blend_mix, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;
uniform int look = 0;
uniform float body = 1.0;          // сама луна, разлом: видны и с закрытым глазом
uniform float open = 1.0;          // насколько открыт, 0..1
uniform float show = 1.0;          // насколько проступил вместе с тучами
uniform vec2 gaze = vec2(0.0);     // куда смотрит, −1..1
uniform float wide = 0.4;          // зрачок: 0 — точка, 1 — во всю радужку
uniform float light = 1.0;
uniform vec3 color : source_color = vec3(1.0, 0.78, 0.5);
uniform vec3 rim_color : source_color = vec3(0.75, 0.08, 0.05);
uniform vec3 white_color : source_color = vec3(0.62, 0.58, 0.6);   // белок
uniform vec3 moon_color : source_color = vec3(0.62, 0.07, 0.05);
uniform vec3 star_color : source_color = vec3(0.72, 0.82, 1.0);
uniform vec3 cloud_color : source_color = vec3(0.1, 0.02, 0.03);

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float puff(vec2 p) { return n2(p) * 0.5 + n2(p * 2.1 + 3.7) * 0.28 + n2(p * 4.3 + 9.1) * 0.15 + n2(p * 9.0) * 0.07; }

// 0. веки из туч, белок, круглый зрачок
vec4 in_clouds(vec2 p, float t) {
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
	float cloud = smoothstep(1.0, 0.35, far + (c1 - 0.5) * 0.9);
	float lit = exp(-max(0.0, -d) * 6.0) * open;
	vec3 veil = cloud_color * (0.35 + 1.3 * c1) + mix(rim_color, white_color, 0.25) * lit * (0.05 + 0.55 * c1 * c1);
	veil *= mix(1.0, 0.15, smoothstep(0.07, 0.0, -d) * open);   // тёмный край века
	float fold = smoothstep(0.05, 0.0, abs(-d - 0.13 - 0.05 * c2)) * step(d, 0.0) * smoothstep(1.05, 0.5, abs(p.x));
	veil *= 1.0 - 0.45 * fold;
	float edge = smoothstep(1.75, 1.31, abs(p.x)) * smoothstep(1.15, 0.8, abs(p.y));
	return vec4(mix(veil, eye, in_eye), max(cloud * 0.92 * edge, in_eye));
}

// лучи и волокна из середины: считаются по направлению, а не по углу, поэтому без шва
float fibre(vec2 q, float r, float t) {
	vec2 u = q / max(0.0001, length(q));
	return n2(u * 7.0 + 40.0 + u * (r * 0.5 - t)) * 0.5 + n2(u * 19.0 + 90.0 + u.yx * r * 0.7) * 0.5;
}

// 1. кровавая луна: каменный шар в пятнах и кратерах, кора расходится, и под ней глаз
vec4 red_moon(vec2 p, float t) {
	const float R = 0.86;
	float l = length(p);
	vec2 u = p / R;
	float z = sqrt(max(0.0, 1.0 - dot(u, u)));
	vec2 s = u * (1.0 + 0.35 * (1.0 - z)) * 1.1;          // рисунок к краям сжимается, как на шаре
	float sea = smoothstep(0.42, 0.66, puff(s * 2.3 + 5.0));
	float grit = puff(s * 9.0 + 2.0);
	float pit = 0.0;
	for (int k = 0; k < 2; k++) {                          // кратеры: светлый вал, тёмное дно
		float m = k == 0 ? 3.4 : 7.5;
		vec2 c = s * m + float(k) * 7.3; vec2 id = floor(c);
		vec2 at = vec2(h2(id), h2(id + 9.1)) * 0.5 + 0.25;
		float cr = 0.08 + 0.17 * h2(id + 4.7);
		float e = length(fract(c) - at + (grit - 0.5) * 0.10) / cr;
		pit += (smoothstep(0.5, 0.0, abs(e - 1.0)) * 0.28 - smoothstep(1.0, 0.5, e) * 0.35) * step(0.45, h2(id + 2.2)) * (k == 0 ? 1.0 : 0.6);
	}
	float lamp = clamp(dot(vec3(u, z), normalize(vec3(-0.35, 0.45, 0.8))), 0.0, 1.0);
	vec3 rock = moon_color * (0.45 + 0.75 * grit) * mix(1.15, 0.42, sea) * (1.0 + 0.7 * pit) * (0.5 + 2.3 * lamp);
	rock += rim_color * pow(1.0 - z, 3.0) * 0.55;
	// разрез в коре: рваный, с тлеющей кромкой
	float bow = max(0.0, 1.0 - pow(abs(p.x) / 0.66, 2.0));
	float rag = (puff(p * 7.0 + 1.0) - 0.5) * 0.07;
	float d = min(open * 0.37 * pow(bow, 0.8) - p.y, p.y + open * 0.27 * pow(bow, 0.9)) + rag * step(0.001, bow);
	float hole = smoothstep(-0.005, 0.012, d) * smoothstep(0.0, 0.08, open) * step(abs(p.x), 0.68);
	float seam = smoothstep(0.02, 0.0, abs(p.y + rag * 0.8)) * smoothstep(0.62, 0.4, abs(p.x));   // закрытый — трещина через всю луну
	rock *= 1.0 - 0.6 * seam * (1.0 - open);
	rock *= mix(1.0, 0.35, smoothstep(0.10, 0.0, -d) * open * smoothstep(0.0, 0.25, bow));
	rock += color * exp(-abs(d) * 60.0) * open * 0.35 * bow;
	vec2 q = p - gaze * vec2(0.24, 0.09);
	float r = length(q) / 0.34;
	float f = fibre(q, r, t);
	float pup = mix(0.2, 0.66, wide);
	float slit = length(q * vec2(1.0 + 1.6 * (1.0 - wide), 0.8)) / 0.34;
	float k = clamp((r - pup) / (1.0 - pup), 0.0, 1.0);
	vec3 eye = mix(color * 1.2, rim_color, smoothstep(0.05, 0.85, k)) * (0.10 + 1.25 * f * f);
	eye *= smoothstep(pup * 0.72, pup * 0.72 + 0.07, slit) * (1.0 - 0.8 * smoothstep(0.88, 1.0, r));
	eye = mix(eye, moon_color * (0.10 + 0.22 * puff(p * 5.0)) + mix(rim_color, color, 0.25) * 0.55 * exp(-max(0.0, r - 1.0) * 3.5), smoothstep(0.97, 1.05, r));
	eye *= smoothstep(-0.02, 0.13, d);
	float disc = smoothstep(R + 0.004, R - 0.008, l);
	float glow = exp(-max(0.0, l - R) * 6.5) * 0.55 + exp(-max(0.0, l - R) * 28.0) * 0.35;
	glow *= smoothstep(1.13, 0.9, l) * (0.8 + 0.4 * puff(p * 3.0 + t));
	vec3 c = mix(mix(moon_color, rim_color, 0.5) * 0.9, mix(rock, eye, hole), disc);
	return vec4(c, max(disc, glow)) * vec4(1.0, 1.0, 1.0, body);
}

// 2. затмение: чёрный круг вместо зрачка, корона вытянута в разрез глаза
vec4 eclipse(vec2 p, float t) {
	vec2 q = p - gaze * vec2(0.22, 0.09);
	float l = length(q);
	const float R = 0.30;
	vec2 u = q / max(0.0001, l);
	float ray = n2(u * 4.5 + 20.0 + u * (l * 0.4 - t * 3.0)) * 0.55 + n2(u * 15.0 + 60.0 + u.yx * (l * 0.5 + t * 2.0)) * 0.45;
	float bow = max(0.0, 1.0 - pow(abs(p.x) / 1.35, 1.6));
	float lid = (0.10 + 0.55 * open) * pow(bow, 1.15) * (0.75 + 0.5 * ray);
	float in_lid = smoothstep(0.0, 0.26, lid - abs(p.y)) * smoothstep(0.0, 0.25, open);
	float cor = in_lid * (0.30 + 1.0 * pow(ray, 1.4)) * (0.55 + exp(-max(0.0, l - R) * 2.4));
	float ring = exp(-abs(l - R) * mix(70.0, 34.0, ray)) * (0.55 + 0.6 * smoothstep(-0.4, 0.9, dot(u, vec2(0.7, 0.72))));
	float halo = exp(-max(0.0, l - R) * 9.0) * 0.5;
	vec3 c = mix(rim_color, color, clamp(cor * 1.1 + ring, 0.0, 1.0)) * (cor * 1.15 + halo) + mix(color, vec3(1.0), 0.55) * ring * 1.5;
	float disc = smoothstep(R + 0.006, R - 0.008, l);
	c = mix(c, vec3(0.004, 0.001, 0.003) + rim_color * 0.05 * smoothstep(0.6, 1.0, l / R), disc);
	float lash = smoothstep(0.30, 0.0, abs(abs(p.y) - lid * 0.92 - 0.10)) * bow;      // темнота вокруг, чтобы свет читался
	float air = max(max(disc, clamp(cor + ring + halo, 0.0, 1.0)), lash * 0.6 * open);
	return vec4(c, air * body);
}

// 3. разлом: небо треснуло сверху вниз, и из щели смотрит глаз с узким зрачком
vec4 rift(vec2 p, float t) {
	float jag = (n2(vec2(p.y * 5.0, 3.0)) - 0.5) * 0.20 + (n2(vec2(p.y * 14.0, 8.0)) - 0.5) * 0.09;
	float x = p.x - jag * 0.6;
	float bow = max(0.0, 1.0 - pow(abs(p.y) / 1.02, 1.7));
	float side = (n2(vec2(p.y * 9.0, 20.0 + 9.0 * step(0.0, x))) - 0.5) * 0.12 + (n2(vec2(p.y * 27.0, 31.0 + 9.0 * step(0.0, x))) - 0.5) * 0.05;
	float w = (0.012 + 0.46 * open) * pow(bow, 0.9) + side * bow * (0.15 + 0.85 * open);
	float d = w - abs(x);
	float hole = smoothstep(-0.003, 0.008, d) * step(0.001, bow);
	vec2 q = p - gaze * vec2(0.17, 0.20);
	float r = length(q) / 0.50;
	float f = fibre(q, r, t);
	float slit = abs(q.x) / (mix(0.035, 0.17, wide) * sqrt(max(0.0001, 1.0 - pow(min(1.0, abs(q.y) / 0.42), 2.0))));
	vec3 eye = mix(color * 1.3, rim_color, smoothstep(0.15, 0.9, r)) * (0.15 + 1.6 * f * f);
	eye *= smoothstep(0.85, 1.35, slit) * (1.0 - 0.75 * smoothstep(0.85, 1.0, r));
	eye = mix(eye, rim_color * (0.12 + 0.75 * exp(-(r - 1.0) * 4.0)) * (0.3 + puff(p * 5.0 - t * 2.0)), smoothstep(0.96, 1.05, r));
	eye *= smoothstep(0.0, 0.12, d) * 0.9 + 0.1;
	// осколки неба по краям и трещины от щели
	float web = 0.0;
	for (int k = 0; k < 7; k++) {
		float fk = float(k);
		vec2 o = vec2(0.0, -0.72 + fk * 0.24);
		float sg = mod(fk, 2.0) * 2.0 - 1.0;
		vec2 v = p - o; v.x *= sg;
		float len = 0.55 + 0.75 * h2(vec2(fk, 5.0));
		float y = v.y - v.x * (h2(vec2(fk, 1.0)) - 0.5) * 1.3 - (abs(fract(v.x * 3.1 + fk * 0.37) - 0.5) * 0.16 + abs(fract(v.x * 8.3 + fk * 0.71) - 0.5) * 0.05) * min(1.0, v.x * 4.0);
		web = max(web, (smoothstep(0.022 * (1.0 - v.x / len) + 0.002, 0.0, abs(y)) + 0.35 * exp(-abs(y) * 40.0)) * step(0.0, v.x) * smoothstep(len, len * 0.55, v.x));
	}
	web *= step(d, 0.0);
	float ember = exp(-max(0.0, -d) * 26.0) * step(0.001, bow) * (0.4 + 0.6 * open);
	float haze = exp(-max(0.0, -d) * 4.5) * bow * open;
	vec3 c = mix(rim_color, color, clamp(web * 0.6 + ember, 0.0, 1.0)) * (web * 0.8 + ember * 1.1) + rim_color * haze * 0.35;
	float air = max(max(web * 0.85, ember), haze * 0.55);
	return vec4(mix(c, eye, hole), max(hole, air) * body);
}

// 4. из звёзд: веки и радужка сложены из холодных искр, зрачок — пустота
float sparks(vec2 g, float much) {
	vec2 id = floor(g); vec2 at = vec2(h2(id), h2(id + 7.7)) * 0.6 + 0.2;
	float size = 0.09 + 0.24 * pow(h2(id + 3.1), 4.0);
	float blink = 0.65 + 0.35 * sin(TIME * (0.7 + 1.8 * h2(id + 5.0)) + 40.0 * h2(id));
	return smoothstep(size, size * 0.2, length(fract(g) - at)) * step(1.0 - much, h2(id + 1.3)) * blink;
}
vec4 of_stars(vec2 p, float t) {
	float bow = max(0.0, 1.0 - p.x * p.x / 1.3);
	float up = open * 0.62 * pow(bow, 0.8); float low = -open * 0.42 * bow;
	float d = min(up - p.y, p.y - low);
	float in_eye = smoothstep(-0.02, 0.05, d) * smoothstep(0.0, 0.1, open);
	vec2 q = p - gaze * vec2(0.34, 0.15);
	float r = length(q) / 0.44; float a = atan(q.y, q.x);
	float pup = mix(0.18, 0.66, wide);
	// радужка медленно кружится рукавами
	float turn = a + t * 1.5 + 1.6 / max(0.3, r);
	vec2 sw = vec2(cos(turn), sin(turn)) * r;
	float arm = puff(sw * 3.2 + 4.0);
	float zone = smoothstep(pup - 0.02, pup + 0.12, r) * smoothstep(1.12, 0.86, r);
	float dust = zone * (0.12 + 0.85 * smoothstep(0.35, 0.75, arm));
	float st = (sparks(sw * 10.0, 0.8) + sparks(sw * 19.0 + 9.0, 0.8) * 0.8) * zone;
	st += exp(-abs(r - 1.0) * 26.0) * 0.35;
	st += exp(-abs(r - pup) * 30.0) * 0.35;
	// веки — дуги из искр, за ними рой редеет
	float arc = exp(-abs(d) * 34.0) * smoothstep(0.0, 0.25, bow);
	float far = exp(-max(0.0, -d) * 5.0) * smoothstep(0.0, 0.5, bow);
	float lids = arc * (0.16 + 2.2 * sparks(p * 19.0, 0.95)) + exp(-abs(d) * 13.0) * smoothstep(0.0, 0.25, bow) * sparks(p * 24.0 + 5.0, 0.8) + sparks(p * 13.0 + 3.0, 0.5) * far * step(d, 0.0) * 0.9 + sparks(p * 15.0, 0.4) * in_eye * smoothstep(1.0, 1.3, r) * 0.6;
	lids *= 0.35 + 0.65 * open;
	vec3 c = mix(rim_color, star_color, 0.25 + 0.75 * arm) * dust * 1.1 * in_eye + star_color * (st * in_eye * 1.25 + lids);
	c += rim_color * far * 0.10 * open;
	float edge = smoothstep(1.75, 1.3, abs(p.x)) * smoothstep(1.15, 0.8, abs(p.y));
	return vec4(c, clamp(in_eye * 0.9 + lids + far * 0.4 * open, 0.0, 1.0) * edge);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.75, -1.15);
	float t = TIME * 0.05;
	vec4 c;
	if (look == 1) { c = red_moon(p, t); }
	else if (look == 2) { c = eclipse(p, t); }
	else if (look == 3) { c = rift(p, t); }
	else if (look == 4) { c = of_stars(p, t); }
	else { c = in_clouds(p, t); }
	ALBEDO = c.rgb * light;
	ALPHA = clamp(c.a, 0.0, 1.0) * show;
}
