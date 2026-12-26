shader_type spatial;
// Город-мираж: висит в небе вверх ногами над пустыней (scripts/dungeon/12n9_sand_city.gd), настройки — config/sand_city.tres.
// Рисуется дважды: первый раз (solid = 0) только занимает место, чтобы сквозь ближние стены не просвечивали дальние, второй — цвет.
// Дальше дымки подвинут к её концу, как горы на горизонте: горы и холмы закрывают его правильно.
render_mode unshaded, blend_mix, cull_back, depth_draw_always, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "res://shaders/far_haze.gdshaderinc"
uniform float solid = 1.0;
uniform float amount = 1.0;       // насколько проступил
uniform float haze = 0.4;         // насколько растворён в небе
uniform float shimmer = 1.0;      // дрожание
uniform float melt = 0.35;        // доля высоты, на которой тает земля города
uniform float tall = 80.0;        // высота города до увеличения, м
uniform vec3 to_sun = vec3(0.5, 0.6, 0.3);
uniform vec3 lit = vec3(1.0);     // свет, тень и воздух: цвета уже с поправкой на яркость экрана
uniform vec3 shade = vec3(0.4);
uniform vec3 air = vec3(0.6);
uniform vec3 lamp = vec3(0.0);    // огни в окнах
varying float up;                 // 0 — земля города, 1 — макушка
varying vec3 wn;
varying vec3 wp;

void vertex() {
	up = VERTEX.y / tall;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 v = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	float d = length(v);
	// горячий воздух: целые слои медленно ползут вбок, поверх — мелкая рябь
	float k = shimmer * d * 0.001;
	v.x += (sin(wp.y * 0.045 + TIME * 0.6) * 2.2 + sin(wp.y * 0.17 - TIME * 1.7) * 0.9 + sin(wp.y * 0.61 + TIME * 4.3) * 0.28) * k;
	v.y += sin(wp.y * 0.11 + TIME * 1.1) * 1.1 * k;
	VERTEX = v * (d > far_fog.y ? (far_fog.y + (d - far_fog.y) * 0.02) / d : 1.0);
	NORMAL = (VIEW_MATRIX * vec4(wn, 0.0)).xyz;
}

void fragment() {
	// земля города тает, и по всему городу проплывают прозрачные полосы
	float a = smoothstep(0.02, max(melt, 0.03), up);
	float band = sin(wp.y * 0.09 + TIME * 0.35) * 0.5 + sin(wp.y * 0.23 - TIME * 0.5 + 1.7) * 0.5;
	a *= 1.0 - 0.3 * smoothstep(0.35, 1.0, band);
	a *= amount * (1.0 - haze * 0.55);
	if (a < 0.02) {
		discard;
	}
	float sun = clamp(dot(normalize(wn), to_sun) * 0.75 + 0.35, 0.0, 1.0);
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * mix(shade, lit, sun);
	float win = 1.0 - COLOR.a;
	c = mix(c, shade * 0.22, win);
	c = mix(c, air, clamp(haze + 0.25 * (1.0 - up), 0.0, 1.0)) + lamp * win;
	ALBEDO = c;
	ALPHA = a * solid;
}
