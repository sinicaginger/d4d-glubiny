shader_type spatial;
// ОЗЕРО С МАЗУТОМ: mask — где ещё мазут (1) и где уже вода (0). COLOR.r — глубина под этой точкой, 0 у берега.
// Настройки — config/oil_lakes/*.tres, очистка — scripts/dungeon/12j_oil.gd
render_mode cull_disabled, depth_draw_always;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec4 box;   // середина x, z, половина стороны
uniform vec3 water : source_color;
uniform vec3 shore : source_color;
uniform vec3 oil : source_color;
uniform float rainbow = 0.35;
varying vec3 wp;
varying float deep;

float h21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float ripple(vec2 p, float t) {
	return vn(p * 1.3 + vec2(t * 0.7, t * 0.3)) + 0.5 * vn(p * 3.1 - vec2(t * 0.5, t * 0.9));
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	deep = COLOR.r;
}

void fragment() {
	vec2 p = wp.xz;
	float m = texture(mask, (p - box.xy) / (2.0 * box.z) + 0.5).r;
	float edge = vn(p * 2.2) * 0.3;
	float o = smoothstep(0.25, 0.5, m + edge - 0.15);
	// вода: рябь и блики
	float t = TIME;
	float e = 0.12;
	float r0 = ripple(p, t);
	vec2 g = vec2(ripple(p + vec2(e, 0), t) - r0, ripple(p + vec2(0, e), t) - r0) / e;
	vec3 wc = mix(shore, water, smoothstep(0.05, 0.7, deep));
	// мазут: тяжёлые медленные разводы
	vec2 w = p * 0.35 + vec2(vn(p * 0.3 + t * 0.03), vn(p * 0.3 + 9.0 - t * 0.02)) * 2.0;
	float s = vn(w * 1.6);
	float s2 = vn(w * 1.6 + vec2(0.1, 0.0));
	float s3 = vn(w * 1.6 + vec2(0.0, 0.1));
	float band = smoothstep(0.55, 0.75, s) * (1.0 - smoothstep(0.75, 0.95, s));
	vec3 film = 0.5 + 0.5 * cos(6.2832 * (s * 2.6 + vec3(0.0, 0.33, 0.67)));
	vec3 oc = oil + film * rainbow * 0.22 * band;
	// плёнка по краю отмытого
	float rim = smoothstep(0.05, 0.3, m) * (1.0 - o);
	wc = mix(wc, wc + film * 0.25, rim * rainbow);
	vec2 bump = mix(g * 0.09, vec2(s2 - s, s3 - s) * 0.5, o);
	ALBEDO = mix(wc, oc, o);
	ALPHA = mix(mix(0.3, 0.72, smoothstep(0.0, 0.8, deep)), 0.985, o);
	ROUGHNESS = mix(0.08, 0.2, o);
	SPECULAR = mix(0.5, 0.17, o);   // мазут остаётся чёрным: небо в нём почти не отражается
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-bump.x, 1.0, -bump.y)), 0.0)).xyz);
}
