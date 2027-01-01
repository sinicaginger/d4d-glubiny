shader_type spatial;
// Сами витражи: изнутри днём горят от неба, снаружи вечером и ночью — от свечей. UV — место на sprites/chapel/glass.png.
render_mode cull_disabled, specular_disabled, shadows_disabled, skip_vertex_transform;
#include "res://shaders/blight.gdshaderinc"
#include "res://shaders/chapel_far.gdshaderinc"
uniform sampler2D glass : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float glow = 0.0;
uniform float shine = 1.0;
varying vec3 wpos;
varying float up;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = VERTEX.y;
	VERTEX = ch_pull((VIEW_MATRIX * vec4(wpos, 1.0)).xyz, IN_SHADOW_PASS);
	NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	bool outside = dot(NORMAL, VIEW) > 0.0;      // нормаль смотрит наружу
	vec3 c = texture(glass, UV).rgb;
	vec2 m = wpos.xz + wpos.yy;
	float g = fract((m.x * 0.35 + m.y * 0.22) + 0.3);
	float glint = smoothstep(0.30, 0.32, g) * (1.0 - smoothstep(0.50, 0.52, g)) * (1.0 - glow);
	ALBEDO = vec3(0.0);
	vec3 e = outside ? c * mix(vec3(0.72), vec3(4.6, 3.8, 3.0), glow) + glint * 0.055 * vec3(0.7, 0.85, 1.0) : c * mix(1.5, 0.35, glow);
	EMISSION = blighted(e * shine, wpos.xz);
	ROUGHNESS = 1.0;
	FOG = ch_fog(wpos, CAMERA_POSITION_WORLD, up);
}
