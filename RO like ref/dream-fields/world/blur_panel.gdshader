shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur_amount : hint_range(0.0, 10.0) = 3.0;
uniform vec4 tint_color : source_color = vec4(0.0, 0.0, 0.0, 0.3);

uniform vec4 border_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float border_width : hint_range(0.0, 20.0) = 2.0;
uniform float corner_radius : hint_range(0.0, 100.0) = 12.0;

uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.0, 0.5);
uniform float shadow_size : hint_range(0.0, 50.0) = 8.0;
uniform vec2 shadow_offset = vec2(0.0, 4.0);
uniform float shadow_margin : hint_range(0.0, 100.0) = 16.0;

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void fragment() {
	// Реальный размер узла в пикселях, вычисленный из производных UV по экрану.
	// Не приходит извне — не может рассинхронизироваться, шариться между
	// материалами или отставать от layout. Всегда точен на любом ресайзе.
	vec2 rect_size = 1.0 / max(fwidth(UV), vec2(0.0001));

	vec2 px = UV * rect_size;
	vec2 p = px - rect_size * 0.5;

	vec2 half_size = max(rect_size * 0.5 - vec2(shadow_margin), vec2(0.0));
	float r = min(corner_radius, min(half_size.x, half_size.y));

	// --- Блюр фона ---
	vec2 screen_pixel_size = SCREEN_PIXEL_SIZE;
	float lod = blur_amount * 0.5;
	vec2 offset = screen_pixel_size * blur_amount * 1.5;
	vec4 sum = vec4(0.0);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(-offset.x, -offset.y), lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(0.0, -offset.y), lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(offset.x, -offset.y), lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(-offset.x, 0.0), lod);
	sum += textureLod(screen_texture, SCREEN_UV, lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(offset.x, 0.0), lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(-offset.x, offset.y), lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(0.0, offset.y), lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(offset.x, offset.y), lod);
	vec4 blurred_bg = sum / 9.0;
	vec4 glass = mix(blurred_bg, vec4(tint_color.rgb, 1.0), tint_color.a);

	// --- Тень ---
	float sd_shadow = sd_rounded_box(p - shadow_offset, half_size, r);
	float shadow_alpha = (1.0 - smoothstep(-shadow_size, shadow_size, sd_shadow)) * shadow_color.a;
	vec4 result = vec4(shadow_color.rgb, shadow_alpha);

	// --- Обводка + скруглённое стекло ---
	float sd_outer = sd_rounded_box(p, half_size, r);
	float sd_inner = sd_rounded_box(p, half_size - vec2(border_width), max(r - border_width, 0.0));

	float aa_outer = max(fwidth(sd_outer), 0.001);
	float aa_inner = max(fwidth(sd_inner), 0.001);
	float outer_mask = 1.0 - smoothstep(0.0, aa_outer, sd_outer);
	float inner_mask = 1.0 - smoothstep(0.0, aa_inner, sd_inner);

	vec4 panel = mix(border_color, glass, inner_mask);
	result = mix(result, panel, outer_mask);

	COLOR = result;
}

//shader_type canvas_item;
//
//uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
//uniform float blur_amount : hint_range(0.0, 10.0) = 3.0;
//uniform vec4 tint_color : source_color = vec4(0.0, 0.0, 0.0, 0.3); // Тонирование стекла
//
//void fragment() {
	//vec2 screen_pixel_size = SCREEN_PIXEL_SIZE;
	//vec4 sum = vec4(0.0);
	//
	//// Честный 9-точечный разнос (Gaussian/Box Approximation)
	//float lod = blur_amount * 0.5;
	//vec2 offset = screen_pixel_size * blur_amount * 1.5;
	//
	//sum += textureLod(screen_texture, SCREEN_UV + vec2(-offset.x, -offset.y), lod);
	//sum += textureLod(screen_texture, SCREEN_UV + vec2(0.0, -offset.y), lod);
	//sum += textureLod(screen_texture, SCREEN_UV + vec2(offset.x, -offset.y), lod);
	//
	//sum += textureLod(screen_texture, SCREEN_UV + vec2(-offset.x, 0.0), lod);
	//sum += textureLod(screen_texture, SCREEN_UV, lod);
	//sum += textureLod(screen_texture, SCREEN_UV + vec2(offset.x, 0.0), lod);
	//
	//sum += textureLod(screen_texture, SCREEN_UV + vec2(-offset.x, offset.y), lod);
	//sum += textureLod(screen_texture, SCREEN_UV + vec2(0.0, offset.y), lod);
	//sum += textureLod(screen_texture, SCREEN_UV + vec2(offset.x, offset.y), lod);
	//
	//vec4 blurred_bg = sum / 9.0;
	//
	//// Накладываем легкое полупрозрачное тонирование
	//COLOR = mix(blurred_bg, vec4(tint_color.rgb, 1.0), tint_color.a);
//}