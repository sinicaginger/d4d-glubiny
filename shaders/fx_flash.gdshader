shader_type spatial;
// ВСПЫШКА СВЕТА: мягкое сияние, две длинные тонкие иглы и тающее кольцо. Всегда лицом к камере и чуть ближе к ней, чем сам удар.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 tint : source_color = vec4(0.72, 0.86, 1.0, 1.0);
uniform float glow = 1.0;
uniform float size = 1.0;     // полуразмер, м
uniform float near = 0.5;     // на сколько метров ближе к камере
uniform float age = 0.3;      // 0…1
uniform float turn = 0.0;     // наклон игл, рад
uniform float ring = 0.5;     // яркость кольца
uniform float haze = 1.0;     // сила мягкого сияния
uniform float needle = 1.0;   // яркость игл

void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	c.xyz *= max(0.3, 1.0 - near / max(length(c.xyz), 0.01));
	vec2 q = (UV - 0.5) * 2.0;
	c.xy += mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * q * size;
	POSITION = PROJECTION_MATRIX * c;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float fade = pow(1.0 - age, 2.0);
	float edge = 1.0 - smoothstep(0.75, 1.0, r);
	float px = fwidth(q.x) + 1e-5;
	float core = exp(-r * r * mix(170.0, 320.0, age)) * 1.3;
	float mist = (exp(-r * 6.0) * 0.30 + (haze > 1.0 ? exp(-r * r * 7.0) * 0.16 : 0.0)) * haze;
	float go = 0.35 + 0.65 * (1.0 - pow(1.0 - min(1.0, age * 3.0), 3.0));   // иглы вырастают
	float t = max(0.009 * (1.0 - age * 0.6), px * 0.7);
	float n1 = exp(-pow(q.y / t, 2.0)) * pow(max(0.0, 1.0 - abs(q.x) / go), 1.1);
	float n2 = exp(-pow(q.x / t, 2.0)) * pow(max(0.0, 1.0 - abs(q.y) / (go * 0.42)), 1.6) * 0.7;
	float n0 = exp(-abs(q.y) / 0.03) * pow(max(0.0, 1.0 - abs(q.x) / go), 2.0) * 0.22;
	float rr = mix(0.10, 0.62, 1.0 - pow(1.0 - age, 3.0));
	float rw = max(0.010, px * 0.8);
	float o = (exp(-pow((r - rr) / rw, 2.0)) * 0.65 + exp(-abs(r - rr) / 0.05) * 0.16) * ring;
	float white = core * fade + (n1 + n2) * needle * fade * 1.1 + o * fade * 0.8;
	float soft = (mist + n0 * needle) * fade;
	vec3 col = vec3(1.0) * white + mix(vec3(1.0), tint.rgb, 0.75) * soft;
	ALBEDO = col * glow * edge * tint.a;
	ALPHA = clamp(white * 0.8 + soft * (haze > 1.0 ? 0.75 : 0.55), 0.0, 1.0) * edge * tint.a;
}
