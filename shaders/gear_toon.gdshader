shader_type spatial;
// Аниме-вещи героя (AnimeGear): та же рисовка, что у героя из файла (vrm_toon), плюс металл с нарисованным отражением неба и земли.
// Цвет вершины — тень в углублениях; его прозрачность 0 — место светится само. Маска: R — ткань, G — блеск, B — металл.
render_mode cull_disabled, specular_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D mask : filter_linear_mipmap_anisotropic, hint_default_black;
uniform vec4 steel : source_color = vec4(1.0);      // оттенок стали (редкость вещи)
uniform float soft = 0.06;
uniform float rim = 0.35;
uniform float lift = 0.06;
instance uniform vec4 mod = vec4(1.0);
instance uniform float glow = 0.0;

varying vec2 gloss;

void fragment() {
	vec3 t = texture(tex, UV).rgb;
	vec3 k = texture(mask, UV).rgb;
	gloss = k.gb;
	float sat = max(t.r, max(t.g, t.b)) - min(t.r, min(t.g, t.b));
	float iron = k.b * (1.0 - smoothstep(0.16, 0.34, sat));
	t *= mix(vec3(1.0), steel.rgb, iron);
	float ao = COLOR.r;
	t *= mix(vec3(0.42, 0.34, 0.46), vec3(1.0), smoothstep(0.15, 0.95, ao));
	vec3 n = normalize(NORMAL);
	// отражение: небо сверху, тёмная полоса у горизонта, тёплая земля снизу
	vec3 r = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz);
	float up = r.y;
	vec3 env = mix(vec3(0.62, 0.55, 0.50), vec3(0.30, 0.30, 0.38), smoothstep(-0.60, -0.08, up));
	env = mix(env, vec3(1.14, 1.12, 1.10), smoothstep(-0.03, 0.12, up));
	env = mix(env, vec3(0.70, 0.75, 0.86), smoothstep(0.25, 0.90, up));
	t *= mix(vec3(1.0), env * 1.10, k.b * 0.85);
	ALBEDO = t * mod.rgb * 0.86;
	float fr = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	EMISSION = ALBEDO * (lift + glow) + ALBEDO * smoothstep(0.35, 0.6, fr) * rim * mix(0.5, 0.9, k.b) + t * (1.0 - COLOR.a) * 0.9;
	ROUGHNESS = 1.0;
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	float e = smoothstep(-soft, soft, d - 0.02) * a;
	vec3 c = mix(LIGHT_IS_DIRECTIONAL ? vec3(0.60, 0.53, 0.68) * 0.72 : vec3(0.0), vec3(1.0), e);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * c * 0.74;
	vec3 h = normalize(LIGHT + VIEW);
	float s = pow(max(dot(NORMAL, h), 0.0), mix(12.0, 130.0, gloss.x));
	s = mix(s, smoothstep(0.35, 0.55, s), 0.6) * gloss.x * e;
	SPECULAR_LIGHT += LIGHT_COLOR / PI * s * mix(vec3(0.35), ALBEDO * 1.9 + 0.12, gloss.y);
}
