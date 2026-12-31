shader_type spatial;
// ЛЁД ПОД НОГАМИ: круглая льдина с инеем по краю и тонкими трещинками. UV — −1…1.
render_mode cull_back, shadows_disabled;
uniform float show = 0.0;
uniform float seed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 hash2(vec2 p) { return vec2(hash(p), hash(p + 17.3)); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float cracks(vec2 p) {
	vec2 c = floor(p);
	float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = c + vec2(float(x), float(y));
		float d = distance(p, g + hash2(g + seed));
		if (d < a) { b = a; a = d; } else if (d < b) b = d;
	}
	return 1.0 - smoothstep(0.0, 0.06, b - a);
}
void fragment() {
	vec2 p = UV2;
	float r = length(p) + (noise(p * 4.0 + seed) - 0.5) * 0.35;
	float frost = smoothstep(show * 0.35, show * 0.9, r);
	ALBEDO = mix(vec3(0.36, 0.62, 0.78), vec3(0.66, 0.82, 0.93), clamp(frost + cracks(p * 2.6 + seed) * 0.6, 0.0, 1.0));
	EMISSION = ALBEDO * 0.06;
	ROUGHNESS = 0.08 + frost * 0.5;
	ALPHA = (0.62 + frost * 0.25) * (1.0 - smoothstep(show * 0.82, show * 0.92, r));
}
