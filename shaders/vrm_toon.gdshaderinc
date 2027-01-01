// Нарисованная модель (VrmHero): картинки модели, тень своей краской, блеск металла и кожи по маске, кольцо на волосах, светлый край.
// Вырез по прозрачности — для кончиков волос и кружев.
#include "res://shaders/sun_cast.gdshaderinc"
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
#ifdef ATLAS                         // всё на одной картинке (lunatic.gdshader): что кожа, лицо и волосы — в цвете вершин, куда смотрит голова — в касательной
varying float skin;
varying float is_face;
varying float is_hair;
varying float ao;
varying vec3 ahead;
uniform vec4 mod = vec4(1.0);
uniform float glow = 0.0;
instance uniform float shut = 0.0;      // глаза закрыты: веки едут туда, куда записано в CUSTOM0
instance uniform float gone = 0.0;      // спящий пропадает точками: сквозь платье не просвечивает тело
instance uniform vec4 head = vec4(0.0, 0.0, 0.0, 1.0);      // как повёрнута голова (кватернион): CUSTOM0 вместе с костями не поворачивается
#else
uniform float skin = 0.0;           // кожа: граница тени тёплая
uniform float is_face = 0.0;        // лицо: свет ровный, без пятен от носа
uniform float is_hair = 0.0;        // волосы: блестящее кольцо
instance uniform vec4 mod = vec4(1.0);
instance uniform float glow = 0.0;
instance uniform vec3 ahead = vec3(0.0, 0.0, 1.0);   // куда смотрит голова, в мире
#endif
// герой из частей (HeroMaker): картинка хранит не цвет, а доли. 1 — волосы и радужка: R тень, G светлое, B блик; 2 — ткань: к картинке прибавляются места dye_a, dye_b, dye_c (R, G, B); 3 — кожа тела (dye_d) с чулками dye_a и гольфами dye_b (a — надеты)
uniform int dye = 0;
uniform sampler2D zones : filter_linear_mipmap_anisotropic, hint_default_black;
uniform vec4 dye_a : source_color = vec4(1.0);      // основной цвет
uniform vec4 dye_b : source_color = vec4(0.5, 0.5, 0.5, 1.0);      // тень / второй цвет
uniform vec4 dye_c : source_color = vec4(1.0);      // светлое / третий цвет
uniform vec4 dye_d : source_color = vec4(1.0);      // блик
uniform float pale = 0.0;           // холодная кожа: румянец и розовые тени уходят, 0..1
uniform vec4 tip : source_color = vec4(1.0, 1.0, 1.0, 0.0);        // кончики волос (a — сколько) или второй глаз (a = 1)
uniform vec4 tip_b : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 tip_c : source_color = vec4(1.0);
uniform int look = 0;               // шейдер персонажей: 0 как было, 1 аниме, 2 рисованный свет, 3 студийный глянец
varying vec3 dark;
varying vec2 gloss;
varying vec3 obj;
varying float ring;                 // кольцо на волосах
varying float up;

vec3 unblush(vec3 c) {
	vec3 s = pow(c, vec3(0.4545));
	return pow(vec3(s.r, mix(s.gb, s.rr, pale)), vec3(2.2));
}

