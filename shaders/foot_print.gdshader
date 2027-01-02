shader_type spatial;
// ОТПЕЧАТОК на земле (13h_tracks.gd): только затемняет то, что под ним, поэтому годится для травы, песка и снега.
// INSTANCE_CUSTOM: x — какой отпечаток, y — случайное число, z — насколько виден. COLOR — во что красит.
render_mode blend_mul, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float dark = 0.75;
uniform float fade = 1.0;
varying flat vec3 info;
varying flat vec3 tint;
varying float far_k;

void vertex() {
	info = INSTANCE_CUSTOM.xyz;
	tint = COLOR.rgb;
	float d = distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	far_k = 1.0 - smoothstep(55.0, 75.0, d);
}
float h2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
// расстояние до края овала, примерно: меньше нуля — внутри
float oval(vec2 p, vec2 c, vec2 r) {
	return (length((p - c) / r) - 1.0) * min(r.x, r.y);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;   // −y — вперёд
	float n = n2(p * 5.0 + info.y * 40.0);
	int kind = int(info.x + 0.5);
	float d = 1.0;
	float soft = 0.09;
	if (kind == 0) {           // лапка
		d = oval(p, vec2(0.0, 0.28), vec2(0.44, 0.36));
		d = min(d, oval(p, vec2(-0.56, -0.16), vec2(0.16, 0.22)));
		d = min(d, oval(p, vec2(-0.2, -0.5), vec2(0.17, 0.24)));
		d = min(d, oval(p, vec2(0.2, -0.5), vec2(0.17, 0.24)));
		d = min(d, oval(p, vec2(0.56, -0.16), vec2(0.16, 0.22)));
	} else if (kind == 1) {    // длинная лапка
		d = oval(p, vec2(0.0, 0.2), vec2(0.3, 0.62));
		d = min(d, oval(p, vec2(-0.25, -0.58), vec2(0.14, 0.2)));
		d = min(d, oval(p, vec2(0.25, -0.58), vec2(0.14, 0.2)));
	} else if (kind == 2) {    // копытце
		d = max(oval(p, vec2(0.0), vec2(0.58, 0.74)), 0.09 - abs(p.x) + 0.05 * p.y);
	} else if (kind == 3) {    // ласта
		float a = atan(p.x, 0.8 - p.y);
		d = max(length(p - vec2(0.0, 0.8)) - 1.3 - 0.13 * cos(a * 9.0), abs(a) - 0.62);
	} else if (kind == 4) {    // круглый
		d = oval(p, vec2(0.0), vec2(0.62)) + (n - 0.5) * 0.12;
	} else if (kind == 5) {    // подпалина
		d = oval(p, vec2(0.0), vec2(0.55)) + (n - 0.5) * 0.7;
		soft = 0.3;
	} else {                   // разрытая земля
		float m = n2(p * 11.0 + info.y * 17.0);
		d = oval(p, vec2(0.0), vec2(0.6)) + (n - 0.5) * 0.5 + (m - 0.5) * 0.3;
		soft = 0.12;
	}
	float in_k = 1.0 - smoothstep(-soft, soft, d);
	in_k *= 0.82 + 0.18 * n;
	ALBEDO = mix(vec3(1.0), tint, in_k * dark * fade * info.z * far_k);
}
