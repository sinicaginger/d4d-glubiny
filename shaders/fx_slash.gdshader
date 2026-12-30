shader_type spatial;
// СЛЕД КЛИНКА: тонкая светлая кромка, за ней полупрозрачная вуаль и нити света. Всё мягкое, краёв нет, тает плавно.
// UV.x — вдоль взмаха, UV.y — от руки (0) к кончику (1). Ставит scripts/common/strike_fx.gd.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 tint : source_color = vec4(0.72, 0.86, 1.0, 1.0);
uniform float glow = 1.0;
uniform float a0 = -2.0;      // откуда и докуда взмах, рад
uniform float a1 = 1.6;
uniform float radius = 2.2;
uniform float cup = 0.42;     // чаша: внутренний край ниже кромки, поэтому след виден и сзади, с камеры
uniform float head = 1.0;     // где сейчас клинок, 0…1
uniform float melt = 0.0;     // 0 — свежий, 1 — растаял
uniform float seed = 0.0;
uniform float edge = 1.0;     // яркость кромки
uniform float veil = 0.5;     // плотность вуали
uniform float threads = 0.6;  // яркость нитей
uniform float wide = 0.3;     // ширина вуали, доля радиуса

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float a = mix(a0, a1, UV.x);
	float r = radius * mix(0.30, 1.10, UV.y);
	VERTEX = vec3(sin(a) * r, -cup * radius * (1.0 - UV.y), cos(a) * r);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float s = clamp(UV.x / max(head, 0.001), 0.0, 1.0);
	float front = 1.0 - smoothstep(head - 0.05, head, UV.x);
	// хвост тает первым, к клинку свет ярче
	float along = pow(s, 1.4) * front * smoothstep(melt * 1.1 - 0.35, melt * 1.1 + 0.25, s + 0.12);
	float d = 0.10 / 0.80 - (1.0 - UV.y);      // от кромки: внутрь минус, наружу плюс
	d = -d * 0.80;
	float w = 0.35 + 0.65 * s;                 // к хвосту след сужается
	float drift = melt * 0.10;                 // тая, расходится внутрь
	// кромка: волосок света и ореол вокруг него
	float px = fwidth(d) + 1e-5;
	float thin = max(0.0055 * w * (1.0 - melt * 0.5), px * 0.7);
	float line = exp(-pow(d / thin, 2.0)) * min(1.0, 0.0055 * w / thin * 1.6);
	float halo = exp(-abs(d) / (0.030 * w)) * 0.34;
	// вуаль: шёлк, складки вдоль взмаха
	float in_d = max(d, 0.0);
	float fold = noise(vec2(UV.x * 2.2 + seed * 7.0, in_d * 13.0 - UV.x * 1.7 + seed * 11.0 - melt * 1.5));
	float fold2 = noise(vec2(UV.x * 3.6 - seed * 5.0, in_d * 34.0 + UV.x * 2.4 + melt));
	float silk = exp(-in_d / (wide * w * 0.55)) * smoothstep(-0.02, 0.02, d) * (0.28 + 0.72 * fold * (0.55 + 0.75 * fold2));
	silk *= smoothstep(0.0, 0.18, UV.y);
	// нити: тоньше кромки, плавно расходятся веером
	float th = 0.0;
	for (int i = 0; i < 4; i++) {
		float h = hash(vec2(float(i) + 1.0, seed * 53.0));
		float at = (0.05 + 0.085 * float(i) + 0.03 * h) * (0.45 + 0.55 * s) + drift * (1.0 + float(i) * 0.5) + 0.012 * sin(UV.x * (5.0 + 3.0 * h) + h * 6.0);
		float t = max(0.0035, px * 0.7);
		th += (exp(-pow((d - at) / t, 2.0)) * min(1.0, 0.0035 / t * 1.6) + 0.12 * exp(-abs(d - at) / 0.014)) * (0.9 - 0.17 * float(i)) * smoothstep(0.12 * float(i), 0.12 * float(i) + 0.4, s);
	}
	float fade = 1.0 - melt;
	float white = (line * 1.25 * fade + th * threads * 0.65 * fade * fade) * edge;
	float soft = halo * edge * fade + silk * veil * fade * fade;
	vec3 col = vec3(1.0) * white + mix(vec3(1.0), tint.rgb, 0.65) * soft;
	float a = clamp(white * 0.8 + soft * 0.62, 0.0, 1.0);
	ALBEDO = col * glow * along * tint.a;
	ALPHA = a * along * tint.a;
}
