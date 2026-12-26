// Стекло для панелей: размывает то, что под панелью, и кладёт сверху цвета её StyleBox.
// Цвет фона, рамка, скругление — как обычно в теме (scenes/ui/game_theme.tres) или в StyleBox узла:
// альфа фона = насколько стекло затемнено/окрашено, рамка рисуется как есть.
// Основа — blur_panel.gdshader из «RO like ref/dream-fields».
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur_amount : hint_range(0.0, 10.0) = 3.0;   // сила размытия
uniform float solid : hint_range(1.0, 20.0) = 8.0;          // насколько быстро края становятся непрозрачными (сглаживание углов)

void fragment() {
	vec4 sb = COLOR;  // цвет StyleBox в этой точке: фон или рамка
	float lod = blur_amount * 0.5;
	vec2 o = SCREEN_PIXEL_SIZE * blur_amount * 1.5;
	vec4 sum = vec4(0.0);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(-o.x, -o.y), lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(0.0, -o.y), lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(o.x, -o.y), lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(-o.x, 0.0), lod);
	sum += textureLod(screen_texture, SCREEN_UV, lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(o.x, 0.0), lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(-o.x, o.y), lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(0.0, o.y), lod);
	sum += textureLod(screen_texture, SCREEN_UV + vec2(o.x, o.y), lod);
	vec3 bg = sum.rgb / 9.0;
	COLOR = vec4(mix(bg, sb.rgb, sb.a), clamp(sb.a * solid, 0.0, 1.0));
}
