// Мёртвая земля вокруг работающих вышек (scripts/dungeon/12e2_captured.gd): трава, деревья, камни и постройки там серые.
// x, z — середина, z — радиус, w — волна света от погашенной вышки: внутри неё цвет уже вернулся.
global uniform vec4 blight_a;
global uniform vec4 blight_b;

float blight_one(vec4 b, vec2 p) {
	if (b.z <= 0.0) {
		return 0.0;
	}
	float d = distance(b.xy, p);
	return (1.0 - smoothstep(b.z * 0.65, b.z, d)) * (b.w > 0.0 ? smoothstep(b.w - 4.0, b.w, d) : 1.0);
}
float blight_at(vec2 p) {
	return max(blight_one(blight_a, p), blight_one(blight_b, p));
}
// край волны: светлая полоса
float blight_edge(vec2 p) {
	float a = blight_a.w > 0.0 ? exp(-pow((distance(blight_a.xy, p) - blight_a.w + 2.0) / 1.6, 2.0)) : 0.0;
	float b = blight_b.w > 0.0 ? exp(-pow((distance(blight_b.xy, p) - blight_b.w + 2.0) / 1.6, 2.0)) : 0.0;
	return max(a, b);
}
vec3 blighted(vec3 c, vec2 p) {
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	return mix(c, vec3(1.0, 0.95, 0.9) * g * 0.78, blight_at(p) * 0.9) + vec3(1.0, 0.72, 0.25) * blight_edge(p) * 0.8;
}
