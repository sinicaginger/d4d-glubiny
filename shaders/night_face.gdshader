shader_type spatial;
// ЛИЦО ЗЛОГО ДРУГА (scripts/common/night_shade.gd): косые светящиеся глаза и зубастая ухмылка. Рисуется целиком здесь, поэтому края чистые вблизи.
// UV — место на морде: 0 посередине, ±1 у края.
uniform vec3 eye : source_color = vec3(1.0, 0.16, 0.22);
uniform float glow = 1.4;
instance uniform float open = 0.0;    // пасть: 0 — ухмылка, 1 — настежь
instance uniform float hue = 0.0;     // у каждого вида свой оттенок глаз
instance uniform float wink = 0.0;    // прищур

vec3 turn(vec3 c, float h) {
	const vec3 k = vec3(0.57735);
	float a = h * 6.2832;
	return c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a));
}
void fragment() {
	vec2 p = UV;
	float aa = max(fwidth(p.y), fwidth(p.x)) * 0.8;
	vec3 dark = vec3(0.012, 0.0, 0.02);
	vec3 col = dark;
	vec3 lit = vec3(0.0);
	float mask = 0.0;
	// ── пасть ──
	float mid = -0.37 - 0.05 * open + 0.44 * p.x * p.x;
	float w = clamp(1.0 - pow(abs(p.x) / 0.86, 2.6), 0.0, 1.0);
	float th = (0.19 + 0.21 * open) * pow(w, 0.62);
	float dy = p.y - mid;
	float edge = th + 0.045 * smoothstep(0.0, 0.05, w) - abs(dy);
	float mouth = smoothstep(-aa, aa, edge) * step(0.001, w);
	float inn = smoothstep(-aa, aa, th - abs(dy)) * step(0.001, w);
	float tw = 0.155;
	float cell = p.x / tw + 0.5 + (dy > 0.0 ? 0.0 : 0.5 * step(0.02, open));
	float tri = 1.0 - abs(fract(cell) - 0.5) * 2.0;           // 1 — середина зуба
	float gum = abs(dy) / max(th, 0.001);
	float gap = mix(0.09, 0.80 - 0.62 * tri, smoothstep(0.0, 0.6, open));
	float tooth = smoothstep(-aa / max(th, 0.02), aa / max(th, 0.02), gum - gap) * smoothstep(0.05, 0.05 + aa / tw * 2.0, tri);
	vec3 m = mix(dark, vec3(0.05, 0.0, 0.04), open);
	float tongue = smoothstep(0.0, aa * 2.0, 0.30 * open - length(vec2(p.x * 0.75, dy + 0.30 * open + 0.02)));
	m = mix(m, vec3(0.62, 0.05, 0.20), tongue);
	m = mix(m, vec3(0.93, 0.90, 0.84) * (0.80 + 0.2 * tri), tooth);
	if (mouth > 0.0) {
		col = mix(dark, m, inn);
		lit = m * inn * (0.10 + 0.32 * tooth);
		mask = mouth;
	}
	// ── глаза ──
	vec2 e = vec2(abs(p.x) - 0.43, p.y - 0.30);
	vec2 r = vec2(0.33, 0.33);
	float brow = 0.02 + 0.62 * e.x - 0.10 * wink;
	float body = min((1.0 - length(e / r)) * 0.33, (brow - e.y) * 0.85);
	float out_ = body + 0.055;
	float em = smoothstep(-aa, aa, out_);
	if (em > mask) {
		vec3 c = turn(eye, hue);
		vec2 q = e - vec2(-0.02, -0.11);
		float core = smoothstep(0.17, 0.02, length(q));
		vec3 k = mix(c, mix(c, vec3(1.0, 0.95, 0.7), 0.75), core);
		float slit = smoothstep(aa, -aa, abs(q.x) - 0.028 * (1.0 - pow(min(abs(q.y) / 0.12, 1.0), 2.0)));
		k = mix(k, dark, slit * step(abs(q.y), 0.12));
		float ii = smoothstep(-aa, aa, body);
		col = mix(dark, k, ii);
		lit = k * ii * glow;
		mask = em;
	}
	if (mask < 0.5) {
		discard;
	}
	ALBEDO = col;
	EMISSION = lit;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
