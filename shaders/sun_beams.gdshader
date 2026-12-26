shader_type spatial;
// Столбы света у деревьев (day_cycle.tres → «Лучи солнца» → «Столбы у деревьев»): полоса стоит вдоль лучей солнца и поворачивается к глазам.
// Код — scripts/dungeon/07f8_sun_rays.gd.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 axis = vec3(0.3, 0.8, 0.3);   // к солнцу
uniform vec3 col = vec3(1.0);
varying float k;

void vertex() {
	// размер полосы: ширина и длина — в масштабе, низ стоит на земле
	vec3 base = MODEL_MATRIX[3].xyz;
	float wid = length(MODEL_MATRIX[0].xyz);
	float len = length(MODEL_MATRIX[1].xyz);
	vec3 p = base + axis * (VERTEX.y + 0.5) * len;
	vec3 see = CAMERA_POSITION_WORLD - p;
	vec3 side = normalize(cross(axis, see) + vec3(1e-4));
	p += side * VERTEX.x * wid * mix(1.0, 0.7, UV.y < 0.5 ? 1.0 : 0.0);
	float d = length(see);
	float to_sun = max(dot(normalize(-see), axis), 0.0);
	k = smoothstep(3.0, 10.0, d) * smoothstep(46.0, 26.0, d) * (0.45 + 0.9 * to_sun * to_sun)
			* (0.75 + 0.25 * sin(TIME * 0.5 + base.x * 1.7 + base.z * 2.3));
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float edge = (1.0 - x * x);
	float up = 1.0 - UV.y;   // 0 — земля, 1 — верх
	ALBEDO = col * (k * edge * edge * smoothstep(0.0, 0.3, up) * smoothstep(1.0, 0.35, up) * 0.95);
}
