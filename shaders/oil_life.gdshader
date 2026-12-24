shader_type spatial;
// жизнь чистого озера: рыбки (kind 0) ходят кругами под водой, светлячки (kind 1) парят. INSTANCE_CUSTOM: радиус, сдвиг, скорость, высота
uniform int kind = 0;
uniform vec4 col : source_color;
uniform float glow = 0.0;
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float a = c.y * 6.2832 + TIME * c.z;
	if (kind == 0) {
		vec3 b = VERTEX.xzy * (0.7 + 0.7 * fract(c.y * 37.0));   // призма ложится носом вперёд
		vec3 n = NORMAL.xzy;
		float sw = sin(TIME * 9.0 + c.y * 40.0 + b.z * 6.0) * 0.06 * (0.5 - b.z);
		vec3 v = b + vec3(sw, 0.0, 0.0);
		float r = c.x + sin(a * 3.0) * 0.8;
		vec3 at = vec3(cos(a) * r, c.w, sin(a) * r);
		vec3 f = vec3(-sin(a), 0.0, cos(a)) * sign(c.z);
		vec3 s = vec3(f.z, 0.0, -f.x);
		VERTEX = at + s * v.x + vec3(0.0, v.y, 0.0) + f * v.z;
		NORMAL = normalize(s * n.x + vec3(0.0, n.y, 0.0) + f * n.z);
	} else {
		float r = c.x + sin(TIME * 0.31 + c.y * 50.0) * 1.6;
		VERTEX += vec3(cos(a) * r, c.w + sin(TIME * 0.8 + c.y * 30.0) * 0.5, sin(a) * r);
	}
}
void fragment() {
	ALBEDO = col.rgb;
	ROUGHNESS = 0.4;
	EMISSION = col.rgb * glow;
}
