shader_type spatial;
// Трещины на жиле и завале: второй слой поверх камня. part — сколько уже выбито (0…1), at — куда ударили (в осях камня).
// Ставит scripts/dungeon/12z2_mining.gd. Рисунок ступеньками, под кубики.
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;

uniform float part = 0.0;
uniform vec3 at = vec3(0.0);
uniform vec4 col : source_color = vec4(0.03, 0.025, 0.03, 1.0);

varying vec3 lp;
varying vec3 ln;

vec3 rnd(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 p = (floor((lp - ln * 0.01) / 0.04) + 0.5) * 0.04;
	vec3 q = p * 2.1;
	vec3 c = floor(q);
	vec3 f = fract(q);
	float a = 9.0;
	float b = 9.0;
	for (int z = -1; z <= 1; z++) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec3 o = vec3(float(x), float(y), float(z));
		float d = length(o + rnd(c + o) - f);
		if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	float far = distance(p, at) / mix(0.3, 3.2, part);   // докуда дошли
	float wide = mix(0.035, 0.1, part) * clamp(1.25 - far, 0.0, 1.0);
	ALBEDO = col.rgb;
	ALPHA = step(b - a, wide) * step(0.001, part) * 0.75;
}
