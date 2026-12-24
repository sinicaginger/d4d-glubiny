shader_type spatial;
// Сетчатый забор захваченных мест (12e2_captured.gd). UV — метры по полотнищу.
render_mode cull_disabled, depth_draw_opaque;
uniform vec3 wire : source_color = vec3(0.45);
uniform float cubes = 0.0;       // 1 — вид из кубиков: сетка крупнее, ступеньками
uniform float cell = 0.16;       // размер ячейки, м

void fragment() {
	float s = cubes > 0.5 ? cell * 1.8 : cell;
	vec2 uv = UV;
	if (cubes > 0.5) {
		uv = floor(uv / (s / 8.0)) * (s / 8.0);
	}
	vec2 q = vec2(uv.x + uv.y, uv.x - uv.y) / s;
	vec2 f = abs(fract(q) - 0.5);
	float w = max(fwidth(UV.x), fwidth(UV.y)) / s * 1.4;
	float th = cubes > 0.5 ? 0.1 : 0.06;
	float line = max(smoothstep(0.5 - th - w, 0.5 - th + w, f.x), smoothstep(0.5 - th - w, 0.5 - th + w, f.y));
	// вдали проволоку не различить: ровная лёгкая дымка вместо ряби
	float a = mix(line, th * 3.2, smoothstep(0.25, 0.8, w));
	// колючка поверху
	a = max(a, step(3.12, UV.y) * 0.9);
	ALBEDO = wire;
	ALPHA = a;
	METALLIC = 0.3;
	ROUGHNESS = 0.55;
}
