shader_type spatial;
// ВОДА НАДМИРА: озёра и океан — одна плоскость. Вид воды — water_common.gdshaderinc, настройки — config/water.tres.
render_mode blend_mix, depth_draw_opaque, cull_back;
#include "res://shaders/water_common.gdshaderinc"
#include "res://shaders/blight.gdshaderinc"
uniform sampler2D ground : filter_linear, repeat_disable;     // высота земли
uniform sampler2D sea_map : filter_linear, repeat_disable;    // океан (1) или озеро (0)
uniform bool has_sea = false;     // за краем карты — океан, иначе озёрная вода
uniform float map_m = 640.0;
uniform float level = -2.5;
uniform float bottom = -8.5;      // дно за краем карты
uniform vec3 lake_shallow : source_color;
uniform vec3 lake_deep : source_color;
uniform vec3 sea_shallow : source_color;
uniform vec3 sea_deep : source_color;
uniform float haze = 0.7;
uniform vec4 fog_col : source_color = vec4(0.4, 0.6, 1.0, 1.0);
uniform vec4 fog_par = vec4(10.0, 350.0, 0.66, 1.0);   // начало, конец, кривая, густота
uniform float fog_energy = 1.0;
uniform vec2 fog_low = vec2(0.0);   // туман в низинах: до какой высоты, густота
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wp.xz / map_m;
	vec2 out_v = max(abs(uv - 0.5) - 0.5, vec2(0.0)) * map_m;
	float out_m = clamp(max(out_v.x, out_v.y) / 10.0, 0.0, 1.0);
	vec2 gp = (wp.xz + 0.25) / map_m;
	float g = texture(ground, gp).r;
	float depth = level - mix(g, bottom, out_m);
	float steep = length(vec2(texture(ground, gp + vec2(2.0 / map_m, 0.0)).r, texture(ground, gp + vec2(0.0, 2.0 / map_m)).r) - g) * 0.5;
	float sea = has_sea ? max(texture(sea_map, uv).r, step(0.0001, out_m)) : 0.0;
	Water w = water_at(wp, depth, steep, sea, mix(lake_shallow, sea_shallow, sea), mix(lake_deep, sea_deep, sea), CAMERA_POSITION_WORLD);
	float dk = dread.x > 0.0 ? dread_k(wp.xz) * dread_water.a : 0.0;
	ALBEDO = mix(w.color, dread_water.rgb * (0.6 + 0.8 * dot(w.color, vec3(0.333))), dk);
	ALPHA = mix(w.alpha, max(w.alpha, 0.9 * step(0.02, w.alpha)), dk);
	NORMAL = normalize((VIEW_MATRIX * vec4(w.normal, 0.0)).xyz);
	ROUGHNESS = w.rough;
	SPECULAR = w.spec;
	// дымка своя: общая при густоте больше 1 вычитает солнечный блик, и у горизонта выходит тёмное пятно.
	// Озёра тают в ней, как всё вокруг, океан — не до конца
	float far = distance(CAMERA_POSITION_WORLD, wp);
	float f = clamp(pow(smoothstep(fog_par.x, fog_par.y, far), fog_par.z) * fog_par.w, 0.0, 1.0);
	FOG = vec4(fog_col.rgb * fog_energy, max(f * mix(1.0, haze, sea), 1.0 - exp(min(0.0, (wp.y - fog_low.x) * fog_low.y))));
}
