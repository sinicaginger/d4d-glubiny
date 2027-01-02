shader_type spatial;
// СТИХИЯ НА КЛИНКЕ: тонкая плёнка поверх оружия (накладка material_overlay), пока оно держит стихию.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_back;

uniform int el = 2;           // 1 огонь, 2 вода, 3 земля, 4 гроза
uniform vec4 tint : source_color = vec4(0.66, 0.84, 1.0, 1.0);
uniform float k = 1.0;        // сила: последние секунды слабеет
uniform float lum = 1.0;      // ночью темнее

varying vec3 wp;
varying vec3 wn;

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.006 / max(length(v.xyz), 0.1);      // на 6 мм ближе к камере: иначе плёнка прячется под гранями самого оружия
	POSITION = PROJECTION_MATRIX * v;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float side = wp.x + wp.z;
	float a;
	vec3 c = tint.rgb;
	if (el == 2) {            // вода: блик по краю, струйки бегут вниз
		a = 0.06 + rim * 0.3 * (0.5 + 0.5 * wn.y) + smoothstep(0.58, 0.85, noise(vec2(side * 60.0, wp.y * 9.0 + TIME * 1.3))) * 0.42;
		c = vec3(0.3, 0.66, 1.0);
	} else if (el == 1) {     // жар: тлеет изнутри
		float n = noise(vec2(side * 22.0, wp.y * 22.0 - TIME * 1.3)) * 0.65 + noise(vec2(side * 50.0, wp.y * 50.0 - TIME * 2.0)) * 0.35;
		a = 0.05 + smoothstep(0.35, 0.85, n) * 0.6;
		c = mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.55, 0.16), smoothstep(0.5, 0.9, n));
	} else if (el == 4) {     // ток: тонкие жилки вспыхивают и гаснут
		float n = noise(vec2(side * 30.0 + floor(TIME * 9.0) * 3.7, wp.y * 34.0));
		float here = smoothstep(0.52, 0.72, noise(vec2(side * 7.0 - floor(TIME * 9.0) * 2.3, wp.y * 6.0 + floor(TIME * 9.0) * 1.7)));      // каждый миг искрит в другом месте
		a = 0.05 + rim * 0.2 + here * 0.12 + (1.0 - smoothstep(0.0, 0.09, abs(n - 0.5))) * here;
		c = mix(c, vec3(1.0), 0.4);
	} else {                  // пыльца: редкие крупинки
		float n = h2(floor(vec2(side * 60.0, wp.y * 60.0)));
		a = 0.05 + rim * 0.15 + smoothstep(0.93, 1.0, n) * (0.45 + 0.35 * sin(TIME * 2.0 + n * 90.0));
	}
	ALBEDO = c * a * k * lum;
}
