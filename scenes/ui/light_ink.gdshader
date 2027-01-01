// Буквы, кнопки и всё нарисованное в окнах. Картинки (иконки вещей) не трогает: у них своя текстура, не шрифт и не сплошной цвет.
shader_type canvas_item;
#include "res://scenes/ui/light.gdshaderinc"
uniform bool everything = false;   // и картинки тоже: галочки, стрелки списков, ползунки

uniform bool soft = false;         // «Воздух» внутри окна: тень у букв тоньше

varying flat float pic;
varying flat float font;

void vertex() {
	vec2 s = 1.0 / TEXTURE_PIXEL_SIZE;
	font = step(250.0, s.x);
	pic = s.x > 8.5 && s.x < 250.0 ? 1.0 : 0.0;
}

void fragment() {
	if (everything || pic < 0.5) {
		vec4 was = COLOR;
		COLOR = light_flip(was);
		if (soft && font > 0.5) {
			COLOR.a *= mix(0.5, 1.0, smoothstep(0.2, 0.62, dot(was.rgb, vec3(0.299, 0.587, 0.114))));
		}
		if (pic < 0.5 && !air && dark_paper()) {   // чёрная обводка букв на чёрном стекле только утяжеляет
			COLOR.a *= mix(0.3, 1.0, smoothstep(0.2, 0.5, max(was.r, max(was.g, was.b))));
		}
		if (everything && !air && pic > 0.5) {   // тёмная дорожка выключателя на светлом окне пропала бы
			COLOR.rgb = mix(COLOR.rgb, ink.rgb, 0.3 * (1.0 - smoothstep(0.2, 0.5, dot(was.rgb, vec3(0.333)))));
		}
	}
}
