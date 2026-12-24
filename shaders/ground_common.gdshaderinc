// Общее для гладкой земли (ground_smooth.gdshader) и травинок (ground_blades.gdshader): одинаковый цвет луга.
uniform sampler2D biome_a : source_color, filter_linear, repeat_disable;  // цвет травы биома, a — сколько травы
uniform sampler2D biome_b : source_color, filter_linear, repeat_disable;  // цвет скал, a — цветы
uniform sampler2D roads : filter_linear, repeat_disable;                  // 1 — дорога
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform float map_m = 640.0;      // сторона карты, м
uniform vec2 road_px;             // сдвиг на полпикселя и масштаб карты дорог
uniform float sand_y = -2.0;      // ниже — пляж
uniform vec3 dry_color : source_color;
uniform float dry_amount = 0.4;
uniform float dry_size = 45.0;
uniform float rock_cos = 0.8;     // наклон, с которого начинается камень (косинус)

float road_at(vec2 p) {
	float n = texture(noise_t, p / 7.0).r - 0.5;
	return smoothstep(0.35, 0.65, texture(roads, (p + 0.25) / road_px.x).r + n * 0.35);
}
float sand_at(float y, vec2 p) {
	return 1.0 - smoothstep(-0.12, 0.18, y - sand_y + (texture(noise_t, p / 11.0).r - 0.5) * 0.5);
}
vec3 meadow(vec2 p, vec3 base) {
	float n = texture(noise_t, p / dry_size / 4.0).r * 0.7 + texture(noise_t, p / dry_size * 1.7).r * 0.3;
	base = mix(base, dry_color, smoothstep(0.42, 0.75, n) * dry_amount);
	return base * (0.86 + 0.28 * texture(noise_t, p.yx / 23.0).r);
}
