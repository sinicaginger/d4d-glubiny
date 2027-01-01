shader_type spatial;
render_mode unshaded, shadows_disabled;
// Капля дождя (12b_world.gd, _wx_rain_tick). Под крышей, скалой и густой кроной капли не рисуются: cover — карта укрытий вокруг камеры,
// r — выше этой высоты открытое небо, ниже сухо; g — то же для крон, но в грозу сквозь них проходит доля капель drip
uniform sampler2D cover : filter_linear, repeat_disable;
uniform vec2 cover_at = vec2(0.0);      // угол карты, м
uniform float cover_size = 0.0;         // сторона карты, м (0 — карты нет)
uniform float drip = 0.0;
varying float far;

float rnd(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	vec3 w = MODEL_MATRIX[3].xyz;
	vec2 uv = (w.xz - cover_at) / max(cover_size, 0.001);
	if (cover_size > 0.0 && uv == clamp(uv, 0.0, 1.0)) {
		vec2 c = textureLod(cover, uv, 0.0).rg;
		if (w.y < c.r || (w.y < c.g && rnd(float(INSTANCE_ID) + 1.0) >= drip)) {
			VERTEX = vec3(0.0);
		}
	}
	far = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * smoothstep(0.6, 3.5, far);      // капля у самой камеры не встаёт толстой палкой
}
