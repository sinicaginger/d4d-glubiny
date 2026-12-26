shader_type canvas_item;

// Лёгкое сглаживание пиксель-арта — чуть размывает жёсткие рёбра пикселей,
// но не как filter_linear — пиксели остаются читаемыми
uniform float blur_strength : hint_range(0.0, 2.0) = 0.5;

void fragment() {
	// Базовый текстурный выбор
	vec4 col = texture(TEXTURE, UV);

	// 1-tap blur — сглаживание краёв пикселей
	// textureSize(TEXTURE, 0) — размер текстуры в пикселях (ivec2)
	ivec2 tex_size = textureSize(TEXTURE, 0);
	vec2 pixel_size = vec2(tex_size) > ivec2(0) ? 1.0 / vec2(tex_size) : vec2(0.0);
	float d = blur_strength * pixel_size.x;


0.0)) * 0.5;
	col += texture(TEXTURE, UV - vec2(d, 0.0)) * 0.5;
	col /= 2.0;

	COLOR = col;
}
