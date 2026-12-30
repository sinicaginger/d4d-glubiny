shader_type spatial;
// ПРЯМОЙ СЛЕД: укол копья, хвост стрелы и магии. Узел смотрит осью −Z вперёд, полоса сама повёрнута к камере. UV.x — от хвоста (0) к носу (1).
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform vec4 rim : source_color = vec4(0.1, 0.25, 0.6, 1.0);
uniform float glow = 1.4;
uniform float len = 2.0;
uniform float width = 0.3;
uniform float melt = 0.0;
uniform float seed = 0.0;
uniform float pixel = 0.0;
uniform float nose = 0.12;    // длина острия, доля полосы

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 ax = -normalize(MODEL_MATRIX[2].xyz);
	vec3 p = at - ax * len * (1.0 - UV.x);
	vec3 side = cross(ax, CAMERA_POSITION_WORLD - p);
	side = length(side) > 0.001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	p += side * (UV.y - 0.5) * width;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 uv = UV;
	if (pixel > 0.0) {
		vec2 n = max(vec2(1.0), floor(vec2(len, width) / pixel));
		uv = (floor(uv * n) + 0.5) / n;
	}
	float d = abs(uv.y - 0.5) * 2.0;
	float fine = noise(vec2(uv.x * 4.0 + seed, uv.y * 13.0 + seed * 3.0));
	float w = pow(uv.x, 0.7) * smoothstep(0.0, nose, 1.0 - uv.x) * (1.0 - melt * 0.6);
	float e = d / max(0.001, w) + (fine - 0.5) * 0.4;
	float eat = melt * 1.3 - uv.x * 0.25;
	float keep = pixel > 0.0 ? step(eat, fine) : smoothstep(eat - 0.06, eat + 0.06, fine);
	float aa = pixel > 0.0 ? 0.001 : max(0.02, fwidth(e));
	vec3 col = mix(vec3(1.0) * glow, tint.rgb * mix(1.0, glow, 0.5), smoothstep(0.40 - aa, 0.40 + aa, e));
	col = mix(col, rim.rgb, smoothstep(0.80 - aa, 0.80 + aa, e));
	ALBEDO = col;
	ALPHA = clamp((1.0 - smoothstep(1.0 - aa, 1.0 + aa, e)) * keep, 0.0, 1.0) * tint.a;
}
