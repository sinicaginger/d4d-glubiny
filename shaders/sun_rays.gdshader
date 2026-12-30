shader_type spatial;
// Лучи солнца. Веер из полос вокруг солнца на экране. Где небо закрыто деревом, скалой или облаком, спрашивает не каждая точка
// экрана, а только вершины веера (их около двух тысяч), поэтому видеокарте это почти ничего не стоит.
// Код — scripts/dungeon/07f8_sun_rays.gd, настройки — config/day_cycle.tres → «Лучи солнца» и sun_rays в каждой фазе.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);   // куда смотреть, чтобы увидеть солнце
uniform vec3 col = vec3(1.0);                 // цвет, уже с силой
uniform float reach = 1.3;                    // длина лучей в высотах экрана
uniform float spread = 0.5;                   // насколько широко вокруг солнца небо светит
uniform float streaks = 0.35;                 // полосы даже на чистом небе
uniform float seen = 1.0;                       // тает, когда солнце уходит за край экрана
uniform float spokes = 192.0;

uniform float wide = 0.0;                      // лучи шире и реже: на сколько радиан смешивать соседние направления
uniform float halo = 0.0;                      // 1 — без лучей, ровное сияние вокруг солнца
uniform float fade = 2.0;                      // как быстро слабеют к краю

const int STEPS = 48;
varying float glow;

float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }

// плавный шум по кругу: n полос, у 0 и TAU сходится
float ring(float a, float n, float s) {
	float x = fract(a / TAU) * n;
	float i = floor(x);
	float f = x - i;
	return mix(h1(i + s), h1(mod(i + 1.0, n) + s), f * f * (3.0 - 2.0 * f));
}

void vertex() {
	// вершина задаётся номером луча (UV.x, 0–1) и долей длины (UV.y, 0–1)
	vec4 c = PROJECTION_MATRIX * vec4((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz, 1.0);
	glow = 0.0;
	POSITION = vec4(2.0, 2.0, 0.5, 1.0);      // за экраном
	if (c.w > 0.02) {
		float asp = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		// всё в высотах экрана: сам экран — от -box до box
		vec2 box = vec2(asp, 1.0) * 0.5;
		vec2 s = c.xy / c.w * box;
		// какие направления от солнца попадают на экран: солнце в кадре — весь круг, за краем — только сектор
		float a0 = 0.0;
		float span = TAU;
		if (abs(s.x) >= box.x || abs(s.y) >= box.y) {
			float mid = atan(-s.y, -s.x);
			float lo = 0.0;
			float hi = 0.0;
			for (int i = 0; i < 4; i++) {
				vec2 q = box * vec2((i & 1) == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0) - s;
				float d = mod(atan(q.y, q.x) - mid + PI, TAU) - PI;
				lo = min(lo, d);
				hi = max(hi, d);
			}
			a0 = mid + lo;
			span = hi - lo;
		}
		float a = a0 + UV.x * span;
		vec2 dir = vec2(cos(a), sin(a));
		// где луч входит в экран и где выходит
		vec2 inv = 1.0 / (abs(dir) + 1e-5) * mix(vec2(-1.0), vec2(1.0), step(vec2(0.0), dir));
		vec2 t0 = (-box - s) * inv;
		vec2 t1 = (box - s) * inv;
		vec2 t2 = ((box + 0.1) * sign(inv) - s) * inv;   // дальний край с запасом: иначе срезаны углы и рвётся кромка экрана
		float from = max(max(min(t0.x, t1.x), min(t0.y, t1.y)), 0.0);
		float to = min(min(t2.x, t2.y), reach);
		// луч прошёл мимо экрана или экран дальше его длины: сжимаем его в точку на месте. Выбрасывать такие вершины нельзя —
		// треугольник до соседнего луча растягивался через весь экран косой полосой
		to = max(to, from);
		float r = mix(max(from - 0.08, 0.0), to, UV.y * UV.y * 0.6 + UV.y * 0.4);
		// сколько света дошло: доля открытого неба вдоль луча, ближе к солнцу она важнее
		float da = span / spokes * 0.55 + wide * 0.5;
		float len = min(to - from, spread * 1.6);
		float sum = 0.0;
		float all = 0.0;
		for (int j = 0; j < STEPS; j++) {
			float k = (float(j) + 0.5) / float(STEPS);
			float t = from + len * k;
			float w = exp(-k * k * 3.0) * smoothstep(0.0, 0.08, r - t + 0.04);
			if (j == 0) { w = max(w, 0.05); }
			float b = a + (float((j * 2) % 5) - 2.0) * da;   // соседние направления по очереди: край луча мягче
			vec2 q = s + vec2(cos(b), sin(b)) * t;
			vec2 uv = clamp(q / box * 0.5 + 0.5, vec2(0.002), vec2(0.998));
			sum += w * (textureLod(depth_tex, uv, 0.0).r <= 0.0 ? 1.0 : 0.0);
			all += w;
		}
		float open = sum / all;
		if (wide > 0.0) {
			open = smoothstep(0.0, 1.0, open);
		}
		if (halo > 0.0) {
			// насколько открыто само солнце: точки вокруг него
			float seen_sun = 0.0;
			for (int j = 0; j < 24; j++) {
				vec2 q = s + vec2(cos(float(j) * 2.4), sin(float(j) * 2.4)) * sqrt(float(j) + 0.5) * 0.05;
				vec2 uv = clamp(q / box * 0.5 + 0.5, vec2(0.002), vec2(0.998));
				seen_sun += textureLod(depth_tex, uv, 0.0).r <= 0.0 ? 1.0 : 0.0;
			}
			open = mix(open, seen_sun / 24.0, halo);
		}
		float fall = pow(max(1.0 - r / reach, 0.0), fade);
		float line = mix(1.0, wide > 0.0 ? 1.6 * ring(a, 17.0, 3.0) + 0.1 : 0.35 + 1.3 * ring(a, 37.0, 1.0) * ring(a, 23.0, 7.0) * 1.6, streaks);
		glow = open * fall * mix(1.0, line, smoothstep(0.02, 0.2, r));
		POSITION = vec4((s + dir * r) / box, 0.5, 1.0);
	}
}

void fragment() {
	ALBEDO = col * (glow * seen);
}
