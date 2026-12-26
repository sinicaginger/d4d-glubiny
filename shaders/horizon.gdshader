shader_type spatial;
// ГОРЫ НА ГОРИЗОНТЕ (scripts/dungeon/07f7_horizon.gd): вся земля мира крупным шагом, видна только дальше обычной дымки.
render_mode skip_vertex_transform, shadows_disabled, specular_disabled;
#include "res://shaders/far_haze.gdshaderinc"
uniform float water_y = -2.0;
uniform float from_m = 350.0;   // отсюда кончается обычная земля и начинается даль: конец дымки, а в кратере у старта — ближе него
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 v = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	float d = length(v);
	// Даль подвинута к самому концу дымки вдоль взгляда: на экране она там же, но закрывает собой всё, что за дымкой.
	// Иначе дома, вышки и деревья, целиком ушедшие в дымку, светились бы бледными силуэтами на фоне гор
	VERTEX = v * (d > from_m ? (from_m + (d - from_m) * 0.02) / d : 1.0);
	NORMAL = (VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	if (distance(wp, CAMERA_POSITION_WORLD) < from_m || wp.y < water_y) {
		discard;
	}
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 1.0;
	FOG = far_haze(wp, CAMERA_POSITION_WORLD);
}
