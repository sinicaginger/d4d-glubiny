// Смешивание четырёх текстур по весам в вершинных цветах (vertex color splat).
// Веса считает GridTerrain: r = тёмная трава, g = земля/дорога,
// b = камень, a = трава. Границы пятен получаются плавными и не совпадают
// с клетками сетки, поэтому рельеф не читается как квадраты.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_grass : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_grass_dark : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_dirt : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_stone : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
// Крупная "макро"-текстура, чтобы убрать повторы рисунка на дальних планах.
uniform sampler2D tex_macro : source_color, filter_linear, repeat_enable;
uniform float macro_scale = 0.06;
uniform float macro_strength : hint_range(0.0, 0.5) = 0.14;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.95;
uniform float specular_value : hint_range(0.0, 1.0) = 0.1;

void fragment() {
	vec4 w = max(COLOR, vec4(0.0));
	float total = w.r + w.g + w.b + w.a;
	if (total < 0.0001) {
		w = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		w /= total;
	}

	vec3 c = texture(tex_grass_dark, UV).rgb * w.r
		+ texture(tex_dirt, UV).rgb * w.g
		+ texture(tex_stone, UV).rgb * w.b
		+ texture(tex_grass, UV).rgb * w.a;

	float macro = texture(tex_macro, UV * macro_scale).r;
	ALBEDO = c * (1.0 + (macro - 0.5) * macro_strength * 2.0);
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
}
