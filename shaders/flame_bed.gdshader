shader_type spatial;
// ЖИВОЙ ОГОНЬ на траве и на горящих (scripts/common/flame_bed.gd): много мелких языков вместо одинаковых костерков.
// Язык рождается, тянется, рвётся и гаснет, следующий на его месте уже другой: место, рост, ширина, наклон и кадр каждый раз новые.
// Картинка пламени та же, что у костра (config/fire.tres), но её мнёт шум, поэтому двух одинаковых языков нет.
// INSTANCE_CUSTOM.x: 0 язык, 1 отсвет на земле, 2 искра, 3 дымок. Остальное случайные числа.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D flame_t : repeat_disable, filter_linear_mipmap;
uniform sampler2D noise_f : repeat_enable, filter_linear_mipmap;
uniform vec3 core_color : source_color = vec3(1.0, 0.74, 0.3);
uniform vec3 flame_color : source_color = vec3(1.0, 0.36, 0.06);
uniform vec3 tip_color : source_color = vec3(0.75, 0.09, 0.01);
uniform float speed = 1.0;
uniform float bright = 2.0;
uniform float solid = 0.65;
uniform float smoke = 0.3;
uniform float lum = 1.0;
uniform vec2 wind = vec2(0.0);
instance uniform float life = 1.0;
instance uniform float seed = 0.0;
instance uniform float big = 1.0;      // рост языка, м

varying flat vec3 info;    // что рисуем, сила, плотность рваных краёв
varying flat vec4 cell;
varying flat vec3 turn;    // сдвиг шума, доля второго кадра
varying vec2 q;

