shader_type spatial;
// Камень в аниме-стиле (scripts/common/anime_rock.gd): ровные грани, светлые рёбра, две краски света, сверху мох.
// COLOR — цвет камня, a — сколько мха; UV и UV2.x — цвет мха; UV2.y — 1 на ребре.
#include "res://shaders/blight.gdshaderinc"
render_mode specular_disabled;

uniform int look = 1;          // как у вещей и героя (config/anime.tres)
uniform float gem = 0.0;       // самородок: блики и отсвет
uniform float glow = 0.0;
uniform sampler2D pic : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // рисунок сколов: стены плато
uniform float pic_on = 0.0;    // сколько его видно
uniform float pic_m = 9.0;     // метров на картинку, одинаково во все стороны: камень не тянется
uniform bool cap_own = false;   // цвет мха — свой у каждой копии (INSTANCE_CUSTOM): глыбы в склонах
varying vec3 cap;
varying vec3 wpos;
varying vec3 wnl;
varying vec2 bl_xz;
varying vec3 pos;
varying vec3 nl;
varying vec3 shift;
varying float paint;
varying float edge;
varying vec3 shade;

float h3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	cap = cap_own ? INSTANCE_CUSTOM.rgb : vec3(UV, UV2.x);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnl = NORMAL * mat3(inverse(MODEL_MATRIX));
	bl_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	shift = fract(MODEL_MATRIX[3].xyz * 0.137) * 17.0;      // у копий одного камня мазки разные
	pos = VERTEX;
	nl = NORMAL;
}

void fragment() {
	vec3 q = pos + shift;
	float far = length(VERTEX);
	float a = n3(q * vec3(1.3, 0.9, 1.3));                          // крупные пятна
	float b = n3(q * vec3(7.0, 2.6, 7.0) + a * 3.0);                // мазки кистью, вытянутые вниз
	float fine = 1.0 - smoothstep(25.0, 60.0, far);
	paint = (a - 0.5) * 0.7 + (b - 0.5) * 0.45 * fine;
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	if (gem > 0.5) {      // металл мягче чистой краски: медь — медная, а не оранжевая
		c = mix(c, COLOR.rgb, 0.18);
		c = mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2))), 0.14);
	}
	c *= 1.0 + 0.10 * smoothstep(0.04, 0.14, paint) - 0.10 * smoothstep(0.06, 0.18, -paint);      // три ровных тона вместо шума
	if (pic_on > 0.0) {
		vec3 w = pow(abs(normalize(wnl)), vec3(6.0));
		w /= w.x + w.y + w.z;
		vec3 g = (wpos + shift * 3.0) / pic_m;
		vec3 s = texture(pic, vec2(g.z, -g.y)).rgb * w.x + texture(pic, g.xz).rgb * w.y + texture(pic, vec2(g.x, -g.y)).rgb * w.z;
		vec3 mean = textureLod(pic, vec2(0.5), 12.0).rgb;
		c *= mix(vec3(1.0), pow(s / max(mean, vec3(0.02)), vec3(0.9)), pic_on);
	}
	float up = normalize(nl).y;
	c *= mix(vec3(0.84, 0.82, 0.98), vec3(1.08, 1.05, 0.98), smoothstep(-0.4, 0.7, up));          // верх теплее, бока холоднее
	c *= mix(0.62, 1.0, smoothstep(-0.05, 0.45, pos.y + (a - 0.5) * 0.3));                        // у земли темнее
	// ребро: светлая черта, местами стёртая
	edge = smoothstep(0.52, 0.66, UV2.y + (b - 0.5) * 0.4 + (a - 0.58) * 0.9) * (1.0 - smoothstep(60.0, 140.0, far) * 0.6);
	c = mix(c, c * 1.35 + vec3(0.055, 0.05, 0.045), edge * (gem > 0.5 ? 1.0 : 0.85));
	// мох: ровное пятно на верхних гранях, край рваный, под ним тёмная черта
	float mo = COLOR.a > 0.01 ? up - mix(1.02, 0.42, COLOR.a) + (n3((cap_own ? wpos * 1.1 : q * 0.8) + 5.0) - 0.5) * (cap_own ? 0.5 : pic_on > 0.0 ? 0.35 : 0.9) + (b - 0.5) * 0.16 : -1.0;
	float rimline = smoothstep(-0.09, -0.03, mo);
	c *= mix(1.0, 0.66, rimline);
	float ms = smoothstep(0.0, 0.03, mo);
	vec3 mc = pow(cap, vec3(2.2)) * (pic_on > 0.0 ? 0.96 + 0.12 * b : 0.86 + 0.34 * smoothstep(0.45, 0.55, b));
	if (cap_own) {      // трава на глыбе не ровной краской, а кочками и штрихами, как вокруг неё
		float tuft = n3(wpos * vec3(2.2, 1.0, 2.2));
		float blade = n3(wpos * vec3(19.0, 5.0, 19.0));
		mc *= 0.74 + 0.34 * smoothstep(0.30, 0.70, tuft) + 0.30 * (blade - 0.4) * (1.0 - smoothstep(20.0, 45.0, far));
	}
	c = mix(c, mc, ms);
	edge *= 1.0 - ms;
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	vec3 own = c / max(max(c.r, max(c.g, c.b)), 0.02);
	shade = mix(vec3(0.60, 0.60, 0.84), own * vec3(0.80, 0.74, 0.90), clamp(sat * 3.0, 0.0, 0.7));
	ALBEDO = blighted(c, bl_xz);
	EMISSION = ALBEDO * (gem * 0.03 + glow);
	ROUGHNESS = 1.0;
}

void light() {
	float sun = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.0;
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	float d = dot(NORMAL, LIGHT) + paint * (look == 1 || look == 0 ? 0.35 : 0.2);
	float w = look == 2 ? 0.30 : look == 3 ? 0.45 : 0.035;
	float lit = smoothstep(-w, w, d - 0.18) * a;
	float top = smoothstep(-w, w, d - 0.72) * a;
	vec3 q = mix(shade * sun * 0.50, vec3(0.92), lit) + vec3(0.14, 0.12, 0.08) * top;
	q *= 1.0 - gem * 0.22;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * q * 0.92;
	if (gem > 0.5) {
		float hh = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
		SPECULAR_LIGHT += LIGHT_COLOR / PI * (smoothstep(0.90, 0.92, hh) * 0.9 + smoothstep(0.72, 0.75, hh) * 0.22) * a * (ALBEDO + 0.35);
	}
}
