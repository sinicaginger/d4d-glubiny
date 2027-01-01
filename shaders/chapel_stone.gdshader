shader_type spatial;
// Храм (scripts/common/chapel_mesh.gd): камень, черепица, дерево, звёздный свод. Свет с чёткой границей, как у своего дома (home_toon.gdshader).
// COLOR.a × 8: 0 — стена из блоков, 1 — дерево, 2 — резной камень, 3 — черепица, 4 — свод со звёздами, 5 — плиты пола, 6 — лист, 7 — огонь, 8 — ткань.
// Солнце в зале проходит только через окна: цвет берётся с того места витража, через которое луч попал в точку.
render_mode cull_disabled, specular_disabled, skip_vertex_transform;
#include "res://shaders/blight.gdshaderinc"
#include "res://shaders/chapel_far.gdshaderinc"
#include "res://shaders/chapel_glass.gdshaderinc"
uniform sampler2DArray paint : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int look = 1;
uniform float glow = 0.0;           // ночь: 0..1
uniform float stained = 1.0;        // сила цветных пятен
varying flat int kind;
varying vec3 wpos;
varying vec3 lpos;
varying vec3 dark;
varying float room;

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	kind = int(COLOR.a * 8.0 + 0.5);
	lpos = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = ch_pull((VIEW_MATRIX * vec4(wpos, 1.0)).xyz, IN_SHADOW_PASS);
	NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
}

// кладка: x — кромка камня 0..1, y — номер камня, z — шов
vec3 blocks(vec2 p, vec2 s, float shift) {
	p /= s;
	vec2 w = fwidth(p) * s;
	float r = floor(p.y);
	p.x += shift * (h2(vec2(r, 3.0)) * 0.5 + 0.5 * mod(r, 2.0));
	vec2 f = fract(p);
	vec2 e = min(f, 1.0 - f) * s;
	float d = min(e.x, e.y);
	float ww = max(w.x, w.y);
	float seam = (1.0 - smoothstep(0.012, 0.030 + ww, d)) * (1.0 - smoothstep(0.05, 0.22, ww));
	float rim = (1.0 - smoothstep(0.03, 0.085 + ww, d)) * (1.0 - smoothstep(0.03, 0.1, ww));
	return vec3(rim, h2(vec2(floor(p.x), r)), seam);
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	room = ch_inside(lpos) ? 1.0 : 0.0;
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	int lay = kind == 0 || kind == 5 ? 2 : (kind == 8 ? 4 : (kind == 4 ? 0 : min(kind, 7)));
	vec3 k = texture(paint, vec3(UV / (kind == 0 || kind == 4 ? 2.6 : (kind == 1 ? 1.1 : 1.5)), float(lay))).rgb * 2.0;
	vec3 t = c * pow(mix(vec3(k.g), k, 0.5), vec3(kind == 4 ? 0.8 : (kind == 0 || kind == 2 || kind == 5 ? 0.75 : 1.4)));
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	t *= mix(vec3(0.90, 0.89, 0.97), vec3(1.05, 1.02, 0.96), smoothstep(-0.5, 0.7, up));
	vec3 shine = vec3(0.0);
	if (kind == 0) {
		vec3 b = blocks(UV, vec2(0.92, 0.44), 1.0);
		t *= mix(vec3(0.84, 0.83, 0.90), vec3(1.14, 1.10, 1.02), b.y);
		t = mix(t, t * 1.22, b.x * 0.55);
		t = mix(t, t * vec3(0.42, 0.40, 0.50), b.z);
		float wet = smoothstep(2.6, 0.0, lpos.y + 1.6 * (k.g - 1.0)) * (1.0 - room);
		t = mix(t, t * vec3(0.72, 0.84, 0.62), wet * 0.7);           // снизу снаружи — мох и сырость
	} else if (kind == 5) {
		vec3 b = blocks(lpos.xz + 0.35, vec2(0.7), 0.0);
		vec2 id = floor((lpos.xz + 0.35) / 0.7);
		t *= mix(0.62, 1.12, mod(id.x + id.y, 2.0)) * (0.9 + 0.2 * b.y);
		t = mix(t, t * 0.45, b.z);
	} else if (kind == 4) {
		vec2 g = UV / 0.62;
		vec2 id = floor(g);
		vec2 f = fract(g) - 0.5 - (vec2(h2(id), h2(id + 7.0)) - 0.5) * 0.5;
		float r = 0.10 + 0.13 * h2(id + 3.0);
		float s = abs(f.x * f.y) * 26.0 + length(f) / r * 0.5;       // четырёхлучевая звезда
		float w = fwidth(g.x) * 3.0;
		float st = (1.0 - smoothstep(0.42 - w, 0.58 + w, s)) * (1.0 - smoothstep(0.1, 0.5, fwidth(g.x)));
		t = mix(t, vec3(1.0, 0.70, 0.22), st);
		shine = vec3(1.0, 0.66, 0.22) * st * (0.16 + 0.24 * glow);
	}
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	vec3 own = t / max(max(t.r, max(t.g, t.b)), 0.02);
	dark = mix(vec3(0.62, 0.58, 0.82), own * vec3(0.80, 0.66, 0.88), 0.32 * smoothstep(0.05, 0.4, sat));
	float rub = smoothstep(0.35, 0.8, UV2.x) * smoothstep(0.78, 1.02, k.g);
	t = mix(t, t * 1.4 + vec3(0.02, 0.016, 0.01), rub * 0.7);
	t *= mix(vec3(1.0), dark * 0.75, smoothstep(0.0, 1.0, UV2.y));
	if (kind == 7) {
		ALBEDO = c * 0.5;
		EMISSION = c * (1.2 + 1.6 * glow);
	} else {
		ALBEDO = max(blighted(t, wpos.xz), vec3(0.003));
		EMISSION = shine;
	}
	AO = mix(1.0, mix(0.62, 0.8, glow), room);
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 1.0;
	FOG = ch_fog(wpos, CAMERA_POSITION_WORLD, lpos.y);
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float sun = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.0;
	float a = LIGHT_IS_DIRECTIONAL ? smoothstep(0.15, 0.7, ATTENUATION) : ATTENUATION;
	float lit = LIGHT_IS_DIRECTIONAL && look == 1 ? smoothstep(0.02, 0.10, d) : smoothstep(-0.25, 0.75, d);
	vec3 q;
	if (LIGHT_IS_DIRECTIONAL && room > 0.5) {
		vec3 s = normalize(transpose(mat3(MODEL_MATRIX)) * (mat3(INV_VIEW_MATRIX) * LIGHT));
		vec3 g = ch_stained(lpos + s * 0.02, s, 1.5);
		q = dark * 0.16 + g * smoothstep(-0.05, 0.25, d) * a * 2.6 * stained;
	} else {
		q = mix(dark * sun * 0.42, vec3(0.94), lit * a);
		if (LIGHT_IS_DIRECTIONAL && look == 1) {
			q += vec3(0.10, 0.09, 0.06) * smoothstep(0.66, 0.72, d) * a;
			q += vec3(0.16, 0.05, 0.03) * smoothstep(-0.02, 0.03, d) * (1.0 - smoothstep(0.05, 0.14, d)) * a;
		}
	}
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * q * 0.8;
}