float rnd(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 side = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float own = fract(r.y + seed * 0.731) * 53.0;
	q = vec2(UV.x, 1.0 - UV.y);      // y вверх
	cell = vec4(0.0);
	turn = vec3(0.0);
	info = vec3(r.x, 0.0, 0.0);
	vec3 p = at;
	// по пожару ходит общее дыхание: где-то огонь припал, где-то взметнулся
	float gust = 0.78 + 0.28 * sin(TIME * 1.9 + at.x * 1.1 + sin(TIME * 0.7 + at.z * 0.9) * 2.0);
	if (r.x < 0.5) {
		float t = TIME * speed * mix(0.5, 1.15, r.z) + own;
		float age = fract(t);
		float n = floor(mod(t, 512.0)) + own * 3.0;
		float a = rnd(n), b = rnd(n + 1.7), c = rnd(n + 3.1), d = rnd(n + 4.9);
		float env = smoothstep(0.0, 0.22, age) * (1.0 - smoothstep(0.62, 1.0, age));
		float h = big * mix(0.45, 1.75, a * a * r.w + 0.15 * b) * mix(0.55, 1.0, smoothstep(0.0, 0.45, age)) * gust * (0.3 + 0.7 * life);
		float w = big * mix(0.5, 1.0, b) * mix(0.8, 1.2, c);
		p.xz += (vec2(c, d) - 0.5) * 0.34 * big;
		p.y -= 0.05 * big;
		p.y += big * 0.22 * smoothstep(0.6, 1.0, age);      // напоследок отрывается
		vec3 rise = normalize(mix(vec3(0.0, 1.0, 0.0), up, 0.4));
		float y = q.y;
		p += side * (UV.x - 0.5) * w + rise * y * h * 1.35;
		p += side * (d - 0.5) * 0.55 * y * y * h;
		p.xz += wind * y * y * h * 1.3;
		float f = TIME * 24.0 * speed * mix(0.75, 1.1, c) + a * 64.0;
		float k = mod(floor(f), 64.0);
		float k2 = mod(k + 1.0, 64.0);
		cell = vec4(mod(k, 8.0), floor(k / 8.0), mod(k2, 8.0), floor(k2 / 8.0));
		turn = vec3(a * 7.0, b * 5.0, fract(f));
		info.y = env * mix(0.65, 1.0, c);
		info.z = mix(0.12, 0.5, smoothstep(0.35, 1.0, age)) + 0.25 * (1.0 - life);
		if (d > 0.5) {
			q.x = 1.0 - q.x;
		}
	} else if (r.x < 1.5) {
		p += vec3(UV.x - 0.5, 0.0, UV.y - 0.5) * big * 3.4;
		p.y += 0.1;
		info.y = gust;
	} else if (r.x < 2.5) {
		float t = TIME * speed * mix(0.45, 0.9, r.z) + own;
		float age = fract(t);
		float n = floor(mod(t, 512.0)) + own * 7.0;
		float a = rnd(n) * TAU;
		float hi = big * mix(1.0, 3.2, rnd(n + 2.1));
		p += vec3(cos(a), 0.0, sin(a)) * big * 0.4 * rnd(n + 1.3);
		p.y += 0.15 + age * hi;
		p.x += sin(age * 7.0 + a) * 0.16 * age * hi;
		p.z += cos(age * 5.0 + a * 2.0) * 0.16 * age * hi;
		p.xz += wind * age * hi * 0.8;
		float w = max(0.012, distance(p, CAMERA_POSITION_WORLD) * 0.0011) * (1.0 - age * age) * step(rnd(n + 7.0), life);
		p += (side * (UV.x - 0.5) + up * (UV.y - 0.5)) * w * 2.0;
		info.y = (1.0 - age) * (0.6 + 0.4 * sin(TIME * 31.0 + n));
	} else {
		float t = TIME * 0.42 * mix(0.8, 1.2, r.z) + own;
		float age = fract(t);
		float n = floor(mod(t, 512.0)) + own;
		float hi = age * (1.4 + 1.9 * big);
		p.y += 0.35 * big + hi;
		p.xz += wind * hi * 0.9 + (vec2(rnd(n), rnd(n + 2.0)) - 0.5) * 0.7 * big;
		float w = big * mix(0.5, 2.1, age);
		float g = rnd(n + 5.0) * TAU + age * 0.7;
		vec2 o = mat2(vec2(cos(g), sin(g)), vec2(-sin(g), cos(g))) * (UV - 0.5);
		p += (side * o.x + up * o.y) * w;
		turn = vec3(rnd(n + 1.0) * 9.0, rnd(n + 3.0) * 9.0, age);
		info.y = smoothstep(0.0, 0.25, age) * (1.0 - age) * (1.0 - age) * smoke * (0.4 + 0.6 * life);
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	vec3 c = vec3(0.0);
	float a = 0.0;
	if (info.x < 0.5) {
		// шум ползёт вверх вместе с газом и мнёт язык тем сильнее, чем выше
		vec2 nq = vec2(q.x * 0.33, q.y * 0.28 - TIME * 0.55 * speed) + turn.xy;
		float n1 = texture(noise_f, nq).r - 0.5;
		float n2 = texture(noise_f, nq * 2.3 + 0.37).r - 0.5;
		vec2 u = q + vec2(n1 * 0.75 + n2 * 0.3, n2 * 0.25) * smoothstep(0.0, 0.6, q.y) * vec2(1.0, 0.7);
		u.y = 1.0 - u.y * 0.9;
		float inside = step(0.0, u.x) * step(u.x, 1.0) * step(0.0, u.y);
		u = clamp(u, vec2(0.01), vec2(0.99));
		vec2 dx = dFdx(q) / 8.0;
		vec2 dy = dFdy(q) / 8.0;
		vec2 v = mix(textureGrad(flame_t, (cell.xy + u) / 8.0, dx, dy).rg, textureGrad(flame_t, (cell.zw + u) / 8.0, dx, dy).rg, turn.z);
		float l = v.x * inside;
		float cut = info.z * (0.35 + q.y) + n2 * 0.5 * q.y;      // рвётся, догорая
		l *= smoothstep(cut, cut + 0.4, l + 0.1);
		// у самой земли огонь рыхлый и прячется в траве, ровного среза нет
		l *= smoothstep(0.0, 0.2, q.y + n1 * 0.22) * smoothstep(0.0, 0.16, q.x) * smoothstep(0.0, 0.16, 1.0 - q.x) * smoothstep(1.0, 0.8, q.y);
		l *= info.y * smoothstep(0.0, 0.25, life) * 1.25;
		float h = v.y * (0.5 + 0.6 * v.x) * mix(1.1, 0.6, q.y) * (0.5 + 0.5 * life);
		c = mix(tip_color, flame_color, smoothstep(0.05, 0.38, h));
		c = mix(c, core_color, smoothstep(0.42, 0.95, h));
		c *= l * bright * (0.4 + 0.75 * h);
		a = l * solid * 0.8;
	} else if (info.x < 1.5) {
		float k = max(0.0, 1.0 - length(q - 0.5) * 2.0);
		c = flame_color * k * k * 0.42 * info.y * life;
	} else if (info.x < 2.5) {
		float k = 1.0 - smoothstep(0.3, 1.0, length(q - 0.5) * 2.0);
		c = mix(flame_color, core_color, 0.5) * k * info.y * bright * 1.3;
		a = k * info.y * solid;
	} else {
		float n = texture(noise_f, q * 0.3 + turn.xy).r * 0.6 + texture(noise_f, q * 0.8 + turn.yx + vec2(0.0, turn.z * 0.2)).r * 0.4;
		float k = smoothstep(1.0, 0.1, length(q - 0.5) * 2.0 + (n - 0.5) * 1.5) * smoothstep(1.0, 0.75, length(q - 0.5) * 2.0);
		a = k * info.y;
		c = mix(vec3(0.42, 0.34, 0.28), vec3(0.46, 0.46, 0.48), turn.z) * lum * a;
	}
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 1.0);
}
