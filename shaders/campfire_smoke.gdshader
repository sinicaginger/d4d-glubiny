shader_type spatial;
// Дым костра: клубы поднимаются, растут и тают. Место каждого клуба считается здесь по времени, частиц и симуляции нет.
// Свет — от солнца или луны (свет с трёх сторон записан в картинке), неба и снизу от огня. Вблизи клубы тают, чтобы не закрывать экран.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D smoke_t : repeat_disable, filter_linear_mipmap;
uniform vec3 sun_dir = vec3(0.3, 0.8, 0.3);
uniform vec3 sun_col = vec3(1.0);
uniform vec3 sky_col = vec3(0.4);
uniform vec3 fire_col : source_color = vec3(1.0, 0.36, 0.06);
uniform vec2 wind = vec2(0.0);
uniform float width = 1.0;
uniform float spread = 0.2;
uniform float speed = 2.2;
uniform float swirl = 1.0;
uniform float glow = 1.0;
instance uniform vec4 shape = vec4(14.0, 0.3, 160.0, 1.0);   // высота, густота, докуда видно (0 — отовсюду), отсвет огня
instance uniform vec3 tint = vec3(0.6);

varying flat vec4 lit;    // сколько света справа, сверху, слева, снизу
varying flat vec4 puff;   // угол картинки (xy), густота, как сильно растаял
varying flat vec3 lamp;   // отсвет огня
varying flat vec2 face;   // солнце за спиной и солнце напротив
varying vec2 q;

void vertex() {
	vec3 org = MODEL_MATRIX[3].xyz;
	float seed = fract(org.x * 0.37 + org.z * 0.73);
	vec4 r = INSTANCE_CUSTOM;   // очередь клуба и три случайных
	float high = shape.x;
	float t = TIME * speed / high + r.x + seed;
	float age = fract(t);
	float n = floor(mod(t, 256.0));
	vec3 rr = fract(r.yzw + n * vec3(0.618, 0.381, 0.727));
	float h = high * pow(age, 1.3);
	float d = (0.5 + spread * h * mix(1.15, 0.75, age)) * width * mix(0.8, 1.25, rr.x);
	vec3 c = vec3(0.0, h, 0.0);
	// ветер сносит тем сильнее, чем дольше клуб летит; столб целиком ещё и гуляет
	c.xz += wind * h * smoothstep(0.0, 9.0, h) + wind * h * 0.25;
	float w1 = h * 0.35 - TIME * 0.7 + seed * 40.0;
	float w2 = h * 0.13 - TIME * 0.31 + seed * 70.0;
	float go = swirl * min(h * 0.12, 1.0 + h * 0.03);
	c.xz += vec2(sin(w1), cos(w1 * 0.83 + 1.7)) * go * 0.45 + vec2(sin(w2 + 2.0), cos(w2 * 1.21)) * go;
	c.xz += (rr.yz - 0.5) * d * 0.55 * swirl;
	vec3 to = CAMERA_POSITION_WORLD - (org + c);
	float dist = length(to);
	to /= max(dist, 0.001);

	float a = shape.y * smoothstep(0.0, 0.05, age) * pow(1.0 - age, 1.1);
	a *= smoothstep(1.2, 4.5, dist - d * 0.4);
	if (shape.z > 0.0) {
		a *= 1.0 - smoothstep(shape.z * 0.75, shape.z, dist);
	}
	vec3 side = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float turn = r.y * TAU + (r.z - 0.5) * 3.0 * age * swirl;
	vec3 s2 = side * cos(turn) + up * sin(turn);
	vec3 u2 = up * cos(turn) - side * sin(turn);
	if (a < 0.004) {
		d = 0.0;   // невидимый клуб видеокарта не красит
	}
	VERTEX = c + (s2 * VERTEX.x + u2 * (VERTEX.y - 0.5)) * d * 1.5;
	q = UV;
	puff = vec4(mod(floor(rr.y * 4.0), 2.0) * 0.5, floor(rr.y * 2.0) * 0.5, a, age);
	vec2 l = vec2(dot(sun_dir, s2), dot(sun_dir, u2));
	lit = max(vec4(l.x, l.y, -l.x, -l.y), vec4(0.0));
	float f = dot(sun_dir, to);
	face = vec2(max(f, 0.0), max(-f, 0.0));
	lamp = fire_col * glow * shape.w * exp(-h * 0.8) * 0.8;
}

void fragment() {
	vec4 v = texture(smoke_t, puff.xy + clamp(q, vec2(0.004), vec2(0.996)) * 0.5);
	// тает не ровно, а с краёв и дырами
	float e = puff.w * 0.45;
	float a = smoothstep(e, e + 0.6, v.a) * puff.z;
	float low = clamp(v.r + v.b - v.g, 0.0, 1.0);
	float s = dot(lit, vec4(v.rgb, low)) + face.x * 0.75 + face.y * (1.0 - v.a * 0.7);
	float open = 0.55 + 0.45 * v.g;
	ALBEDO = tint * (sun_col * s + sky_col * open + lamp * (0.4 + 0.6 * low));
	ALPHA = a;
}
