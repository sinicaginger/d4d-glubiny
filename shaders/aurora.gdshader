shader_type spatial;
// Сияние над снегами: ленты света спускаются с неба к вершине Ледяной короны. UV.x — вдоль ленты (1 — у короны), UV.y — 0 верх, 1 низ.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 low : source_color = vec3(0.25, 1.0, 0.70);
uniform vec3 high : source_color = vec3(0.45, 0.35, 1.0);
uniform float power = 0.0;
uniform float sway = 1.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

void vertex() {
	float t = TIME * 0.25;
	float k = sway * (1.0 - UV.x * 0.9);
	VERTEX.x += (sin(UV.x * 23.0 + t) + 0.5 * sin(UV.x * 51.0 - t * 1.7)) * 9.0 * k;
	VERTEX.z += (cos(UV.x * 19.0 - t * 0.8) + 0.5 * sin(UV.x * 43.0 + t * 1.3)) * 9.0 * k;
}

void fragment() {
	float ray = texture(noise, vec2(UV.x * 5.0 + TIME * 0.006, 0.3)).r * 0.6 + texture(noise, vec2(UV.x * 17.0 - TIME * 0.012, 0.7)).r * 0.4;
	ray = smoothstep(0.32, 0.72, ray);
	float up = 1.0 - UV.y;
	float body = smoothstep(0.0, 0.10, up) * pow(1.0 - up, 1.6);
	float ends = smoothstep(0.0, 0.12, UV.x);
	vec3 c = mix(low, high, smoothstep(0.15, 0.85, up + (ray - 0.5) * 0.2));
	ALBEDO = c * body * (0.25 + 1.15 * ray) * ends * power;
}
