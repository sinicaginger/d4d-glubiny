shader_type spatial;
// Реалистичные дома и постройки (scripts/common/real_build.gd). UV — метры по поверхности, поэтому рисунок везде одного размера.
// COLOR — цвет, a — свечение (огонь, магия)
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 mean = vec3(0.214);
uniform float size = 1.6;
uniform float own_color = 0.0;
uniform float relief = 1.0;
uniform float shine = 0.0;

void fragment() {
	vec2 uv = UV / size;
	vec3 c = texture(tex, uv).rgb;
	// крупные пятна: стена не выглядит плиткой из одной картинки
	float big = dot(texture(tex, uv.yx * 0.173 + 0.31).rgb, vec3(0.333)) / max(dot(mean, vec3(0.333)), 0.01);
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(base * c / mean, c, own_color) * mix(1.0, big, 0.22);
	NORMAL_MAP = texture(nrm, uv).rgb;
	NORMAL_MAP_DEPTH = relief;
	EMISSION = base * COLOR.a * 2.2;
	ROUGHNESS = mix(0.88, 0.12, shine);
	SPECULAR = mix(0.25, 0.6, shine);
}
