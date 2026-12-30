shader_type spatial;
// ВСПЫШКА ПОПАДАНИЯ (mode 0): рваная звезда с белой серединой, из середины её выедает, лучи улетают наружу.
// КЛУБ ДЫМА (mode 1): круглый, в два тона, тает дырами. Всегда лицом к камере и чуть ближе к ней, чем сам удар.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform vec4 rim : source_color = vec4(0.8, 0.25, 0.05, 1.0);
uniform float glow = 1.4;
uniform float size = 1.0;     // полуразмер, м
uniform float near = 0.5;     // на сколько метров ближе к камере
uniform float age = 0.3;      // 0…1
uniform float seed = 0.0;
uniform float spikes = 9.0;
uniform float pixel = 0.0;
uniform int mode = 0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float far = length(c.xyz);
	c.xyz *= max(0.3, 1.0 - near / max(far, 0.01));
	float a = seed * 6.2831;
	vec2 q = (UV - 0.5) * 2.0;
	c.xy += mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q * size;
	POSITION = PROJECTION_MATRIX * c;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	if (pixel > 0.0) {
		float n = max(2.0, floor(size / pixel));
		q = (floor(q * n) + 0.5) / n;
	}
	float r = length(q);
	float e;
	float cut;
	float white;
	if (mode == 0) {
		float g = (atan(q.y, q.x) / 6.28318 + 0.5) * spikes;
		float k = floor(g);
		float h = hash(vec2(k, seed * 91.0));
		float mid = 0.5 + (hash(vec2(k, seed * 37.0)) - 0.5) * 0.35;
		float f = 1.0 - clamp(abs(fract(g) - mid) / 0.5, 0.0, 1.0);
		float grow = 1.0 - pow(1.0 - clamp(age * 2.6, 0.0, 1.0), 3.0);
		float lim = mix(0.20, mix(0.55, 1.0, h), pow(f, 2.6)) * mix(0.45, 1.0, grow);
		e = r / lim;
		cut = smoothstep(0.30, 1.0, age) * lim * 1.02;     // дыра из середины
		white = mix(0.62, 0.40, age);
	} else {
		float n = noise(q * 2.6 + seed * 17.0);
		float lim = 0.62 + n * 0.36;
		e = r / lim;
		cut = -1.0;
		white = 0.0;
	}
	float aa = pixel > 0.0 ? 0.001 : max(0.02, fwidth(r) * 2.0);
	float a = (1.0 - smoothstep(1.0 - aa, 1.0 + aa, e)) * smoothstep(cut - aa, cut + aa, r);
	vec3 col;
	if (mode == 0) {
		col = mix(vec3(1.0) * glow, tint.rgb * mix(1.0, glow, 0.5), smoothstep(white - aa, white + aa, e));
		col = mix(col, rim.rgb, smoothstep(0.84 - aa, 0.84 + aa, e));
	} else {
		float lit = q.y * 0.7 - q.x * 0.35 + noise(q * 3.0 + seed * 5.0) * 0.5;
		// узел повёрнут случайно, свет считаем сверху экрана
		float an = seed * 6.2831;
		lit = dot(q, vec2(sin(an), cos(an))) * 0.8 + noise(q * 3.0 + seed * 5.0) * 0.5;
		col = mix(rim.rgb, tint.rgb, smoothstep(0.12 - aa, 0.12 + aa, lit));
		float eat = smoothstep(0.25, 1.0, age) * 1.05;
		float hole = noise(q * 3.4 + seed * 29.0);
		a *= pixel > 0.0 ? step(eat, hole) : smoothstep(eat - 0.05, eat + 0.05, hole + 0.001);
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0) * tint.a;
}
