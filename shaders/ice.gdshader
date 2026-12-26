shader_type spatial;
// Лёд снегов: кристаллы Ледяной короны, льдины, кристаллы в её залах. Непрозрачный, глубина нарисована: трещины и свет лежат под поверхностью.
// COLOR.r — тон грани, COLOR.g — затемнение прохода (1 — нет), COLOR.b — где 0 — низ, 1 — остриё; вдали силуэт в дымке не тонет.
render_mode fog_disabled, cull_back;
#include "res://shaders/far_haze.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.10, 0.30, 0.62);
uniform vec3 light_ice : source_color = vec3(0.70, 0.90, 1.0);
uniform vec3 snow : source_color = vec3(0.93, 0.96, 1.0);
uniform vec3 core : source_color = vec3(0.35, 0.80, 1.0);   // свет изнутри
uniform float shine = 0.25;       // сколько света изнутри
uniform float snowy = 1.0;        // снег на пологом
uniform float seen = 0.35;        // сколько силуэта остаётся в самой густой дымке
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
varying vec3 wn;

float n3(vec3 p, vec3 w) {
	return texture(noise, p.yz).r * w.x + texture(noise, p.xz).r * w.y + texture(noise, p.xy).r * w.z;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 w = abs(wn) / (abs(wn.x) + abs(wn.y) + abs(wn.z));
	vec3 eye = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 into = refract(eye, wn, 0.76);
	// трещины на двух глубинах: внутренние едут при взгляде сбоку
	vec3 long_y = vec3(1.0, 0.3, 1.0);   // прожилки тянутся вдоль кристалла
	float a = n3(wp * 0.045 * long_y, w);
	float b = n3((wp + into * 0.9) * 0.06 * long_y, w);
	float c = n3((wp + into * 2.2) * 0.022 * long_y + 0.37, w);
	float crack = smoothstep(0.016, 0.0, abs(b - 0.5)) * 0.16 + smoothstep(0.010, 0.0, abs(c - 0.52)) * 0.4;
	float rim = pow(1.0 - clamp(dot(-eye, wn), 0.0, 1.0), 2.5);
	float k = clamp(COLOR.b * 0.55 + (COLOR.r - 0.5) * 0.95 + (a - 0.5) * 0.7 + 0.08 + rim * 0.6, 0.0, 1.0);
	vec3 col = mix(deep, light_ice, k) + crack * 0.35;
	float sn = snowy * smoothstep(0.45, 0.75, wn.y + (a - 0.5) * 0.5);
	col = mix(col, snow, sn);
	vec4 h = far_haze(wp, CAMERA_POSITION_WORLD);
	float f = min(h.a, 1.0 - seen * smoothstep(0.1, 0.5, COLOR.b));
	ALBEDO = col * COLOR.g * (1.0 - f);
	EMISSION = core * shine * (0.15 + 0.85 * pow(1.0 - k, 1.5) + crack * 0.7) * (1.0 - sn) * COLOR.g * (1.0 - f) + h.rgb * f;
	ROUGHNESS = mix(0.12 + a * 0.25, 0.9, max(sn, f));
	SPECULAR = 0.6 * (1.0 - f);
}
