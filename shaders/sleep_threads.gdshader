shader_type spatial;
// НИТИ ЛУНАТИКА (SleepRig): пять тонких светящихся лент от темени, локтей и кистей вверх, в темноту. Одна сетка и один вызов на всех пятерых.
// UV.x — край ленты (−1…1), UV.y — доля высоты, UV2.x — номер нити, UV2.y — 1 у огонька в месте, где нить держит
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
uniform vec4 color : source_color = vec4(1.0, 0.36, 0.16, 1.0);
uniform vec4 knot : source_color = vec4(1.0, 0.66, 0.38, 1.0);
uniform float tall = 4.5;              // докуда видно, м
uniform float wide = 0.007;            // половина ширины с ореолом, м
instance uniform vec3 p0;
instance uniform vec3 p1;
instance uniform vec3 p2;
instance uniform vec3 p3;
instance uniform vec3 p4;
instance uniform float cut = 0.0;      // порваны: 0 держат, 1 ушли вверх
instance uniform float seed = 0.0;
varying float fine;
varying float thin;
void vertex() {
	int i = int(UV2.x + 0.5);
	vec3 p = i == 0 ? p0 : (i == 1 ? p1 : (i == 2 ? p2 : (i == 3 ? p3 : p4)));
	float t = UV.y * UV.y;
	float h = mix(t, 1.0, cut) * tall;
	float free = cut * (1.0 - UV.y);      // нижний конец порванной нити хлещет
	vec3 top = vec3(p.x * 0.62, p.y, p.z * 0.62);
	vec3 at = mix(p, top, h / tall) + vec3(0.0, h, 0.0);
	float s = TIME * 1.3 + float(i) * 2.1 + seed;
	at.x += sin(s + h * 1.7) * 0.012 * t + sin(h * 9.0 + s * 9.0) * 0.16 * free;
	at.z += cos(s * 0.9 + h * 1.5) * 0.012 * t + cos(h * 8.0 + s * 8.0) * 0.16 * free;
	vec3 v = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
	float px = abs(v.z) * 1.6 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);      // не тоньше точки экрана, иначе рябит
	if (UV2.y > 0.5) {
		v += vec3(UV.x, COLOR.r * 2.0 - 1.0, 0.0) * max(0.030, px * 2.0) * (1.0 - cut);
		v.z += 0.03;
		thin = 1.0;
	} else {
		vec3 up = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		vec2 side = normalize(vec2(up.y, -up.x) + vec2(1e-5, 0.0));
		float w = max(wide, px * 2.6);
		thin = pow(wide / w, 0.35);
		v.xy += side * UV.x * w;
	}
	fine = (1.0 - h / tall) * (1.0 - cut * cut);
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
	VERTEX = v;
}
void fragment() {
	if (UV2.y > 0.5) {
		float r = length(vec2(UV.x, COLOR.r * 2.0 - 1.0));
		ALBEDO = mix(color.rgb, knot.rgb, smoothstep(0.5, 0.2, r)) * 2.6;
		ALPHA = (smoothstep(0.34, 0.24, r) + 0.35 * pow(max(0.0, 1.0 - r), 2.0)) * fine;
	} else {
		float a = abs(UV.x);
		ALBEDO = mix(color.rgb, knot.rgb, smoothstep(0.35, 0.0, a) * 0.35) * 2.6;
		ALPHA = (smoothstep(0.42, 0.18, a) * 0.95 + 0.22 * pow(1.0 - a, 2.0)) * thin * pow(fine, 1.2);
	}
}
