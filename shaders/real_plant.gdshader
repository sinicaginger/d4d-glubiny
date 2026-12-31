shader_type spatial;
// Реалистичные растения (scripts/common/real_plant.gd): цветы, грибы, кристаллы, травинки — цвет в вершинах, без картинок.
// COLOR — цвет, a — насколько точку качает ветер; UV.x — блеск (кристалл), UV.y — свечение насквозь (лепестки, листья)
render_mode cull_disabled;
#include "res://shaders/blight.gdshaderinc"
varying vec2 bl_xz;
uniform float wind = 0.5;
uniform float wind_speed = 1.0;

void vertex() {
	bl_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec3 org = MODEL_MATRIX[3].xyz;
	float t = TIME * wind_speed;
	float ph = org.x * 0.7 + org.z * 0.9 + VERTEX.x * 2.0;
	vec3 o = vec3(sin(t * 1.7 + ph) + 0.5 * sin(t * 3.1 + ph * 2.0), 0.0, cos(t * 1.4 + ph * 1.3)) * 0.06 * wind * (1.0 - dread_wave.w) * COLOR.a;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(o, 0.0)).xyz;
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = blighted(ALBEDO, bl_xz);
	BACKLIGHT = ALBEDO * UV.y;
	// лепестки и листья с изнанки освещены как с лица: свет приходит сверху
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = mix(0.8, 0.12, UV.x);
	SPECULAR = mix(0.25, 0.7, UV.x);
	EMISSION = ALBEDO * UV.x * 0.25;
}
