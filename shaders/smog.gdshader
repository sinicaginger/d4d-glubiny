shader_type spatial;
// Серое небо над заводом: кусок купола вокруг камеры в сторону Сердца. Весь дым — одна маленькая картинка шума,
// прочитанная четыре раза, поэтому видеокарте это дёшево; отвернулась — не рисуется вовсе.
// Код — scripts/dungeon/07f9b_smog.gd, настройки — config/smog.tres.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 size = vec2(37.0, 27.0);   // половина ширины и высота, градусов
uniform float amount = 1.0;             // насколько проступило
uniform float thick = 0.9;
uniform float soft = 0.45;
uniform float ragged = 0.6;
uniform float speed = 1.0;
uniform vec3 lit = vec3(0.3);           // цвета уже с поправкой на яркость экрана
uniform vec3 dark = vec3(0.05);
uniform vec3 body = vec3(0.02);         // очертание завода
uniform float body_a = 1.0;
uniform float body_haze = 0.35;
uniform float per_m = 0.08;             // градусов в одном метре завода
uniform float base = 0.0;               // высота его подножия, градусов
uniform vec4 stacks[7];                 // трубы: x, верх, толщина столба (градусы), сдвиг узора
uniform int stack_n = 0;
uniform float plume_a = 0.8;
uniform float lean = 0.35;
varying vec2 ang;                       // градусы: вправо от середины и вверх от горизонта
varying flat float solid;

void vertex() {
	solid = UV2.x;
	ang = solid > 0.5 ? vec2(UV.x * per_m, base + UV.y * per_m) : vec2(UV.x * size.x, mix(-4.0, size.y, UV.y));
	vec2 r = radians(ang);
	VERTEX = vec3(sin(r.x) * cos(r.y), sin(r.y), -cos(r.x) * cos(r.y));
}

void fragment() {
	float t = TIME * speed;
	if (solid > 0.5) {
		float n = texture(noise, vec2(ang.x * 0.03 - t * 0.004, ang.y * 0.05)).r;
		// у земли завод тонет сильнее
		float h = clamp(body_haze + (n - 0.5) * 0.5 * body_haze + 0.3 * exp(-max(ang.y - base, 0.0) * 0.9), 0.0, 1.0);
		ALBEDO = mix(body, mix(dark, lit, 0.2), h);
		ALPHA = body_a * amount * smoothstep(-0.9, 1.0, ang.y - base);   // подножие тает: в просветы под горизонтом не торчит
	} else {
		vec2 q = ang / 60.0;
		float n1 = texture(noise, q * vec2(0.55, 1.0) + vec2(-0.0012, 0.0) * t).r;
		float n2 = texture(noise, q * vec2(1.7, 2.6) + vec2(-0.003, -0.002) * t + n1 * 0.25).r;
		float n = mix(n1, n2, 0.38) - 0.5;
		float ex = abs(ang.x) / size.x;
		float ey = max(ang.y, 0.0) / (size.y * (1.0 - 0.45 * ex * ex));
		float rim = max(ex, ey);
		rim = mix(rim, length(vec2(ex, ey)), 0.6) + n * ragged * 0.75;
		// клубы, а под ними и чуть шире — ровная серая пелена: сквозь неё видно не чистое небо, а хмарь
		float d = 1.0 - smoothstep(0.88 - soft, 0.95, rim);
		float veil = 1.0 - smoothstep(0.75 - soft, 1.0, rim - n * ragged * 0.5);
		// до самого края куска дым не доходит, что бы ни вышло с узором
		float edge = smoothstep(1.0, 0.85, abs(UV.x)) * smoothstep(1.0, 0.8, UV.y);
		float a = max(d, veil * 0.9) * edge * thick;
		float up = clamp(ey, 0.0, 1.0);
		vec3 c = mix(dark, lit, smoothstep(0.0, 1.0, up * 0.7 + 0.42 + n * 1.15));
		// столбы дыма из труб: расширяются, клубятся и расходятся в общем сером
		float pl = 0.0;
		float pn = 0.0;
		for (int i = 0; i < stack_n; i++) {
			float y = ang.y - stacks[i].y;
			float w = stacks[i].z * (1.0 + max(y, 0.0) * 0.42);
			float x = ang.x - stacks[i].x - lean * y * (0.35 + y * 0.035);
			if (y > -0.1 && abs(x) < w * 1.7) {
				float k = texture(noise, vec2(x, y) * 0.05 / sqrt(w * stacks[i].z) + vec2(stacks[i].w, -t * 0.012)).r;
				float s = smoothstep(1.0, 0.1, abs(x) / w + (k - 0.5) * 1.1) * smoothstep(-0.1, 0.4, y) * smoothstep(0.75, 0.2, y / size.y);
				if (s > pl) {
					pl = s;
					pn = k + 0.25 * x / w;
				}
			}
		}
		pl *= plume_a * edge;
		c = mix(c, mix(dark, lit, smoothstep(0.15, 0.85, pn)), pl);
		a = a + (1.0 - a) * pl;
		// под горизонтом — на нет
		a *= smoothstep(-4.0, -0.5, ang.y);
		ALBEDO = c;
		ALPHA = clamp(a * amount, 0.0, 1.0);
	}
}
