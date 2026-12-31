shader_type spatial;
// Листва реалистичных деревьев (scripts/common/real_mesh.gd): веточки-картинки с прозрачностью.
// COLOR — цвет породы, a — затенение; UV2.x — насколько веточку треплет ветер, UV2.y — её случайное число
render_mode cull_disabled;
#include "res://shaders/blight.gdshaderinc"
varying vec2 bl_xz;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float own_color = 0.0;
uniform float cut = 0.4;
uniform float glow = 0.35;
uniform float wind = 0.5;
uniform float flutter = 0.5;
uniform float wind_speed = 1.0;
varying vec3 nrm;

void vertex() {
	bl_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec3 org = MODEL_MATRIX[3].xyz;
	float t = TIME * wind_speed;
	float ph = org.x * 0.13 + org.z * 0.17;
	float up = max(VERTEX.y, 0.0) * 0.1;
	vec3 o = vec3(sin(t * 0.9 + ph), 0.0, cos(t * 0.7 + ph * 1.3)) * 0.16 * wind * (1.0 - dread_wave.w) * up * sqrt(up);
	float r = UV2.y * 6.2832;
	o += vec3(sin(t * 2.1 + r), sin(t * 2.7 + r * 1.7) * 0.7, cos(t * 2.4 + r * 2.3)) * 0.07 * flutter * UV2.x;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(o, 0.0)).xyz;
	nrm = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec4 c = texture(tex, UV);
	// вдали картинка расплывается и листва редела бы: чем мельче копия, тем мягче обрез
	float lod = textureQueryLod(tex, UV).x;
	// веточка, повёрнутая к нам ребром, превращалась бы в полосу — прячем
	float face = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));
	ALPHA = clamp(c.a * (1.0 + max(lod, 0.0) * 0.25), 0.0, 1.0) * smoothstep(0.04, 0.22, face);
	ALPHA_SCISSOR_THRESHOLD = cut;
	// COLOR — sRGB; серая картинка: 0.5 (в линейном виде 0.214) — ровно цвет породы
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(base * c.rgb / 0.214, c.rgb, own_color) * tint.rgb * COLOR.a;
	ALBEDO = blighted(ALBEDO, bl_xz);
	// нормаль от середины кроны, одна для обеих сторон листа
	NORMAL = normalize(nrm);
	BACKLIGHT = ALBEDO * glow;
	ROUGHNESS = 0.75;
	SPECULAR = 0.2;
}
