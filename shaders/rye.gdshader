shader_type spatial;
// РОЖЬ у мельницы: стебли с колосьями. Меш — плитка поля; где стебель стоит, какой он высоты и куда клонится, решает видеокарта
// по маленькой карте поля. Ветер, шум и герой — те же, что у травы (ground_blades.gdshader): волны бегут по лугу и по ржи вместе.
// Настройки — config/mill.tres → «Рожь».
render_mode cull_disabled, skip_vertex_transform;
#include "res://shaders/blight.gdshaderinc"
uniform sampler2D field : filter_linear, repeat_disable;   // r — высота земли, g — сколько здесь ржи 0..1; шаг 0.5 м
uniform vec2 field_at;        // угол карты поля в мире, м
uniform vec2 field_m;         // и её размер, м
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform float height = 1.15;
uniform float far_m = 170.0;
uniform float full_distance = 14.0;
uniform float wind = 0.6;
uniform float wind_speed = 1.3;
uniform vec2 wind_dir = vec2(0.82, 0.57);
uniform float wind_wave = 31.0;
uniform float wind_shiver = 0.18;
uniform vec3 low_color : source_color;
uniform vec3 top_color : source_color;
uniform vec3 ear_color : source_color;
uniform vec3 hero;
uniform vec3 eye;
varying vec3 tone;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// VERTEX: x, z — корень в плитке, y — доля высоты 0..1. UV.x — бок −1..1, UV.y — 0 стебель, 1 — колос.
// UV2.x — очередь стебля (вдали остаются первые), UV2.y — поворот колоса: две плоскости крест-накрест
void vertex() {
	vec2 p = VERTEX.xz + MODEL_MATRIX[3].xz;
	float t = VERTEX.y;
	vec2 c = floor(p * 64.0);
	float r1 = hash(c);
	float r2 = hash(c + 71.7);
	float r3 = hash(c + 191.3);
	vec4 f = textureLod(field, (p - field_at) / field_m, 0.0);
	float d = distance(eye, vec3(p.x, f.r, p.y));
	float dens = clamp(full_distance / max(d, full_distance), 0.0, 1.0);
	float grown = smoothstep(0.12 + r3 * 0.3, 0.5 + r3 * 0.3, f.g);
	float hgt = height * (0.8 + 0.3 * r2) * grown * (1.0 - smoothstep(far_m * 0.9, far_m, d));
	hgt *= 0.88 + 0.24 * textureLod(noise_t, p / 9.0, 0.0).r;
	if (UV2.x > dens + 0.0001 || hgt < 0.05) {
		VERTEX = vec3(0.0);
		NORMAL = vec3(0.0, 1.0, 0.0);
		tone = vec3(0.0);
	} else {
		float tm = TIME * wind_speed;
		float gust = textureLod(noise_t, p / wind_wave - wind_dir * tm * 0.04, 0.0).r;
		float wave = gust * 1.5 - 0.35;
		vec2 lean = wind_dir * (wave + wind_shiver * sin(tm * 2.3 + r2 * 6.28 + p.x)) * wind;
		float ang = r1 * 6.2832;
		lean += vec2(cos(ang), sin(ang)) * 0.1;
		vec2 away = p - hero.xz;
		float pd = length(away);
		float near_hero = (1.0 - smoothstep(0.3, 1.05, pd)) * step(abs(hero.y - f.r), 1.6);
		lean += away / max(pd, 0.05) * near_hero * 0.85;
		vec2 side = vec2(cos(ang + UV2.y), sin(ang + UV2.y));
		// вдали стебли шире: поле не редеет
		float w = mix(0.016, 0.05, UV.y) * min(3.2, 1.0 / sqrt(dens));
		float k = t * t;
		vec3 pos = vec3(p.x, f.r - 0.03, p.y);
		pos.xz += lean * hgt * k + side * UV.x * w;
		pos.y += hgt * t * (1.0 - 0.25 * min(1.4, dot(lean, lean)) * t) - hgt * 0.35 * near_hero * k;
		// колос тяжёлый: кончик клонится
		pos.xz += (wind_dir * 0.6 + vec2(cos(ang), sin(ang)) * 0.5) * max(0.0, t - 0.86) * hgt * 0.9 * UV.y;
		vec3 stalk = mix(low_color, top_color, smoothstep(0.0, 0.75, t));
		tone = mix(stalk, ear_color, UV.y) * (0.86 + 0.28 * r2);
		tone *= 0.93 + 0.22 * wave;                            // волна ветра светлее: видно, как она бежит
		tone *= mix(0.6, 1.0, smoothstep(0.0, 0.6, t));       // внизу в гуще темнее
		tone = dreaded(tone, p);
		VERTEX = (VIEW_MATRIX * vec4(pos, 1.0)).xyz;
		NORMAL = normalize((VIEW_MATRIX * vec4(lean.x * 0.5 + side.x * 0.2, 1.0, lean.y * 0.5 + side.y * 0.2, 0.0)).xyz);
	}
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
