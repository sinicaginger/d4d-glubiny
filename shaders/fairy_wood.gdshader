shader_type spatial;
// Стволы сказочных деревьев и грибы (scripts/common/fairy_mesh.gd): цвет в вершинах, нарисованные полосы коры, мох сверху, свет в два тона.
// COLOR.a — сколько полос; UV: x — вокруг ствола, y — метры вдоль
#include "res://shaders/blight.gdshaderinc"
uniform float moss = 0.0;
uniform vec3 moss_color : source_color = vec3(0.4, 0.6, 0.2);
uniform float soft = 0.12;
uniform float wind = 0.6;
varying vec3 wpos;
varying vec3 shade;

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

void vertex() {
	vec3 org = MODEL_MATRIX[3].xyz;
	float ph = org.x * 0.13 + org.z * 0.17;
	float up = max(VERTEX.y, 0.0) * 0.1;
	vec3 o = vec3(sin(TIME * 0.9 + ph), 0.0, cos(TIME * 0.7 + ph * 1.3)) * 0.16 * wind * (1.0 - dread_wave.w) * min(up * sqrt(up), 2.5);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(o, 0.0)).xyz;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 b = pow(COLOR.rgb, vec3(2.2));
	float round_ = abs(fract(UV.x) * 2.0 - 1.0);      // без шва там, где картинка смыкается
	float ny = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	// кора: длинные пластины с тёмными щелями, на рёбрах светлее; бугры ловят свет
	float bark = COLOR.a;
	vec2 q = vec2(round_ * 5.0 + sin(UV.y * 1.3) * 0.35 + cloudy(vec2(round_ * 3.0, UV.y * 0.7)) * 1.3, UV.y * 0.55);
	float s = cloudy(q * vec2(1.6, 1.0));
	float s2 = cloudy(vec2(round_ * 16.0 + 7.0, UV.y * 2.6));
	float plate = 1.0 - abs(cloudy(q * vec2(2.1, 1.3) + 3.7) * 2.0 - 1.0);
	float hgt = smoothstep(0.35, 0.95, plate * 0.75 + s2 * 0.35);
	float near = 1.0 - smoothstep(30.0, 80.0, -VERTEX.z);
	b *= mix(1.0, mix(1.2, 0.62, hgt), bark * near);
	b = mix(b, b * vec3(1.12, 1.0, 0.86), s * bark * 0.7);
	b *= 1.0 + 0.16 * (s2 - 0.5) * bark * near;
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	vec3 gr;
	float bump = smoothstep(0.35, 0.95, plate * 0.95);
	gr = sign(det) * (dFdx(-bump) * r1 + dFdy(-bump) * r2);      // мелкая рябь только красит: в свете она мельтешит
	NORMAL = normalize(abs(det) * NORMAL - gr * 0.06 * bark * near + NORMAL * 1e-9);
	float m = COLOR.a * moss * step(0.001, moss);
	float patch_ = cloudy(wpos.xz * 1.6 + wpos.y * 0.7) * 0.6 + cloudy(wpos.xz * 5.0 - wpos.y * 3.0) * 0.25;
	b = mix(b, moss_color * (0.75 + 0.5 * s2), smoothstep(0.0, 0.22, m * 0.85 - patch_ + ny * 0.7 * m));
	ALBEDO = max(blighted(b, wpos.xz), vec3(0.004));
	shade = ALBEDO * vec3(0.62, 0.56, 0.68);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = mix(0.8, 0.5, COLOR.a);                     // под кроной неба почти не видно
}

void light() {
	float n = dot(NORMAL, LIGHT);
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.1, 0.7, ATTENUATION) : ATTENUATION;
	float k = smoothstep(-soft, soft, n - 0.08) * a;
	vec3 c = mix(LIGHT_IS_DIRECTIONAL ? shade : vec3(0.0), ALBEDO, k);
	c *= 1.0 + 0.16 * smoothstep(-soft, soft, n - 0.6) * a;
	vec3 lc = mix(vec3(dot(LIGHT_COLOR, vec3(0.3, 0.55, 0.15))), LIGHT_COLOR, LIGHT_IS_DIRECTIONAL ? 0.35 : 1.0);   // тёплое солнце не красит кору в рыжий
	DIFFUSE_LIGHT += lc / PI * c / ALBEDO * 0.8;
}
