shader_type spatial;
// ВИХРЬ: прозрачные нити воздуха, закрученные в столб. UV.x — по кругу, UV.y — снизу вверх.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(1.0, 0.9, 0.7);
uniform float show = 0.0;
uniform float speed = 1.6;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ringn(float x, float n, float y) {
	float i = floor(x * n), f = fract(x * n);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(vec2(mod(i, n), y)), hash(vec2(mod(i + 1.0, n), y)), f);
}
void vertex() {
	float w = sin(UV.y * 7.0 - TIME * 6.0) * 0.14 * UV.y;
	VERTEX.xz = VERTEX.xz * mix(0.6, 1.0, show) + vec2(w, w * 0.6);
}
void fragment() {
	float x = fract(UV.x + UV.y * 1.3 - TIME * speed);
	float a = pow(ringn(x, 14.0, 1.0), 3.0) + pow(ringn(fract(x * 1.0 + 0.37), 37.0, 5.0), 5.0) * 0.8;
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5);
	float ends = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.45, 1.0, UV.y));
	ALBEDO = mix(tint, vec3(1.0), clamp(a, 0.0, 1.0) * 0.7);
	ALPHA = clamp(a * 0.6 + rim * 0.12, 0.0, 0.8) * ends * show;
}
