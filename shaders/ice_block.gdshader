shader_type spatial;
// Льдина (12n9d_warm_lantern.gd): грани просвечивают, рёбра и края светлые, снег сверху плотный.
// COLOR.r — тон грани, COLOR.a — сколько на ней снега; UV, UV2.x — расстояния до рёбер треугольника (1 — ребра тут нет).
render_mode cull_back, depth_draw_opaque;
uniform vec4 ice : source_color = vec4(0.55, 0.8, 1.0, 0.5);
uniform float melt = 0.0;
varying float side;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 d = vec3(UV, UV2.x);
	vec3 w = fwidth(d) + 0.02;
	vec3 e = 1.0 - smoothstep(vec3(0.0), w * 1.1, d);
	float edge = max(max(e.x, e.y), e.z);
	float snow = COLOR.a * (1.0 - melt);
	vec3 deep = ice.rgb * ice.rgb * COLOR.r * 0.85;
	ALBEDO = mix(mix(deep, vec3(0.86, 0.95, 1.0), clamp(rim * 0.8 + edge * 0.4, 0.0, 1.0)), vec3(0.95, 0.97, 1.0), snow);
	ALPHA = clamp(max(ice.a * (1.0 - 0.55 * melt) + rim * 0.45 + edge * 0.25, snow), 0.0, 1.0);
	ROUGHNESS = mix(0.06, 0.9, snow);
	SPECULAR = 0.7;
	EMISSION = ice.rgb * (0.06 + 0.12 * edge);
}
