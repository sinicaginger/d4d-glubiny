// Буквы, кнопки и всё нарисованное в окнах. Картинки (иконки вещей) не трогает: у них своя текстура, не шрифт и не сплошной цвет.
shader_type canvas_item;
#include "res://scenes/ui/light.gdshaderinc"
uniform bool everything = false;   // и картинки тоже: галочки, стрелки списков, ползунки

varying flat float pic;

void vertex() {
	vec2 s = 1.0 / TEXTURE_PIXEL_SIZE;
	pic = s.x > 8.5 && s.x < 250.0 ? 1.0 : 0.0;
}

void fragment() {
	if (everything || pic < 0.5) {
		vec4 was = COLOR;
		COLOR = light_flip(was);
		if (pic < 0.5 && !air && dark_paper()) {   // чёрная обводка букв на чёрном стекле только утяжеляет
			COLOR.a *= mix(0.3, 1.0, smoothstep(0.2, 0.5, max(was.r, max(was.g, was.b))));
		}
		if (everything && !air && pic > 0.5) {   // тёмная дорожка выключателя на светлом окне пропала бы
			COLOR.rgb = mix(COLOR.rgb, ink.rgb, 0.3 * (1.0 - smoothstep(0.2, 0.5, dot(was.rgb, vec3(0.333)))));
		}
	}
}
