shader_type spatial;
// Лучи из окон храма в пыльном воздухе. UV — середина своего окна на рисунке. UV2.y: 0 — у стекла, 1 — конец луча. sun — куда до солнца в осях храма, power — сила.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/chapel_glass.gdshaderinc"
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform float power = 0.0;
uniform vec3 tint = vec3(1.0);
varying vec3 p;

void vertex() {
	float on = step(0.08, dot(NORMAL, sun));
	VERTEX = on > 0.5 && power > 0.001 ? VERTEX - sun * UV2.y * 14.0 : vec3(0.0);
	p = VERTEX;
}

void fragment() {
	if (!ch_inside(p)) {
		discard;
	}
	vec3 c = textureLod(glass, UV, 5.5).rgb;
	ALBEDO = (c + 0.8 * dot(c, vec3(0.33))) * tint * power * (1.0 - UV2.y) * smoothstep(0.0, 0.8, p.y);
}
