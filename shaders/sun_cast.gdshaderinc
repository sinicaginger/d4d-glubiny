// ЧУЖАЯ ТЕНЬ на рисованных фигурах, камнях и растениях. Их теневая сторона светлая и своей краской — так нарисовано, и раньше
// она оставалась такой же под деревом и за скалой. Здесь тень спрашивают не в самой точке, а чуть ближе к солнцу, уже снаружи
// фигуры: собственная тень так не мешает, а чужая гасит солнце целиком, как на земле.
// sun_cast: xyz — куда к солнцу, w — сила (config/anime.tres → cast_dark). 0 — как было. Ставит _sun_place (12b_world.gd)
global uniform vec4 sun_cast;
// деревьям и домам — только днём (1): точка отходит к солнцу на несколько метров, и ночью до неё не достал бы свет костра
global uniform float sun_cast_day;

// на сколько м отойти к солнцу, чтобы выйти из фигуры: wide — поперёк, tall — вверх
vec3 cast_step(mat4 view, float wide, float tall) {
	if (sun_cast.w <= 0.0) return vec3(0.0);
	float t = min(wide / max(length(sun_cast.xz), 0.05), tall / max(sun_cast.y, 0.05));
	return (view * vec4(sun_cast.xyz * t, 0.0)).xyz;
}

// сколько солнца оставить теневой краске; у ламп и у чужого солнца (окна с примеркой) — всё
float cast_left(float at, vec3 light, mat4 view, bool sun) {
	if (!sun || sun_cast.w <= 0.0 || dot(light, (view * vec4(sun_cast.xyz, 0.0)).xyz) < 0.999) return 1.0;
	return mix(1.0, smoothstep(0.15, 0.7, at), sun_cast.w);
}

vec3 cast_step_big(mat4 view, float wide, float tall) {
	return sun_cast_day > 0.0 ? cast_step(view, wide, tall) : vec3(0.0);
}

float cast_left_big(float at, vec3 light, mat4 view, bool sun) {
	return mix(1.0, cast_left(at, light, view, sun), sun_cast_day);
}
