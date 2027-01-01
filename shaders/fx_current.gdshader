shader_type spatial;
// ТОК ПО ВОДЕ: тонкие белые жилки бегут от места разряда и гаснут. Плоский круг на воде, UV2 — −1…1 (AskFx.disc).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 tint : source_color = vec4(0.66, 0.8, 1.0, 1.0);
uniform float age = 0.3;      // 0…1
uniform float radius = 7.0;
uniform float seed = 0.0;
uniform float glow = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV2 * radius;
	float r = length(UV2);
	float beat = floor(TIME * 14.0) * 1.7 + seed * 50.0;      // ломается рывками, а не плывёт
	vec2 w = p + (vec2(noise(p * 1.5 + beat), noise(p * 1.5 - beat + 9.0)) - 0.5) * 1.3;
	float n1 = abs(noise(w * 0.85 + seed * 31.0) - 0.5);
	float n2 = abs(noise(w * 2.1 + seed * 77.0 + beat * 0.2) - 0.5);
	float vein = exp(-n1 * 75.0) + exp(-n2 * 60.0) * 0.4;
	float veil = exp(-n1 * 13.0) * 0.2;
	float front = smoothstep(0.0, 0.35, age * 3.2 - r);                   // расходится от середины
	float rim = exp(-pow((age * 3.2 - r) * 5.0, 2.0)) * 0.25;
	float fade = pow(1.0 - age, 1.4) * (1.0 - smoothstep(0.55, 1.0, r));
	float some = 0.45 + 0.55 * noise(p * 0.5 + beat * 0.6);
	float white = vein * some * front * fade;
	float soft = (veil + rim) * front * fade;
	ALBEDO = (vec3(1.0) * white + tint.rgb * soft) * glow;
	ALPHA = clamp(white * 0.7 + soft * 0.35, 0.0, 1.0);
}
