shader_type spatial;
// ВОЛНА ПО ЗЕМЛЕ: рваная кайма, разбегается кругом и стоит бортиком, поэтому видна и в высокой траве. UV.x — по кругу, UV.y — 0 внизу, 1 вверху.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform vec4 rim : source_color = vec4(0.6, 0.4, 0.2, 1.0);
uniform float glow = 1.3;
uniform float radius = 2.0;
uniform float tall = 0.6;
uniform float age = 0.3;
uniform float seed = 0.0;
uniform float pixel = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ringn(float x, float n, float y) {           // шум без шва на круге
	float g = x * n;
	float i = floor(g), f = fract(g);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(vec2(mod(i, n), y)), hash(vec2(mod(i + 1.0, n), y)), f);
}

void vertex() {
	float go = 1.0 - pow(1.0 - age, 3.0);
	float r = radius * mix(0.25, 1.0, go) * mix(1.0, 1.22, UV.y);
	float a = UV.x * 6.28318;
	VERTEX = vec3(cos(a) * r, UV.y * tall * (1.0 - age * 0.35), sin(a) * r);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 uv = UV;
	if (pixel > 0.0) {
		vec2 n = max(vec2(1.0), floor(vec2(radius * 6.28318, tall) / pixel));
		uv = (floor(uv * n) + 0.5) / n;
	}
	float h = 0.30 + 0.70 * ringn(uv.x, 34.0, seed) * mix(0.6, 1.0, ringn(uv.x, 9.0, seed + 3.0));
	h *= 1.0 - smoothstep(0.35, 1.0, age);
	float e = uv.y / max(0.001, h);
	float aa = pixel > 0.0 ? 0.001 : max(0.02, fwidth(e));
	vec3 col = mix(vec3(1.0) * glow, tint.rgb, smoothstep(0.30 - aa, 0.30 + aa, e));
	col = mix(col, rim.rgb, smoothstep(0.78 - aa, 0.78 + aa, e));
	ALBEDO = col;
	ALPHA = (1.0 - smoothstep(1.0 - aa, 1.0 + aa, e)) * tint.a * smoothstep(0.0, 0.05, age);
}
