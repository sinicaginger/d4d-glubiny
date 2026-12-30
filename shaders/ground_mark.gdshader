shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Пятно приёма на земле. Рисуется по глубине кадра, как наклейка: ложится и на землю, и на траву, и на камни, —
// поэтому видно и в высокой траве. Высоту земли берёт из маленькой карты h_tex, чтобы не красить никого выше колена.
// Форму и числа ставит scripts/common/ground_mark.gd.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D h_tex : filter_linear, repeat_disable;
uniform vec4 col : source_color = vec4(1.0, 0.4, 0.2, 1.0);
uniform vec3 at;             // центр или начало
uniform vec2 dir = vec2(0.0, 1.0);
uniform int kind = 0;        // 0 круг, 1 полоса, 2 веер
uniform float r = 2.0;       // радиус или длина, м
uniform float w = 1.0;       // половина ширины полосы, м
uniform float fan = 0.6;     // половина раствора веера
uniform float half_size = 3.0; // половина стороны карты высот, м
uniform float k = 0.0;       // насколько заполнилось
uniform float a = 1.0;       // общая яркость
uniform float hit = 0.0;     // вспышка удара
uniform float tall = 0.75;   // выше этого над землёй не красит, м

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, d);
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 p = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz - at;
	float up = p.y - texture(h_tex, p.xz / (half_size * 2.0) + 0.5).r;
	float f = dot(p.xz, dir);
	float s = dir.x * p.z - dir.y * p.x;
	float len = length(p.xz);
	float u;                   // 0 в начале, 1 у края
	float e;                   // до края, м (внутри больше нуля)
	if (kind == 0) {
		u = len / r;
		e = r - len;
	} else if (kind == 1) {
		u = f / r;
		e = min(min(f, r - f), w - abs(s));
	} else {
		u = len / r;
		float ang = abs(atan(s, f));
		e = min(r - len, (fan - ang) * max(len, 0.3));
	}
	float in_it = smoothstep(0.0, 0.05, e) * smoothstep(-0.8, -0.3, up) * smoothstep(tall, tall * 0.55, up);
	float rim = smoothstep(0.16, 0.06, e);
	float full = smoothstep(k + 0.02, k - 0.02, u);
	float edge = smoothstep(0.07, 0.0, abs(u - k)) * step(0.02, k) * step(k, 0.995);
	float al = max(max(0.22 + 0.4 * full, rim * 0.95), edge * 0.8);
	vec3 c = mix(col.rgb, vec3(1.0, 0.98, 0.9), max(hit * 0.4, rim * 0.3));
	// удар: ярче к краю, в середине видно траву
	float ring = kind == 1 ? smoothstep(0.55 * w, 0.0, e) : smoothstep(0.35, 1.0, u);
	al = mix(al, max(0.16 + 0.55 * ring, rim * 0.9), hit);
	ALBEDO = c;
	ALPHA = clamp(al * in_it * a * col.a, 0.0, 1.0);
}
