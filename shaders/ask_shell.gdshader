shader_type spatial;
// ПРОЗРАЧНАЯ ОБОЛОЧКА: лёд вокруг врага, свет вокруг кометы. Середина почти прозрачна, край светится.
render_mode cull_back, shadows_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.7, 0.92, 1.0);
uniform float core = 0.3;
uniform float glow = 0.3;
uniform float show = 1.0;
uniform float soft = 0.0;      // 1 — мягкий огонёк: светится середина, края тают
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(tint, vec3(1.0), rim);
	EMISSION = ALBEDO * (glow + rim * glow);
	ROUGHNESS = 0.1;
	float mid = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = mix(ALBEDO, mix(tint, vec3(1.0), mid * 0.6), soft);
	EMISSION = mix(EMISSION, ALBEDO * glow, soft);
	ALPHA = clamp(mix(core + rim * 0.75, mid * (core + 0.45), soft), 0.0, 1.0) * show;
}
