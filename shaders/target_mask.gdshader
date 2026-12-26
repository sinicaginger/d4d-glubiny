shader_type spatial;
// Обводка цели, шаг 1: ничего не рисует, только помечает в трафарете (stencil), где на экране стоит враг.
// Без проверки глубины: трава и камни перед врагом не попадают внутрь обводки.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 1;

uniform bool flat_pic = false;   // картинка (Sprite3D), а не модель: форму берём из прозрачности
uniform bool billboard = false;
uniform sampler2D pic : filter_nearest;

void vertex() {
	if (billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3])
				* mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
}

void fragment() {
	if (flat_pic && texture(pic, UV).a < 0.5) {
		discard;
	}
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
