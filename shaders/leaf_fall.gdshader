shader_type particles;
// Листопад (scripts/common/leaf_fall.gd): лист планирует качаясь или кружится, ложится на землю и тает.
// CUSTOM: x — прозрачность, y — какой лист в ряду картинки; USERDATA1: возраст, фаза, насколько лёг (0…1), поворот; USERDATA2: размер, качается или кружится, скорость, наклон оси
render_mode disable_velocity;

uniform vec3 middle;                 // вокруг кого, м
uniform vec3 box = vec3(40.0, 10.0, 40.0);
uniform float fall = 0.7;
uniform vec2 wind = vec2(1.2, 0.4);
uniform float leaf = 0.17;
uniform int kind = 0;                // 0 — вперемешку, 1…4 — один вид
uniform vec4 c_one : source_color = vec4(1.0);
uniform vec4 c_two : source_color = vec4(1.0);
uniform sampler2D ground : filter_linear, repeat_disable;   // высота земли вокруг
uniform vec3 g_box;                  // угол x, z и сторона, м
uniform float water = -1000.0;       // на воду лист тоже ложится

float h(uint n, uint s) {
	n = n * 747796405u + s * 2891336453u;
	n = ((n >> ((n >> 28u) + 4u)) ^ n) * 277803737u;
	return float((n >> 22u) ^ n) / 4294967295.0;
}
float land(vec2 p) {
	return max(textureLod(ground, (p - g_box.xy) / g_box.z, 0.0).r, water);
}
mat3 turn(vec3 a, float t) {
	float c = cos(t), s = sin(t), k = 1.0 - c;
	return mat3(vec3(c + a.x*a.x*k, a.x*a.y*k + a.z*s, a.x*a.z*k - a.y*s), vec3(a.x*a.y*k - a.z*s, c + a.y*a.y*k, a.y*a.z*k + a.x*s), vec3(a.x*a.z*k + a.y*s, a.y*a.z*k - a.x*s, c + a.z*a.z*k));
}

void start() {
	uint n = NUMBER * 31u + RANDOM_SEED;
	if (h(n, 1u) > AMOUNT_RATIO) {
		ACTIVE = false;
	}
	vec3 p = middle + vec3(h(n, 2u) - 0.5, 0.0, h(n, 3u) - 0.5) * box;
	p.xz -= wind * 3.0;              // пока падает, ветер отнесёт его к середине
	p.y = max(land(p.xz), middle.y - box.y * 0.6) + 0.3 + h(n, 4u) * box.y;
	float k = h(n, 5u);
	CUSTOM = vec4(0.0, float(kind > 0 ? kind - 1 : int(k * 3.999)), 0.0, 0.0);
	USERDATA1 = vec4(0.0, h(n, 6u) * TAU, 0.0, h(n, 7u) * TAU);
	USERDATA2 = vec4(leaf * mix(0.7, 1.25, h(n, 8u)), step(0.62, h(n, 9u)), mix(0.75, 1.3, h(n, 10u)), h(n, 11u) * TAU);
	float m = h(n, 12u);
	vec3 c = mix(c_one.rgb, c_two.rgb, smoothstep(0.3, 0.8, m));
	COLOR = vec4(mix(c, c * vec3(0.85, 0.5, 0.5), step(0.8, h(n, 13u))) * mix(0.85, 1.1, h(n, 14u)), 1.0);
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = p;
}

void process() {
	USERDATA1.x += DELTA;
	float age = USERDATA1.x;
	float ph = USERDATA1.y + age * 2.3 * USERDATA2.z;
	float yaw = USERDATA1.w;
	vec3 p = TRANSFORM[3].xyz;
	float g = land(p.xz) + 0.1;   // чуть выше земли: видно среди травы
	float lie = USERDATA1.z;
	vec2 side = vec2(cos(yaw), sin(yaw));
	float spin = USERDATA2.y;
	if (lie <= 0.0) {
		// качается маятником: в крайних точках замирает, посередине скользит вниз; порывы идут по лесу волной
		float gust = 0.75 + 0.45 * sin(TIME * 0.5 + p.x * 0.06 + p.z * 0.04) + 0.2 * sin(TIME * 1.3 + p.z * 0.1);
		vec3 v = vec3(wind.x, 0.0, wind.y) * gust;
		v.xz += side * cos(ph) * mix(0.9, 0.3, spin);
		v.y = -fall * USERDATA2.z * mix(0.55 + 0.9 * cos(ph) * cos(ph), 1.25, spin);
		p += v * DELTA;
		if (p.y <= g) {
			p.y = g;
			lie = 0.001;
		}
	} else {
		lie = min(1.0, lie + DELTA * 2.5);
		p.y = g;
	}
	USERDATA1.z = lie;
	// качание — вокруг оси поперёк хода, кружение — вокруг своей наклонной оси
	float up = 1.0 - smoothstep(0.0, 1.0, lie);
	float stop = lie > 0.0 ? 1.0 : 0.0;
	USERDATA1.w += (1.0 - stop) * DELTA * mix(0.35, 1.6, spin) * (USERDATA2.w > PI ? 1.0 : -1.0);
	if (stop > 0.5) {
		USERDATA1.y -= DELTA * 2.3 * USERDATA2.z;   // лёг — фаза стоит
	}
	mat3 b = turn(vec3(-side.y, 0.0, side.x), (sin(ph) * 0.95 * (1.0 - spin) + ph * 1.3 * spin) * 1.0);
	b = b * turn(vec3(0.0, 1.0, 0.0), USERDATA2.w);
	// лежит по склону
	float e = 0.5;
	vec3 n = normalize(vec3(land(p.xz - vec2(e, 0.0)) - land(p.xz + vec2(e, 0.0)), 2.0 * e, land(p.xz - vec2(0.0, e)) - land(p.xz + vec2(0.0, e))));
	vec3 y = normalize(mix(n, b[1] * (b[1].y < 0.0 && lie > 0.0 ? -1.0 : 1.0), up) + vec3(0.0, 1e-4, 0.0));
	vec3 x = normalize(b[0] - y * dot(b[0], y) + vec3(1e-4, 0.0, 0.0));
	float s = USERDATA2.x;
	TRANSFORM = mat4(vec4(x * s, 0.0), vec4(y * s, 0.0), vec4(cross(x, y) * s, 0.0), vec4(p, 1.0));
	CUSTOM.x = smoothstep(0.0, 1.0, age) * (1.0 - smoothstep(LIFETIME - 1.8, LIFETIME - 0.1, age));
	CUSTOM.z = up;
}
