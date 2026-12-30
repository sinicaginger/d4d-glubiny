shader_type spatial;
render_mode diffuse_toon, specular_disabled;
// Злые друзья ночью (scripts/common/night_shade.gd): тёмное матовое тело, край чуть светится. Лицо — night_face.gdshader.
uniform vec3 edge : source_color = vec3(0.55, 0.25, 0.95);
uniform float edge_k = 0.6;
instance uniform float flash = 0.0;
void fragment() {
	vec3 c = COLOR.rgb;
	c = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	ALBEDO = c;
	ROUGHNESS = 0.85;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = c * 0.35 + edge * rim * edge_k * 0.5 + vec3(0.8, 0.7, 1.0) * flash * 0.7;
}
