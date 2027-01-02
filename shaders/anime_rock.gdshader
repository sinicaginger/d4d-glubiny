shader_type spatial;
// Камень в аниме-стиле (scripts/common/anime_rock.gd): ровные грани, светлые рёбра, две краски света, сверху мох.
// COLOR — цвет камня, a — сколько мха; UV и UV2.x — цвет мха; UV2.y — 1 на ребре.
#include "res://shaders/blight.gdshaderinc"
#include "res://shaders/texture_lay.gdshaderinc"
render_mode specular_disabled;
#include "res://shaders/sun_cast.gdshaderinc"

uniform int look = 1;          // как у вещей и героя (config/anime.tres)
uniform float gem = 0.0;       // самородок: блики и отсвет
uniform float glow = 0.0;
uniform sampler2D pic : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // рисунок сколов: стены плато
uniform float pic_on = 0.0;    // сколько его видно
uniform float pic_m = 9.0;     // метров на картинку, одинаково во все стороны: камень не тянется
// глыбы в склонах: у каждой картинка породы своего биома с её неровностями и щелями — те же стопки, что у земли (ground_smooth)
uniform bool kinds = false;
uniform sampler2DArray rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rock_nrm : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray rock_hgt : filter_linear_mipmap, repeat_enable;
uniform vec4 rock_par[32];     // x — метров на картинку, z — вытянута
uniform vec4 rock_lay[32];
uniform float deep = 1.0;      // глубина трещин и сколов
uniform float pic_k = 1.0;     // крупность рисунка
uniform sampler2D heights : filter_nearest, repeat_disable;   // высоты земли, шаг 0.5 м: где глыба выходит из склона
uniform float drift = 0.9;     // м: насколько песок и снег наползают на глыбу. Трава — втрое ниже
varying flat float mark;       // целое — слой картинки, дробь × 2 — песок или снег вокруг
varying float above;           // м над склоном
varying flat vec4 turn;        // как повёрнута глыба: кватернион
varying flat vec3 big;         // во сколько раз растянута заготовка
uniform bool cap_own = false;   // цвет мха — свой у каждой копии (INSTANCE_CUSTOM): глыбы в склонах
varying vec3 cap;
varying vec3 wpos;
varying float out_by;          // м к солнцу, чтобы выйти из камня: он считается шаром вокруг своей середины
uniform vec3 pit = vec3(0.0, 1.0, 0.0);   // расщелина: край (y), м до полной темноты, сила. Гасит солнце и общий свет, а лампы нет
uniform bool hollow = false;   // пустой внутри (вход в пещеру): тень в самой точке, иначе солнце светило бы в тоннель
varying vec3 wnl;
varying vec3 pos;
varying vec3 nl;
varying vec3 shift;
varying float paint;
varying vec4 shade;           // цвет тени; a — насколько свет как у самой земли: в песках глыба и песок в тени одного тона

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

float pit_dark(float y) {
	return pit.z * smoothstep(0.3, pit.y, pit.x - y);
}

float ground_at(vec2 p) {
	p /= 0.5;
	ivec2 i = ivec2(floor(p));
	vec2 f = p - floor(p);
	ivec2 m = textureSize(heights, 0) - 1;
	return mix(mix(texelFetch(heights, clamp(i, ivec2(0), m), 0).r, texelFetch(heights, clamp(i + ivec2(1, 0), ivec2(0), m), 0).r, f.x),
		mix(texelFetch(heights, clamp(i + ivec2(0, 1), ivec2(0), m), 0).r, texelFetch(heights, clamp(i + ivec2(1), ivec2(0), m), 0).r, f.x), f.y);
}

void vertex() {
	cap = cap_own ? INSTANCE_CUSTOM.rgb : vec3(UV, UV2.x);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnl = NORMAL * mat3(inverse(MODEL_MATRIX));
	shift = fract(MODEL_MATRIX[3].xyz * 0.137) * 17.0;      // у копий одного камня мазки разные
	pos = VERTEX;
	vec3 from = wpos - MODEL_MATRIX[3].xyz;
	// сетка в координатах мира (середина за сотни метров) — не шар: точка ушла бы так далеко, что её закрасил бы туман
	out_by = hollow || length(from) > 30.0 ? 0.0 : length(from) * 1.15 - dot(from, sun_cast.xyz);
	nl = NORMAL;
	if (kinds) {
		mark = INSTANCE_CUSTOM.a;
		above = wpos.y - ground_at(wpos.xz);
		big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		vec3 x = MODEL_MATRIX[0].xyz / big.x;
		vec3 y = MODEL_MATRIX[1].xyz / big.y;
		vec3 z = MODEL_MATRIX[2].xyz / big.z;
		turn = vec4(y.z - z.y, z.x - x.z, x.y - y.x, 1.0 + x.x + y.y + z.z);
		turn = dot(turn, turn) > 1e-6 ? normalize(turn) : vec4(0.0, 1.0, 0.0, 0.0);
	}
}

