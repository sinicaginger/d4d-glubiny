// Когда исчезает каждая точка тела (MeltAway): 0 — сразу, 1 — в самом конце.
uniform float mlt_k = 0.0;
uniform int mlt_style = 0;              // 0 пепел, 1 лепестки, 2 дымка, 3 песок
uniform vec3 mlt_at = vec3(0.0);        // середина подошвы
uniform vec2 mlt_size = vec2(1.0);      // половина ширины и рост, м
uniform vec3 mlt_wind = vec3(1.0, 0.0, 0.0);
uniform vec3 mlt_hot : source_color = vec3(1.0, 0.45, 0.12);

float mlt_h(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float mlt_n(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(mlt_h(i), mlt_h(i + vec3(1, 0, 0)), f.x), mix(mlt_h(i + vec3(0, 1, 0)), mlt_h(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(mlt_h(i + vec3(0, 0, 1)), mlt_h(i + vec3(1, 0, 1)), f.x), mix(mlt_h(i + vec3(0, 1, 1)), mlt_h(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
// номер чешуйки, в которую попала точка: лепестки отрываются целиком
float mlt_cell(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	float best = 9.0, id = 0.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 o = vec3(float(x), float(y), float(z));
		vec3 d = o + vec3(mlt_h(i + o), mlt_h(i + o + 31.0), mlt_h(i + o + 57.0)) - f;
		float l = dot(d, d);
		if (l < best) { best = l; id = mlt_h(i + o + 11.0); }
	}
	return id;
}
float mlt_when(vec3 w) {
	vec3 p = w - mlt_at;
	float y = clamp(p.y / mlt_size.y, 0.0, 1.0);
	float side = clamp(dot(p, mlt_wind) / mlt_size.x * 0.5 + 0.5, 0.0, 1.0);
	float s = 1.0 / mlt_size.y;
	float n;
	if (mlt_style == 0) {
		n = mlt_n(p * 6.0 * s) * 0.65 + mlt_n(p * 17.0 * s) * 0.35;
		return 0.02 + 0.55 * (1.0 - y) + 0.43 * smoothstep(0.15, 0.85, n);
	} else if (mlt_style == 1) {
		return 0.02 + 0.32 * (1.0 - side) + 0.22 * (1.0 - y) + 0.44 * mlt_cell(p * 7.5 * s);
	} else if (mlt_style == 2) {
		n = mlt_n(p * 4.0 * s) * 0.5 + mlt_h(floor(p * 110.0 * s)) * 0.5;
		return 0.02 + 0.35 * y + 0.63 * n;
	}
	n = mlt_n(p * 5.0 * s) * 0.35 + mlt_h(floor(p * 60.0 * s)) * 0.65;
	return 0.02 + 0.68 * (1.0 - y) + 0.30 * n;
}
void mlt_edge(float left, inout vec3 alb, inout vec3 emi) {
	float on = smoothstep(0.0, 0.06, mlt_k);
	if (mlt_style == 0) {                                     // тлеющая кромка, перед ней всё темнеет
		float near = (1.0 - smoothstep(0.03, 0.20, left)) * on;
		float hot = (1.0 - smoothstep(0.0, 0.035, left)) * on;
		alb = mix(alb, vec3(0.035, 0.03, 0.035), near * 0.9);
		emi = mix(emi, vec3(0.0), near) + mlt_hot * hot * 2.2;
	} else if (mlt_style == 1) {                              // чешуйка светлеет перед тем, как оторваться
		alb = mix(alb, vec3(1.0, 0.97, 0.94), (1.0 - smoothstep(0.0, 0.10, left)) * on * 0.3);
	} else if (mlt_style == 3) {                              // цвет сереет, как сухая глина
		float dry = (1.0 - smoothstep(0.0, 0.35, left)) * on;
		float g = dot(alb, vec3(0.3, 0.59, 0.11));
		alb = mix(alb, mix(vec3(g), vec3(0.42, 0.34, 0.25), 0.6), dry * 0.75);
		emi *= 1.0 - dry;
	}
}
