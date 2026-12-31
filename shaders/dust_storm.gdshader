shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Пыльная буря (scripts/dungeon/12z9h_survive.gd): wall = 1 — стена пыли, что идёт издалека, 2 — купол пыли вдали, 0 — струи пыли вокруг камеры
uniform vec3 tint : source_color = vec3(0.86, 0.66, 0.42);
uniform float k = 0.0;            // сколько её сейчас
uniform float wall = 0.0;
uniform float speed = 1.0;
uniform vec2 grain = vec2(5.0, 3.0);

float h21(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float vn(vec2 p, float w) {        // по кругу без шва: x повторяется через w
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, w);
	float x1 = mod(i.x + 1.0, w);
	return mix(mix(h21(vec2(x0, i.y)), h21(vec2(x1, i.y)), f.x), mix(h21(vec2(x0, i.y + 1.0)), h21(vec2(x1, i.y + 1.0)), f.x), f.y);
}
float puff(vec2 p, float w) {
	return vn(p, w) * 0.5 + vn(p * 2.0 + 3.0, w * 2.0) * 0.27 + vn(p * 4.0 + 9.0, w * 4.0) * 0.15 + vn(p * 8.0 + 1.0, w * 8.0) * 0.08;
}
void fragment() {
	vec2 p = UV * grain;
	float t = TIME * speed;
	if (wall > 1.5) {                  // купол: за ним ни неба, ни облаков
		float a = puff(vec2(p.x - t, p.y), grain.x);
		ALBEDO = tint * mix(0.93, 1.07, smoothstep(0.3, 0.7, a) * smoothstep(0.5, 0.35, UV.y) + 0.5 * smoothstep(0.35, 0.5, UV.y));
		ALPHA = clamp(k, 0.0, 1.0);
	} else if (wall > 0.5) {
		float a = puff(p + vec2(0.0, t * 0.35), grain.x);
		float b = puff(p * 2.0 + vec2(a * 2.0, t * 0.6), grain.x * 2.0);
		float top = 1.0 - UV.y;
		float edge = smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x);
		float puffy = (a - 0.5) * 1.0 + (b - 0.5) * 0.35;
		float body = smoothstep(0.80, 0.68, top - puffy + (1.0 - edge) * 0.8);      // клубящийся верх под небом
		float lit = clamp(0.45 + puffy * 1.9 + (b - 0.5) * 0.9 + (top - 0.35) * 0.45, 0.0, 1.0);
		lit = mix(lit, smoothstep(0.25, 0.75, lit), 0.7);
		ALBEDO = mix(tint * vec3(0.60, 0.52, 0.50), tint * vec3(1.18, 1.16, 1.10), lit);
		ALPHA = clamp(body * k, 0.0, 1.0);
	} else {
		float a = puff(vec2(p.x - t, p.y + sin(UV.x * 12.566) * 0.4), grain.x);
		float fine = puff(vec2(p.x * 2.0 - t * 3.0, p.y * 5.0), grain.x * 2.0);
		float s = smoothstep(0.42, 0.72, a) * (0.55 + 0.45 * smoothstep(0.35, 0.65, fine));
		float v = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.7, UV.y);
		ALBEDO = tint * mix(0.92, 1.18, fine);
		ALPHA = clamp(s * v * k, 0.0, 1.0);
	}
}
