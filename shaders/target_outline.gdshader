shader_type spatial;
// Обводка цели, шаг 2: тот же враг, сдвинутый на экране на толщину линии, — рисуется только там, где его самого нет.
// Таких сдвигов восемь (по кругу), вместе они дают ровную линию в пикселях при любом расстоянии и любой форме.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 1;

uniform vec4 color : source_color = vec4(1.0, 0.05, 0.05, 1.0);
uniform vec2 shift = vec2(0.0);   // пикселей при высоте экрана 1080
uniform bool flat_pic = false;
uniform bool billboard = false;
uniform sampler2D pic : filter_nearest;

void vertex() {
	mat4 mv = MODELVIEW_MATRIX;
	if (billboard) {
		mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3])
				* mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_MATRIX = mv;
	}
	vec4 p = PROJECTION_MATRIX * mv * vec4(VERTEX, 1.0);
	p.xy += shift * (2.0 / 1080.0) * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * p.w;
	POSITION = p;
}

void fragment() {
	if (flat_pic && texture(pic, UV).a < 0.5) {
		discard;
	}
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
