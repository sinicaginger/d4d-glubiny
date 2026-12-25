shader_type spatial;
// Реалистичные дома и постройки (scripts/common/real_build.gd). UV — метры по поверхности, поэтому рисунок везде одного размера.
// COLOR — цвет, a — свечение (огонь, магия)
render_mode cull_disabled;
#include "res://shaders/texture_lay.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 mean = vec3(0.214);
uniform float size = 1.6;
uniform vec4 lay = vec4(1.0, 0.0, 0.0, 0.0);   // поворот и сдвиг картинки (texture_lay.gdshaderinc)
uniform float stretch = 1.0;
uniform float own_color = 0.0;
uniform float relief = 1.0;
uniform float shine = 0.0;

void fragment() {
	vec2 uv = lay_at(UV / size, lay, stretch);
	vec3 c = texture(tex, uv).rgb;
	// крупные пятна: стена не выглядит плиткой из одной картинки
	float big = dot(texture(tex, uv.yx * 0.173 + 0.31).rgb, vec3(0.333)) / max(dot(mean, vec3(0.333)), 0.01);
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(base * c / mean, c, own_color) * mix(1.0, big, 0.22);
	vec3 nm = texture(nrm, uv).rgb;
	nm.xy = lay_bump(nm.xy * 2.0 - 1.0, lay * vec4(1.0, -1.0, 1.0, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = relief;
	EMISSION = base * COLOR.a * 2.2;
	ROUGHNESS = mix(0.88, 0.12, shine);
	SPECULAR = mix(0.25, 0.6, shine);
}
