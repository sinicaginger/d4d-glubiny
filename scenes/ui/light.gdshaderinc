// Перевод цветов тёмного интерфейса в светлый (config/ui_look.tres): белое становится чернилами, чёрное — бумагой,
// цветное остаётся своего цвета, но темнеет, чтобы читалось на светлом. В «Воздухе» белое остаётся белым, чёрное — синей тенью.
uniform vec4 ink : source_color = vec4(0.1, 0.15, 0.29, 1.0);
uniform vec4 paper : source_color = vec4(0.97, 0.98, 1.0, 1.0);
uniform vec4 gold : source_color = vec4(0.6, 0.41, 0.06, 1.0);
uniform vec4 air_ink : source_color = vec4(1.0);
uniform vec4 air_shadow : source_color = vec4(0.1, 0.16, 0.4, 0.75);
uniform bool air = false;

vec4 light_flip(vec4 c) {
	float hi = max(c.r, max(c.g, c.b));
	float chroma = hi - min(c.r, min(c.g, c.b));
	float y = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	float lit = smoothstep(0.2, 0.62, y);
	float col = smoothstep(0.16, 0.34, chroma);
	if (air) {
		vec4 a = mix(vec4(air_shadow.rgb, c.a * air_shadow.a), vec4(air_ink.rgb, c.a), lit);
		return mix(a, vec4(c.rgb, c.a), col);
	}
	float a = mix(c.a, pow(c.a, 0.55), smoothstep(0.15, 0.5, c.a));
	vec3 n = mix(paper.rgb, ink.rgb, lit);
	vec3 own = c.rgb * min(1.0, 0.36 / max(y, 0.01));
	// жёлтое на белом выцветает: у него свой цвет
	float yel = smoothstep(0.1, 0.3, min(c.r, c.g) - c.b) * smoothstep(0.55, 0.8, c.g / max(c.r, 0.01)) * step(c.g, c.r * 1.02);
	own = mix(own, gold.rgb, yel * smoothstep(0.3, 0.6, y));
	return vec4(mix(n, own, col), mix(mix(c.a, a, lit), a, col));
}