#ifdef ATLAS
vec4 paint(vec2 uv, float lod) {
	return lod < 0.0 ? texture(tex, uv) : textureLod(tex, uv, lod);
}
#else
vec4 paint(vec2 uv, float lod) {
	if (dye == 1) {
		vec4 z = lod < 0.0 ? texture(zones, uv) : textureLod(zones, uv, lod);
		float w = max(1.0 - z.r - z.g - z.b, 0.0);
		vec3 a = dye_a.rgb * w + dye_b.rgb * z.r + dye_c.rgb * z.g;
		vec3 b = tip.rgb * w + tip_b.rgb * z.r + tip_c.rgb * z.g;
		float k = is_hair > 0.5 ? smoothstep(0.42, 0.95, uv.y) * tip.a : step(0.5, uv.x) * tip.a;
		return vec4(mix(a, b, k) + dye_d.rgb * z.b, z.a);
	}
	vec4 t = lod < 0.0 ? texture(tex, uv) : textureLod(tex, uv, lod);
	if (pale > 0.0) t.rgb = unblush(t.rgb);
	if (dye == 2) {
		vec3 z = pow((lod < 0.0 ? texture(zones, uv) : textureLod(zones, uv, lod)).rgb, vec3(2.2)) * 3.1;      // запас яркости: tools/vroid/maker/dye.py (GAIN)
		t.rgb += dye_a.rgb * z.r + dye_b.rgb * z.g + dye_c.rgb * z.b;
	} else if (dye == 3) {
		vec3 z = (lod < 0.0 ? texture(zones, uv) : textureLod(zones, uv, lod)).rgb;
		t.rgb *= dye_d.rgb;
		t.rgb = mix(t.rgb, dye_a.rgb * z.r * 1.25, smoothstep(0.2, 0.3, z.r) * dye_a.a);
		t.rgb = mix(t.rgb, dye_b.rgb * z.g * 1.25, smoothstep(0.2, 0.3, z.g) * dye_b.a);
	}
	return t;
}
#endif

void vertex() {
	obj = VERTEX;
#ifdef ATLAS
	skin = COLOR.r;
	is_face = COLOR.g;
	is_hair = COLOR.b;
	ao = COLOR.a;
	VERTEX += (CUSTOM0.xyz + 2.0 * cross(head.xyz, cross(head.xyz, CUSTOM0.xyz) + head.w * CUSTOM0.xyz)) * shut;
	ahead = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
#endif
}

void fragment() {
	vec4 t = paint(UV, -1.0) * color;
#ifdef BLEND
	if (t.a < 0.01) discard;
#else
	if (t.a < cut) discard;
#ifdef ATLAS
	if (gone > 0.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) < gone) discard;
#endif
#endif
#ifdef ATLAS
	t.rgb *= mix(0.6, 1.0, smoothstep(0.15, 0.95, ao));
	dark = t.rgb * mix(vec3(0.84, 0.78, 0.92), vec3(0.90, 0.76, 0.82), skin);
	gloss = texture(mask, UV).gb;
#else
	dark = (dye > 0 || pale > 0.0 ? t.rgb : texture(shade_tex, UV).rgb * color.rgb) * shade.rgb;
	gloss = texture(mask, UV).gb;
	NORMAL_MAP = texture(bump, UV).xyz;
	NORMAL_MAP_DEPTH = bump_k;
#endif
	ring = 0.0;
	up = (INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).y;
	if (look > 0) {
		vec3 blur = paint(UV, 4.5).rgb * color.rgb;
		if (look == 2) {
			t.rgb = clamp(t.rgb + (t.rgb - blur) * 0.55 * (1.0 - is_face) * (1.0 - skin * 0.6), 0.0, 1.0);        // роспись виднее: складки, швы, пряди
			t.rgb *= mix(vec3(0.80, 0.74, 0.92), vec3(1.04, 1.02, 0.97), smoothstep(-0.2, 0.9, up * 0.35 + obj.y * 0.55));   // низ прохладнее, верх теплее
			// объём кистью: к краям формы темнее и лиловее, как на рисованных моделях
			float vol = smoothstep(0.05, 0.75, dot(normalize(NORMAL), VIEW));
			t.rgb *= mix(mix(vec3(0.60, 0.48, 0.66), vec3(0.93, 0.76, 0.74), max(skin, is_face)), vec3(1.0), vol);
			t.rgb = mix(t.rgb, t.rgb * t.rgb * vec3(1.18, 1.10, 1.12), 0.30 * (1.0 - is_face));
		} else if (look == 1) {
			float g = dot(t.rgb, vec3(0.3, 0.59, 0.11));
			t.rgb = clamp(mix(vec3(g), t.rgb, 1.12), 0.0, 1.0);
		}
		// кольцо идёт вокруг макушки и чуть ползёт за взглядом, край рваный по прядям
		float strand = dot(t.rgb - blur, vec3(0.6)) * 1.6;
		float eye_up = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).y;
		float q = up - 0.46 - eye_up * 0.30 + strand * (look == 1 ? 0.18 : 0.45);
		float w = look == 1 ? 0.075 : 0.14;
		ring = is_hair * (1.0 - smoothstep(w * 0.45, w, abs(q))) * (look == 1 ? 0.80 : 0.62) * smoothstep(0.1, 0.45, dot(normalize(NORMAL), VIEW));
	}
	ALBEDO = t.rgb * mod.rgb * 0.86;      // запас: светлая кожа и рубаха на солнце не выгорают
	dark = dark * mod.rgb * 0.86 / max(ALBEDO, vec3(0.004));
	vec3 n = normalize(NORMAL);
	float fr = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	EMISSION = ALBEDO * (lift + glow) + ALBEDO * smoothstep(0.35, 0.6, fr) * rim * 0.5 * (1.0 - is_face) * (look == 0 ? 1.0 : 0.25);
