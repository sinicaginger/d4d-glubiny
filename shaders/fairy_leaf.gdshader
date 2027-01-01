shader_type spatial;
// Листва и украшения сказочных деревьев (scripts/common/fairy_mesh.gd): каждая карточка повёрнута к камере, свет — от комка кроны, тремя красками.
// Точка — середина карточки, UV2 — угол карточки в метрах; COLOR: r — светлее или темнее, g — второй цвет, b — треплет ветер, a — 1: висит отвесно
render_mode cull_disabled, skip_vertex_transform;
#include "res://shaders/blight.gdshaderinc"
#include "res://shaders/sun_cast.gdshaderinc"
uniform vec2 body = vec2(6.0, 8.0);      // поперечник и рост того, что само себя не затеняет, м
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 c_light : source_color = vec3(0.8, 0.9, 0.4);
uniform vec3 c_mid : source_color = vec3(0.4, 0.7, 0.3);
uniform vec3 c_dark : source_color = vec3(0.1, 0.4, 0.35);
uniform vec3 c_two : source_color = vec3(1.0, 0.8, 0.4);
uniform float own = 0.0;
uniform float glow = 0.0;
uniform float clumps = 1.0;         // 0 — крона единая, 1 — каждое облачко со своим светом
uniform float fan = 0.0;           // 1 — веточка верхом повёрнута от середины комка: к краю кроны торчат острые кончики
uniform float deco = 0.0;          // 1 — украшение: R — свет, G — сколько цвета, B — сердцевина
uniform float soft = 0.12;
uniform float through = 0.35;
uniform float wind = 0.6;
varying vec2 bl_xz;
varying float base_tone;
varying float tone;
varying float two;
varying vec3 lit;
varying vec3 shade;
varying vec3 top;

void vertex() {
	vec3 org = MODEL_MATRIX[3].xyz;
	bl_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float still = wind * (1.0 - dread_wave.w);
	float ph = org.x * 0.13 + org.z * 0.17;
	float up = max(VERTEX.y, 0.0) * 0.1;
	vec3 o = vec3(sin(TIME * 0.9 + ph), 0.0, cos(TIME * 0.7 + ph * 1.3)) * 0.16 * still * min(up * sqrt(up), 2.5);
	float r = dot(VERTEX, vec3(1.7, 2.3, 1.1));
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + o + vec3(sin(TIME * 1.7 + r), sin(TIME * 2.1 + r * 1.7) * 0.6, cos(TIME * 1.9 + r * 2.3)) * 0.05 * still * COLOR.b;
	vec3 c = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	vec3 y = vec3(0.0, 1.0, 0.0);
	vec3 x = vec3(1.0, 0.0, 0.0);
	vec2 q = UV2 * s;
	if (COLOR.a > 0.5) {
		y = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		x = normalize(cross(y, vec3(0.0, 0.0, 1.0)) + vec3(1e-4, 0.0, 0.0));
		q.x += sin(TIME * 1.1 + r) * 0.09 * still * (UV.y > 0.5 ? 1.0 : 0.0);
	} else {
		float a = sin(TIME * 1.3 + r * 3.0) * 0.07 * still * COLOR.b;
		q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q;
		if (fan > 0.5) {
			vec2 d = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xy / s;
			float r2 = sin(r * 57.0) * 3.1;
			d = normalize(mix(vec2(sin(r2), cos(r2)) * 0.8 + vec2(0.0, 0.3), d, smoothstep(0.1, 0.6, length(d))) + vec2(1e-4));
			q = vec2(q.x * d.y + q.y * d.x, q.y * d.y - q.x * d.x);
		}
	}
	if (deco > 0.5) {      // плод чуть ближе к глазу, чем его веточка: соседние листья не закрывают, а вбок он не сдвигается
		c *= max(1.0 - length(UV2) * s * 3.0 / max(length(c), 0.1), 0.5);
	}
	VERTEX = c + x * q.x + y * q.y;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) + normalize(vec3(q, 1e-4)) * (COLOR.a > 0.5 ? 0.1 : mix(0.16, 0.55, clumps));
	base_tone = COLOR.r;
	two = COLOR.g;
}

