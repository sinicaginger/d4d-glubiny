shader_type spatial;
// ЛЕТАЮЩИЙ ГЛАЗ страшной ночи (scripts/common/tear_eye.gd): младший брат глаза в небе (dread_eye.gdshader), радужка считается так же.
// Веки — чёрная кора, сзади тянутся корни. Что за кусок — в COLOR.b: 0 — шар, 0.5 — корень, 1 — шип-ресница. COLOR.r — доля пути от основания к кончику.
uniform float glow = 1.0;
uniform vec3 color : source_color = vec3(1.0, 0.5, 0.22);
uniform vec3 rim_color : source_color = vec3(0.62, 0.03, 0.04);
uniform vec3 white_color : source_color = vec3(0.66, 0.62, 0.66);
uniform vec3 lid_color : source_color = vec3(0.16, 0.14, 0.2);
instance uniform float open = 0.0;         // насколько открыт, 0..1
instance uniform vec2 gaze = vec2(0.0);    // куда скосился, рад
instance uniform float wide = 0.35;        // зрачок: 0 — точка, 1 — во всю радужку
instance uniform float phase = 0.0;
instance uniform float sway = 1.0;
instance uniform float flash = 0.0;
varying vec3 dir;
varying float part;
varying float along;

float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
// край века: side 1 — верхнее, −1 — нижнее
float edge_of(float az, float side) {
	float u = az / 1.02;
	float bow = max(0.0, 1.0 - u * u);
	float rest = -0.16 * bow * (1.0 - open);
	return rest + (side > 0.0 ? 0.70 * pow(bow, 0.7) : -0.54 * pow(bow, 0.85)) * open;
}
float slit(vec3 n) {      // больше нуля — внутри разреза
	float az = atan(n.x, -n.z);
	float el = asin(clamp(n.y, -1.0, 1.0));
	return min(edge_of(az, 1.0) - el, el - edge_of(az, -1.0)) - 3.0 * max(0.0, abs(az) - 1.02);
}
float bark(vec3 n) {      // складки коры сбегаются к разрезу
	float a = atan(n.y * 1.6, n.x);
	float b = acos(clamp(-n.z, -1.0, 1.0));
	return n3(vec3(cos(a) * 5.0, sin(a) * 5.0, b * 2.4)) * 0.6 + n3(vec3(cos(a) * 12.0, sin(a) * 12.0, b * 3.4 + 7.0)) * 0.4;
}

void vertex() {
	part = COLOR.b;
	along = COLOR.r;
	if (part < 0.25) {
		dir = normalize(VERTEX);
		float lid = smoothstep(0.02, -0.10, slit(dir));
		VERTEX *= 1.0 + lid * (0.10 + 0.16 * (bark(dir) - 0.45));
	} else if (part < 0.75) {
		dir = normalize(VERTEX);
		float k = along * along * sway;
		VERTEX += vec3(sin(phase * 1.6 + along * 5.0 + UV2.x), 0.7 * cos(phase * 1.2 + along * 4.0 + UV2.x * 2.0), 0.25 * sin(phase + UV2.x)) * 0.34 * k;
	} else {
		float el = edge_of(UV2.x, UV2.y) + 0.05 * UV2.y;
		vec3 o = vec3(sin(UV2.x) * cos(el), sin(el), -cos(UV2.x) * cos(el));
		vec3 u = normalize(vec3(-sin(UV2.x) * sin(el), cos(el), cos(UV2.x) * sin(el)));
		vec3 r = cross(u, o);
		float bend = mix(-0.35, UV2.y, smoothstep(0.0, 0.6, open));      // закрыт — ресницы лежат, открыт — торчат
		VERTEX = o * (1.03 + VERTEX.z * 0.8) + u * VERTEX.z * bend * 1.1 + r * (VERTEX.x + UV2.x * VERTEX.z * 0.6) + u * VERTEX.y;
		NORMAL = normalize(o * NORMAL.z + u * NORMAL.y + r * NORMAL.x);
		dir = o;
	}
}

void fragment() {
	vec3 n = normalize(dir);
	float d = part < 0.25 ? slit(n) : -1.0;
	float b = part < 0.25 ? bark(n) : n3(vec3(UV2.x * 9.0, UV.x * 5.0, along * 9.0));
	float rag = (n3(n * 9.0) - 0.5) * 0.05 * smoothstep(0.0, 0.3, open);
	float inside = smoothstep(-0.012, 0.012, d + rag);
	// кора
	float side = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 lid = lid_color * (0.15 + 3.0 * b * b);
	lid *= part < 0.25 ? mix(1.0, 0.25, smoothstep(-0.12, 0.0, d)) : mix(1.0, 0.5, along);
	vec3 shine = rim_color * pow(side, 3.5) * (0.1 + 0.4 * b);      // отсвет красного неба по краю
	// закрытый: свет пробивается в щёлку
	float seam = part < 0.25 ? exp(-abs(d) * 42.0) * (1.0 - smoothstep(0.0, 0.2, open)) * (0.55 + 0.45 * sin(phase * 1.3)) * step(abs(atan(n.x, -n.z)), 0.98) : 0.0;
	shine += mix(rim_color, color, 0.5) * seam * 0.9;
	shine += mix(rim_color, color, 0.35) * exp(-max(0.0, -d) * 9.0) * open * 0.22 * step(part, 0.25);      // открытый подсвечивает веки
	// глаз: как в dread_eye
	vec2 p = vec2(atan(n.x, -n.z), asin(clamp(n.y, -1.0, 1.0)));
	vec2 q = p - gaze;
	float r = length(q) / 0.56;
	float a = atan(q.y, q.x);
	float ball = clamp(1.0 - dot(p * vec2(0.75, 1.0), p * vec2(0.75, 1.0)), 0.0, 1.0);
	vec3 white = white_color * mix(0.08, 0.62, ball) * (0.75 + 0.5 * n3(n * 6.0));
	white = mix(white, rim_color * 0.35, smoothstep(0.4, 1.0, abs(p.x)) * 0.7);
	vec3 ring = vec3(cos(a), sin(a), 0.0);
	float fib = n3(ring * 6.0 + vec3(0.0, 0.0, r * 2.0 - phase * 0.15)) * 0.55 + n3(ring * 17.0 + vec3(0.0, 0.0, r * 4.0 - phase * 0.25)) * 0.45;
	float pup = mix(0.14, 0.75, wide) * (1.0 + (fib - 0.5) * 0.12);
	float k = clamp((r - pup) / (1.0 - pup), 0.0, 1.0);
	vec3 iris = mix(color, rim_color, smoothstep(0.1, 0.85, k)) * (0.35 + 1.1 * fib) * mix(1.5, 0.6, k);
	iris *= (1.0 - 0.75 * smoothstep(0.86, 1.0, r)) * smoothstep(pup - 0.03, pup + 0.05, r);
	vec3 eye = mix(iris * glow, white, smoothstep(0.96, 1.05, r));
	eye += rim_color * exp(-max(0.0, r - 1.0) * 5.0) * 0.2 * step(1.0, r);
	eye *= mix(0.1, 1.0, smoothstep(0.0, 0.2, d));      // тень от век
	ALBEDO = mix(lid, eye * 0.25, inside) + vec3(flash * 0.4);
	EMISSION = mix(shine + lid * 0.22, eye, inside) + mix(rim_color, color, 0.5) * flash * 0.5;
	ROUGHNESS = mix(0.8, 0.35, inside);
	SPECULAR = mix(0.25, 0.4, inside);
}
