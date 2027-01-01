shader_type spatial;
// Рисованные растения и вещи (scripts/common/anime_plant.gd): цвет в вершинах, свет с чёткой тенью, как у героя.
// COLOR.a — насколько точку качает ветер. UV.x — поперёк листа (−1…1), UV.y — вдоль (0…1). UV2.x — что это:
// 0 гладкое с бликом (ягода, шляпка), 1 лист с жилкой, 2 лепесток, 3 кристалл, 4 матовое (корни, мох). UV2.y — светится ли само.
#include "res://shaders/blight.gdshaderinc"
render_mode cull_disabled, specular_disabled;
#include "res://shaders/sun_cast.gdshaderinc"
uniform float wind = 0.5;
uniform int look = 1;
uniform float glow = 1.0;
varying vec2 at;
varying vec3 dark;
varying vec3 deep;
varying flat int kind;

void vertex() {
	vec3 org = MODEL_MATRIX[3].xyz;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	kind = int(UV2.x + 0.5);
	float ph = org.x * 0.7 + org.z * 0.9 + VERTEX.x * 2.0;
	vec3 o = vec3(sin(TIME * 1.7 + ph) + 0.5 * sin(TIME * 3.1 + ph * 2.0), 0.0, cos(TIME * 1.4 + ph * 1.3)) * 0.06 * wind * (1.0 - dread_wave.w) * COLOR.a;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(o, 0.0)).xyz;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float x = abs(UV.x);
	if (kind == 1) {
		float w = fwidth(UV.x) * 1.2;
		float side = abs(fract(UV.y * 5.0 - x * 0.9) - 0.5);
		c *= mix(1.0, 1.16, smoothstep(0.1, 0.9, UV.y));
		c = mix(c, c * 1.5 + 0.015, (1.0 - smoothstep(0.07, 0.07 + w, x)) * 0.65);          // жилка посередине
		c = mix(c, c * 0.82, (1.0 - smoothstep(0.05, 0.12, side)) * smoothstep(0.1, 0.3, x) * 0.7);
		c *= UV.x > 0.0 ? 1.07 : 0.93;                                                       // половинки листа под разным светом
	} else if (kind == 2) {
		c = mix(c * vec3(0.72, 0.60, 0.80), c, smoothstep(0.0, 0.45, UV.y));                 // к середине цветка темнее
		c = mix(c, c * 0.86, (1.0 - smoothstep(0.02, 0.10, abs(fract(UV.x * 1.5 + 0.5) - 0.5))) * (1.0 - smoothstep(0.45, 0.8, UV.y)));
		c = mix(c, min(c * 1.25 + 0.03, vec3(1.0)), smoothstep(0.72, 0.98, max(x, UV.y)) * 0.6);
	}
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * (FRONT_FACING ? 1.0 : -1.0);
	c *= mix(vec3(0.84, 0.84, 0.98), vec3(1.05, 1.02, 0.96), smoothstep(-0.5, 0.7, up));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	if (kind == 3) {
		float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		c = mix(c, min(c * 1.7 + 0.08, vec3(1.0)), smoothstep(0.35, 0.95, rim) * 0.6);
	}
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	vec3 own = c / max(max(c.r, max(c.g, c.b)), 0.02);
	dark = mix(vec3(0.62, 0.58, 0.82), own * vec3(0.72, 0.74, 0.86), 0.45 * smoothstep(0.05, 0.4, sat));
	deep = c;
	ALBEDO = max(blighted(c, at), vec3(0.003));
	EMISSION = c * UV2.y * glow;
	ROUGHNESS = 1.0;
	LIGHT_VERTEX = VERTEX + cast_step(VIEW_MATRIX, 0.9, 0.9);
}

void light() {
	vec3 sunny = LIGHT_COLOR * cast_left(ATTENUATION, LIGHT, VIEW_MATRIX, LIGHT_IS_DIRECTIONAL);
	float d = dot(NORMAL, LIGHT);
	// листья и лепестки просвечивают: с изнанки не чёрные
	if (kind == 1 || kind == 2) {
		d = max(d, -d * 0.7);
	}
	float sun = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.0;
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	float lit = LIGHT_IS_DIRECTIONAL && look == 1 ? smoothstep(0.02, 0.10, d) : smoothstep(-0.25, 0.75, d);
	vec3 q = mix(dark * sun * 0.46, vec3(0.94), lit * a);
	if (kind == 0 || kind == 3) {        // круглый мультяшный блик
		float s = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
		q += vec3(0.55) * smoothstep(0.955, 0.965, s) * a * (LIGHT_IS_DIRECTIONAL ? 1.0 : 0.4);
	}
	DIFFUSE_LIGHT += sunny / PI * q * 0.8;
}
