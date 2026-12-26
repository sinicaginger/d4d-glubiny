shader_type spatial;
// Знамёна замков: выцветшая ткань с рваным низом и вышитым мечом. UV — 0..1 по полотнищу, v — вниз; UV2 — ширина и высота, м.
render_mode cull_disabled;
#include "res://shaders/blight.gdshaderinc"
uniform vec3 cloth = vec3(0.1, 0.01, 0.015);
uniform vec3 sign_col = vec3(0.45, 0.4, 0.3);
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float wind = 1.0;
varying vec2 xz;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	xz = w.xz;
	float t = TIME * 1.1 + w.x * 0.7 + w.z * 0.5;
	float k = UV.y * UV.y * wind;
	VERTEX += NORMAL * (0.16 + 0.13 * sin(t + UV.y * 4.0) + 0.05 * sin(t * 2.3 + UV.x * 3.0 + UV.y * 7.0)) * k * UV2.y * 0.35;
}

float box(vec2 p, vec2 b) {
	vec2 q = abs(p) - b;
	return max(q.x, q.y);
}

void fragment() {
	vec2 m = UV * UV2;
	float n = texture(noise, m * 0.35 + UV2 * 0.13).r;
	float n2 = texture(noise, m * 1.7).r;
	// низ рваный: два языка и бахрома, кое-где дыры
	float tail = 0.80 + 0.16 * abs(UV.x - 0.5) * 2.0;
	float a = step(UV.y, tail + (n - 0.5) * 0.35 - 0.04 * n2);
	a *= step(0.17, n + (1.0 - UV.y) * 0.12);
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec2 p = vec2(m.x - UV2.x * 0.5, m.y - UV2.y * 0.40);
	float s = UV2.x * 0.5;
	float d = min(box(p - vec2(0.0, s * 0.35), vec2(s * 0.075, s * 0.95)), min(box(p + vec2(0.0, s * 0.62), vec2(s * 0.42, s * 0.06)), box(p + vec2(0.0, s * 0.85), vec2(s * 0.05, s * 0.25))));
	d = min(d, length(p + vec2(0.0, s * 1.12)) - s * 0.11);
	float trim = step(min(m.x, UV2.x - m.x), 0.09) * step(0.03, min(m.x, UV2.x - m.x));
	float w = fwidth(m.x);
	float sg = max(1.0 - smoothstep(-w, w, d), trim) * smoothstep(0.25, 0.5, n2 + 0.15);
	vec3 c = mix(cloth, sign_col, sg * 0.75);
	c = mix(c, vec3(dot(c, vec3(0.4))) * 1.25 + 0.012, 0.22 + 0.35 * UV.y * n);   // выцвело
	c *= 0.7 + 0.55 * n2;
	ALBEDO = blighted(c, xz);
	BACKLIGHT = ALBEDO * 0.6;
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
}
