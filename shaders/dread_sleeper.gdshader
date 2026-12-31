shader_type spatial;
// СПЯЩИЕ В НЕБЕ страшной ночи (scripts/dungeon/12z1c_dread_sleepers.gd). Одна сетка — человек и провод (COLOR.a = 0), копий много.
// Место каждого считается здесь: узор висит в мире и повторяется через tile метров вокруг камеры, поэтому кадру они ничего не стоят.
// COLOR: rgb — цвет с тенью в складках, a — 0 провод, 1 тело. Точка 0 сетки — где провод входит в спину.
render_mode unshaded, blend_mix, depth_draw_always, fog_disabled, shadows_disabled, cull_disabled, skip_vertex_transform;
uniform vec3 eye_at;                 // камера
uniform float ground = 0.0;          // от какой высоты считать
uniform float tile = 200.0;
uniform vec2 high = vec2(18.0, 34.0);
uniform vec2 size = vec2(1.5, 1.5);  // внизу и наверху
uniform float air = 1.0;             // 0 — подтянуты в темноту, 1 — висят
uniform float sway = 1.0;
uniform float cable = 60.0;          // видимая длина провода, м
uniform float light = 1.0;
uniform float watch = 1.0;           // насколько открыт глаз: он подсвечивает их сбоку
uniform vec3 watch_dir = vec3(0.0, 0.4, -1.0);
uniform vec3 color : source_color = vec3(0.3, 0.33, 0.45);
uniform vec3 mist : source_color = vec3(0.1, 0.02, 0.03);
uniform vec3 rim : source_color = vec3(1.0, 0.3, 0.15);
uniform vec3 pulse : source_color = vec3(1.0, 0.6, 0.3);
uniform vec4 free_at[4];             // земля отключённой вышки: x, z, радиус, 0..1 — сколько уже отпущено
varying float up;                    // метров вверх по проводу
varying float let_go;
varying float haze;
varying float thin;
varying vec3 wn;
varying flat vec4 rnd;
varying vec3 at;

float h1(float x) { return fract(sin(x * 91.7 + 3.1) * 43758.5); }

void vertex() {
	rnd = INSTANCE_CUSTOM;
	vec3 seat = MODEL_MATRIX[3].xyz;        // 0..1 по трём осям
	vec2 flat_at = (fract(seat.xz - eye_at.xz / tile) - 0.5) * tile + eye_at.xz;
	vec2 from_eye = flat_at - eye_at.xz;
	float tall = seat.y;
	let_go = 0.0;
	for (int i = 0; i < 4; i++) {
		if (free_at[i].z > 0.0 && distance(flat_at, free_at[i].xy) < free_at[i].z) {
			let_go = max(let_go, clamp(free_at[i].w * 1.8 - rnd.x * 0.8, 0.0, 1.0));
		}
	}
	float drop = clamp(air * 1.7 - rnd.y * 0.7, 0.0, 1.0);        // вечером спускаются вразнобой, утром их уводит вверх
	drop = 1.0 - pow(1.0 - drop, 2.0);
	float s = mix(size.x, size.y, tall) * (0.88 + 0.24 * rnd.z);
	float t = TIME * (0.32 + 0.16 * rnd.z) + rnd.x * 60.0;
	vec2 sw = vec2(sin(t) + 0.4 * sin(t * 2.3 + 1.0), cos(t * 0.83) + 0.3 * sin(t * 1.9)) * 0.022 * sway;   // наклон маятника
	vec3 p;
	vec3 base = vec3(flat_at.x, ground + mix(high.x, high.y, tall) + (1.0 - drop) * 75.0, flat_at.y);
	float dist = distance(base, eye_at);
	// к герою больше боком и чуть отклонены: ровно снизу видны одни подошвы
	vec3 to = (eye_at - base) / max(dist, 0.001);
	float a = atan(to.x, to.z) + (rnd.w - 0.5) * 1.9 + sin(TIME * 0.13 + rnd.x * 40.0) * 0.28 * sway;     // провод чуть закручивается
	float lean = clamp(asin(clamp(-to.y, -1.0, 1.0)) * 0.38, 0.0, 0.5);
	vec3 ax = vec3(sin(a) * cos(lean), -sin(lean), cos(a) * cos(lean)) * (h1(rnd.y + 0.3) > 0.5 ? 1.0 : -1.0);
	vec3 az = normalize(cross(ax, vec3(0.0, 1.0, 0.0)));
	mat3 turn = mat3(ax, cross(az, ax), az);
	thin = 1.0;
	if (COLOR.a < 0.5) {
		up = VERTEX.y * VERTEX.y * cable;                            // у спины колец больше
		float wide = 0.020 * s; float least = dist * 0.0007;          // издали не тоньше точки экрана
		thin = clamp(wide / least, 0.12, 1.0);
		p = vec3(VERTEX.x, 0.0, VERTEX.z) * max(wide, least);
		p.y = up + let_go * 26.0 * let_go;                           // отпустил — провод уходит вверх
		wn = NORMAL;
	} else {
		up = 0.0;
		float breath = 1.0 + 0.012 * sin(TIME * 0.9 + rnd.x * 30.0);
		// руки и ноги расслаблены: отстают от качания и чуть болтаются
		float low = max(0.0, -VERTEX.y - 0.12);
		vec3 dangle = vec3(sin(t * 1.9 - low * 1.6 + sign(VERTEX.x) * 0.7), 0.0, cos(t * 1.6 - low * 1.4 + sign(VERTEX.x) * 0.9)) * low * low * 0.055 * sway * smoothstep(0.0, 0.03, abs(VERTEX.x));
		p = turn * (VERTEX * vec3(breath, 1.0, breath) + dangle) * s;
		p.y -= let_go * let_go * 7.0;
		wn = turn * NORMAL;
	}
	p.xz += sw * (cable - max(p.y, 0.0) - min(p.y, 0.0) * 2.0) * smoothstep(cable, 0.0, up);
	at = p / s;
	haze = clamp((dist - high.x) / (high.y * 1.35), 0.0, 1.0);
	vec3 w = base + p;
	float side = 1.0 - smoothstep(tile * 0.34, tile * 0.49, length(from_eye));     // у края узора тают
	thin *= side * smoothstep(0.0, 0.25, drop);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(wn, 0.0)).xyz;
}

