shader_type spatial;
// Водяная плёнка вокруг героя (пузырь Каплюша): в середине почти не видна, к краю густеет, по ней бежит рябь, сверху сбоку мягкий блик.
render_mode cull_back, depth_draw_never, shadows_disabled;
uniform vec3 water : source_color = vec3(0.45, 0.78, 0.95);
uniform float show = 1.0;      // 0 — нет, 1 — вся на месте
varying vec3 lp;

void vertex() {
	lp = VERTEX;
	float w = sin(lp.y * 5.0 + TIME * 3.1) + sin(lp.x * 4.0 - TIME * 2.3) + sin(lp.z * 4.5 + TIME * 2.7);
	VERTEX += NORMAL * w * 0.016;
}

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - face, 2.6);
	// рябь: две встречные волны, видны ближе к краю
	float r = sin(lp.y * 11.0 + sin(lp.x * 5.0 + TIME) * 1.3 - TIME * 2.4) * sin(lp.z * 7.0 + lp.x * 6.0 + TIME * 1.3);
	float wave = smoothstep(0.55, 0.95, r) * (0.25 + rim);
	// блик: дуга вдоль верхнего левого края и точка напротив
	vec2 n = NORMAL.xy;
	float a = atan(n.y, n.x);
	float len = length(n);
	float arc = smoothstep(0.62, 0.3, abs(a - 2.25)) * smoothstep(0.07, 0.02, abs(len - 0.84));
	float dot2 = smoothstep(0.16, 0.05, distance(n, vec2(0.62, -0.5)));
	float hi = clamp(arc + dot2 * 0.45, 0.0, 1.0);
	float edge = smoothstep(0.0, 0.12, face);      // самый край мягкий, без обводки
	ALBEDO = mix(water, vec3(1.0), clamp(hi + wave * 0.35, 0.0, 1.0));
	EMISSION = ALBEDO * (0.12 + hi * 0.25);
	ROUGHNESS = 0.35;
	SPECULAR = 0.3;
	ALPHA = clamp(0.07 + rim * 0.62 * edge + wave * 0.16 + hi * 0.65, 0.0, 0.85) * show;
}
