shader_type spatial;
// Мясные монстры ночью (scripts/common/flesh_mesh.gd): рисованное мясо — чистый матовый цвет и мягкие широкие полосы мышц, без сырой фактуры и блеска.
// COLOR.a: 1 — мясо, 0.5 — светящаяся радужка, 0 — кость и зубы.
render_mode diffuse_toon, specular_disabled;
uniform vec3 eye : source_color = vec3(1.0, 0.12, 0.05);
uniform float eye_glow = 3.0;
instance uniform float flash = 0.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX += NORMAL * step(0.9, COLOR.a) * 0.010 * sin(TIME * 2.6 + VERTEX.y * 5.0 + VERTEX.x * 3.0);
}
void fragment() {
	vec3 c = COLOR.rgb;
	c = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	float meat = smoothstep(0.8, 1.0, COLOR.a);
	float iris = (1.0 - abs(COLOR.a - 0.5) * 4.0) * step(abs(COLOR.a - 0.5), 0.2);
	// мышцы: редкие плавные полосы чуть светлее
	float band = sin((at.y + 0.10 * sin(at.x * 7.0 + 1.0) + 0.08 * sin(at.z * 9.0)) * 26.0);
	c *= 1.0 + meat * (0.22 * smoothstep(0.35, 0.75, band) - 0.05);
	ALBEDO = c;
	ROUGHNESS = 0.9;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * (0.16 + 0.35 * rim * meat) + eye * eye_glow * iris + vec3(1.0, 0.75, 0.6) * flash * 0.7;
}
