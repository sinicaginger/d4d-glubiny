shader_type spatial;
// ИСКРЫ СВЕТА: одна сетка из многих крошечных огоньков, каждый летит сам. UV — угол огонька, UV2.x — его номер 0…1.
// mode 0 — слетают с дуги клинка, 1 — разлетаются из точки, 2 — поднимаются с круга на земле.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 tint : source_color = vec4(0.72, 0.86, 1.0, 1.0);
uniform float glow = 1.0;
uniform int mode = 0;
uniform float amount = 1.0;
uniform float t = 0.3;         // с, сколько прошло
uniform float life = 0.9;
uniform float seed = 0.0;
uniform float a0 = -2.0;
uniform float a1 = 1.6;
uniform float radius = 2.2;
uniform float cup = 0.42;
uniform float size = 0.05;
uniform float speed = 1.0;

varying float power;

float h1(float n) { return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453); }

void vertex() {
	float i = UV2.x * 97.0;
	float a = h1(i), b = h1(i + 13.0), c = h1(i + 29.0), e = h1(i + 41.0);
	float born = mode == 0 ? a * 0.13 : b * 0.05;
	float my = life * mix(0.45, 1.0, c);
	float k = clamp((t - born) / my, 0.0, 1.0);
	float slow = (1.0 - exp(-3.0 * k)) * 1.05;          // разлетелись и повисли
	vec3 p;
	if (mode == 0) {
		float g = mix(a0, a1, a);
		float r = radius * mix(0.78, 1.02, sqrt(b));
		p = vec3(sin(g) * r, -cup * radius * (1.02 - r / radius), cos(g) * r);
		vec3 along = vec3(cos(g), 0.0, -sin(g)) * sign(a1 - a0);
		p += (along * mix(0.15, 0.75, c) + vec3(sin(g), 0.0, cos(g)) * mix(-0.05, 0.35, e)) * slow * speed;
	} else if (mode == 1) {
		float g = a * 6.2831, v = b * 2.0 - 1.0;
		p = vec3(cos(g) * sqrt(1.0 - v * v), v * 0.8 + 0.25, sin(g) * sqrt(1.0 - v * v)) * mix(0.25, 1.0, c * c) * radius * slow * speed;
	} else {
		float g = a * 6.2831;
		p = vec3(cos(g), 0.0, sin(g)) * radius * mix(0.35, 1.0, sqrt(b)) * mix(0.4, 1.0, slow);
		p.y += slow * mix(0.3, 1.2, e) * speed;
	}
	vec4 w = MODEL_MATRIX * vec4(p, 1.0);
	w.y += k * k * mix(0.05, 0.35, e);                   // свет поднимается, а не падает
	float tw = 0.55 + 0.45 * sin(t * mix(14.0, 30.0, e) + i);
	power = t < born || UV2.x > amount ? 0.0 : (1.0 - k) * (1.0 - k) * tw * smoothstep(0.0, 0.06, k);
	vec4 v4 = VIEW_MATRIX * w;
	float s = size * mix(0.45, 1.5, c * c) * (power > 0.0 ? 1.0 : 0.0);
	v4.xy += (UV - 0.5) * 2.0 * s;
	POSITION = PROJECTION_MATRIX * v4;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float edge = 1.0 - smoothstep(0.6, 1.0, r);
	float core = exp(-r * r * 40.0);
	float cross_l = exp(-abs(q.x) * 26.0) * exp(-abs(q.y) * 3.5) + exp(-abs(q.y) * 26.0) * exp(-abs(q.x) * 3.5);
	float haze = exp(-r * 5.0) * 0.45;
	float white = (core * 1.3 + cross_l * 0.5) * power;
	float soft = haze * power;
	ALBEDO = (vec3(1.0) * white + mix(vec3(1.0), tint.rgb, 0.85) * soft) * glow * edge * tint.a;
	ALPHA = clamp(white * 0.8 + soft * 0.5, 0.0, 1.0) * edge * tint.a;
}
