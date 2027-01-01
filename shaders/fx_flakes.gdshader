shader_type spatial;
// ЧЕШУЙКИ с побеждённого: каждая отрывается там, где в этот миг тает тело (melt_bits.gdshaderinc), и улетает сама. UV — угол, UV2.x — номер 0…1.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;

uniform int style = 0;          // 0 пепел, 1 лепестки, 3 песок
uniform float t = 0.0;          // с
uniform float melt = 0.7;       // за сколько секунд тает тело
uniform vec2 body = vec2(0.5, 1.0);
uniform vec3 wind = vec3(1.0, 0.0, 0.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 hot : source_color = vec3(1.0, 0.45, 0.12);
uniform float light = 1.0;      // сколько вокруг света: ночью чешуйки темнее
uniform float seed = 0.0;
varying float power;
varying float age;
varying float pick;
varying float face;

float h(float n) { return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453); }
mat3 rot(vec3 a, float g) {
	float s = sin(g), c = cos(g), o = 1.0 - c;
	return mat3(vec3(o*a.x*a.x+c, o*a.x*a.y+a.z*s, o*a.z*a.x-a.y*s), vec3(o*a.x*a.y-a.z*s, o*a.y*a.y+c, o*a.y*a.z+a.x*s), vec3(o*a.z*a.x+a.y*s, o*a.y*a.z-a.x*s, o*a.z*a.z+c));
}
void vertex() {
	float i = UV2.x * 397.0;
	float a = h(i), b = h(i + 13.0), c = h(i + 29.0), e = h(i + 41.0), g = h(i + 67.0);
	float y = b, th = a * 6.2831;
	float R = body.x * sqrt(max(0.05, 1.0 - pow(abs(y - 0.4) / 0.62, 2.0))) * mix(0.75, 1.0, c);
	vec3 p = vec3(cos(th) * R, y * body.y, sin(th) * R);
	float side = dot(p, wind) / body.x * 0.5 + 0.5;
	float born, life, size;
	vec3 q = p;
	float scale = sqrt(body.y);
	if (style == 0) {
		born = (0.05 + 0.55 * (1.0 - y) + 0.4 * e) * melt; life = mix(0.6, 1.3, g); size = mix(0.008, 0.034, c * c * c);
		float s = max(0.0, t - born);
		q += wind * s * mix(0.3, 1.5, g) * scale + vec3(0.0, s * mix(0.15, 1.05, a) * scale, 0.0);
		q += vec3(sin(s * 5.0 + i), sin(s * 3.0 + i * 2.0) * 0.5, cos(s * 4.3 + i)) * 0.16 * s;
	} else if (style == 1) {
		born = (0.05 + 0.32 * (1.0 - side) + 0.22 * (1.0 - y) + 0.44 * e) * melt; life = mix(0.7, 1.35, g); size = mix(0.030, 0.085, c * c);
		float s = max(0.0, t - born);
		q += wind * (s * 0.5 + s * s * 1.3) * mix(0.6, 1.1, g) * scale;
		q.y += (sin(s * mix(3.0, 5.0, e) + i) * 0.16 + s * mix(-0.25, 0.45, c)) * min(1.0, s * 3.0) * scale;
		q += cross(wind, vec3(0, 1, 0)) * sin(s * 2.6 + i) * 0.22 * s;
	} else {
		born = (0.04 + 0.68 * (1.0 - y) + 0.28 * e) * melt; life = mix(0.7, 1.1, g); size = mix(0.005, 0.012, c);
		float s = max(0.0, t - born);
		q.xz *= mix(1.0, pow(g, 0.8) * 1.3, smoothstep(0.0, 0.45, s));       // ложится плоской горкой, а не кольцом
		q += wind * s * 0.22 * g;
		q.y = max(0.012 + 0.05 * body.y * a * pow(max(0.0, 1.0 - length(q.xz) / (body.x * 1.2)), 1.5), q.y - 3.6 * s * s);
	}
	float s = t - born;
	age = clamp(s / life, 0.0, 1.0);
	pick = e;
	power = s < 0.0 || age >= 1.0 ? 0.0 : smoothstep(0.0, 0.06, s) * (1.0 - smoothstep(0.55, 1.0, age));
	vec2 u = (UV - 0.5) * 2.0;
	size *= scale * (power > 0.0 ? 1.0 : 0.0);
	vec3 w = (MODEL_MATRIX * vec4(q, 1.0)).xyz;
	face = 1.0;
	if (style == 3) {
		POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0) + vec4(u * size, 0.0, 0.0));
	} else {
		vec3 ax = normalize(vec3(a - 0.5, b - 0.5, g - 0.5) + 0.01);
		mat3 m = rot(ax, i + max(s, 0.0) * mix(3.0, 8.0, c));
		vec3 n = m * vec3(0.0, 0.0, 1.0);
		face = 0.72 + 0.28 * abs(n.y);
		vec3 v = vec3(u.x * size, u.y * size * (style == 1 ? 0.62 : 0.8), style == 1 ? u.x * u.x * size * 0.35 : 0.0);   // лепесток выгнут
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w + m * v, 1.0);
	}
}
void fragment() {
	vec2 u = (UV - 0.5) * 2.0;
	float a;
	vec3 c;
	if (style == 0) {
		float g = atan(u.y, u.x);
		float e = length(u * vec2(1.0, mix(1.0, 1.9, pick))) + 0.10 * sin(g * 3.0 + pick * 20.0) + 0.07 * sin(g * 7.0 + pick * 50.0);   // неровный клочок
		a = 1.0 - smoothstep(0.62, 0.9, e);
		float glow = 1.0 - smoothstep(0.0, mix(0.05, 0.5, pick * pick), age);
		c = mix(mix(vec3(0.07), vec3(0.34, 0.33, 0.34), pick) * light, hot * 1.5, glow);
	} else if (style == 1) {
		float x = u.x * 0.5 + 0.5;                       // капля: острый носик, круглый край с выемкой
		float half_w = sqrt(x) * (1.0 - pow(x, 6.0)) * 1.05;
		a = 1.0 - smoothstep(half_w - 0.14, half_w, abs(u.y));
		c = mix(tint.rgb, vec3(1.0, 0.95, 0.92), 0.05 + 0.40 * pick * pick + 0.18 * x) * face * light;
	} else {
		a = 1.0 - smoothstep(0.6, 1.0, length(u));
		c = mix(tint.rgb, vec3(0.60, 0.52, 0.41), 0.6) * light * mix(0.62, 1.15, pick);
	}
	ALBEDO = c;
	ALPHA = a * power;
}
