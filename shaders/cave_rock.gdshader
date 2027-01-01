shader_type spatial;
// Камень пещер (scripts/common/cave_mesh.gd, config/cave_look.tres): рисунок породы со сколами и трещинами, светлые рёбра,
// тёмные углы, мягкий рисованный свет от факелов. COLOR — цвет стены, a — ребро или угол; UV и UV2.x — цвет пола.
render_mode specular_disabled;
uniform sampler2D wall_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wall_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D wall_hgt : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_hgt : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float wall_m = 9.0;       // метров на картинку
uniform float ground_m = 9.0;
uniform float deep = 1.0;
uniform float ribs = 0.6;
varying vec3 wpos;
varying vec3 wnl;
varying float paint;
varying vec3 dark;

float h3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnl = NORMAL;
}

void fragment() {
	vec3 nn = normalize(wnl);
	vec3 w = pow(abs(nn), vec3(6.0));
	w /= w.x + w.y + w.z;
	float a = n3(wpos * 0.45);
	float b = n3(wpos * vec3(3.2, 1.5, 3.2) + a * 3.0);
	float flo = smoothstep(0.55, 0.8, nn.y + (b - 0.5) * 0.25);      // пол: граница рваная
	vec3 s = vec3(0.0);
	vec3 o = vec3(0.0);
	float h = 0.0;
	if (flo < 0.99) {
		vec3 g = wpos / wall_m;
		vec3 t;
		if (w.x > 0.02) {
			vec2 u = vec2(g.z, -g.y);
			s += texture(wall_tex, u).rgb * w.x;
			h += texture(wall_hgt, u).r * w.x;
			vec2 q = texture(wall_nrm, u).xy * 2.0 - 1.0;
			o += vec3(0.0, q.y, q.x) * w.x;
		}
		if (w.y > 0.02) {
			vec2 u = g.xz;
			s += texture(wall_tex, u).rgb * w.y;
			h += texture(wall_hgt, u).r * w.y;
			vec2 q = texture(wall_nrm, u).xy * 2.0 - 1.0;
			o += vec3(q.x, 0.0, -q.y) * w.y;
		}
		if (w.z > 0.02) {
			vec2 u = vec2(g.x, -g.y);
			s += texture(wall_tex, u).rgb * w.z;
			h += texture(wall_hgt, u).r * w.z;
			vec2 q = texture(wall_nrm, u).xy * 2.0 - 1.0;
			o += vec3(q.x, q.y, 0.0) * w.z;
		}
		s /= max(textureLod(wall_tex, vec2(0.5), 12.0).rgb, vec3(0.02));
	}
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * s;
	if (flo > 0.01) {
		vec2 u = wpos.xz / ground_m;
		vec3 gs = texture(ground_tex, u).rgb / max(textureLod(ground_tex, vec2(0.5), 12.0).rgb, vec3(0.02));
		vec2 q = texture(ground_nrm, u).xy * 2.0 - 1.0;
		c = mix(c, pow(vec3(UV, UV2.x), vec3(2.2)) * gs, flo);
		h = mix(h, texture(ground_hgt, u).r, flo);
		o = mix(o, vec3(q.x, 0.0, -q.y) * 0.7, flo);
	}
	c *= 1.0 - 0.55 * clamp(deep, 0.0, 1.5) * (1.0 - smoothstep(0.05, 0.38, h));
	paint = (a - 0.5) * 0.5 + (b - 0.5) * 0.3;
	c *= 1.0 + 0.22 * (smoothstep(0.35, 0.7, a) - 0.5);
	// ребро светлее, угол темнее
	float bend = COLOR.a - 0.5;
	c *= mix(1.0, 0.45, ribs * smoothstep(0.02, 0.30, bend));
	float rub = smoothstep(0.06, 0.20, -bend + (b - 0.5) * 0.12 + (h - 0.5) * 0.06);
	c = mix(c, c * 1.55 + vec3(0.016, 0.015, 0.016), ribs * rub);
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	vec3 own = c / max(max(c.r, max(c.g, c.b)), 0.01);
	dark = mix(vec3(0.60, 0.60, 0.86), own * vec3(0.8, 0.72, 0.95), clamp(sat * 3.0, 0.0, 0.6));
	vec3 nw = normalize(nn + o * deep * 1.1);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = 1.0;
}

void light() {
	float d = dot(NORMAL, LIGHT) + paint * 0.3;
	float lit = smoothstep(-0.15, 0.55, d);
	float top = smoothstep(0.55, 0.85, d);
	vec3 q = mix(dark * 0.22, vec3(0.85), lit) + vec3(0.16, 0.13, 0.08) * top;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * q * ATTENUATION;
}
