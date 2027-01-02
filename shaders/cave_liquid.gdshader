shader_type spatial;
// Вода, лава, кислота в рисованных пещерах: плавные разводы вместо клеток. Поля те же, что у прежней жидкости (08b_rooms.gd).
render_mode cull_disabled, depth_draw_opaque;
uniform vec4 col : source_color = vec4(0.2, 0.4, 0.8, 1.0);
uniform float glow = 0.3;
uniform float alpha = 0.75;
uniform float fall = 0.0;
uniform float t = 0.0;
instance uniform vec4 shore = vec4(0.0);      // берег слева, справа, сзади, спереди
varying vec3 wp;

float h2(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.13);
}
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float hot = step(1.2, glow);
	float time = TIME;
	vec3 c;
	float e;
	if (fall > 0.5) {
		vec2 p = vec2(UV.x * 5.0, UV.y * 2.2 - time * 2.2);
		float n = n2(p * vec2(1.6, 0.5)) * 0.6 + n2(p * vec2(3.7, 0.9)) * 0.4;
		float s = smoothstep(0.55, 0.75, n);
		c = col.rgb * (0.7 + 0.5 * n) + vec3(0.35) * s * (1.0 - hot * 0.6);
		e = 0.5 + n;
		float side = smoothstep(0.0, 0.18, UV.x + (n - 0.5) * 0.15) * smoothstep(1.0, 0.82, UV.x + (n - 0.5) * 0.15);
		ALPHA = alpha * side;
	} else {
		vec2 p = wp.xz * 0.8;
		vec2 w = vec2(n2(p + time * 0.09), n2(p.yx + 7.0 - time * 0.07)) - 0.5;
		float n = n2(p * 1.3 + w * 2.2 + time * 0.05);
		float v = 1.0 - abs(n2(p * 1.9 + w * 2.6 - time * 0.04) * 2.0 - 1.0);
		float line = smoothstep(0.91, 0.98, v) * smoothstep(0.35, 0.7, n);
		// сколько до берега, м: край рваный
		vec4 to = mix(vec4(9.0), vec4(UV.x, 1.0 - UV.x, UV.y, 1.0 - UV.y) * 2.0, shore);
		float far = min(min(to.x, to.y), min(to.z, to.w)) - 0.3 * n2(wp.xz * 2.1) - 0.1 * n2(wp.xz * 6.3);
		if (hot > 0.5) {
			// остывшая корка тёмная, между ней светится
			float crust = smoothstep(0.52, 0.72, n + 0.12 * (v - 0.5));
			crust = max(crust, 1.0 - smoothstep(0.06, 0.24, far));
			c = mix(col.rgb, col.rgb * vec3(0.16, 0.09, 0.1), crust);
			e = mix(0.75 + 0.5 * v, 0.05, crust);
		} else {
			c = col.rgb * (0.65 + 0.5 * n) + vec3(0.22, 0.26, 0.28) * line;
			c *= 0.35 + 0.65 * smoothstep(-0.05, 0.45, far);
			c += vec3(0.16, 0.2, 0.22) * smoothstep(0.1, 0.0, abs(far - 0.06 - 0.05 * sin(time * 0.9 + n * 9.0)));
			e = 0.5 + 0.7 * n + line * 0.6;
		}
		ALPHA = alpha * smoothstep(-0.02, 0.05, far);
	}
	ALBEDO = c;
	EMISSION = col.rgb * glow * e * mix(0.5, 0.62, hot);
	ROUGHNESS = mix(0.3, 0.9, hot);
	SPECULAR = mix(0.5, 0.1, hot);
}
