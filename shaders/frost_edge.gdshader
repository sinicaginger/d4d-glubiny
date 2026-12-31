shader_type canvas_item;
// Иней по краям экрана и слипающиеся глаза. Включает 12z9h_needs_feel.gd
uniform float frost = 0.0;    // 0 — нет, 1 — совсем замёрз
uniform float lids = 0.0;     // 0 — глаза открыты, 1 — почти закрыты
uniform float aspect = 1.78;

vec2 h2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}
// x — до ближнего зерна, y — до границы между зёрнами
vec2 cells(vec2 p) {
	vec2 g = floor(p), f = fract(p);
	float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y));
		vec2 d = o + h2(g + o) - f;
		float l = dot(d, d);
		if (l < a) { b = a; a = l; } else if (l < b) { b = l; }
	}
	return vec2(sqrt(a), sqrt(b) - sqrt(a));
}
void fragment() {
	vec2 q = abs(UV * 2.0 - 1.0);
	float edge = pow(pow(q.x, 5.0) + pow(q.y, 5.0), 0.2);   // 1 — у самого края, углы дальше
	float reach = mix(1.10, 0.78, frost);
	float m = smoothstep(reach, reach + 0.55, edge);
	vec4 c = vec4(0.0);
	if (frost > 0.001 && edge > reach - 0.12) {
		vec2 p = vec2(UV.x * aspect, UV.y);
		vec2 big = cells(p * 7.0);
		vec2 w = p + (big.x - 0.5) * 0.05;
		vec2 mid = cells(w * vec2(26.0, 26.0));
		vec2 fine = cells(w * 70.0);
		float veins = (1.0 - smoothstep(0.0, 0.10, big.y)) * 0.45 + (1.0 - smoothstep(0.0, 0.22, mid.y)) * 0.4 + (1.0 - smoothstep(0.0, 0.4, fine.y)) * 0.35;
		float grow = smoothstep(reach - 0.12 + big.x * 0.22, reach + 0.42 + big.x * 0.1, edge);   // край рваный
		float a = grow * (0.2 + 0.5 * clamp(veins, 0.0, 1.0)) + m * 0.28;
		c = vec4(mix(vec3(0.62, 0.8, 1.0), vec3(0.95, 0.98, 1.0), clamp(veins * grow, 0.0, 1.0)), clamp(a, 0.0, 0.72) * smoothstep(0.0, 0.25, frost));
	}
	float y = abs(UV.y * 2.0 - 1.0) + 0.16 * (UV.x * 2.0 - 1.0) * (UV.x * 2.0 - 1.0);
	float l = smoothstep(1.25 - lids * 1.0, 1.75 - lids * 1.15, y) * step(0.001, lids);
	COLOR = vec4(mix(c.rgb, vec3(0.01, 0.01, 0.02), l), max(c.a, l * 0.92));
}
