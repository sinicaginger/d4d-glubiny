shader_type spatial;
// Пыль вместо мультяшного облачка: те же клубы, что у дыма костра. Клуб растёт и тает с краёв. COLOR — цвет и густота (частицы ведут сами)
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

uniform sampler2D smoke_t : repeat_disable, filter_linear_mipmap;
varying flat vec3 cell;      // какая картинка и густота
varying flat float turn;

void vertex() {
	float r = fract(sin(float(INSTANCE_ID) * 12.9898 + 4.1) * 43758.5453);
	cell = vec3(mod(floor(r * 4.0), 2.0) * 0.5, floor(r * 2.0) * 0.5, COLOR.a);
	float a = r * TAU;
	vec2 v = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 w = c + (INV_VIEW_MATRIX[0].xyz * v.x + INV_VIEW_MATRIX[1].xyz * v.y) * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	NORMAL = vec3(0.0, 1.0, 0.0);
	// вплотную к глазам клуб не закрывает экран
	cell.z *= smoothstep(0.5, 2.0, distance(w, CAMERA_POSITION_WORLD));
}

void fragment() {
	vec4 v = texture(smoke_t, cell.xy + clamp(UV, vec2(0.004), vec2(0.996)) * 0.5);
	float e = (1.0 - cell.z) * 0.4;
	ALBEDO = COLOR.rgb * (0.7 + 0.3 * v.g);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALPHA = smoothstep(e, e + 0.6, v.a) * cell.z;
}
