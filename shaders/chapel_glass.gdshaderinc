// Витражи храма: где какое окно и какого цвета свет пришёл в точку зала. Размеры — те же, что в scripts/common/chapel_mesh.gd.
uniform sampler2D glass : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
const float CH_W = 4.2;       // полширины зала
const float CH_T = 0.7;       // толщина стены
const float CH_ZF = 9.3;      // дверь (изнутри)
const float CH_ZB = -8.0;     // здесь начинается алтарная часть
const float CH_BAY = 3.46;
const float CH_Y0 = 1.9;
const float CH_YS = 5.4;      // отсюда окно сужается
const float CH_HW = 0.7;
const float CH_ROSE_Y = 9.2;
const float CH_ROSE_R = 1.9;

bool ch_inside(vec3 p) {
	float a = CH_W * 0.951 + 0.33;      // откосы окон до стекла — тоже зал
	vec2 q = abs(p.xz - vec2(0.0, CH_ZB));
	bool nave = abs(p.x) < CH_W + 0.33 && p.z > CH_ZB && p.z < CH_ZF + 0.33;
	bool apse = p.z <= CH_ZB && q.y < a && dot(q, vec2(0.588, 0.809)) < a && dot(q, vec2(0.951, 0.309)) < a;
	return (nave || apse) && p.y > -0.05 && p.y < 12.5;
}

// uv: вдоль стены от середины окна и высота. i — какой рисунок
vec3 ch_lancet(vec2 q, float i, float lod) {
	float x = abs(q.x) / CH_HW;
	float up = (q.y - CH_YS) / CH_HW;
	if (x > 1.0 || q.y < CH_Y0 || (up > 0.0 && length(vec2(x + 1.0, up)) > 2.0)) {
		return vec3(0.0);
	}
	float v = 1.0 - (q.y - CH_Y0) / (CH_YS + CH_HW * 1.732 - CH_Y0);
	return textureLod(glass, vec2((i + 0.5 + 0.5 * q.x / CH_HW) * 0.1, v), lod).rgb;
}

// p — точка зала, s — куда до солнца (в осях храма)
vec3 ch_stained(vec3 p, vec3 s, float lod) {
	if (s.y < 0.02) {
		return vec3(0.0);
	}
	float best = 1e5;
	int which = -1;
	for (int i = 0; i < 8; i++) {
		vec2 n;
		float d;
		if (i < 2) {
			n = vec2(i == 0 ? 1.0 : -1.0, 0.0);
			d = CH_W + CH_T * 0.5;
		} else if (i == 2) {
			n = vec2(0.0, 1.0);
			d = CH_ZF + CH_T * 0.5;
		} else {
			float a = radians(float(i - 5) * 36.0);
			n = vec2(sin(a), -cos(a));
			d = CH_W * 0.951 + CH_T * 0.5 + n.y * CH_ZB;
		}
		float k = dot(n, s.xz);
		if (k > 0.0005) {
			float t = (d - dot(n, p.xz)) / k;
			if (t >= 0.0 && t < best) {
				best = t;
				which = i;
			}
		}
	}
	if (which < 0) {
		return vec3(0.0);
	}
	vec3 h = p + s * best;
	if (which < 2) {
		float k = floor((CH_ZF - h.z) / CH_BAY);
		if (k < 0.0 || k > 4.0 || (which == 1 && k < 1.0)) {
			return vec3(0.0);
		}
		float c = CH_ZF - (k + 0.5) * CH_BAY;
		return ch_lancet(vec2(which == 0 ? c - h.z : h.z - c, h.y), which == 0 ? k : mod(k + 2.0, 5.0), lod);
	}
	if (which == 2) {
		vec2 q = vec2(h.x, h.y - CH_ROSE_Y) / CH_ROSE_R;
		return length(q) > 1.0 ? vec3(0.0) : textureLod(glass, vec2(0.8 + 0.2 * q.x, 0.5 - 0.5 * q.y), lod).rgb;
	}
	float a = radians(float(which - 5) * 36.0);
	float i = which == 5 ? 5.0 : (which == 3 ? 1.0 : (which == 4 ? 3.0 : (which == 6 ? 0.0 : 2.0)));
	return ch_lancet(vec2(-dot(vec2(cos(a), sin(a)), h.xz - vec2(0.0, CH_ZB)), h.y), i, lod);
}
