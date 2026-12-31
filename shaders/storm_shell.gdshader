shader_type spatial;
// Грозовой шар вокруг героя (Молнёнок): оболочка почти не видна, тонкий край светится, по ней пробегают три редкие ломаные молнии.
// Каждая живёт долю секунды и появляется в новом месте.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 air : source_color = vec3(0.55, 0.50, 0.95);      // край
uniform vec3 bolt : source_color = vec3(0.50, 0.94, 1.0);      // молнии
uniform float show = 1.0;      // 0 — нет, 1 — весь на месте
varying vec3 lp;

float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }

// ломаная линия: высоты в точках случайные, между ними прямые
float jag(float x, float seed) {
	float i = floor(x);
	return mix(h1(i + seed), h1(i + 1.0 + seed), fract(x)) - 0.5;
}

void vertex() {
	lp = normalize(VERTEX);
}

void fragment() {
	float face = abs(dot(NORMAL, VIEW));
	float rim = pow(1.0 - face, 3.5) * smoothstep(0.0, 0.1, face);
	float core = 0.0;
	float halo = 0.0;
	for (int i = 0; i < 3; i++) {
		float t = TIME * (1.5 + 0.35 * float(i)) + float(i) * 0.37;
		float s = floor(t) * 7.0 + float(i) * 31.0;
		float k = fract(t);
		if (k > 0.62) { continue; }                    // пауза: молнии редкие
		// большой круг со случайным наклоном, молния бежит по его куску
		float z = h1(s) * 1.4 - 0.7;
		float a = h1(s + 1.0) * 6.2832;
		vec3 ax = vec3(cos(a) * sqrt(1.0 - z * z), z, sin(a) * sqrt(1.0 - z * z));
		vec3 u = normalize(cross(ax, vec3(0.31, 0.17, 0.93)));
		vec3 v = cross(ax, u);
		float along = atan(dot(lp, v), dot(lp, u));
		float redo = floor(TIME * 16.0) * 3.0;          // ломается заново 16 раз в секунду
		float off = jag(along * 4.0, s) * 0.42 + jag(along * 11.0, s + redo) * 0.15;
		float dist = abs(dot(lp, ax) - off);
		float head = -2.6 + 5.2 * k / 0.62;             // где сейчас середина
		float body = smoothstep(1.15, 0.5, abs(along - head));
		core += smoothstep(0.026, 0.010, dist) * body;
		halo += smoothstep(0.15, 0.0, dist) * body * 0.55;
	}
	core = min(core, 1.0);
	halo = min(halo, 0.6);
	ALBEDO = mix(mix(air, bolt, clamp(halo * 2.0, 0.0, 1.0)), vec3(1.0), core * 0.55) * (1.0 + core * 0.9);
	float back = FRONT_FACING ? 1.0 : 0.35;             // задняя сторона тише
	ALPHA = clamp((FRONT_FACING ? 0.05 + rim * 0.8 : 0.0) + (halo + core) * back, 0.0, 0.95) * show;
}
