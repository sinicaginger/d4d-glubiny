// Общее для гладкой земли (ground_smooth.gdshader) и травинок (ground_blades.gdshader): одинаковый цвет луга.
#include "res://shaders/blight.gdshaderinc"
uniform sampler2D biome_a : source_color, filter_linear, repeat_disable;  // цвет травы биома, a — сколько травы
uniform sampler2D biome_b : source_color, filter_linear, repeat_disable;  // цвет скал, a — цветы
uniform sampler2D roads : filter_linear, repeat_disable;                  // дороги, см. ниже
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform float map_m = 640.0;      // сторона карты, м
uniform vec2 road_px;             // x — сторона карты дорог, м
uniform float sand_y = -2.0;      // ниже — пляж
uniform float sand_edge_rough = 0.5;
uniform float sand_edge_size = 11.0;
uniform float sand_edge_soft = 0.3;
uniform vec3 dry_color : source_color;
uniform float dry_amount = 0.4;
uniform float dry_size = 45.0;
uniform float spots = 0.28;
uniform float spots_size = 23.0;
uniform vec3 grass_tint : source_color = vec3(1.0);
uniform float rock_cos_sand = 0.8;   // то же в песках: там камень проступает и между глыбами, с мягким рваным краем
uniform float rock_cos = 0.8;     // наклон, с которого начинается камень (косинус)

// Дороги (07i_roads.gd, виды — config/roads). Карта roads: r — до края (128 — сам край, больше — внутри), g — вид, b — до середины (128 — середина); 1/32 м; a — штрихи разметки
uniform vec4 road_edge_par[16];   // x — размытость края, y — неровность края, м; z — трава посередине, w — заросла
uniform vec4 road_rut_par[16];    // x — сила колей, y — до середины колеи, м; z — ширина колеи, м; w — метров на картинку

int road_kind(vec2 p) {
	ivec2 s = textureSize(roads, 0);
	return int(texelFetch(roads, clamp(ivec2(p * 2.0 + 0.5), ivec2(0), s - 1), 0).g * 255.0 + 0.5);
}
// сколько здесь голой дороги (0..1). n1, n2 — крупный и мелкий шум −0.5..0.5; rut — насколько это колея
float road_bare(vec2 p, int kind, float n1, float n2, out float rut) {
	vec4 m = textureLod(roads, (p + 0.25) / road_px.x, 0.0);
	rut = 0.0;
	if (m.r < 0.1) {
		return 0.0;
	}
	vec4 e = road_edge_par[kind];
	vec4 r = road_rut_par[kind];
	float side = (m.r * 255.0 - 128.0) / 32.0;
	float mid = abs(m.b * 255.0 / 32.0 - 4.0) + n1 * 0.35;
	float s = max(e.x * 0.5, 0.03);
	float bare = smoothstep(-s, s, side + (n1 + n2 * 0.6) * e.y * 2.0);
	float hw = r.z * 0.5;
	float in_rut = 1.0 - smoothstep(hw * 0.6, hw + 0.12, abs(mid - r.y));
	rut = in_rut * r.x * bare;
	float keep = in_rut * step(0.01, r.x);   // по колеям ездят: трава там не растёт
	float middle = e.z * (1.0 - smoothstep(r.y - hw - 0.3, r.y - hw + 0.05, mid)) * smoothstep(-0.22, 0.12, n2 + n1 * 0.5 + e.z * 0.3 - 0.2);
	float wild = smoothstep(0.78 - e.w * 0.9, 0.88 - e.w * 0.9, n1 + n2 * 0.5 + 0.5 - 0.12) * step(0.01, e.w);
	return bare * (1.0 - max(middle, wild) * (1.0 - keep));
}
float sand_at(float y, vec2 p) {
	float s = max(sand_edge_soft, 0.01) * 0.5;
	return 1.0 - smoothstep(0.03 - s, 0.03 + s, y - sand_y + (texture(noise_t, p / max(sand_edge_size, 0.5)).r - 0.5) * sand_edge_rough);
}
uniform vec4 fields;              // поля в кратере у старта (07f6b_valley.gd): угол и сторона картинки, м; w — сила
uniform sampler2D field_map : source_color, filter_linear, repeat_disable;

vec3 meadow(vec2 p, vec3 base) {
	float n = texture(noise_t, p / dry_size / 4.0).r * 0.7 + texture(noise_t, p / dry_size * 1.7).r * 0.3;
	base = mix(base, dry_color, smoothstep(0.42, 0.75, n) * dry_amount) * grass_tint;
	if (fields.w > 0.0) {
		vec4 f = textureLod(field_map, (p - fields.xy) / fields.z, 0.0);
		base = mix(base, f.rgb, f.a * fields.w);
	}
	return base * (1.0 + spots * (texture(noise_t, p.yx / spots_size).r - 0.5));
}
