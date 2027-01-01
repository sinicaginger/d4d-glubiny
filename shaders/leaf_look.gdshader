shader_type spatial;
// Вид одного листа листопада (scripts/common/leaf_fall.gd). Картинка sprites/fairy/fall.png: четыре листа в ряд, серый — ровно цвет листа
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
#include "res://shaders/blight.gdshaderinc"
uniform sampler2D tex : filter_linear_mipmap, repeat_disable;
uniform float near = 1.2;            // вплотную к глазам лист не закрывает экран
varying vec2 at;
varying float see;

void vertex() {
	// согнут вдоль жилки, кончик завёрнут; на земле почти плоский
	float k = mix(0.35, 1.0, INSTANCE_CUSTOM.z);
	float f = abs(VERTEX.x) * 0.7 * k;
	float c = (VERTEX.z * VERTEX.z * 0.55) * k;
	NORMAL = normalize(vec3(-sign(VERTEX.x) * 0.55 * k, 1.0, -VERTEX.z * 1.1 * k));
	VERTEX.y += f + c;
	UV.x = (UV.x + floor(INSTANCE_CUSTOM.y + 0.5)) * 0.25;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at = w.xz;
	see = INSTANCE_CUSTOM.x * smoothstep(near * 0.4, near, distance(w, CAMERA_POSITION_WORLD));
}

void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = max(blighted(COLOR.rgb * clamp(1.0 + (t.r - 0.5) * 3.2, 0.3, 1.6), at), vec3(0.004));
	ALPHA = t.a * see;
	ROUGHNESS = 1.0;
	// лист тонкий: солнце просвечивает его насквозь
	BACKLIGHT = ALBEDO * 0.7;
}
