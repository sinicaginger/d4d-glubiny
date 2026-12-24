shader_type spatial;
// Реалистичный камень: картинка ложится с трёх сторон, сверху мох.
// COLOR — цвет камня (уже с затенением), a — сколько мха; UV и UV2.x — цвет мха
#include "res://shaders/blight.gdshaderinc"
varying vec2 bl_xz;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 mean = vec3(0.214);
uniform vec3 moss_mean = vec3(0.214);
uniform float size = 2.4;
uniform float moss_size = 1.2;
uniform float own_color = 0.0;
uniform float relief = 1.0;
varying vec3 pos;
varying vec3 nl;
varying vec3 shift;
varying mat3 nm;

void vertex() {
	bl_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	// у копий одного камня картинка сдвинута по-разному
	shift = fract(MODEL_MATRIX[3].xyz * 0.137) * 7.0;
	pos = VERTEX;
	nl = NORMAL;
	nm = MODELVIEW_NORMAL_MATRIX;
}

void fragment() {
	vec3 w = pow(abs(normalize(nl)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 q = (pos + shift) / size;
	vec3 c = texture(tex, q.zy).rgb * w.x + texture(tex, q.xz).rgb * w.y + texture(tex, q.xy).rgb * w.z;
	// вторая, крупная, картинка убирает повторы
	vec3 q2 = q * 0.31 + 0.4;
	vec3 big = texture(tex, q2.zy).rgb * w.x + texture(tex, q2.xz).rgb * w.y + texture(tex, q2.xy).rgb * w.z;
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	vec3 col = mix(base * c / mean, c, own_color) * mix(vec3(1.0), big / mean, 0.6);
	vec3 tx = texture(nrm, q.zy).xyz * 2.0 - 1.0;
	vec3 ty = texture(nrm, q.xz).xyz * 2.0 - 1.0;
	vec3 tz = texture(nrm, q.xy).xyz * 2.0 - 1.0;
	vec3 bump = vec3(0.0, tx.y, tx.x) * w.x + vec3(ty.x, 0.0, ty.y) * w.y + vec3(tz.x, tz.y, 0.0) * w.z;
	vec3 n = normalize(nl) + bump * relief * 0.8;
	// мох: на верхних гранях, край рваный по рисунку камня, гуще в выемках
	float up = smoothstep(0.15, 0.75, normalize(nl).y);
	float m = smoothstep(0.42, 0.62, COLOR.a * up * 1.25 + (0.5 - dot(c, vec3(0.333)) / dot(mean, vec3(0.333)) * 0.5) * 0.7);
	m *= step(0.01, COLOR.a);
	vec3 mc = pow(vec3(UV, UV2.x), vec3(2.2)) * texture(moss, (pos.xz + shift.xz) / moss_size).rgb / moss_mean;
	ALBEDO = mix(col, mc, m);
	ALBEDO = blighted(ALBEDO, bl_xz);
	n = mix(n, normalize(nl) + bump * 0.2, m);
	NORMAL = normalize(nm * n);
	ROUGHNESS = mix(0.85, 1.0, m);
	SPECULAR = 0.25;
}
