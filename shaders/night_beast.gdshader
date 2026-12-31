shader_type spatial;
// Ночные твари (scripts/common/night_beast.gd) и злые друзья (sway = 0): краски из вершин, щупальца извиваются сами. Альфа краски меньше 1 — это место светится.
uniform float glow = 2.4;
uniform vec3 tint : source_color = vec3(1.0);
instance uniform float sway = 1.0;      // насколько сильно извиваются
instance uniform float phase = 0.0;
instance uniform float mid = 1.0;       // высота середины тела, м
instance uniform float core = 0.45;     // всё ближе этого к середине не гнётся, м
instance uniform float flash = 0.0;

void vertex() {
	vec3 d = VERTEX - vec3(0.0, mid, 0.0);
	float k = smoothstep(core, core + 0.9, length(d)) * smoothstep(-0.02, 0.3, VERTEX.y) * sway;
	float a = atan(d.x, d.z) * 2.0 + phase;
	float r = length(d) * 3.4;
	VERTEX += vec3(sin(phase * 1.7 + r + a), 0.6 * sin(phase * 1.3 + r * 0.8 + a * 1.5), cos(phase * 1.5 + r + a)) * 0.11 * k;
}

void fragment() {
	vec3 c = COLOR.rgb;
	c = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	c *= tint;
	float lit = step(COLOR.a, 0.75);
	ALBEDO = mix(c, vec3(1.0), flash * 0.6);
	ROUGHNESS = 0.85;
	EMISSION = c * lit * glow + c * (0.16 + 0.3 * smoothstep(0.35, 0.7, min(c.r, min(c.g, c.b)))) + vec3(flash * 0.35);
}
