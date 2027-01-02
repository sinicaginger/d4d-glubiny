// Расписанные мобы и друзья (AnimeBeast): картинка, мягкая граница света и тени, тень своей краской, блеск, светящиеся места.
// Маска: R — где красится в цвет из настроек, G — блеск, B — светится само.
#include "res://shaders/sun_cast.gdshaderinc"
uniform vec2 body = vec2(1.0, 1.2);      // поперечник и рост, м: откуда спрашивать чужую тень
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D bump : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mask : filter_linear_mipmap, hint_default_black;
uniform vec4 mod = vec4(1.0);          // вспышка от удара, таяние
uniform vec3 dye = vec3(1.0);          // во сколько раз выбранный цвет отличается от нарисованного
uniform vec3 dye2 = vec3(1.0);         // то же для синих мест топотуна: крылья, хохол, хвост
uniform float two = 0.0;               // 1 — на фигуре две краски: светлые перья — dye, синие — dye2
uniform float swap = 0.0;               // 1 — красное и синее меняются местами: синее пламя
uniform float soft = 0.06;
uniform float rim = 0.35;
uniform float jelly = 0.0;             // студень: свет проходит насквозь
uniform vec3 glow : source_color = vec3(0.5, 0.94, 1.0);
uniform float glow_power = 1.4;
uniform float bump_k = 0.8;
uniform float toy = 0.0;               // 1 — гладкая виниловая игрушка: мягкий объём и сатиновый блеск вместо аниме-границы света

uniform int look = 0;                   // шейдер персонажей: 0 винил, 1 аниме, 2 рисованный свет, 3 студийный глянец

varying vec3 dark;
varying vec3 obj;
varying float stroke;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float cloud(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	obj = VERTEX;
}

varying float gloss;
varying float shine;

void fragment() {
	vec3 t = texture(tex, UV).rgb;
	vec3 k = texture(mask, UV).rgb;
	t = mix(t, t.bgr, swap * k.r);
	t *= mix(vec3(1.0), mix(dye, dye2, two * smoothstep(0.0, 0.12, t.b - t.r)), k.r);
	t = pow(min(t, vec3(1.0)), vec3(0.86));     // цвета в игре гуще, чем на рисунке
	NORMAL_MAP = texture(bump, UV).xyz;
	NORMAL_MAP_DEPTH = bump_k;
	ALBEDO = t * mod.rgb * 0.88;
	gloss = k.g;
	shine = mix(0.25, 1.0, max(k.r, clamp(dot(t, vec3(0.4)) * 2.0, 0.0, 1.0)));     // на чёрных глазах блик нарисован, широкий их выбеливает
	dark = mix(vec3(0.62, 0.46, 0.62), sqrt(max(t, vec3(0.0))) * vec3(0.95, 0.72, 0.86), 0.55);
	float fr = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	EMISSION = ALBEDO * 0.07 + ALBEDO * smoothstep(0.3, 0.75, fr) * rim * (0.5 + jelly * 0.7) + mix(glow, t, 0.35) * k.b * glow_power * mod.rgb;
	if (toy > 0.5) {
		dark = mix(vec3(0.46, 0.42, 0.62), sqrt(max(t, vec3(0.0))) * vec3(1.0, 0.66, 0.78), 0.6);
		float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5, 0.0, 1.0);
		EMISSION = ALBEDO * 0.05 + mix(ALBEDO, vec3(0.75, 0.88, 1.0), 0.45) * fr * up * 0.32 * (0.4 + gloss) + t * k.b * glow_power * mod.rgb;
		stroke = 0.0;
		if (look == 1) {
			float g = dot(t, vec3(0.3, 0.59, 0.11));
			ALBEDO = clamp(mix(vec3(g), t, 1.18), 0.0, 1.0) * mod.rgb * 0.92;
			dark = mix(vec3(0.55, 0.50, 0.80), sqrt(max(t, vec3(0.0))) * vec3(1.0, 0.68, 0.82), 0.6);
			EMISSION = ALBEDO * 0.05 + t * k.b * glow_power * mod.rgb;
		} else if (look == 2) {
			vec3 q = obj * vec3(13.0, 5.0, 13.0) + cloud(obj * 4.0) * 1.1;
			stroke = (cloud(q) - 0.5) * smoothstep(0.15, 0.6, max(k.r, clamp(dot(t, vec3(0.4)), 0.0, 1.0)));     // глаза и рот не мазать
			float top = smoothstep(-0.2, 0.9, up * 0.35 + obj.y * 0.75 + stroke * 0.25);
			vec3 c = t * mix(vec3(0.84, 0.74, 0.94), vec3(1.05, 1.02, 0.95), top);                               // низ прохладнее, верх теплее
			c = mix(c, c * c * 1.25, 0.22 * k.r);                                                               // цвет гуще
			ALBEDO = clamp(c * (1.0 + stroke * 0.16), 0.0, 1.0) * mod.rgb * 0.92;
			dark = mix(vec3(0.44, 0.42, 0.76), sqrt(max(t, vec3(0.0))) * vec3(1.0, 0.66, 0.84), 0.58);
			EMISSION = ALBEDO * 0.06 + t * k.b * glow_power * mod.rgb;
		} else if (look == 3) {
			EMISSION = ALBEDO * 0.03 + t * k.b * glow_power * mod.rgb;
		}
	}
	ROUGHNESS = 1.0;
#ifdef FADE
	ALPHA = clamp(mod.a, 0.0, 1.0);
