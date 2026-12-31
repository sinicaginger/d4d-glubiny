shader_type spatial;
// КРУГ СВЕТА ПО ЗЕМЛЕ: невысокая прозрачная завеса, расходится и гаснет. Стоит бортиком, поэтому видна и в высокой траве. UV.x — по кругу, UV.y — 0 внизу, 1 вверху.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 tint : source_color = vec4(0.72, 0.86, 1.0, 1.0);
uniform float glow = 1.0;
uniform float radius = 2.0;
uniform float tall = 0.6;
uniform float age = 0.3;
uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ringn(float x, float n, float y) {           // шум без шва на круге
	float g = x * n;
	float i = floor(g), f = fract(g);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(vec2(mod(i, n), y)), hash(vec2(mod(i + 1.0, n), y)), f);
}

void vertex() {
	float go = 1.0 - pow(1.0 - age, 3.0);
	float r = radius * mix(0.2, 1.0, go) * mix(1.0, 1.10, UV.y);
	float a = UV.x * 6.28318;
	VERTEX = vec3(cos(a) * r, UV.y * tall, sin(a) * r);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float fade = pow(1.0 - age, 1.6) * smoothstep(0.0, 0.08, age);
	float h = 0.45 + 0.55 * ringn(UV.x, 26.0, seed) * ringn(UV.x, 7.0, seed + 3.0);
	float y = UV.y / h;
	float soft = exp(-y * 3.2) * 0.42 * (1.0 - smoothstep(0.7, 1.0, UV.y));
	float ray = pow(ringn(UV.x, 90.0, seed + 9.0), 5.0) * exp(-y * 1.8) * 0.45 * (1.0 - smoothstep(0.6, 1.0, UV.y));
	float base = exp(-pow((UV.y - 0.10) / 0.035, 2.0)) * 0.75;
	vec3 col = vec3(1.0) * (base + ray) + mix(vec3(1.0), tint.rgb, 0.65) * soft;
	ALBEDO = col * glow * fade * tint.a;
	ALPHA = clamp((base + ray) * 0.75 + soft * 0.6, 0.0, 1.0) * fade * tint.a;
}
