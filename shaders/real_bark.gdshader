shader_type spatial;
// Кора реалистичных деревьев. COLOR — цвет породы, a — затенение; UV в метрах
#include "res://shaders/blight.gdshaderinc"
varying vec2 bl_xz;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float size = 1.6;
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
	vec2 uv = UV / size;
	vec3 c = texture(tex, uv).rgb;
	ALBEDO = mix(pow(COLOR.rgb, vec3(2.2)) * c / 0.214, c, own_color) * COLOR.a;
	ALBEDO = blighted(ALBEDO, bl_xz);
	NORMAL_MAP = texture(nrm, uv).rgb;
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
