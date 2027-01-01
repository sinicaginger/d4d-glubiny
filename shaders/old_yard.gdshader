shader_type spatial;
// Заброшенная вышка, контейнеры, столбы и провода (scripts/dungeon/12z2c_dead_tower.gd). Цвет из вершин, COLOR.a — сколько ржавчины, UV.x — светится ли ночью, UV.y — метры вдоль провода.
// part: 0 — железо, 1 — мох (страшной ночью осыпается по кубику), 2 — то, что есть только страшной ночью, 3 — провод: по нему бежит свет.
// Насколько страшно, решает dread_k: у волны, у погашенной вышки и у костра всё меняется само.
render_mode skip_vertex_transform;
#include "res://shaders/blight.gdshaderinc"
#include "res://shaders/far_haze.gdshaderinc"
uniform int part = 0;
uniform float cube = 0.17;
uniform bool soft = false;      // рисованный вид: ржавчина и мох мягкими пятнами, а не клетками
uniform vec3 rust : source_color = vec3(0.43, 0.24, 0.14);
uniform vec3 moss_color : source_color = vec3(0.36, 0.5, 0.2);
uniform float moss = 0.7;
uniform vec3 glow_color : source_color = vec3(1.0, 0.36, 0.16);
uniform float power = 0.0;      // насколько вышка под током
uniform float far_seen = 0.55;
varying vec3 wp;
varying vec3 lp;
varying vec3 wn;
varying vec3 ln;
varying float up_m;

float h3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	up_m = wp.y - MODEL_MATRIX[3].y;
	vec3 v = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	float d = length(v);
	// в проходе теней v считается от солнца, а не от камеры: там подтягивать нельзя, иначе тень далёкой постройки ложится рядом и едет за взглядом
	VERTEX = v * (!IN_SHADOW_PASS && d > far_fog.y ? (far_fog.y + (d - far_fog.y) * 0.02) / d : 1.0);
	NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float k = dread_k(wp.xz);
	vec3 q = (lp - ln * 0.02) / cube;
	if (!soft) {
		q = floor(q);
	}
	float h = soft ? clamp(n3(q * 0.8 + 40.0) * 1.6 - 0.3, 0.0, 0.999) : h3(q + 40.0);
	if (part == 1 && h < k * 1.02 || part == 2 && h >= k) {
		discard;
	}
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * (0.86 + 0.28 * h);
	if (part == 0 || part == 3) {
		float n = n3(q * cube * 1.1) * 0.72 + h * 0.28;
		c = mix(c, rust * (0.6 + 0.7 * h), COLOR.a > 0.0 ? smoothstep(0.86 - COLOR.a, 1.0 - COLOR.a, n) : 0.0);
		// мох пятнами: снизу и на том, что смотрит вверх
		float m = moss * (1.0 - k) * (0.12 + 0.55 * (1.0 - smoothstep(0.2, 3.4, up_m)) + 0.5 * max(wn.y, 0.0)) * step(0.001, COLOR.a);
		c = mix(c, moss_color * (0.6 + 0.6 * h), step(1.0 - m, n3(q * cube * 1.6 + 9.0) * 0.7 + h * 0.3));
	}
	ALBEDO = blighted(c, wp.xz);
	float g = UV.x;
	if (part == 3) {
		float t = fract(UV.y / 13.0 + TIME * 0.42);
		g *= 0.12 + 1.6 * pow(t, 9.0) + 0.25 * step(0.9, h3(vec3(floor(TIME * 11.0), 3.0, 7.0)));
	}
	EMISSION = glow_color * g * power * k;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	float far = distance(wp, CAMERA_POSITION_WORLD);
	float f = clamp(pow(smoothstep(far_fog.x, far_fog.y, far), far_fog.z) * far_fog.w, 0.0, 1.0);
	float seen = max(far_seen, g * power * k) * smoothstep(1.0, 14.0, up_m) * exp(-max(far - far_fog.y, 0.0) / 700.0);
	FOG = vec4(far_col.rgb, max(min(f, 1.0 - min(seen, 1.0) * 0.55), low_mist(wp.y)));
}