void fragment() {
	float side = FRONT_FACING ? 1.0 : -1.0;
	vec3 n = normalize(wn) * side;
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	vec3 c;
	float a = thin;
	float seen = 1.0 - 0.62 * haze;
	float heart = 0.5 + 0.5 * sin(TIME * 0.7 + rnd.x * 50.0);
	if (COLOR.a < 0.5) {
		c = color * 0.55;
		// свет уходит по проводу вверх: не у всех сразу
		float every = 7.0 + 9.0 * h1(rnd.y);
		float run = fract(TIME / every + rnd.z) * every * 9.0;       // м от спины, 9 м/с
		float k = exp(-abs(up - run) * 0.9) + 0.5 * exp(-max(0.0, run - up) * 0.28) * step(up, run);
		k *= smoothstep(46.0, 6.0, up) * (1.0 - let_go) * watch;
		c = c + pulse * k * 1.5;
		a *= max(mix(1.0, 0.0, smoothstep(cable * 0.15, cable * 0.95, up)), k * 0.7) * (1.0 - smoothstep(0.0, 0.8, let_go));
		a *= seen + 0.4 * k;
	} else {
		vec3 own = COLOR.rgb;
		own = mix(vec3(dot(own, vec3(0.3, 0.55, 0.15))), own, 0.5);       // цвета одежды почти съедены ночью
		own = (0.05 + own * 0.9) * mix(0.7, 1.1, h1(rnd.w));
		float sky = 0.45 + 0.30 * n.y + 0.35 * n.x;
		c = color * own * 1.6 * (0.25 + 0.75 * clamp(sky, 0.0, 1.0));
		float edge = pow(1.0 - facing, 2.2);
		c += rim * watch * (0.10 * clamp(dot(n, watch_dir), 0.0, 1.0) + 0.42 * edge * smoothstep(-0.4, 0.7, dot(n, watch_dir)));
		c += pulse * exp(-length(at) * 7.0) * (0.25 + 0.55 * heart) * watch * (1.0 - let_go);      // место, где входит провод
		// отпущенный становится прозрачным: светится только край и огонёк в груди, потом гаснут и они
		float warm = smoothstep(0.0, 0.35, let_go);
		float line = pow(1.0 - facing, 1.6);
		float ember = exp(-length(at - vec3(0.0, -0.12, 0.12)) * 6.0);
		c = mix(c, vec3(1.0, 0.72, 0.42) * (0.10 + 1.1 * line + 1.6 * ember), warm);
		a *= seen * mix(1.0, clamp(0.14 + 0.9 * line + 0.8 * ember, 0.0, 1.0), warm) * (1.0 - smoothstep(0.35, 1.0, let_go));
	}
	ALBEDO = mix(c, mist, haze * 0.45) * light;
	ALPHA = a;
}
