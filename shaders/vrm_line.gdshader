shader_type spatial;
// Цветная линия вокруг нарисованной модели: та же краска, только тёмная. Толщина — в точках экрана на 1080, вдали тоньше.
render_mode unshaded, cull_front, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, hint_default_white;
uniform float width = 1.2;
uniform float cut = 0.5;
instance uniform vec4 mod = vec4(1.0);

void vertex() {
	float d = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	VERTEX += NORMAL * clamp(d * 0.00085, 0.0006, 0.0028) * width * smoothstep(30.0, 14.0, d);
}

void fragment() {
	vec4 t = texture(tex, UV);
	if (t.a < cut) discard;
	ALBEDO = t.rgb * mix(vec3(0.40, 0.26, 0.36), vec3(0.50, 0.25, 0.20), t.r) + vec3(0.020, 0.006, 0.010) * mod.rgb;
}
