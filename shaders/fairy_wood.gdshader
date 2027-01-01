shader_type spatial;
// Стволы сказочных деревьев и грибы (scripts/common/fairy_mesh.gd): цвет в вершинах, нарисованные полосы коры, мох сверху, свет в два тона.
// COLOR.a — сколько полос; UV: x — вокруг ствола, y — метры вдоль
#include "res://shaders/blight.gdshaderinc"
#include "res://shaders/sun_cast.gdshaderinc"
uniform vec2 body = vec2(1.2, 9.0);      // поперечник и рост того, что само себя не затеняет, м
uniform float moss = 0.0;
uniform vec3 moss_color : source_color = vec3(0.4, 0.6, 0.2);
uniform float soft = 0.38;
uniform float wind = 0.6;
varying vec3 wpos;
varying vec3 shade;
varying vec4 along;                // откуда от оси ветви эта точка и путь вдоль неё: рисунок коры течёт по изгибу
varying float groove;              // борозда между жилами ствола
varying float fold;                // складка между жилами: темнее, и мох в ней

float h21(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float cloudy(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float mist(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec2 a = i.xy + i.z * vec2(37.0, 17.0);
	vec2 b = a + vec2(37.0, 17.0);
	vec4 lo = vec4(h21(a), h21(a + vec2(1.0, 0.0)), h21(a + vec2(0.0, 1.0)), h21(a + vec2(1.0, 1.0)));
	vec4 hi = vec4(h21(b), h21(b + vec2(1.0, 0.0)), h21(b + vec2(0.0, 1.0)), h21(b + vec2(1.0, 1.0)));
	vec4 m = mix(lo, hi, f.z);
	return mix(mix(m.x, m.y, f.x), mix(m.z, m.w, f.x), f.y);
}

void vertex() {
	vec3 org = MODEL_MATRIX[3].xyz;
	float ph = org.x * 0.13 + org.z * 0.17;
	float up = max(VERTEX.y, 0.0) * 0.1;
	vec3 o = vec3(sin(TIME * 0.9 + ph), 0.0, cos(TIME * 0.7 + ph * 1.3)) * 0.16 * wind * (1.0 - dread_wave.w) * min(up * sqrt(up), 2.5);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(o, 0.0)).xyz;
	fold = UV2.x;
	groove = UV2.y;
	along = CUSTOM0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 b = pow(COLOR.rgb, vec3(2.2));
	float ny = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	// кора: широкие мягкие мазки вдоль ствола, между ними тонкие тёмные чёрточки
	float bark = COLOR.a;
	float near = 1.0 - smoothstep(20.0, 50.0, -VERTEX.z);
	vec3 flow = along.w * vec3(0.3, 0.24, 0.17);
	float s = mist(along.xyz * 3.2 + flow + 9.0);
	b *= mix(1.0, 0.72 + 0.56 * s, bark);
	float s2 = 0.5;
	if (near > 0.0) {            // вдали этих волокон всё равно не видно
		s2 = mist(along.xyz * 13.0 + flow * 2.6 + s * 1.5 + 30.0);
		float line = smoothstep(0.6, 0.74, mist(along.xyz * 12.0 + flow * 1.6 + s * 1.6 + 60.0));
		// волокна: тонкие длинные линии по ходу ветви
		float grain = mist(along.xyz * 30.0 + flow * 5.0 + s * 3.0 + 90.0);
		b *= mix(1.0, 0.78 + 0.4 * smoothstep(0.25, 0.7, grain), bark * near);
		b *= mix(1.0, 0.84 + 0.32 * s2, bark * near);
		b = mix(b, b * vec3(0.55, 0.47, 0.44), line * 0.45 * bark * near);
	}
	b *= mix(1.0, 0.42, fold * fold * bark);
	float m = COLOR.a * moss * step(0.001, moss);
	float patch_ = cloudy(wpos.xz * 1.6 + wpos.y * 0.7) * 0.6 + cloudy(wpos.xz * 5.0 - wpos.y * 3.0) * 0.25;
	b = mix(b, moss_color * (0.75 + 0.5 * s2), 0.75 * smoothstep(0.0, 0.3, (ny * 0.3 + 0.1 + fold * 0.5 + groove * 1.6) * m - patch_));
	ALBEDO = max(blighted(b, wpos.xz), vec3(0.004));
	shade = ALBEDO * vec3(0.92, 0.85, 0.86);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = 0.85;                     // под кроной неба почти не видно
	LIGHT_VERTEX = VERTEX + cast_step(VIEW_MATRIX, body.x, body.y);
}

void light() {
	vec3 sunny = LIGHT_COLOR * cast_left(ATTENUATION, LIGHT, VIEW_MATRIX, LIGHT_IS_DIRECTIONAL);
	float n = dot(NORMAL, LIGHT);
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.1, 0.7, ATTENUATION) : ATTENUATION;
	// у самой границы света тень от собственных граней рябит — там её заменяет сам поворот к солнцу
	a = mix(1.0, a, smoothstep(0.08, 0.42, n));
	float k = smoothstep(0.0, soft * 1.6, n) * a;
	vec3 c = mix(LIGHT_IS_DIRECTIONAL ? shade * (0.95 + 0.25 * n) : vec3(0.0), ALBEDO, k);
	c *= 1.0 + 0.16 * smoothstep(-soft, soft, n - 0.6) * a;
	vec3 lc = mix(vec3(dot(sunny, vec3(0.3, 0.55, 0.15))), sunny, LIGHT_IS_DIRECTIONAL ? 0.35 : 1.0);   // тёплое солнце не красит кору в рыжий
	DIFFUSE_LIGHT += lc / PI * c / ALBEDO * 0.8;
}
