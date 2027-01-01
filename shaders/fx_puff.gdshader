shader_type spatial;
// ПОБЕЖДЁННЫЙ РАСТАЯЛ: белый полупрозрачный росчерк на месте врага, в духе следа клинка (fx_slash). Всегда лицом к камере.
// style 0 — «Вихрь»: шёлковые ленты раскручиваются и тают; 1 — «Дымка»: шёлковые нити дыма расходятся и тянутся вверх.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 tint : source_color = vec4(0.72, 0.86, 1.0, 1.0);
uniform float glow = 1.0;
uniform float size = 1.0;     // полуразмер, м
uniform float near = 0.5;     // на сколько метров ближе к камере
uniform float age = 0.3;      // 0…1
uniform float seed = 0.0;
uniform int style = 0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float k = max(0.3, 1.0 - near / max(length(c.xyz), 0.01));
	c.xyz *= k;
	c.xy += (UV - 0.5) * 2.0 * size * k;   // ближе к камере, но на экране того же размера
	POSITION = PROJECTION_MATRIX * c;
}

void fragment() {
	vec2 q = (UV - 0.5) * vec2(2.0, -2.0);
	float r = length(q);
	float px = fwidth(q.x) + 1e-5;
	float go = 1.0 - pow(1.0 - age, 3.0);
	float line = 0.0;     // белые кромки
	float veil = 0.0;     // прозрачная вуаль с оттенком
	if (style == 0) {
		for (int i = 0; i < 6; i++) {
			float fi = float(i);
			float a = hash(vec2(fi, seed * 91.0)), b = hash(vec2(fi + 7.0, seed * 53.0)), c = hash(vec2(fi + 3.0, seed * 17.0));
			// лента закручивается от середины наружу: короткий серп, толстый посередине и острый с концов
			float t = (fi + a * 0.5) * 1.0472 + seed * 6.28 + (1.0 - go) * 2.4;
			vec2 p = mat2(vec2(cos(t), -sin(t)), vec2(sin(t), cos(t))) * (q - vec2(0.0, 0.10 * go));
			float R = mix(0.10, mix(0.26, 0.52, b), go);              // радиус дуги
			p -= vec2(R * mix(0.25, 0.75, c), R * 0.75);              // её середина — в стороне от центра: голова уходит наружу, как у вертушки
			p.y *= mix(1.0, 1.2, a);
			float rr = length(p);
			float th = atan(p.y, p.x) / 6.28318 + 0.5;
			float len = mix(0.34, 0.5, a);
			float u = clamp((th - 0.5 + len * 0.5) / len, 0.0, 1.0);   // хвост → голова
			float taper = pow(max(0.0, sin(u * 3.14159)), 1.4);
			float w = R * mix(0.35, 0.75, c) * taper * mix(1.0, 0.45, age);
			float on = smoothstep(age * 1.25 - 0.4, age * 1.25, u) * smoothstep(0.0, 0.12, taper);
			float d = (R - rr) / max(w, 0.001);                       // 0 — кромка, 1 — внутренний край
			float lw = max(0.015 * (1.0 - age * 0.6) * taper, px * 0.8);
			line += exp(-pow((rr - R) / lw, 2.0)) * on * mix(0.6, 1.0, b);
			float in_ = smoothstep(-0.10, 0.06, d) * pow(clamp(1.0 - d, 0.0, 1.0), 1.5);
			float silk = pow(noise(vec2(d * 7.0 + fi * 9.0, u * 2.0 + seed * 40.0)), 2.0);
			veil += in_ * on * (0.45 + 0.8 * silk);
		}
	} else {
		q.y -= 0.16 * age;
		float tw = (1.0 - r) * 1.6 - go * 1.3;                        // дым закручен, к концу раскручивается
		vec2 p = mat2(vec2(cos(tw), sin(tw)), vec2(-sin(tw), cos(tw))) * q / mix(0.35, 1.0, go);
		vec2 o = vec2(seed * 37.0, seed * 61.0);
		vec2 warp = vec2(noise(p * 2.2 + o), noise(p * 2.2 + o + 40.0)) - 0.5;
		p += warp * 0.9;
		p += (vec2(noise(p * 4.5 + o + 9.0), noise(p * 4.5 + o + 23.0)) - 0.5) * 0.32;
		float n = noise(p * 2.6 + o) * 0.7 + noise(p * 5.5 + o) * 0.3;
		float n2 = noise(p * 3.1 + o + 70.0);
		float R = mix(0.20, 0.80, go) * mix(0.75, 1.15, n2);          // рваный край
		float in_ = (1.0 - smoothstep(R * 0.55, R, r)) * mix(1.0, smoothstep(0.0, R * 0.7, r), smoothstep(0.1, 0.5, age));
		float f = abs(n - 0.5);
		line = (exp(-f * 75.0) + exp(-abs(n2 - 0.48) * 60.0) * 0.5) * in_ * 0.8;
		veil = (exp(-f * 11.0) * 0.9 + 0.12) * in_ * mix(1.5, 0.8, age);
	}
	float fade = smoothstep(0.0, 0.05, age) * pow(1.0 - age, 0.85);
	float edge = 1.0 - smoothstep(0.86, 1.0, r);
	float core = exp(-r * r * mix(24.0, 60.0, min(1.0, age * 3.0))) * pow(max(0.0, 1.0 - age * 3.2), 2.0) * 0.75;   // вспышка в самом начале
	line = min(line, 1.2);
	veil = 1.0 - exp(-veil * 1.4);
	vec3 col = vec3(1.0) * (line * fade + core) + mix(vec3(1.0), tint.rgb, 0.55) * veil * fade * 0.8;
	ALBEDO = col * glow * edge * tint.a;
	ALPHA = clamp((line * 0.8 + veil * 0.62) * fade + core * 0.8, 0.0, 1.0) * edge * tint.a;
}