void fragment() {
	float kind = floor(mark + 0.1);
	float loose = (mark - kind) * 2.0;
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
	if (pic_on > 0.0 && !kinds) {
		vec3 w = pow(abs(normalize(wnl)), vec3(6.0));
		w /= w.x + w.y + w.z;
		vec3 g = (wpos + shift * 3.0) / pic_m;
		vec3 s = texture(pic, vec2(g.z, -g.y)).rgb * w.x + texture(pic, g.xz).rgb * w.y + texture(pic, vec2(g.x, -g.y)).rgb * w.z;
		vec3 mean = textureLod(pic, vec2(0.5), 12.0).rgb;
		c *= mix(vec3(1.0), pow(s / max(mean, vec3(0.02)), vec3(0.9)), pic_on);
	}
	float crack = 0.0;
	if (kinds && pic_on > 0.0) {
		// картинка лежит по самой глыбе, а не по миру: не тянется, и у каждой глыбы свой кусок
		float f = kind;
		int k = int(kind + 0.5);
		vec3 ln = normalize(nl / big);
		vec3 m = (pos * big) / (rock_par[k].x * pic_k) + shift;
		vec3 mx = dFdx(pos * big) / (rock_par[k].x * pic_k);
		vec3 my = dFdy(pos * big) / (rock_par[k].x * pic_k);
		vec4 l = rock_lay[k];
		float st = rock_par[k].z;
		vec3 w = pow(abs(ln), vec3(8.0));
		w /= w.x + w.y + w.z;
		vec3 s = vec3(0.0);
		vec3 d = vec3(0.0);
		float h = 0.0;
		for (int i = 0; i < 3; i++) {
			if (w[i] < 0.02) {
				continue;
			}
			float way = i == 1 ? 1.0 : (i == 0 ? -sign(ln.x) : sign(ln.z));
			vec4 ly = i == 1 ? l : lay_wall(l, way);
			vec2 u = lay_at(i == 0 ? m.zy : i == 1 ? m.xz : m.xy, ly, st);
			vec2 ux = lay_dir(i == 0 ? mx.zy : i == 1 ? mx.xz : mx.xy, ly, st);
			vec2 uy = lay_dir(i == 0 ? my.zy : i == 1 ? my.xz : my.xy, ly, st);
			s += textureGrad(rock_tex, vec3(u, f), ux, uy).rgb * w[i];
			h += textureGrad(rock_hgt, vec3(u, f), ux, uy).r * w[i];
			vec2 t = lay_bump(textureGrad(rock_nrm, vec3(u, f), ux, uy).xy * 2.0 - 1.0, ly) * w[i];
			d += i == 0 ? vec3(0.0, t.y, t.x) : i == 1 ? vec3(t.x, 0.0, t.y) : vec3(t, 0.0);
		}
		vec3 mean = max(textureLod(rock_tex, vec3(0.5, 0.5, f), 12.0).rgb, vec3(0.02));
		c *= mix(vec3(1.0), s / mean, pic_on);
		c *= 1.0 - 0.6 * clamp(deep, 0.0, 1.5) * (1.0 - smoothstep(0.02, 0.34, h)) * pic_on;
		crack = 1.0 - smoothstep(0.05, 0.40, h);
		c *= mix(0.68, 1.0, smoothstep(0.08, 0.5, pos.y * 0.25));      // ниже, в щели между глыбами, темнее
		vec3 o = normalize(ln + d * deep * 1.3);
		o += 2.0 * cross(turn.xyz, cross(turn.xyz, o) + turn.w * o);
		NORMAL = normalize((VIEW_MATRIX * vec4(o, 0.0)).xyz);
	}
	float up = normalize(nl).y;
	c *= mix(mix(vec3(0.84, 0.82, 0.98), vec3(1.08, 1.05, 0.98), smoothstep(-0.4, 0.7, up)), vec3(1.0), kinds ? loose : 0.0);          // верх теплее, бока холоднее
	c *= mix(0.62, 1.0, smoothstep(-0.05, 0.45, pos.y + (a - 0.5) * 0.3));                        // у земли темнее
	// ребро: светлая черта, местами стёртая
	float edge = smoothstep(0.52, 0.66, UV2.y + (b - 0.5) * 0.4 + (a - 0.58) * 0.9) * (1.0 - smoothstep(60.0, 140.0, far) * 0.6);
	c = mix(c, c * 1.35 + vec3(0.055, 0.05, 0.045), edge * (gem > 0.5 ? 1.0 : 0.85));
	// мох: пятнами, а не ровной крышкой. Гуще в щелях, у земли и с северного бока, на ребре стёрт, и камень между пятнами виден
	float mo = -1.0;
	if (COLOR.a > 0.01) {
		vec3 mp = cap_own ? wpos : q;
		float spot = n3(mp * 0.9 + 5.0) * 0.42 + n3(mp * 2.7 + 9.0) * 0.28 + n3(mp * 9.0) * 0.18 + n3(mp * 23.0) * 0.12;
		float lean = up - 0.30 * normalize(wnl).z;
		mo = smoothstep(mix(0.95, 0.25, COLOR.a), 1.0, lean) * mix(0.26, 0.66, COLOR.a);
		mo += 0.20 * crack * smoothstep(0.1, 0.7, up) - 0.16 * UV2.y;
		mo += kinds ? 0.20 * (1.0 - smoothstep(0.0, 1.1, above)) * smoothstep(0.3, 0.8, up) + 0.15 * loose * smoothstep(0.5, 0.9, up) : 0.0;
		mo -= spot;
	}
	c *= mix(1.0, 0.80, smoothstep(-0.07, 0.0, mo));
	float ms = smoothstep(0.0, 0.09, mo) * 0.94;
	vec3 mc = pow(cap, vec3(2.2)) * (pic_on > 0.0 ? 0.96 + 0.12 * b : 0.86 + 0.34 * smoothstep(0.45, 0.55, b));
	if (cap_own) {      // трава на глыбе не ровной краской, а кочками и штрихами, как вокруг неё
		float tuft = n3(wpos * 2.2);
		float blade = n3(wpos * 15.0);
		mc *= 0.74 + 0.34 * smoothstep(0.30, 0.70, tuft) + 0.30 * (blade - 0.4) * (1.0 - smoothstep(20.0, 45.0, far));
	}
	c = mix(c, mc, ms);
	if (kinds && drift > 0.0) {      // где глыба выходит из склона, песок и снег лежат на ней и редеют рваным краем, земля и трава — чуть-чуть
		float reach = drift * mix(0.35, 1.0, loose);
		vec3 run = vec3(1.0, mix(1.0, 0.32, loose), 1.0);      // песок стекает струйками, трава и мох по бокам не тянутся
		float n = n3(wpos * 0.9) * 0.5 + n3(wpos * 5.0 * run) * 0.3 + n3(wpos * 17.0 * run) * 0.2;
		float dust = 1.0 - smoothstep(0.15, 0.85, above / reach - (up - 0.1) * 0.5 - (n - 0.5) * 2.2 + 0.05);
		dust *= mix(0.55 * (1.0 - smoothstep(0.45, 0.85, up)), 1.0, loose);      // верх зарастает мхом выше, не сплошь
		c = mix(c, pow(cap, vec3(2.2)) * mix(0.55, 1.0, loose), dust);
		NORMAL = normalize(mix(NORMAL, normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.5)), dust * loose));
		ms = max(ms, dust);
	}
	edge *= 1.0 - ms;
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	vec3 own = c / max(max(c.r, max(c.g, c.b)), 0.02);
	shade.a = kinds ? loose : 0.0;
	shade.rgb = mix(vec3(0.60, 0.60, 0.84), own * vec3(0.80, 0.74, 0.90), clamp(sat * 3.0, 0.0, 0.7));
	ALBEDO = blighted(c, wpos.xz);
	EMISSION = ALBEDO * (gem * 0.03 + glow);
	ROUGHNESS = 1.0;
	AO = 1.0 - pit_dark(wpos.y);
	if (sun_cast.w > 0.0) LIGHT_VERTEX = VERTEX + (VIEW_MATRIX * vec4(sun_cast.xyz * max(out_by, 0.0), 0.0)).xyz;
}

