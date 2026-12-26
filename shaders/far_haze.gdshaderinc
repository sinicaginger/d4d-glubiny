// Дымка вдали: как обычная дымка окружения, но горы и холмы выше horizon_mist в ней не тонут.
// Общее для земли (ground_smooth.gdshader) и горизонта (horizon.gdshader): на стыке цвет одинаковый.
// Передаёт scripts/dungeon/07f7_horizon.gd из окружения и config/world.tres → «Вид и даль».
global uniform vec4 far_fog;    // начало, конец, кривая, густота
global uniform vec4 far_col;    // цвет дымки, w — отчётливость гор (0 — горизонт выключен)
global uniform vec4 far_lift;   // высота, где низинная дымка начинает таять, за сколько метров тает, как быстро горы бледнеют, м; w — высота снега
global uniform vec2 far_low;    // туман в низинах: до какой высоты стоит, густота (0 — нет)

// туман в низинах, как у самого движка (fog_height): чем ниже его верха, тем гуще
float low_mist(float y) {
	return 1.0 - exp(min(0.0, (y - far_low.x) * far_low.y));
}

vec4 far_haze(vec3 wp, vec3 eye) {
	float d = distance(wp, eye);
	float f = clamp(pow(smoothstep(far_fog.x, far_fog.y, d), far_fog.z) * far_fog.w, 0.0, 1.0);
	float seen = far_col.w * smoothstep(far_lift.x, far_lift.x + far_lift.y, wp.y) * exp(-max(d - far_fog.y, 0.0) / far_lift.z);
	return vec4(far_col.rgb, max(min(f, 1.0 - seen), low_mist(wp.y)));
}
