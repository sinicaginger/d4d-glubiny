// Расписанные мобы и друзья (AnimeBeast): картинка, мягкая граница света и тени, тень своей краской, блеск, светящиеся места.
// Маска: R — где красится в цвет из настроек, G — блеск, B — светится само.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D bump : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mask : filter_linear_mipmap, hint_default_black;
uniform vec4 mod = vec4(1.0);          // вспышка от удара, таяние
uniform vec3 dye = vec3(1.0);          // во сколько раз выбранный цвет отличается от нарисованного
uniform float soft = 0.06;
uniform float rim = 0.35;
uniform float jelly = 0.0;             // студень: свет проходит насквозь
uniform vec3 glow : source_color = vec3(0.5, 0.94, 1.0);
uniform float glow_power = 1.4;
uniform float bump_k = 0.8;

varying vec3 dark;
varying float gloss;

void fragment() {
	vec3 t = texture(tex, UV).rgb;
	vec3 k = texture(mask, UV).rgb;
	t *= mix(vec3(1.0), dye, k.r);
	t = pow(min(t, vec3(1.0)), vec3(0.86));     // цвета в игре гуще, чем на рисунке
	NORMAL_MAP = texture(bump, UV).xyz;
	NORMAL_MAP_DEPTH = bump_k;
	ALBEDO = t * mod.rgb * 0.88;
	gloss = k.g;
	dark = mix(vec3(0.62, 0.46, 0.62), sqrt(max(t, vec3(0.0))) * vec3(0.95, 0.72, 0.86), 0.55);
	float fr = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	EMISSION = ALBEDO * 0.07 + ALBEDO * smoothstep(0.3, 0.75, fr) * rim * (0.5 + jelly * 0.7) + mix(glow, t, 0.35) * k.b * glow_power * mod.rgb;
	ROUGHNESS = 1.0;
#ifdef FADE
	ALPHA = clamp(mod.a, 0.0, 1.0);
#endif
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	float w = soft + jelly * 0.25;
	float e = smoothstep(-w, w, d - 0.02 + jelly * 0.10) * a;
	vec3 c = mix(LIGHT_IS_DIRECTIONAL ? dark * (0.62 + jelly * 0.16) : vec3(0.0), vec3(1.0), e);
	c += dark * jelly * 0.45 * pow(clamp(dot(-LIGHT, VIEW) * 0.5 + 0.5, 0.0, 1.0), 2.0) * a;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * c * 0.78;
	float s = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), mix(14.0, 110.0, gloss)) * gloss * e;
	SPECULAR_LIGHT += LIGHT_COLOR / PI * s * 0.7;
}