void light() {
	vec3 sunny = LIGHT_COLOR * cast_left(ATTENUATION, LIGHT, VIEW_MATRIX, LIGHT_IS_DIRECTIONAL);
	float sun = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.0;
	sunny *= 1.0 - sun * pit_dark(wpos.y);
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	float d = dot(NORMAL, LIGHT) + paint * (look == 1 || look == 0 ? 0.35 : 0.2);
	float w = look == 2 ? 0.30 : look == 3 ? 0.45 : 0.035;
	float lit = smoothstep(-w, w, d - 0.18) * a;
	float top = smoothstep(-w, w, d - 0.72) * a;
	vec3 q = mix(shade.rgb * sun * 0.50, vec3(0.92), lit) + vec3(0.14, 0.12, 0.08) * top;
	q = mix(q, vec3(max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION), shade.a);
	if (pit.z > 0.0 && !LIGHT_IS_DIRECTIONAL) {      // брошенный свет лежит на самом дне: светит вскользь, и без мягкого перехода пол остался бы чёрным
		float soft = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5 + paint * 0.25, 0.0, 1.0);
		q = vec3(0.34 * soft * soft * ATTENUATION);
	}
	q *= 1.0 - gem * 0.22;
	DIFFUSE_LIGHT += sunny / PI * q * 0.92;
	if (gem > 0.5) {
		float hh = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
		SPECULAR_LIGHT += sunny / PI * (smoothstep(0.90, 0.92, hh) * 0.9 + smoothstep(0.72, 0.75, hh) * 0.22) * a * (ALBEDO + 0.35);
	}
}
