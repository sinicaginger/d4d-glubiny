shader_type spatial;
// Кора реалистичных деревьев. COLOR — цвет породы, a — затенение; UV в метрах
#include "res://shaders/blight.gdshaderinc"
#include "res://shaders/texture_lay.gdshaderinc"
varying vec2 bl_xz;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float size = 1.6;
uniform vec4 lay = vec4(1.0, 0.0, 0.0, 0.0);   // поворот и сдвиг картинки (texture_lay.gdshaderinc)
uniform float stretch = 1.0;
uniform float own_color = 0.0;
uniform float relief = 1.0;
uniform float wind = 0.5;
uniform float wind_speed = 1.0;

void vertex() {
	bl_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	// качается вместе с листвой (те же числа, что в real_leaf)
	vec3 org = MODEL_MATRIX[3].xyz;
	float t = TIME * wind_speed;
	float ph = org.x * 0.13 + org.z * 0.17;
	float up = max(VERTEX.y, 0.0) * 0.1;
	vec3 o = vec3(sin(t * 0.9 + ph), 0.0, cos(t * 0.7 + ph * 1.3)) * 0.16 * wind * up * sqrt(up);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(o, 0.0)).xyz;
}

void fragment() {
	vec4 l = lay_wall(lay, 1.0);
	vec2 uv = lay_at(UV / size, l, stretch);
	vec3 c = texture(tex, uv).rgb;
	ALBEDO = mix(pow(COLOR.rgb, vec3(2.2)) * c / 0.214, c, own_color) * COLOR.a;
	ALBEDO = blighted(ALBEDO, bl_xz);
	vec3 nm = texture(nrm, uv).rgb;
	nm.xy = lay_bump(nm.xy * 2.0 - 1.0, l * vec4(1.0, -1.0, 1.0, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
