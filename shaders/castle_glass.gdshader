shader_type spatial;
// Окна замков: тёмная глубина и свинцовый переплёт, вечером в части окон тёплый свет. UV — метры; COLOR.r — горит ли это окно.
#include "res://shaders/blight.gdshaderinc"
uniform vec3 glow = vec3(1.0, 0.35, 0.06);
uniform float lamp = 0.0;          // 0 — днём, больше — вечером
uniform float all_lit = 0.0;       // 1 — горят все окна, а не часть
varying vec2 xz;

void vertex() {
	xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 q = vec2(UV.x + UV.y * 0.6, UV.x - UV.y * 0.6) / 0.17;
	vec2 f = abs(fract(q) - 0.5);
	float w = max(fwidth(q.x), fwidth(q.y));
	float lead = mix(smoothstep(0.42 - w, 0.42 + w, max(f.x, f.y)), 0.25, smoothstep(0.3, 1.2, w));
	float r = fract(sin(dot(floor(q), vec2(12.9, 78.2))) * 437.5);
	ALBEDO = blighted(mix(vec3(0.012, 0.015, 0.02) * (0.7 + 0.9 * r), vec3(0.01), lead), xz);
	EMISSION = glow * max(COLOR.r, all_lit * 0.8) * lamp * (1.0 - lead * 0.85) * (0.65 + 0.5 * r) * (0.93 + 0.07 * sin(TIME * 3.1 + xz.x * 5.0) * sin(TIME * 1.7 + xz.y));
	ROUGHNESS = mix(0.22 + 0.2 * r, 0.7, lead);
	SPECULAR = 0.6;
}
