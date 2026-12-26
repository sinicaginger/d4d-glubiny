shader_type spatial;
// Ангел: life = 0 — каменная статуя, 1 — живой, каким он приснился. Между ними — превращение.
// Гладкая модель (cube = 0): цвет вершин r — тень в складках, g — что это (0 ткань, 0.5 кожа, 0.75 волосы, 1 перья).
// Из кубиков (cube — сторона кубика, м): цвет вершин — цвет кубика, в прозрачности — тень в щелях. Камень, мох и превращение идут по целым кубикам.
render_mode cull_back, diffuse_burley;
uniform float life : hint_range(0.0, 1.0) = 0.0;
uniform float glow : hint_range(0.0, 3.0) = 0.0;
uniform float moss : hint_range(0.0, 1.0) = 0.35;
uniform vec3 stone : source_color = vec3(0.76, 0.75, 0.71);
uniform vec3 moss_color : source_color = vec3(0.42, 0.5, 0.25);
uniform vec3 robe : source_color = vec3(0.93, 0.92, 0.9);
uniform vec3 skin : source_color = vec3(0.93, 0.74, 0.62);
uniform vec3 hair : source_color = vec3(0.46, 0.33, 0.2);
uniform vec3 lips : source_color = vec3(0.84, 0.5, 0.47);
uniform float face = 0.0;      // 1 — у модели лицо из сна: рисуем ресницы, брови, губы, румянец
uniform vec3 feather : source_color = vec3(0.97, 0.97, 1.0);
uniform vec3 aura : source_color = vec3(0.75, 0.86, 1.0);
uniform vec2 dusk = vec2(-1000.0, -999.0);   // во сне подол тает в черноте: ниже x — чернота, выше y — виден целиком
uniform float cube = 0.0;
instance uniform vec3 shift = vec3(0.0);       // где стоит часть: рисунок камня общий на всю фигуру, а у надгробий — у каждого свой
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
	at = cube > 0.0 ? VERTEX + shift - NORMAL * cube * 0.5 : VERTEX + shift;
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float ao = COLOR.r, m = COLOR.g;
	vec3 p = at;
	vec3 c = mix(robe, skin, smoothstep(0.2, 0.45, m));
	c = mix(c, hair, smoothstep(0.58, 0.7, m));
	c = mix(c, feather, smoothstep(0.82, 0.95, m));
	if (face > 0.0) {   // в своих координатах головы: x — вбок, y — вверх, z — вперёд (наклон и середина — как в sculpt.py)
		vec3 q = at - vec3(0.0, 1.655, 0.035);
		q = vec3(abs(q.x), 0.98007 * q.y + 0.19867 * q.z, -0.19867 * q.y + 0.98007 * q.z);
		float on = smoothstep(0.03, 0.05, q.z) * (1.0 - smoothstep(0.1, 0.25, abs(m - 0.5)));
		float w = max(length(fwidth(q.xy)), 0.0004);
		c = mix(c, lips * 1.05, on * 0.42 * exp(-dot((q.xy - vec2(0.043, -0.024)) / vec2(0.017, 0.012), (q.xy - vec2(0.043, -0.024)) / vec2(0.017, 0.012))));
		float e = (q.x - 0.029) / 0.0185;      // ресницы: веко опущено, линия провисает дугой
		float lash = abs(q.y - (-0.0085 + 0.0055 * e * e)) - 0.0013 * (1.0 + 0.5 * e) * step(abs(e), 1.12);
		lash = max(lash, (abs(e) - 1.08) * 0.0185);
		c = mix(c, hair * vec3(0.22, 0.15, 0.13), on * 0.92 * (1.0 - smoothstep(-w, w, lash)));
		e = (q.x - 0.030) / 0.021;
		float brow = max(abs(q.y - (0.0285 - 0.0045 * e * e)) - 0.0014 * (1.1 - 0.5 * e), (abs(e) - 1.0) * 0.021);
		c = mix(c, hair * vec3(0.55, 0.44, 0.36), on * 0.6 * (1.0 - smoothstep(-w - 0.0006, w + 0.0006, brow)));
		e = q.x / 0.0185;      // улыбка: уголки выше середины
		float mid = -0.0488 + 0.0043 * e * e;
		float up_l = mid + 0.0052 * (1.0 - e * e) * (1.0 - 0.35 * exp(-e * e * 30.0));
		float lo_l = mid - 0.0070 * (1.0 - e * e);
		float lip = max(max(q.y - up_l, lo_l - q.y), (abs(e) - 1.0) * 0.0185);
		c = mix(c, lips, on * 0.75 * (1.0 - smoothstep(-w, w + 0.0008, lip)));
		c = mix(c, lips * 0.38, on * 0.75 * (1.0 - smoothstep(-w, w, max(abs(q.y - mid) - 0.0007, (abs(e) - 1.12) * 0.0185))));
	}
	vec3 st = stone;
	float alive = life;
	if (cube > 0.0) {
		ao = COLOR.a;
		c = pow(COLOR.rgb, vec3(2.2));
		p = (floor(at / cube) + 0.5) * cube;
		st *= mix(0.15, 1.18, pow(dot(COLOR.rgb, vec3(0.3, 0.6, 0.1)), 1.5));   // рисунок лица и складок виден и в камне
		c *= 0.95 + 0.1 * h3(p * 91.0);
		alive = clamp(life * 1.7 - 0.7 * h3(p * 57.0), 0.0, 1.0);
	}
	float a = n3(p * 3.1), b = n3(p * 13.0), g = n3(p * 70.0);
	if (cube > 0.0) { a = 0.6 + 0.4 * (a - 0.5); b = 0.5 + 0.35 * (b - 0.5); g = 0.3 + 0.4 * h3(p * 33.0); }      // иначе пятна спорят с лицом и перьями
	vec3 s = st * (0.72 + 0.34 * a) * (0.86 + 0.24 * b) * (0.9 + 0.2 * g);
	s *= mix(vec3(0.2, 0.19, 0.17), vec3(1.0), smoothstep(0.1, 0.9, ao));      // грязь в складках
	s *= 1.0 - 0.3 * smoothstep(0.52, 0.75, n3(p * vec3(16.0, 1.6, 16.0))) * (1.0 - smoothstep(0.3, 0.9, up.y));   // потёки
	float ms = smoothstep(0.6 - 0.4 * moss, 0.95 - 0.4 * moss, up.y * 0.42 + a * 0.5 + b * 0.25 - ao * 0.12) * step(0.001, moss);
	s = mix(s, moss_color * (0.6 + 0.8 * g), ms * 0.7);
	ALBEDO = mix(s, c * mix(vec3(0.22, 0.2, 0.26), vec3(1.0), smoothstep(0.05, 0.85, ao)), alive);
	float d = smoothstep(dusk.x, dusk.y, wy);
	ALBEDO *= d;
	ROUGHNESS = mix(0.92, 0.62, alive);
	SPECULAR = 0.35 * d;
	AO = mix(0.55, 1.0, ao);
	AO_LIGHT_AFFECT = 0.35;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	if (cube > 0.0) rim = 0.05;      // у плоских граней край не светится: светятся чуть-чуть целиком
	EMISSION = alive * glow * (aura * rim * 0.55 + c * 0.05) * ao * d;
}
