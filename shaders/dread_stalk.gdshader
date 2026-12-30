shader_type spatial;
// ОТРОСТКИ страшной ночи (scripts/dungeon/12z_dread.gd): щупальца лезут из земли там, где мясо и жилы, и шевелятся. Один меш вокруг камеры:
// VERTEX — место клетки в сетке (x, z) и доля длины (y), UV.x — угол вокруг стебля. Где растут, решает видеокарта, как у травы.
render_mode skip_vertex_transform, cull_disabled;
#include "res://shaders/blight.gdshaderinc"
uniform sampler2D heights : filter_nearest, repeat_disable;   // высоты земли, шаг 0.5 м — те же, что у травинок
uniform sampler2D no_grass : filter_linear, repeat_disable;
uniform sampler2D roads : filter_linear, repeat_disable;
uniform vec2 road_px;
uniform float sand_y = -2.0;
uniform float map_m = 640.0;
uniform float amount = 0.3;
uniform float tall = 2.0;
uniform float thick = 0.09;
uniform float move = 1.0;
uniform float cell = 5.0;
uniform float far_m = 45.0;
uniform vec3 hero;
varying vec3 tone;
varying float beat;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float ground(vec2 p) {
	vec2 g = p * 2.0;
	ivec2 i = ivec2(floor(g));
	vec2 f = fract(g);
	ivec2 m = textureSize(heights, 0) - 1;
	return mix(mix(texelFetch(heights, clamp(i, ivec2(0), m), 0).r, texelFetch(heights, clamp(i + ivec2(1, 0), ivec2(0), m), 0).r, f.x),
		mix(texelFetch(heights, clamp(i + ivec2(0, 1), ivec2(0), m), 0).r, texelFetch(heights, clamp(i + ivec2(1, 1), ivec2(0), m), 0).r, f.x), f.y);
}
// ось щупальца на доле t, от корня
vec3 spine(float t, float h, float r1, float r2, vec2 lean) {
	float w = TIME * move * (0.5 + 0.5 * r2);
	float c = t * t;
	vec2 s = vec2(sin(t * 5.0 - w * 1.7 + r1 * 40.0), cos(t * 4.0 - w * 1.3 + r2 * 40.0)) * 0.22 * t;
	// кончик загибается крючком
	return vec3(lean.x * c, t * (1.0 - 0.45 * c * r2), lean.y * c) * h + vec3(s.x, 0.0, s.y) * h;
}

void vertex() {
	vec2 id = floor(hero.xz / cell) + VERTEX.xz;
	float r1 = hash(id);
	float r2 = hash(id + 51.3);
	float r3 = hash(id + 117.9);
	vec2 p = (id + 0.1 + 0.8 * vec2(r2, r3)) * cell;
	vec4 d = dread_at(p);
	float grow = step(r1, amount) * smoothstep(0.25, 0.9, max(d.x, d.y)) * d.w * (1.0 - smoothstep(far_m * 0.8, far_m, distance(hero.xz, p)));
	grow *= step(0.5, p.x) * step(0.5, p.y) * step(p.x, map_m - 0.5) * step(p.y, map_m - 0.5);
	grow *= step(textureLod(no_grass, (p + 0.25) / road_px.x, 0.0).r, 0.02) * step(textureLod(roads, (p + 0.25) / road_px.x, 0.0).r, 0.4);
	float y = ground(p);
	grow *= step(sand_y, y);
	VERTEX = vec3(0.0);
	NORMAL = vec3(0.0, 1.0, 0.0);
	tone = vec3(0.0);
	beat = 0.0;
	if (grow > 0.02) {
		float t = COLOR.r;
		float h = tall * (0.45 + 0.8 * r3) * grow;
		vec2 away = p - hero.xz;
		float hd = length(away);
		// к герою тянутся, но вплотную расступаются
		vec2 lean = vec2(cos(r2 * 6.28), sin(r2 * 6.28)) * 0.5 - away / max(hd, 0.1) * 0.5 * smoothstep(9.0, 3.0, hd) + away / max(hd, 0.1) * 1.6 * smoothstep(1.6, 0.6, hd);
		vec3 a = spine(t, h, r1, r2, lean);
		vec3 up = normalize(spine(t + 0.04, h, r1, r2, lean) - a + vec3(0.0, 0.0001, 0.0));
		vec3 sx = normalize(cross(up, vec3(0.31, 0.12, 0.94)));
		vec3 sz = cross(sx, up);
		vec3 n = sx * cos(UV.x) + sz * sin(UV.x);
		float b = dread_beat(p);
		float w = thick * (0.7 + 0.6 * r2) * (1.0 - 0.88 * pow(t, 0.8)) * (1.0 + 1.6 * exp(-t * 14.0)) * (1.0 + 0.14 * sin(t * 34.0) + 0.12 * b) * sqrt(grow);
		vec3 at = vec3(p.x, y - 0.08, p.y) + a + n * w;
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		tone = mix(mix(dread_deep.rgb, dread_skin.rgb, 0.55 + 0.3 * sin(t * 34.0)), dread_vein.rgb * 1.4, smoothstep(0.35, 0.05, d.x));
		tone = mix(tone, dread_skin.rgb * 1.5, smoothstep(0.75, 1.0, t) * 0.7);
		beat = b * dread_vein.a * 0.15 * t;
	}
}

void fragment() {
	ALBEDO = tone;
	EMISSION = tone * beat;
	ROUGHNESS = 1.0 - 0.6 * dread_skin.a;
	SPECULAR = 0.45 * dread_skin.a;
}
