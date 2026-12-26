shader_type spatial;
// витая верёвка: косые пряди по UV (x — вокруг, y — метры вдоль). Цвета — config/rope.tres
uniform vec3 color : source_color = vec3(0.82, 0.66, 0.42);
uniform vec3 color_dark : source_color = vec3(0.5, 0.36, 0.2);
uniform float twist = 14.0;
uniform sampler2D tex : source_color, repeat_enable, filter_nearest_mipmap;
uniform bool use_tex = false;

void fragment() {
	float s = abs(fract(UV.x * 2.0 + UV.y * twist) * 2.0 - 1.0);
	vec3 c = mix(color_dark, color, smoothstep(0.05, 0.5, s));
	if (use_tex) {
		c = texture(tex, vec2(UV.x, UV.y)).rgb;
	}
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
