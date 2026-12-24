shader_type spatial;
// ГЛАДКАЯ ЗЕМЛЯ: трава, дорога, песок и камень на склонах. Настройки — config/ground.tres.
#include "res://shaders/ground_common.gdshaderinc"
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 tex_size = vec4(2.6, 2.5, 3.0, 6.0);   // трава, дорога, песок, камень
uniform vec3 road_color : source_color;
uniform sampler2D beach : source_color, filter_linear, repeat_disable;   // цвет берега по биомам
uniform float own_color = 0.35;
uniform float rock_bumps = 1.0;
uniform float under_blades = 0.7;   // под травинками земля темнее
uniform float blade_far = 56.0;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

// рисунок картинки поверх нужного цвета: средний цвет картинки — её самый мелкий мип
vec3 tint(sampler2D t, vec3 px, vec3 col) {
	vec3 mean = max(textureLod(t, vec2(0.5), 12.0).rgb, vec3(0.01));
	return mix(col * px / mean, px, own_color);
}

void fragment() {
	vec3 n = normalize(wn);
	vec2 p = wp.xz;
	float nz = texture(noise_t, p / 5.0).r - 0.5;
	vec4 ba = texture(biome_a, p / map_m);
	vec4 bb = texture(biome_b, p / map_m);
	float rock = 1.0 - smoothstep(rock_cos - 0.07, rock_cos + 0.05, n.y + nz * 0.14);
	vec3 col = vec3(0.0);
	float rough = 0.95;
	vec3 nn = n;
	if (rock < 0.995) {
		float sand = max(sand_at(wp.y, p), 0.0);
		float bare = 1.0 - smoothstep(0.2, 0.6, ba.a + nz * 0.3);   // биом без травы: песок его цвета
		vec3 g = vec3(0.0);
		if (bare < 0.99 && sand < 0.99) {
			// два масштаба, второй повёрнут: не видно повтора картинки
			vec3 a = texture(grass_tex, p / tex_size.x).rgb;
			vec3 b = texture(grass_tex, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (tex_size.x * 2.7)).rgb;
			vec3 px = mix(a, b, clamp(0.45 + nz * 1.4, 0.0, 1.0));
			g = tint(grass_tex, px, meadow(p, ba.rgb));
			float d = distance(CAMERA_POSITION_WORLD.xz, p);
			g *= mix(under_blades, 1.0, smoothstep(0.0, blade_far, d));
		}
		if (max(bare, sand) > 0.01) {
			vec3 s = texture(sand_tex, p / tex_size.z).rgb;
			// голая земля биома (пустыня, снег): от картинки только рябь, иначе снег желтеет
			float ripple = s.g / max(textureLod(sand_tex, vec2(0.5), 12.0).g, 0.01);
			vec3 sc = mix(ba.rgb * ripple, tint(sand_tex, s, texture(beach, p / map_m).rgb), sand);
			g = mix(g, sc, max(bare, sand));
			// мокрая кромка у воды
			g *= mix(1.0, 0.72, sand * (1.0 - smoothstep(0.0, 0.35, wp.y - sand_y + 0.6)));
		}
		float road = road_at(p) * (1.0 - sand);
		if (road > 0.01) {
			g = mix(g, tint(road_tex, texture(road_tex, p / tex_size.y).rgb, road_color), road);
		}
		col = g;
	}
	if (rock > 0.005) {
		// с какой стороны класть картинку — по настоящему наклону грани: иначе на обрывах она растягивается
		vec3 w = pow(abs(normalize(cross(dFdx(wp), dFdy(wp)))), vec3(4.0));
		w /= w.x + w.y + w.z;
		vec3 q = wp / tex_size.w;
		vec3 px = texture(rock_tex, q.zy).rgb * w.x + texture(rock_tex, q.xz).rgb * w.y + texture(rock_tex, q.xy).rgb * w.z;
		// тот же камень крупнее — большие пятна на дальних скалах
		vec3 big = texture(rock_tex, vec2(q.x + q.z, q.y * 1.3) * 0.23 + 0.37).rgb;
		vec3 mean = max(textureLod(rock_tex, vec2(0.5), 12.0).rgb, vec3(0.01));
		// где-то главнее мелкий рисунок, где-то крупный: стена не выглядит обоями
		float big_k = smoothstep(0.35, 0.65, texture(noise_t, vec2(q.x + q.z, q.y) * 0.31).r);
		vec3 r = tint(rock_tex, mix(px, big, big_k * 0.75), bb.rgb) * mix(vec3(1.0), big / mean, 0.7);
		r *= 0.8 + 0.4 * texture(noise_t, vec2((q.x + q.z) * 0.06, q.y * 0.7)).r;   // слои породы
		col = mix(col, r, rock);
		rough = mix(rough, 0.88, rock);
		vec3 tx = texture(rock_normal, q.zy).xyz * 2.0 - 1.0;
		vec3 ty = texture(rock_normal, q.xz).xyz * 2.0 - 1.0;
		vec3 tz = texture(rock_normal, q.xy).xyz * 2.0 - 1.0;
		vec3 d = vec3(0.0, tx.y, tx.x) * w.x + vec3(ty.x, 0.0, ty.y) * w.y + vec3(tz.x, tz.y, 0.0) * w.z;
		nn = normalize(n + d * rock_bumps * rock);
	}
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}