#ifdef ATLAS
	EMISSION += ALBEDO * texture(mask, UV).r * 1.1;      // пустые глаза светятся
#endif
#ifdef FADE
	ALPHA = clamp(mod.a, 0.0, 1.0);
#endif
#ifdef BLEND
	ALPHA = t.a;
#endif
	ROUGHNESS = 1.0;
	LIGHT_VERTEX = VERTEX + cast_step(VIEW_MATRIX, 0.7, 1.9);
}

void light() {
	vec3 sunny = LIGHT_COLOR * cast_left(ATTENUATION, LIGHT, VIEW_MATRIX, LIGHT_IS_DIRECTIONAL);
	vec3 f = normalize((VIEW_MATRIX * vec4(ahead, 0.0)).xyz);
	// лицо светится целиком, как будто всё смотрит вперёд, — но только спереди. Уши, скулы и челюсть сбоку и со спины освещены сами по себе,
	// как шея рядом: иначе у отвернувшегося героя они все разом уходят в тень и краснеют
	float even = is_face * smoothstep(-0.2, 0.3, dot(NORMAL, f)) * smoothstep(-0.45, 0.25, dot(f, VIEW));
	if (look > 0) {
		float sun = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.0;
		vec3 m = normalize(mix(NORMAL, f, even * 0.86));      // лицо светится целиком, без пятен
		float dd = dot(m, LIGHT);
		float at = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
		at = mix(at, mix(0.55, 1.0, at), is_face * sun * (1.0 - sun_cast.w));
		float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		vec3 hv = normalize(LIGHT + VIEW);
		float hh = max(dot(NORMAL, hv), 0.0);
		vec3 r = reflect(-VIEW, NORMAL);
		vec3 sh = dark * sun * (look == 3 ? 0.52 : 0.60);
		float lit;
		if (look == 1) {            // чёткая граница и второй, самый светлый тон
			lit = smoothstep(-0.02, 0.02, dd - 0.16 + even * 0.20) * at;
			vec3 q = mix(sh * 0.95, vec3(0.92), lit) + vec3(0.10) * smoothstep(-0.03, 0.03, dd - 0.55) * at;
			q += vec3(0.34, 0.05, 0.05) * (0.25 + skin) * (1.0 - even) * smoothstep(-0.09, 0.0, dd - 0.16 + even * 0.20) * (1.0 - smoothstep(0.0, 0.10, dd - 0.16 + even * 0.20)) * at;
			DIFFUSE_LIGHT += sunny / PI * q * 0.76;
		} else if (look == 2) {     // мягкая граница с тёплой каймой, как кистью
			lit = smoothstep(-0.12, 0.55, dd + even * 0.22) * at;
			vec3 q = mix(sh, vec3(1.0), lit) + mix(vec3(0.20, 0.04, 0.08), vec3(0.34, 0.09, 0.03), skin) * 4.0 * lit * (1.0 - lit) * 0.75;
			q += vec3(0.10, 0.07, 0.02) * smoothstep(0.55, 0.95, dd) * at;
			DIFFUSE_LIGHT += sunny / PI * q * 0.76;
		} else {                    // мягкий объём, как у фигурки под лампами
			lit = clamp((dd + 0.25) / 1.25, 0.0, 1.0);
			lit = lit * lit * (3.0 - 2.0 * lit) * at;
			DIFFUSE_LIGHT += sunny / PI * (mix(sh, vec3(1.0), lit) + vec3(0.22, 0.05, 0.03) * skin * lit * (1.0 - lit) * 2.5) * 0.80;
		}
		// светлый край со стороны солнца
		float edge_ = (1.0 - nv) * smoothstep(-0.6, 0.3, dot(NORMAL, LIGHT)) * (1.0 - is_face * 0.7);
		float k = look == 1 ? smoothstep(0.62, 0.68, edge_) * 0.34 : (look == 2 ? smoothstep(0.45, 0.85, edge_) * 0.52 : pow(1.0 - nv, 4.0) * 0.30);
#ifdef ATLAS
		SPECULAR_LIGHT += sunny / PI * sun * k * mix(vec3(1.0, 0.90, 0.74), ALBEDO * 1.6, 0.45) * mix(0.35, 1.0, at);
#else
		SPECULAR_LIGHT += sunny / PI * sun * k * mix(vec3(1.0, 0.90, 0.74), ALBEDO * 1.6, 0.45) * mix(0.35, 1.0, at);
#endif
		// волосы, кожа ремней и металл
		SPECULAR_LIGHT += sunny / PI * sun * ring * mix(vec3(1.0, 0.97, 0.92), ALBEDO * 1.8, 0.45) * mix(0.30, 1.0, lit);
		vec3 tone = mix(vec3(0.55), ALBEDO * 2.4 + 0.10, gloss.y);
		float lamp = smoothstep(0.08, 0.2, r.x + 0.62) * smoothstep(-0.20, -0.32, r.x) * smoothstep(-0.10, 0.05, r.y) * smoothstep(0.85, 0.70, r.y) + 0.5 * smoothstep(0.25, 0.75, r.y);
		float amount = look == 3 ? 0.55 : (look == 2 ? 0.34 : 0.22);
		SPECULAR_LIGHT += sunny / PI * sun * lamp * gloss.x * amount * tone * mix(0.35, 1.0, at) * (1.0 + gloss.y);
		float sp = look == 1 ? smoothstep(0.93, 0.95, hh) * 0.5 : pow(hh, mix(12.0, 90.0, gloss.x));
		SPECULAR_LIGHT += sunny / PI * sp * gloss.x * at * tone;
	} else {
	vec3 n = normalize(mix(NORMAL, f, even * 0.75));
	float d = dot(n, LIGHT);
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	float w = soft + even * 0.12;
	float e = smoothstep(-w, w, d - 0.02) * a;
	float edge = (1.0 - abs(e * 2.0 - 1.0)) * skin;
	vec3 c = mix(LIGHT_IS_DIRECTIONAL ? dark * 0.50 : vec3(0.0), vec3(1.0), e);
	DIFFUSE_LIGHT += sunny / PI * (c + vec3(0.20, 0.03, 0.0) * edge) * 0.74;
	vec3 h = normalize(LIGHT + VIEW);
	float s = pow(max(dot(NORMAL, h), 0.0), mix(12.0, 90.0, gloss.x)) * gloss.x * e;
	SPECULAR_LIGHT += sunny / PI * s * mix(vec3(0.5), ALBEDO * 2.2, gloss.y);
	}
}