void fragment() {
	vec4 c = texture(tex, UV);
	float lod = textureQueryLod(tex, UV).x;
	ALPHA = clamp(c.a * (1.0 + max(lod, 0.0) * 0.25), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	NORMAL = normalize(NORMAL);
	if (deco > 0.5) {
		vec3 k = pow(c.rgb, vec3(1.0 / 2.2));        // это не цвет, а доли
		vec3 b = mix(k.r < 0.6 ? c_dark * (0.4 + k.r) : vec3(k.r), c_mid * (0.35 + k.r * 0.75), k.g);
		b = mix(b, vec3(1.0, 0.75, 0.2), k.b);
		lit = b;
		top = b;
		shade = b * vec3(0.62, 0.56, 0.78);
		tone = 0.0;
		EMISSION = b * glow * smoothstep(0.35, 0.8, k.r);
	} else {
		float t = pow(dot(c.rgb, vec3(0.3333)), 1.0 / 2.2) - 0.5;   // рисунок листьев
		tone = (base_tone - 0.5) * 1.7 + t * 1.9;
		vec3 m = mix(c_mid, c_two, two);
		vec3 pic = c.rgb;
		lit = mix(m, pic, own);
		top = mix(mix(c_light, min(c_two * 1.25 + 0.06, vec3(1.0)), two), min(pic * 1.3, vec3(1.0)), own);
		shade = mix(mix(c_dark, c_dark * 0.55 + c_two * vec3(0.26, 0.24, 0.32), two), pic * vec3(0.45, 0.5, 0.65), own);
		lit *= 1.0 + t * 0.9;
		top *= 1.0 + t * 0.7;
		shade *= 1.0 + t * 1.1;
		EMISSION = lit * glow;
	}
	ALBEDO = mix(shade, lit, 0.45 + clamp(tone, -0.45, 0.4));
	vec3 was = max(ALBEDO, vec3(0.004));
	ALBEDO = max(blighted(ALBEDO, bl_xz), vec3(0.004));
	// днём ночь и порча цвета не меняют; иначе три краски сходятся к новому цвету
	float same = step(distance(was, ALBEDO), 0.002);
	lit = mix(ALBEDO * dot(lit, vec3(0.333)) / dot(was, vec3(0.333)), lit, same);
	top = mix(ALBEDO * dot(top, vec3(0.333)) / dot(was, vec3(0.333)), top, same);
	shade = mix(ALBEDO * dot(shade, vec3(0.333)) / dot(was, vec3(0.333)), shade, same);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// тень от соседних карточек не пестрит по кроне, а чужую спрашиваем уже за кроной
	LIGHT_VERTEX = VERTEX + (sun_cast.w * sun_cast_day > 0.0 ? cast_step_big(VIEW_MATRIX, body.x, body.y) : NORMAL * 1.2);
}

void light() {
	vec3 sunny = LIGHT_COLOR * cast_left_big(ATTENUATION, LIGHT, VIEW_MATRIX, LIGHT_IS_DIRECTIONAL);
	float n = dot(NORMAL, LIGHT) * 0.8 + tone;
	float a = LIGHT_IS_DIRECTIONAL ? mix(0.25, 1.0, ATTENUATION) : ATTENUATION;
	float k = smoothstep(-soft, soft, n + 0.02) * a;
	float h = smoothstep(-soft * 1.4, soft * 1.4, n - 0.74) * a;
	vec3 c = mix(mix(LIGHT_IS_DIRECTIONAL ? shade : vec3(0.0), lit, k), top, h);
	float back = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 3.0) * through * a;
	c += top * back * (0.6 + tone);
	// тёплое солнце не красит всё в жёлтый: половина его цвета уходит в белый
	vec3 lc = mix(vec3(dot(sunny, vec3(0.3, 0.55, 0.15))), sunny, LIGHT_IS_DIRECTIONAL ? 0.35 : 1.0);
	// край комка светится против неба
	c += mix(lit, top, 0.6) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.45 * k * (1.0 - deco) * mix(0.35, 1.0, clumps);
	DIFFUSE_LIGHT += lc / PI * c / ALBEDO * (LIGHT_IS_DIRECTIONAL ? 0.62 : 0.8);
}
