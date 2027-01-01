shader_type spatial;
// Свой дом в аниме-виде (scripts/common/home_look.gd). Цвет — в вершинах, мазки — слой картинки sprites/home/paint.png,
// тень с чёткой границей своей краской, как у героя (look из config/anime.tres).
// COLOR.a — слой / 8. UV — метры вдоль мазков. UV2.x — кромка (светлее), UV2.y — насколько глубоко место (тень в щелях).
// render_mode cull_disabled нужен листьям и лепесткам.
#include "res://shaders/sun_cast.gdshaderinc"
#include "res://shaders/blight.gdshaderinc"
render_mode cull_disabled, specular_disabled;
uniform sampler2DArray paint : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int look = 1;
uniform float glow = 0.0;           // ночью фонари и окна светят сильнее
varying flat int kind;
varying vec3 wpos;
varying vec3 dark;

void vertex() {
	kind = int(COLOR.a * 8.0 + 0.5);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (kind == 6 && !FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float size = kind == 0 ? 2.6 : (kind == 1 ? 1.1 : (kind == 2 ? 1.6 : (kind == 5 ? 0.5 : 1.3)));
	vec3 k = texture(paint, vec3(UV / size, float(min(kind, 7)))).rgb * 2.0;
	vec3 t = c * pow(k, vec3(kind == 0 ? 0.9 : (kind == 3 ? 1.0 : (kind == 1 ? 1.25 : 1.6))));
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	t *= mix(vec3(0.86, 0.84, 0.98), vec3(1.05, 1.02, 0.96), smoothstep(-0.5, 0.7, up));
	if (kind == 3) {        // красная черепица на закате не уходит в малиновый
		t = mix(vec3(dot(t, vec3(0.3, 0.59, 0.11))), t, 0.86) * vec3(1.02, 1.06, 1.0);
	}
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	vec3 own = t / max(max(t.r, max(t.g, t.b)), 0.02);
	dark = mix(vec3(0.62, 0.56, 0.80), own * vec3(0.80, 0.62, 0.84), 0.32 * smoothstep(0.05, 0.4, sat));
	if (kind == 3) {
		dark *= vec3(0.96, 1.2, 0.96);
	}
	// кромка: неровный светлый мазок по углам дерева, камня и черепицы
	float rub = smoothstep(0.35, 0.8, UV2.x) * smoothstep(0.78, 1.02, k.g);
	t = mix(t, t * 1.45 + vec3(0.02, 0.016, 0.01), rub * 0.75);
	t *= mix(vec3(1.0), dark * 0.75, smoothstep(0.0, 1.0, UV2.y));
	if (kind == 7) {
		ALBEDO = c * 0.5;
		EMISSION = c * (0.7 + 1.5 * glow);
	} else {
		ALBEDO = max(blighted(t, wpos.xz), vec3(0.003));
	}
	ROUGHNESS = 1.0;
	LIGHT_VERTEX = VERTEX + cast_step_big(VIEW_MATRIX, 9.0, 7.0);
}

void light() {
	vec3 sunny = LIGHT_COLOR * cast_left_big(ATTENUATION, LIGHT, VIEW_MATRIX, LIGHT_IS_DIRECTIONAL);
	float d = dot(NORMAL, LIGHT);
	float sun = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.0;
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	float lit = LIGHT_IS_DIRECTIONAL && look == 1 ? smoothstep(0.02, 0.10, d) : smoothstep(-0.25, 0.75, d);
	vec3 q = mix(dark * sun * 0.42, vec3(0.94), lit * a);
	if (LIGHT_IS_DIRECTIONAL && look == 1) {
		q += vec3(0.10, 0.09, 0.06) * smoothstep(0.66, 0.72, d) * a;
		q += vec3(0.16, 0.05, 0.03) * smoothstep(-0.02, 0.03, d) * (1.0 - smoothstep(0.05, 0.14, d)) * a;   // тёплая кайма
	}
	DIFFUSE_LIGHT += sunny / PI * q * 0.8;
}
