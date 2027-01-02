shader_type spatial;
// КАПЛИ: взлетают и падают, тонкие и прозрачные, вытянуты по полёту. UV — угол, UV2.x — номер 0…1 (StrikeFx._dots).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 tint : source_color = vec4(0.72, 0.88, 1.0, 1.0);
uniform float t = 0.2;
uniform float life = 0.8;
uniform float speed = 3.0;
uniform float radius = 0.3;
uniform float tall = 0.0;      // с какой высоты стекает
uniform float amount = 1.0;
uniform float seed = 0.0;
uniform float lum = 1.0;
uniform float thin = 1.0;      // тоньше обычного (×)

varying float power;

float h1(float n) { return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453); }

void vertex() {
	float i = UV2.x * 97.0;
	float a = h1(i), b = h1(i + 13.0), c = h1(i + 29.0), e = h1(i + 41.0);
	float born = tall > 0.0 ? a * life * 0.5 : a * 0.06;
	float s = max(0.0, t - born);
	float g = b * 6.2831;
	vec3 dir = vec3(cos(g), 0.0, sin(g));
	vec3 v = dir * speed * mix(0.15, 0.6, c) + vec3(0.0, speed * mix(0.5, 1.15, e), 0.0);
	vec3 p = dir * radius * mix(0.4, 1.0, a) + vec3(0.0, tall * e, 0.0) + v * s - vec3(0.0, 5.5 * s * s, 0.0);
	vec3 now = v - vec3(0.0, 11.0 * s, 0.0);
	float k = clamp(s / (life * mix(0.55, 1.0, c)), 0.0, 1.0);
	power = t < born || UV2.x > amount ? 0.0 : smoothstep(0.0, 0.08, k) * (1.0 - k * k);
	vec4 v4 = VIEW_MATRIX * MODEL_MATRIX * vec4(p, 1.0);
	vec3 along = mat3(VIEW_MATRIX) * now;
	vec2 up = length(along.xy) > 0.01 ? normalize(along.xy) : vec2(0.0, 1.0);
	float w = mix(0.009, 0.022, c * c) * thin * (power > 0.0 ? 1.0 : 0.0);
	float l = w * (1.3 + length(now) * 0.75);
	v4.xy += vec2(up.y, -up.x) * (UV.x - 0.5) * 2.0 * w + up * (UV.y - 0.5) * 2.0 * l;
	POSITION = PROJECTION_MATRIX * v4;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float body = 1.0 - smoothstep(0.55, 1.0, r);
	float core = exp(-dot(q, q) * 6.0);
	ALBEDO = (mix(tint.rgb, vec3(1.0), 0.45) * body * 0.5 + vec3(1.0) * core * 0.6) * power * lum;
	ALPHA = clamp(body * 0.45 + core * 0.3, 0.0, 1.0) * power;
}
