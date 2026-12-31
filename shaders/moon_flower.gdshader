shader_type spatial;
// Ночной цветок (scripts/dungeon/12z9d_calm_night.gd): стебель обычный, светятся только лепестки — всё, что синее зелёного.
render_mode cull_disabled;
uniform float glow = 2.2;
varying float seed;

void vertex() {
	seed = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z * 2.3;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float petal = smoothstep(0.0, 0.04, COLOR.b - COLOR.g);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	EMISSION = c * petal * glow * (0.85 + 0.15 * sin(TIME * 0.9 + seed));
}
