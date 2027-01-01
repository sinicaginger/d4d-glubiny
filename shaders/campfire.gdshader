shader_type spatial;
// Костёр одним мешем: два слоя пламени, жар углей и искры. Что за квадрат — INSTANCE_CUSTOM.x (0 пламя, 1 угли, 2 искра, 3 зола), .y и .z — случайные.
// Пламя — готовые кадры (tools/fire_textures.py), поэтому на пиксель всего две выборки. Цвета и размеры — config/fire.tres.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D flame_t : repeat_disable, filter_linear_mipmap;
uniform vec3 core_color : source_color = vec3(1.0, 0.74, 0.3);
uniform vec3 flame_color : source_color = vec3(1.0, 0.36, 0.06);
uniform vec3 tip_color : source_color = vec3(0.75, 0.09, 0.01);
uniform vec2 size = vec2(1.15, 1.7);
uniform float speed = 1.0;
uniform float bright = 3.2;
uniform float solid = 0.65;
uniform float embers = 1.0;
uniform float bare = 0.9;
uniform vec2 wind = vec2(0.0);
uniform float life = 1.0;         // 1 — горит, к 0 догорает: языки оседают, рвутся и темнеют, угли гаснут последними
uniform float own_seed = -1.0;   // огонь, который движется (на горящем враге): случайность не от места, а своя

varying flat vec4 cell;   // углы двух соседних кадров
varying flat vec3 info;   // что рисуем, доля второго кадра, яркость
varying vec2 q;

float rnd(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	vec3 org = MODEL_MATRIX[3].xyz;
	float seed = own_seed < 0.0 ? fract(org.x * 0.37 + org.z * 0.73) : own_seed;
	float kind = INSTANCE_CUSTOM.x;
	vec3 side = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 back = INV_VIEW_MATRIX[2].xyz;
	q = UV;
	cell = vec4(0.0);
	info = vec3(kind, 0.0, 1.0);
	vec3 p;
	if (kind < 0.5) {
		float small = INSTANCE_CUSTOM.z;
		float f = TIME * 24.0 * speed * (1.0 - 0.13 * small) + (seed + INSTANCE_CUSTOM.y) * 64.0;
		float a = mod(floor(f), 64.0);
		float b = mod(a + 1.0, 64.0);
		cell = vec4(mod(a, 8.0), floor(a / 8.0), mod(b, 8.0), floor(b / 8.0));
		info.y = fract(f);
		info.z = 1.0 - 0.35 * small;
		if (mod(floor(seed * 16.0) + small, 2.0) > 0.5) {
			q.x = 1.0 - q.x;
		}
		// сверху пламя видно не с ребра: полотнище наполовину поворачивается к камере
		vec3 rise = normalize(mix(vec3(0.0, 1.0, 0.0), up, 0.45));
		vec2 s = size * (1.0 - 0.3 * small);
		s.y *= 0.45 + 0.55 * smoothstep(0.0, 0.9, life);      // ниже, но не уже
		float y = VERTEX.y;
		p = side * VERTEX.x * s.x + rise * y * s.y + back * (0.12 - 0.2 * small) * size.x * 0.4;
		p += side * (0.16 * small * size.x * (INSTANCE_CUSTOM.y - 0.5));
		p.xz += wind * y * y * s.y * 0.5;
		p.y += 0.04;
	} else if (kind < 1.5) {
		p = vec3(VERTEX.x, 0.0, VERTEX.y - 0.5) * size.x * 1.15;
		p.y = 0.22;
	} else if (kind > 2.5) {
		p = vec3(VERTEX.x, 0.0, VERTEX.y - 0.5) * bare * 2.4;
		p.y = 0.12;
	} else {
		float t = TIME * speed * mix(0.45, 0.8, INSTANCE_CUSTOM.y) + INSTANCE_CUSTOM.z + seed;
		float age = fract(t);
		float n = floor(mod(t, 512.0)) + INSTANCE_CUSTOM.y * 91.0 + seed * 37.0;
		float a = rnd(n) * TAU;
		float r = (0.1 + 0.2 * rnd(n + 1.3)) * size.x;
		vec3 c = vec3(cos(a) * r, 0.25 + age * size.y * mix(0.7, 1.9, rnd(n + 2.1)), sin(a) * r);
		float sway = age * 0.35 * size.y;
		c.x += sin(age * 7.0 + a) * sway * 0.35 + (rnd(n + 3.7) - 0.5) * sway;
		c.z += cos(age * 6.0 + a * 2.0) * sway * 0.35 + (rnd(n + 4.9) - 0.5) * sway;
		c.xz += wind * age * age * size.y;
		float d = distance(org + c, CAMERA_POSITION_WORLD);
		float w = max(0.011 * mix(0.6, 1.3, rnd(n + 5.5)), d * 0.0011) * (1.0 - age * age) * step(d, 45.0);
		p = c + (side * VERTEX.x + up * (VERTEX.y - 0.5)) * w * 2.0;
		info.z = step(INSTANCE_CUSTOM.y, life * 1.2) * (1.0 - age) * (0.6 + 0.4 * sin(TIME * 31.0 + n)) * (1.0 - smoothstep(25.0, 45.0, d));
	}
	VERTEX = p;
}

void fragment() {
	vec3 c;
	float a;
	if (info.x < 0.5) {
		vec2 u = clamp(q, vec2(0.008), vec2(0.992));
		vec2 dx = dFdx(q) / 8.0;
		vec2 dy = dFdy(q) / 8.0;
		vec2 v = mix(textureGrad(flame_t, (cell.xy + u) / 8.0, dx, dy).rg, textureGrad(flame_t, (cell.zw + u) / 8.0, dx, dy).rg, info.y);
		float l = v.x * smoothstep(0.02, 0.2, 1.0 - q.y) * info.z;
		// догорая, пламя рвётся сверху вниз: остаётся только самое плотное у земли
		float cut = (1.0 - life) * (0.55 + 0.45 * (1.0 - q.y));
		l *= smoothstep(cut, cut + 0.25, v.x + life * 0.25) * smoothstep(0.0, 0.25, life);
		float h = v.y * (0.55 + 0.6 * v.x) * (0.55 + 0.45 * life);
		c = mix(tip_color, flame_color, smoothstep(0.05, 0.35, h));
		c = mix(c, core_color, smoothstep(0.35, 0.85, h));
		c *= l * bright * (0.45 + 0.75 * h);
		a = l * solid;
	} else if (info.x < 1.5) {
		float r = length(q - 0.5) * 2.0;
		float k = 1.0 - smoothstep(0.0, 1.0, r);
		c = flame_color * k * k * embers * 0.9 * smoothstep(0.0, 0.3, life) * (0.85 + 0.15 * sin(TIME * 3.1) * sin(TIME * 1.7));
		a = 0.0;
	} else if (info.x > 2.5) {
		float r = length(q - 0.5) * 2.0;
		vec2 w = (q - 0.5) * 9.0;
		r += (sin(w.x * 2.1 + sin(w.y * 1.7) * 1.3) + sin(w.y * 2.7 + w.x * 0.9)) * 0.06;   // неровный край
		c = vec3(0.012, 0.010, 0.009);
		a = 0.92 * (1.0 - smoothstep(0.45, 1.0, r));
		c *= a;
	} else {
		float k = 1.0 - smoothstep(0.3, 1.0, length(q - 0.5) * 2.0);
		c = mix(flame_color, core_color, 0.5) * k * info.z * bright * 1.3;
		a = k * info.z * solid;
	}
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 1.0);
}
