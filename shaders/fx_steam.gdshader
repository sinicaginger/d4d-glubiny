shader_type spatial;
// ПАР: мягкие белые клубы, поднимаются, расходятся и тают. Сетка из квадратов: UV — угол, UV2.x — номер 0…1 (StrikeFx._dots).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.4);
uniform float t = 0.5;       // с, сколько прошло
uniform float life = 1.6;
uniform float size = 0.8;
uniform float rise = 1.6;
uniform float seed = 0.0;
uniform float amount = 1.0;

varying float power;
varying vec2 shift;

float h1(float n) { return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float i = UV2.x * 97.0;
	float a = h1(i), b = h1(i + 13.0), c = h1(i + 29.0);
	float born = a * 0.35 * life;
	float k = clamp((t - born) / (life * mix(0.5, 0.65, c)), 0.0, 1.0);
	float g = b * 6.2831;
	float out_ = size * mix(0.2, 1.25, c) * mix(0.35, 1.0, k);
	vec3 p = vec3(cos(g) * out_, size * 0.2 * a + rise * (1.0 - (1.0 - k) * (1.0 - k)) * mix(0.55, 1.0, a), sin(g) * out_);
	p.x += sin(t * 1.7 + i) * 0.12 * k;
	power = t < born || UV2.x > amount ? 0.0 : smoothstep(0.0, 0.18, k) * (1.0 - k) * (1.0 - k);
	shift = vec2(a, b) * 17.0;
	vec4 v4 = VIEW_MATRIX * MODEL_MATRIX * vec4(p, 1.0);
	v4.xy += (UV - 0.5) * 2.0 * size * mix(0.3, 1.05, k) * mix(0.5, 1.15, b) * (power > 0.0 ? 1.0 : 0.0);
	POSITION = PROJECTION_MATRIX * v4;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float n = noise(q * 1.6 + shift + vec2(0.0, -t * 0.5)) * 0.65 + noise(q * 3.7 + shift.yx) * 0.35;
	float soft = smoothstep(1.0, 0.0, length(q) + (n - 0.5) * 1.5);
	ALBEDO = tint.rgb;
	ALPHA = clamp(soft * power * tint.a, 0.0, 1.0) * smoothstep(1.0, 0.8, length(q));
}
