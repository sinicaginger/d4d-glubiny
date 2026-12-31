shader_type spatial;
// Камень замков (scripts/common/castle_mesh.gd): кладка, тёсаный камень, сланец, плиты — один шейдер, разные картинки.
// UV — метры по поверхности, v — вниз, поэтому ряды кирпича везде лежат ровно и сходятся на углах.
// COLOR — оттенок камня, a — открытость небу: внутри башен и под навесами темнее.
render_mode skip_vertex_transform;
#include "res://shaders/blight.gdshaderinc"
#include "res://shaders/far_haze.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D high : filter_linear_mipmap, repeat_enable;   // высота: светлое торчит, тёмное — шов
uniform vec3 mean = vec3(0.214);
uniform float size = 3.6;
uniform vec3 tint = vec3(1.0);
uniform float relief = 1.0;
uniform float depth = 0.0;        // глубина швов, м; 0 — без неё
uniform float moss = 0.4;
uniform vec3 moss_col = vec3(0.05, 0.08, 0.015);
uniform float low = 1.0;           // сколько его на отвесных стенах: мох растёт и там, снег почти не держится
uniform float damp = 0.5;
uniform float spots = 0.45;
uniform float far_seen = 0.75;
varying vec3 wp;
varying vec3 wn;
varying float up_m;               // метров над двором

const float NEAR = 16.0;          // ближе — швы с настоящей глубиной

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
	up_m = wp.y - MODEL_MATRIX[3].y;
	vec3 v = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	// за концом дымки — так же, как горы на горизонте (horizon.gdshader): иначе те закрыли бы башню
	float d = length(v);
	// в проходе теней v считается от солнца, а не от камеры: там подтягивать нельзя, иначе тень далёкой постройки ложится рядом и едет за взглядом
	VERTEX = v * (!IN_SHADOW_PASS && d > far_fog.y ? (far_fog.y + (d - far_fog.y) * 0.02) / d : 1.0);
	NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	TANGENT = normalize(MODELVIEW_NORMAL_MATRIX * TANGENT);
	BINORMAL = normalize(MODELVIEW_NORMAL_MATRIX * BINORMAL);
}

void fragment() {
	float far = distance(wp, CAMERA_POSITION_WORLD);
	vec2 uv = UV / size;
	float sunk = 0.0;
	if (depth > 0.0 && far < NEAR) {
		vec3 e = normalize(VIEW * mat3(TANGENT, -BINORMAL, NORMAL));
		float k = depth * (1.0 - smoothstep(NEAR * 0.6, NEAR, far));
		vec2 dir = -e.xy / max(e.z, 0.28) * k / size;
		float n = mix(12.0, 6.0, e.z);
		vec2 gx = dFdx(uv);
		vec2 gy = dFdy(uv);
		float was = 0.0;
		float h0 = 0.0;
		for (float i = 0.0; i <= n; i += 1.0) {
			float t = i / n;
			float h = 1.0 - textureGrad(high, uv + dir * t, gx, gy).r;
			if (t >= h) {
				float a = h - t;
				float b = h0 - was;
				sunk = mix(was, t, clamp(b / max(b - a, 1e-4), 0.0, 1.0));
				break;
			}
			was = t;
			h0 = h;
			sunk = t;
		}
		uv += dir * sunk;
	}
	vec3 n = normalize(wn);
	vec3 c = texture(tex, uv).rgb;
	vec3 lo = texture(tex, uv.yx * 0.137 + 0.31).rgb / mean;          // крупные пятна: повтора картинки не видно
	float blot = dot(lo, vec3(0.333));
	vec3 col = c * tint * pow(COLOR.rgb, vec3(2.2)) * mix(1.0, blot, spots);
	float wall = 1.0 - smoothstep(0.35, 0.8, abs(n.y));
	// потёки: длинные вниз, гуще под поясами и у земли
	float run = dot(texture(tex, vec2(UV.x * 0.171, UV.y * 0.011)).rgb / mean, vec3(0.333));
	float wet = smoothstep(0.95, 0.62, run) * 0.75 + 0.55 * exp(-max(up_m, 0.0) * 0.45) * smoothstep(1.3, 0.7, blot);
	col *= mix(vec3(1.0), vec3(0.50, 0.52, 0.53), clamp(wet, 0.0, 1.0) * damp * wall);
	// мох: на верхних гранях, внизу стен и в сырых местах; начинается со швов
	float gap = 1.0 - dot(c, vec3(0.333)) / dot(mean, vec3(0.333)) * 0.5;
	float m = max(smoothstep(0.35, 0.9, n.y) * 0.95, low * wall * (0.75 * exp(-max(up_m, 0.0) * 0.35) + 0.32 * smoothstep(0.9, 0.6, run)));
	m = smoothstep(0.50, 0.78, m * moss * 1.7 + (gap - 0.5) * 0.9 + (blot - 1.0) * 0.55) * step(0.01, moss) * smoothstep(0.35, 0.75, COLOR.a);
	col = mix(col, moss_col * (0.65 + 0.7 * dot(c, vec3(0.333)) / dot(mean, vec3(0.333))), m * 0.9);
	ALBEDO = blighted(col, wp.xz) * mix(0.35, 1.0, COLOR.a);
	vec3 nm = texture(nrm, uv).rgb;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = relief * (1.0 - 0.5 * m) * (1.0 - 0.6 * smoothstep(40.0, 160.0, far));
	AO = COLOR.a * (1.0 - 0.45 * sunk * step(far, NEAR));
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(0.86, 0.62, clamp(wet, 0.0, 1.0) * damp * wall);
	SPECULAR = 0.28;
	float f = clamp(pow(smoothstep(far_fog.x, far_fog.y, far), far_fog.z) * far_fog.w, 0.0, 1.0);
	float seen = far_seen * smoothstep(1.0, 14.0, up_m) * exp(-max(far - far_fog.y, 0.0) / 700.0);
	FOG = vec4(far_col.rgb, max(min(f, 1.0 - seen * 0.55), low_mist(wp.y)));
}
