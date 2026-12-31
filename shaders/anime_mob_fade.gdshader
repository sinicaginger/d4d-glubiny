shader_type spatial;
// Мультяшный свет гладких мобов и друзей: краска — цвет вершины. mod — вспышка от удара; этот — пока фигурка тает
render_mode cull_back, specular_disabled, depth_prepass_alpha;
uniform vec4 mod = vec4(1.0);
uniform float soft = 0.06;
uniform float rim = 0.35;
uniform float lift = 0.05;

void fragment() {
	vec3 c = COLOR.rgb;
	c = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	ALBEDO = c * mod.rgb;
	ALPHA = clamp(mod.a, 0.0, 1.0);
	float fr = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	EMISSION = ALBEDO * (lift + smoothstep(0.35, 0.6, fr) * rim * 0.5);
	ROUGHNESS = 1.0;
}

void light() {
	float k = smoothstep(-soft, soft, dot(NORMAL, LIGHT) - 0.02);
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * k * a * 0.74;
}
