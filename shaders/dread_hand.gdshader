shader_type spatial;
// РУКА НА ГОРИЗОНТЕ страшной ночи (scripts/dungeon/12z1c_dread_hand.gd): сплетена из сухих чёрных корней, стоит за горами в дымке.
// Свет ей даёт красное небо позади, снизу она тонет в тумане.
render_mode unshaded, fog_disabled, shadows_disabled, cull_back, blend_mix, depth_draw_always;   // рисуется в очереди неба: купола туч и звёзд ближе неё
uniform vec3 body_color : source_color = vec3(0.035, 0.03, 0.05);
uniform vec3 rim_color : source_color = vec3(0.8, 0.1, 0.08);
uniform vec3 mist_color : source_color = vec3(0.06, 0.06, 0.12);
uniform float light = 1.0;
uniform float base_y = 0.0;        // где земля, и на какой высоте дымка кончается
uniform float mist_h = 100.0;
varying vec3 wp;
varying vec3 lp;

float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	lp = VERTEX;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// жилы коры тянутся вдоль кости
	float a = atan(lp.z, lp.x);
	float bark = n3(vec3(cos(a) * 3.0, lp.y * 2.2 + sin(a * 2.0), sin(a) * 3.0));
	float cut = smoothstep(0.35, 0.65, n3(vec3(cos(a) * 7.0, lp.y * 1.4, sin(a) * 7.0)));
	float edge = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 up = (INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz;
	vec3 c = body_color * (0.5 + 1.1 * bark * (0.4 + 0.6 * cut)) * (0.7 + 0.5 * up.y);
	c += rim_color * pow(edge, 4.5) * (0.4 + 0.6 * cut) * 0.8 * smoothstep(mist_h * 0.75, mist_h * 1.5, wp.y - base_y);
	float m = 1.0 - smoothstep(0.0, mist_h, wp.y - base_y + (n3(wp * 0.012 + vec3(TIME * 0.05)) - 0.5) * mist_h * 0.7);
	ALBEDO = mix(c, mist_color, 0.12 + 0.88 * m) * light;
	ALPHA = 1.0;
}
