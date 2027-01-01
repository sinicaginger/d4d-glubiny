shader_type spatial;
// РИСОВАННАЯ ДЫМКА У ЗЕМЛИ: низкие мазки тумана расползаются от ног побеждённого и рвутся. UV — угол мазка, UV2.x — его номер 0…1.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
uniform float t = 0.0;
uniform float life = 1.3;
uniform vec2 body = vec2(0.5, 1.0);
uniform vec3 wind = vec3(1.0, 0.0, 0.0);
uniform vec4 tint : source_color = vec4(0.93, 0.95, 0.96, 1.0);
uniform float light = 1.0;
uniform float seed = 0.0;
varying float age;
varying float pick;
varying float on;
varying float high;           // над землёй, доля мазка: у самой земли мазок сходит на нет
float h(float n) { return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453); }
float hh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hh(i), hh(i + vec2(1, 0)), f.x), mix(hh(i + vec2(0, 1)), hh(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	float i = floor(UV2.x * 56.0);
	on = i < 16.0 ? 1.0 : 0.0;
	float a = h(i), b = h(i + 13.0), c = h(i + 29.0);
	float born = b * 0.22;
	age = clamp((t - born) / (life * mix(0.65, 1.0, c)), 0.0, 1.0);
	float go = 1.0 - pow(1.0 - age, 2.6);
	float th = (i + a) / 16.0 * 6.2831;
	float R = body.x * mix(0.25, mix(0.9, 2.1, c), go);
	float tall = body.y * mix(0.16, 0.30, a) * mix(0.7, 1.15, go);
	vec3 p = vec3(cos(th) * R, tall * 0.75 + body.y * (i < 5.0 ? 0.30 * go + 0.1 : 0.03 * go), sin(th) * R) + wind * age * body.x * 0.5;
	pick = a;
	vec4 v = VIEW_MATRIX * MODEL_MATRIX * vec4(p, 1.0);
	vec2 u = (UV - 0.5) * 2.0;
	v.xy += vec2(u.x * tall * mix(2.2, 3.4, b) * mix(0.6, 1.0, go), u.y * tall) * on;
	high = p.y / tall + u.y;
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	vec2 u = (UV - 0.5) * vec2(2.0, -2.0);
	vec2 o = vec2(pick * 37.0, pick * 91.0);
	vec2 w = vec2(noise(u * vec2(2.0, 2.6) + o + vec2(0.0, -age * 0.8)), noise(u * vec2(2.0, 2.6) + o + 33.0)) - 0.5;
	vec2 p = u + w * vec2(0.9, 0.7);
	float shape = 1.0 - length(p * vec2(1.0, 1.15));
	float n = noise(p * vec2(2.2, 5.0) + o) * 0.65 + noise(p * vec2(5.0, 12.0) + o) * 0.35;     // мазки тянутся вдоль земли
	float d = shape * 1.25 + (n - 0.5) * 0.9 - mix(0.05, 0.75, age);
	float a = smoothstep(0.0, 0.30, d);
	float top = smoothstep(-0.25, 0.45, p.y + (n - 0.5) * 0.7);                                // свет сверху, тень снизу: два тона, как кистью
	vec3 c = mix(tint.rgb * vec3(0.74, 0.79, 0.88), tint.rgb, smoothstep(0.35, 0.6, top));
	float edge = (1.0 - smoothstep(0.8, 1.0, abs(u.x))) * (1.0 - smoothstep(0.8, 1.0, abs(u.y)));
	ALBEDO = c * light;
	ALPHA = a * edge * smoothstep(0.0, 0.22, high) * 0.48 * smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(0.6, 1.0, age)) * on;
}
