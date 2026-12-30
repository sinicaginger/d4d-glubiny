shader_type spatial;
// Друг-огонёк: кубики светятся своим цветом, по ним снизу вверх бегут волны жара. Тёмное (угольки-башмачки, глаза) не светится.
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
	float wave = sin(v.y * 0.75 - TIME * 7.0 + sin(v.x * 0.9 + TIME * 2.3) * 1.2 + v.z * 0.5) * 0.5 + 0.5;
	float lit = smoothstep(0.12, 0.45, max(c.r, max(c.g, c.b)));
	ALBEDO = c * (1.0 - 0.85 * lit);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	EMISSION = c * lit * power * mix(0.72, 1.18, wave);
}
