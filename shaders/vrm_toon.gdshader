shader_type spatial;
// Нарисованная модель (VrmHero): картинки модели, мягкая граница света и тени, тень своей краской, блеск металла и кожи по маске,
// тёплый край у кожи, светлый контур. Вырез по прозрачности — для кончиков волос и кружев.
render_mode cull_disabled, specular_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D shade_tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D bump : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mask : filter_linear_mipmap_anisotropic, hint_default_black;   // G — блеск, B — металл
uniform vec4 color : source_color = vec4(1.0);
uniform vec4 shade : source_color = vec4(0.78, 0.66, 0.74, 1.0);
uniform float cut = 0.5;
uniform float bump_k = 1.0;
uniform float soft = 0.06;
uniform float rim = 0.35;
uniform float lift = 0.06;
uniform float skin = 0.0;           // кожа: граница тени тёплая
uniform float is_face = 0.0;        // лицо: свет ровный, без пятен от носа
instance uniform vec4 mod = vec4(1.0);
instance uniform float glow = 0.0;
instance uniform vec3 ahead = vec3(0.0, 0.0, 1.0);   // куда смотрит голова, в мире

varying vec3 dark;
varying vec2 gloss;

void fragment() {
	vec4 t = texture(tex, UV) * color;
	if (t.a < cut) discard;
	dark = texture(shade_tex, UV).rgb * color.rgb * shade.rgb;
	float cl = mix(0.80, 1.0, max(skin, is_face));      // ткань, кожа ремней и волосы светлее: цвета в игре гуще, чем на рисунке
	t.rgb = pow(t.rgb, vec3(cl));
	dark = pow(dark, vec3(cl));
	gloss = texture(mask, UV).gb;
	NORMAL_MAP = texture(bump, UV).xyz;
	NORMAL_MAP_DEPTH = bump_k;
	ALBEDO = t.rgb * mod.rgb * 0.86;      // запас: светлая кожа и рубаха на солнце не выгорают
	dark = dark * mod.rgb * 0.86 / max(ALBEDO, vec3(0.004));
	vec3 n = normalize(NORMAL);
	float fr = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	EMISSION = ALBEDO * (lift + glow) + ALBEDO * smoothstep(0.35, 0.6, fr) * rim * 0.5 * (1.0 - is_face);
	ROUGHNESS = 1.0;
}

void light() {
	vec3 f = normalize((VIEW_MATRIX * vec4(ahead, 0.0)).xyz);
	vec3 n = normalize(mix(NORMAL, f, is_face * 0.75));
	float d = dot(n, LIGHT);
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	float w = soft + is_face * 0.12;
	float e = smoothstep(-w, w, d - 0.02) * a;
	float edge = (1.0 - abs(e * 2.0 - 1.0)) * skin;
	vec3 c = mix(LIGHT_IS_DIRECTIONAL ? dark * 0.58 : vec3(0.0), vec3(1.0), e);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (c + vec3(0.20, 0.03, 0.0) * edge) * 0.74;
	vec3 h = normalize(LIGHT + VIEW);
	float s = pow(max(dot(NORMAL, h), 0.0), mix(12.0, 90.0, gloss.x)) * gloss.x * e;
	SPECULAR_LIGHT += LIGHT_COLOR / PI * s * mix(vec3(0.5), ALBEDO * 2.2, gloss.y);
}
