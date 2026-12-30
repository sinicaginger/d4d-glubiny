shader_type spatial;
// ПРЯМОЙ СЛЕД: укол, хвост стрелы и магии. Луч света с мягким ореолом. Узел смотрит осью −Z вперёд, полоса сама повёрнута к камере. UV.x — от хвоста (0) к носу (1).
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 tint : source_color = vec4(0.72, 0.86, 1.0, 1.0);
uniform float glow = 1.0;
uniform float len = 2.0;
uniform float width = 0.5;
uniform float melt = 0.0;
uniform float seed = 0.0;
uniform float veil = 0.5;
uniform float threads = 0.6;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 ax = -normalize(MODEL_MATRIX[2].xyz);
	vec3 p = at - ax * len * (1.0 - UV.x);
	vec3 side = cross(ax, CAMERA_POSITION_WORLD - p);
	side = length(side) > 0.001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	p += side * (UV.y - 0.5) * width;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float y = (UV.y - 0.5) * 2.0;
	float x = UV.x;
	float along = pow(x, 1.6) * (1.0 - smoothstep(0.93, 1.0, x)) * smoothstep(melt * 1.1 - 0.3, melt * 1.1 + 0.25, x + 0.1);
	float px = fwidth(y) + 1e-5;
	float w = max(0.035, px * 0.7);
	float line = exp(-pow(y / w, 2.0)) * min(1.0, 0.035 / w * 1.6);
	float halo = exp(-abs(y) / 0.16) * 0.42 * (1.0 - smoothstep(0.7, 1.0, abs(y)));
	// две нити обвивают луч
	float amp = 0.30 * (1.0 - x) + 0.16 + melt * 0.25;
	float th = 0.0;
	for (int i = 0; i < 2; i++) {
		float c = sin(x * 7.0 + seed * 6.28 + float(i) * 3.14) * amp;
		th += exp(-pow((y - c) / max(0.028, px * 0.7), 2.0)) * 0.55;
	}
	float fade = 1.0 - melt;
	float white = line * 1.2 * fade + th * threads * fade * fade * smoothstep(0.1, 0.5, x) * (1.0 - smoothstep(0.8, 0.95, x));
	float soft = halo * (0.55 + veil * 0.8) * fade;
	vec3 col = vec3(1.0) * white + mix(vec3(1.0), tint.rgb, 0.7) * soft;
	ALBEDO = col * glow * along * tint.a;
	ALPHA = clamp(white * 0.8 + soft * 0.62, 0.0, 1.0) * along * tint.a;
}
