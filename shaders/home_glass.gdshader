shader_type spatial;
// Стекло аниме-дома: свинцовый переплёт ромбами, блик наискосок, ночью — тёплый свет изнутри. UV — метры от середины окна.
render_mode cull_disabled, specular_disabled, shadows_disabled;
uniform float glow = 0.0;
uniform vec4 warm : source_color = vec4(1.0, 0.76, 0.45, 1.0);

void fragment() {
	vec2 p = vec2(UV.x + UV.y, UV.x - UV.y) / 0.24;
	vec2 g = abs(fract(p) - 0.5);
	vec2 w = fwidth(p) * 0.8;
	float lead = max(smoothstep(0.455 - w.x, 0.455 + w.x, g.x), smoothstep(0.455 - w.y, 0.455 + w.y, g.y));
	vec2 id = floor(p);
	float h = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
	float ray = fract((UV.x * 0.9 + UV.y) * 1.15 + 0.2);
	float glint = smoothstep(0.30, 0.32, ray) * (1.0 - smoothstep(0.46, 0.48, ray)) + smoothstep(0.52, 0.54, ray) * (1.0 - smoothstep(0.57, 0.59, ray));
	vec3 day = mix(vec3(0.20, 0.42, 0.52), vec3(0.34, 0.58, 0.64), h);
	ALBEDO = mix((day + glint * 0.35) * (1.0 - 0.95 * glow), vec3(0.05, 0.035, 0.03), lead);
	EMISSION = pow(warm.rgb, vec3(1.5)) * glow * (0.42 + 0.22 * h) * (1.0 - lead);
	ALPHA = mix(mix(0.42 + glint * 0.25, 0.9, glow), 1.0, lead);
	ROUGHNESS = 1.0;
}
