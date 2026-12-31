shader_type spatial;
// ОБЛАКО: мягкий ком, края тают. Живое: чуть колышется.
render_mode cull_back, shadows_disabled, diffuse_lambert_wrap;
uniform vec3 tint : source_color = vec3(1.0, 0.97, 0.95);
uniform vec3 low : source_color = vec3(0.86, 0.84, 0.95);
uniform float dark = 0.0;
uniform float show = 1.0;
varying vec3 at;
void vertex() {
	at = VERTEX;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * (sin(w.x * 5.0 + TIME * 1.4) * sin(w.y * 6.0 - TIME) * sin(w.z * 5.0 + TIME * 1.1)) * 0.10;
}
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(low, tint, smoothstep(-0.7, 0.6, at.y));
	EMISSION = ALBEDO * (0.3 - dark * 0.2);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = smoothstep(0.05, 0.6, f) * 0.95 * show;
}
