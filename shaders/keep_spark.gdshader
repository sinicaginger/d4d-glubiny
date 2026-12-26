shader_type spatial;
// Огонь факела и огонёк в башне: плоскость всегда лицом к камере. INSTANCE_CUSTOM.x — сдвиг мерцания, .y — яркость.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.62, 0.28);
uniform float flame = 1.0;       // 1 — язычок пламени, 0 — круглое сияние
uniform float size = 1.0;        // сторона плоскости, м
uniform float grow = 0.0;        // издалека не мельче этой доли расстояния
varying float ph;
varying float pw;
void vertex() {
	vec3 o = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float s = max(size, length(o) * grow);
	POSITION = PROJECTION_MATRIX * vec4(o + vec3(VERTEX.xy * s, 0.0), 1.0);
	ph = INSTANCE_CUSTOM.x;
	pw = INSTANCE_CUSTOM.y;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = TIME * 5.0 + ph * 17.0;
	float up = 0.5 - p.y * 0.5;
	vec2 q = p;
	q.x += (sin(t + up * 6.0) * 0.14 + sin(t * 1.7 + up * 11.0) * 0.07) * up * up;
	float w = mix(0.42, 0.03, smoothstep(0.1, 0.95, up)) * smoothstep(0.0, 0.16, up);
	float tongue = smoothstep(w, w * 0.25, abs(q.x)) * smoothstep(0.02, 0.1, up);
	float halo = pow(max(0.0, 1.0 - length(p)), 2.2);
	float core = pow(max(0.0, 1.0 - length(p) * 3.2), 1.5);
	float flick = 0.88 + 0.12 * sin(t * 1.3) * sin(t * 0.7 + 1.0);
	vec3 f = mix(tint, vec3(1.0, 0.86, 0.55), smoothstep(0.6, 0.1, up)) * tongue * 2.4 + tint * halo * 0.22;
	vec3 g = tint * halo * 0.8 + mix(tint, vec3(1.0), 0.5) * core * 1.6;
	ALBEDO = mix(g, f, flame) * flick * pw;
}