#endif
	LIGHT_VERTEX = VERTEX + cast_step(VIEW_MATRIX, body.x, body.y);
}

void light() {
	vec3 sunny = LIGHT_COLOR * cast_left(ATTENUATION, LIGHT, VIEW_MATRIX, LIGHT_IS_DIRECTIONAL);
	float d = dot(NORMAL, LIGHT);
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	if (toy > 0.5 && look > 0) {
		vec3 r = reflect(-VIEW, NORMAL);
		float h = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
		float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float sun = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.0;
		vec3 shade = dark * sun;
		if (look == 3) {              // лак: в боках отражаются студийные лампы
			float v = clamp((d + 0.15) / 1.15, 0.0, 1.0) * a;
			DIFFUSE_LIGHT += sunny / PI * mix(shade * 0.42, vec3(1.0), v) * 0.80;
			float f = 0.05 + 0.60 * pow(1.0 - nv, 4.0);
			float boxes = smoothstep(0.10, 0.16, r.x + 0.62) * smoothstep(-0.24, -0.30, r.x) * smoothstep(-0.05, 0.03, r.y) * smoothstep(0.80, 0.72, r.y);
			boxes += 0.55 * smoothstep(0.62, 0.68, r.x) * smoothstep(0.92, 0.86, r.x) * smoothstep(-0.35, -0.2, r.y) * smoothstep(0.60, 0.45, r.y);
			float sky = smoothstep(-0.15, 0.5, r.y);
			SPECULAR_LIGHT += sunny / PI * sun * (boxes * (0.13 + f) + sky * f * 0.7) * (0.35 + gloss) * mix(0.35, 1.0, a) * shine * shine;
			SPECULAR_LIGHT += sunny / PI * pow(h, 220.0) * 1.1 * a * gloss;
		} else if (look == 1) {       // аниме: два тона, чёткий блик и светлый край
			float v = smoothstep(-0.03, 0.03, d - 0.05) * a;
			float half_ = smoothstep(-0.03, 0.03, d - 0.42) * a;
			vec3 c = mix(shade * 0.66, vec3(0.90), v) + vec3(0.12) * half_;
			c += vec3(0.42, 0.10, 0.06) * (smoothstep(-0.10, 0.02, d - 0.05) - smoothstep(0.0, 0.12, d - 0.05)) * a * 0.55;      // тёплая кромка
			DIFFUSE_LIGHT += sunny / PI * c * 0.84;
			SPECULAR_LIGHT += sunny / PI * smoothstep(0.976, 0.982, h) * 0.55 * a * gloss * shine;
			SPECULAR_LIGHT += sunny / PI * sun * smoothstep(0.66, 0.72, (1.0 - nv) * smoothstep(-0.5, 0.4, d)) * 0.42;
		} else {                      // рисованный: мягкая граница мазком, тёплая кайма тени, солнечный край
			float n = d + stroke * 0.22;
			float v = smoothstep(-0.26, 0.36, n) * a;
			vec3 c = mix(shade * 0.60, vec3(1.0), v) + vec3(0.34, 0.07, 0.08) * 4.0 * v * (1.0 - v) * 0.55;
			c += vec3(0.10, 0.07, 0.02) * smoothstep(0.55, 0.95, n) * a;
			DIFFUSE_LIGHT += sunny / PI * c * 0.82;
			SPECULAR_LIGHT += sunny / PI * (smoothstep(0.955, 0.985, h + stroke * 0.02) * 0.38 * gloss + pow(h, 20.0) * 0.10) * a * shine * shine;
			float side = (1.0 - nv) * smoothstep(-0.6, 0.3, d);
			SPECULAR_LIGHT += sunny / PI * sun * smoothstep(0.45, 0.85, side) * 0.50 * mix(vec3(1.0, 0.90, 0.74), ALBEDO * 1.6, 0.45) * mix(0.35, 1.0, a);
		}
	} else if (toy > 0.5) {
		float v = clamp((d + 0.30) / 1.30, 0.0, 1.0);
		v = v * v * (3.0 - 2.0 * v) * a;
		vec3 q = mix(LIGHT_IS_DIRECTIONAL ? dark * 0.60 : vec3(0.0), vec3(1.0), v);
		q += dark * vec3(0.30, 0.06, 0.08) * v * (1.0 - v) * 2.2;     // тёплая кромка тени, как у мягкого винила
		DIFFUSE_LIGHT += sunny / PI * q * 0.86;
		float h = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
		SPECULAR_LIGHT += sunny / PI * (pow(h, 18.0) * 0.16 + smoothstep(0.965, 0.995, h) * 0.34 * gloss) * (0.3 + gloss) * shine * smoothstep(0.0, 0.3, d) * a;
	} else {
	float w = soft + jelly * 0.25;
	float e = smoothstep(-w, w, d - 0.02 + jelly * 0.10) * a;
	vec3 c = mix(LIGHT_IS_DIRECTIONAL ? dark * (0.62 + jelly * 0.16) : vec3(0.0), vec3(1.0), e);
	c += dark * jelly * 0.45 * pow(clamp(dot(-LIGHT, VIEW) * 0.5 + 0.5, 0.0, 1.0), 2.0) * a;
	DIFFUSE_LIGHT += sunny / PI * c * 0.78;
	float s = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), mix(14.0, 110.0, gloss)) * gloss * e;
	SPECULAR_LIGHT += sunny / PI * s * 0.7;
	}
}
