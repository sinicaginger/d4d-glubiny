shader_type spatial;
// ГРЕБЕНЬ ВОЛНЫ: прозрачная вода, светлая пена по краю. UV.x — поперёк (−1…1), UV.y — от подошвы к гребню, COLOR.r — пена.
render_mode cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 water : source_color = vec3(0.45, 0.75, 0.95);
uniform float show = 0.0;
varying float foam;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	foam = COLOR.r;
	VERTEX.y *= show * (0.94 + 0.06 * sin(UV.x * 5.0 + TIME * 7.0));
	VERTEX += NORMAL * (noise(UV * vec2(4.0, 3.0) - vec2(0.0, TIME * 2.0)) - 0.5) * 0.12;
}
void fragment() {
	float lines = noise(vec2(UV.x * 16.0, UV.y * 2.5 - TIME * 2.6));
	float thin = smoothstep(0.55, 0.85, lines * (0.6 + 0.6 * noise(UV * vec2(7.0, 5.0) - vec2(0.0, TIME * 1.5)))) * 0.45;
	float lace = 1.0 - smoothstep(0.03, 0.14, abs(noise(UV * vec2(9.0, 14.0) - vec2(0.0, TIME * 2.2)) - 0.5));
	float f = smoothstep(0.3, 0.75, foam * 1.15 + lace * 0.22 + (noise(UV * vec2(22.0, 9.0) - vec2(0.0, TIME * 3.0)) - 0.5) * 0.6);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	float side = 1.0 - smoothstep(0.72, 1.0, abs(UV.x));
	ALBEDO = mix(water, vec3(1.0), clamp(f + thin + rim * 0.5, 0.0, 1.0));
	EMISSION = ALBEDO * 0.22;
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
	ALPHA = clamp(0.58 + f * 0.4 + thin * 0.4 + rim * 0.35, 0.0, 0.95) * side * smoothstep(0.0, 0.3, show);
}
