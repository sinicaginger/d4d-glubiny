shader_type spatial;
// Друг-молния: кубики светятся своим цветом, по ним то и дело пробегает яркий зубчатый разряд. Тёмное (глаза, рот) не светится.
// Цвета — у существа (config/creatures), яркость — его glow_power.
render_mode cull_back, shadows_disabled;

uniform float power = 1.5;
const float VOXEL = 0.035;

varying vec3 at;

void vertex() {
	at = VERTEX;
	COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec3 v = floor(at / VOXEL + 0.001);      // ступеньками, по кубикам
	float zig = abs(fract((v.x + v.z) * 0.125) - 0.5) * 8.0;      // зубцы
	float run = fract((v.y + zig) * 0.035 - TIME * 0.9);
	float streak = smoothstep(0.9, 0.97, run) * (1.0 - smoothstep(0.985, 1.0, run));
	float lit = smoothstep(0.12, 0.45, max(c.r, max(c.g, c.b)));
	ALBEDO = c * (1.0 - 0.7 * lit);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	EMISSION = lit * power * (c * (0.62 + 0.06 * sin(TIME * 4.0)) + vec3(0.55, 0.65, 0.75) * streak);
}
