shader_type spatial;
// ПЕПЕЛ И СПОРЫ страшной ночи (scripts/dungeon/12z_dread.gd). Хлопья не моделируются: каждый живёт в кубе вокруг камеры и, выйдя за край,
// появляется с другой стороны. VERTEX — место в кубе 0..1, UV — угол хлопа, UV2 — случайные числа, y — очередь (при малом количестве остаются первые)
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float amount = 0.0;
uniform float box = 26.0;
uniform float size = 0.05;
uniform float fall = 0.35;
uniform float drift = 0.4;
uniform vec3 color : source_color = vec3(0.6);
uniform float light = 1.0;
varying float a;

void vertex() {
	float t = TIME;
	float r = UV2.x;
	vec3 p = VERTEX * box;
	p.y -= fall * (0.6 + 0.8 * r) * t;
	p.x += drift * (t * 0.5 + sin(t * (0.5 + r) + r * 40.0));
	p.z += drift * (t * 0.23 + cos(t * (0.4 + r * 0.7) + r * 70.0));
	vec3 eye = CAMERA_POSITION_WORLD;
	p = eye + (fract((p - eye) / box) - 0.5) * box;
	float d = distance(p, eye);
	a = smoothstep(1.0, 3.0, d) * (1.0 - smoothstep(box * 0.36, box * 0.5, d)) * step(UV2.y, amount);
	float turn = t * (r - 0.5) * 3.0 + r * 50.0;
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (UV * vec2(1.0, 0.45 + 0.55 * abs(sin(t * (0.7 + r) + r * 9.0))));
	vec3 v = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	v.xy += q * size * (0.5 + r) * step(0.001, a);
	VERTEX = v;
	NORMAL = vec3(0.0, 0.0, 1.0);
	COLOR = vec4(UV, r, 1.0);
}

void fragment() {
	float l = length(COLOR.xy) + 0.12 * sin(atan(COLOR.y, COLOR.x) * 5.0 + COLOR.z * 20.0) + 0.1 * sin(atan(COLOR.y, COLOR.x) * 2.0 + COLOR.z * 50.0);
	ALBEDO = color * light;
	ALPHA = (1.0 - smoothstep(0.55, 0.95, l)) * a * 0.85;
}
