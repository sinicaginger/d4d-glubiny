// То же, что light_panel, но под окном мир размыт (game_config ui_glass). Держать одинаковыми.
// Пурпурный (1,0,1) — свечение вокруг окна, его ставит ui_look.gd тенью StyleBox.
shader_type canvas_item;
#include "res://scenes/ui/light.gdshaderinc"
uniform float solid = 0.9;
uniform bool rim = true;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur_amount : hint_range(0.0, 10.0) = 4.0;

void fragment() {
	vec4 c = COLOR;
	if (c.r > 0.9 && c.g < 0.35 && c.b > 0.9) {
		COLOR = air ? vec4(0.0) : vec4(glow_color(), c.a * (dark_paper() ? 0.35 : 1.0));
	} else if (air) {
		float y = dot(c.rgb, vec3(0.333));
		COLOR = y > 0.6 ? vec4(air_ink.rgb, c.a * 0.3) : vec4(air_shadow.rgb, c.a * 0.55);
	} else {
		float y = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		float chroma = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
		vec4 f = light_flip(c);
		if (y < 0.4 && chroma < 0.25) {
			// фон: плотность задаёт настройка, сглаженный край остаётся сглаженным
			f.a = solid * smoothstep(0.0, 0.3, c.a);
			f.rgb = mix(paper.rgb, gold.rgb, clamp((chroma - 0.06) * 1.2, 0.0, 0.25));
		} else if (rim && chroma < 0.2 && c.a > 0.3) {
			f = vec4(mix(paper.rgb, vec3(1.0), 0.8), c.a * (dark_paper() ? 0.45 : 1.0));
		}
		COLOR = f;
	}
	float lod = blur_amount * 0.5;
	vec2 o = SCREEN_PIXEL_SIZE * blur_amount * 1.5;
	vec3 bg = textureLod(screen_texture, SCREEN_UV, lod).rgb * 0.36;
	bg += textureLod(screen_texture, SCREEN_UV + vec2(-o.x, -o.y), lod).rgb * 0.16;
	bg += textureLod(screen_texture, SCREEN_UV + vec2(o.x, -o.y), lod).rgb * 0.16;
	bg += textureLod(screen_texture, SCREEN_UV + vec2(-o.x, o.y), lod).rgb * 0.16;
	bg += textureLod(screen_texture, SCREEN_UV + o, lod).rgb * 0.16;
	// свечение размывать незачем; у фона и рамки размытое видно там, где нет своего цвета
	if (!(c.r > 0.9 && c.g < 0.35 && c.b > 0.9)) {
		COLOR = vec4(mix(bg, COLOR.rgb, COLOR.a), clamp(c.a * 8.0, 0.0, 1.0));
	}
}
