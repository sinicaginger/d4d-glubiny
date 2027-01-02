shader_type spatial;
// Травинки на площадках утёса: снизу темнее, к кончику светлее, покачиваются.
render_mode cull_disabled, specular_disabled;
uniform vec3 tint : source_color = vec3(0.35, 0.6, 0.2);
varying float up;
varying float lot;
void vertex() {
	vec3 w = MODEL_MATRIX[3].xyz;
	lot = fract(sin(dot(w.xz, vec2(12.9, 78.2))) * 437.5);
	up = UV.y;
	VERTEX.xz += vec2(0.07, 0.04) * up * up * sin(TIME * 1.6 + w.x * 0.5 + w.z * 0.4 + lot * 2.0);
}
void fragment() {
	ALBEDO = tint * mix(0.55, 1.35, up) * mix(0.85, 1.15, lot);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
}
