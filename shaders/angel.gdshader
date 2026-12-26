shader_type spatial;
// Ангел: life = 0 — каменная статуя, 1 — живой, каким он приснился. Между ними — превращение.
// Цвет вершин модели: r — тень в складках, g — что это (0 ткань, 0.5 кожа, 0.75 волосы, 1 перья).
render_mode cull_back, diffuse_burley;
uniform float life : hint_range(0.0, 1.0) = 0.0;
uniform float glow : hint_range(0.0, 3.0) = 0.0;
uniform float moss : hint_range(0.0, 1.0) = 0.35;
uniform vec3 stone : source_color = vec3(0.76, 0.75, 0.71);
uniform vec3 moss_color : source_color = vec3(0.27, 0.33, 0.15);
uniform vec3 robe : source_color = vec3(0.93, 0.92, 0.9);
uniform vec3 skin : source_color = vec3(0.93, 0.74, 0.62);
uniform vec3 hair : source_color = vec3(0.46, 0.33, 0.2);
uniform vec3 feather : source_color = vec3(0.97, 0.97, 1.0);
uniform vec3 aura : source_color = vec3(0.75, 0.86, 1.0);
uniform vec2 dusk = vec2(-1000.0, -999.0);   // во сне подол тает в черноте: ниже x — чернота, выше y — виден целиком
varying vec3 at;       // в своих координатах: рисунок камня не ползёт
varying float wy;
varying vec3 up;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	at = VERTEX;
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float ao = COLOR.r, m = COLOR.g;
	vec3 c = mix(robe, skin, smoothstep(0.2, 0.45, m));
	c = mix(c, hair, smoothstep(0.58, 0.7, m));
	c = mix(c, feather, smoothstep(0.82, 0.95, m));
	float a = n3(at * 3.1), b = n3(at * 13.0), g = n3(at * 70.0);
	vec3 s = stone * (0.72 + 0.34 * a) * (0.86 + 0.24 * b) * (0.9 + 0.2 * g);
	s *= mix(vec3(0.5, 0.49, 0.46), vec3(1.0), smoothstep(0.15, 0.8, ao));      // грязь в складках
	s *= 1.0 - 0.3 * smoothstep(0.52, 0.75, n3(at * vec3(16.0, 1.6, 16.0))) * (1.0 - smoothstep(0.3, 0.9, up.y));   // потёки
	float ms = smoothstep(0.62 - 0.4 * moss, 0.78 - 0.4 * moss, up.y * 0.42 + a * 0.5 + b * 0.25 - ao * 0.12) * step(0.001, moss);
	s = mix(s, moss_color * (0.6 + 0.8 * g), ms * 0.85);
	ALBEDO = mix(s, c * mix(vec3(0.22, 0.2, 0.26), vec3(1.0), smoothstep(0.05, 0.85, ao)), life);
	float d = smoothstep(dusk.x, dusk.y, wy);
	ALBEDO *= d;
	ROUGHNESS = mix(0.92, 0.62, life);
	SPECULAR = 0.35 * d;
	AO = mix(0.55, 1.0, ao);
	AO_LIGHT_AFFECT = 0.35;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	EMISSION = life * glow * (aura * rim * 0.55 + c * 0.05) * ao * d;
}
