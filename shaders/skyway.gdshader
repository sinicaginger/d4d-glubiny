shader_type spatial;
// ХАЙВЕЙ НА СТОЛБАХ: полотно с разметкой и трещинами (deck) и бетон опор. Настройки — config/skyway.tres, сетка — 07j_skyway.gd.
// UV — метры: x поперёк от середины, y вдоль. UV2.x — половина ширины здесь, UV2.y — насколько разрушено
#include "res://shaders/blight.gdshaderinc"
#include "res://shaders/texture_lay.gdshaderinc"
uniform bool deck = true;
uniform sampler2D road_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform float road_size = 5.0;
uniform vec4 lay = vec4(1.0, 0.0, 0.0, 0.0);   // поворот и сдвиг картинки (texture_lay.gdshaderinc)
uniform float stretch = 1.0;
uniform float own = 0.4;
uniform vec3 road_color : source_color = vec3(0.4);
uniform vec3 concrete : source_color = vec3(0.58);
uniform vec3 line_color : source_color = vec3(0.85);
uniform vec3 middle_color : source_color = vec3(0.88, 0.66, 0.2);
uniform float lane = 3.7;
uniform float lines = 0.8;
uniform float cracks = 0.45;
uniform bool marks = true;
uniform float cube = 0.0;   // земля из кубиков: рисунок тоже крупными клетками, м
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

float band(float d, float w, float px) {
	return (1.0 - smoothstep(w, w + 0.02 + px, d)) * w / (w + px * 0.5);
}

void fragment() {
	vec2 uv = UV;
	vec3 q = wp;
	if (cube > 0.0) {
		uv = (floor(uv / cube) + 0.5) * cube;
		q = (floor(q / cube + 0.001) + 0.5) * cube;
	}
	vec3 col;
	if (deck) {
		float px = max(length(dFdx(UV)), length(dFdy(UV)));
		vec2 p = q.xz;
		vec3 t = textureGrad(road_tex, lay_at(p, lay, stretch) / road_size, lay_dir(dFdx(wp.xz), lay, stretch) / road_size, lay_dir(dFdy(wp.xz), lay, stretch) / road_size).rgb;
		vec3 mean = textureLod(road_tex, vec2(0.5), 12.0).rgb;
		col = mix(road_color * t / max(mean, vec3(0.01)), t, own);
		float worn = texture(noise_t, p / 1.7).r;
		float broken = clamp(cracks + UV2.y * 0.6, 0.0, 1.0);
		col *= 1.0 + 0.5 * broken * (texture(noise_t, p / 27.0).r - 0.5);
		float c1 = abs(texture(noise_t, p / 17.0).r - 0.5 + (worn - 0.5) * 0.05);
		float c2 = abs(texture(noise_t, p.yx / 7.0 + 0.3).r - 0.47);
		float ck = (1.0 - smoothstep(0.0, 0.012 + px * 0.05, c1)) + (1.0 - smoothstep(0.0, 0.014 + px * 0.05, c2)) * smoothstep(0.62 - UV2.y * 0.3, 0.75 - UV2.y * 0.3, texture(noise_t, p / 31.0).r);
		col *= 1.0 - 0.7 * min(ck, 1.0) * broken / (1.0 + px * 6.0);
		// швы между плитами
		col *= 1.0 - 0.35 * band(abs(fract(uv.y / 12.0 + 0.5) - 0.5) * 12.0, 0.05, px);
		float side = UV2.x - abs(uv.x);
		float keep = lines * smoothstep(0.62 - lines * 0.6, 0.78 - lines * 0.6, worn) * (1.0 - UV2.y * 0.6);
		if (marks) {
			float k = abs(uv.x) / lane;
			float dash = step(0.5, fract(uv.y / 12.0));
			float l = band(abs(fract(k + 0.5) - 0.5) * lane, 0.08, px) * dash * step(0.6, k) * step(2.2, side);
			col = mix(col, line_color, l * keep);
			col = mix(col, middle_color, band(abs(abs(uv.x) - 0.22), 0.08, px) * keep);
		}
		col = mix(col, line_color, band(abs(side - 1.0), 0.09, px) * keep);
	} else {
		// бетон: потёки сверху вниз, пятна
		vec2 a = abs(wn.x) > abs(wn.z) ? q.zy : q.xy;
		if (abs(wn.y) > 0.7) {
			a = q.xz;
		}
		float n = texture(noise_t, a / 9.0).r;
		float drip = texture(noise_t, vec2(a.x / 3.0, a.y / 40.0)).r;
		col = concrete * (0.72 + 0.4 * n) * (0.8 + 0.35 * drip) * (1.0 - UV2.y * 0.2);
		col *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.05, abs(fract(a.y / 3.0) - 0.5) * 3.0)) * step(abs(wn.y), 0.7);
	}
	ALBEDO = blighted(col, wp.xz);
	ROUGHNESS = 0.94;
	SPECULAR = 0.2;
}
