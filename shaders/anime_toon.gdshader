shader_type spatial;
// Мультяшный свет для гладких аниме-фигур: ровный свет, мягкая граница тени, тёплый край у кожи, блик на волосах, светлый контур.
// Краска вершины — номер в палитре (UV2.x), тон — UV2.y; лицо — картинка с прозрачным фоном (UV).
render_mode cull_back, specular_disabled;

uniform vec4 pal[16] : source_color;
uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic, hint_default_transparent, repeat_disable;
uniform sampler2D face_shut : source_color, filter_linear_mipmap_anisotropic, hint_default_transparent, repeat_disable;
uniform bool has_face = false;
uniform float phase = 0.0;
uniform float soft = 0.06;          // мягкость границы света и тени
uniform float rim = 0.35;
uniform float lift = 0.06;          // свой слабый свет: в тени краски не гаснут
instance uniform vec4 mod = vec4(1.0);
instance uniform float glow = 0.0;

varying flat int role;
varying float tone;

void vertex() {
	role = int(UV2.x + 0.5);
	tone = UV2.y;
}

void fragment() {
	vec3 c = pal[role].rgb;
	// тон: не чёрная тень, а та же краска темнее и насыщеннее
	vec3 deep = c * mix(vec3(0.62, 0.50, 0.62), vec3(0.78, 0.58, 0.55), float(role == 0));
	c = mix(deep, c, clamp(tone, 0.0, 1.0));
	vec3 n = normalize(NORMAL);
	if (role == 1) {                       // волосы: полоса блеска поперёк прядей
		vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		float h = dot(n, normalize(VIEW + up * 0.75));
		float band = smoothstep(0.955, 0.975, h) * smoothstep(0.80, 0.98, tone);
		c = mix(c, c * 1.25 + vec3(0.16, 0.14, 0.13), band * 0.75);
	}
	if (has_face && UV.x > 0.001) {
		float t = fract(TIME * 0.23 + phase);
		float s = step(t, 0.028) + step(0.5, t) * step(t, 0.525) * step(0.6, fract(TIME * 0.0575 + phase));
		vec4 f = mix(texture(face, UV), texture(face_shut, UV), clamp(s, 0.0, 1.0));
		c = mix(c, f.rgb, f.a);
	}
	ALBEDO = c * mod.rgb;
	float fr = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	EMISSION = ALBEDO * (lift + glow) + ALBEDO * smoothstep(0.35, 0.6, fr) * rim * 0.5;
	ROUGHNESS = 1.0;
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float k = smoothstep(-soft, soft, d - 0.02);
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	float e = k * a;
	// граница света на коже тёплая
	float edge = (1.0 - abs(e * 2.0 - 1.0)) * float(role == 0);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (vec3(e) + vec3(0.22, 0.03, 0.0) * edge) * 0.74;
}
