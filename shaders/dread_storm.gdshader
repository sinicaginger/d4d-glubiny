shader_type spatial;
// ЗАРНИЦЫ страшной ночи (scripts/dungeon/12z_dread.gd): вспышка за тучами и иногда ветвистая молния. Рисуется только пока вспышка идёт.
render_mode unshaded, cull_front, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
uniform float flash = 0.0;
uniform vec2 at = vec2(0.0, 0.35);   // куда ударило: поворот и высота, рад
uniform float seed = 0.0;
uniform float bolt = 1.0;
uniform vec3 color : source_color = vec3(1.0, 0.1, 0.1);
varying vec3 dir;

void vertex() { dir = VERTEX; }

float h1(float n) { return fract(sin(n * 127.1 + seed * 3.7) * 43758.5453); }
float n1(float x) { float i = floor(x); float f = fract(x); return mix(h1(i), h1(i + 1.0), f * f * (3.0 - 2.0 * f)); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float way(float y, float k) {
	return (n1(y * 5.0 + k * 31.0) - 0.5) * 0.3 + (n1(y * 17.0 + k * 57.0) - 0.5) * 0.11 + (n1(y * 53.0 + k * 91.0) - 0.5) * 0.035;
}

void fragment() {
	vec3 d = normalize(dir);
	float x = atan(d.x, d.z) - at.x;
	x = (x - 6.2832 * floor(x / 6.2832 + 0.5)) * cos(at.y);
	float y = asin(clamp(d.y, -1.0, 1.0));
	vec2 p = vec2(x, y - at.y);
	float cloud = n2(p * 4.0 + seed) * 0.55 + n2(p * 9.0 - seed) * 0.3 + n2(p * 21.0) * 0.15;
	float c = exp(-dot(p, p) * 5.0) * smoothstep(0.25, 0.75, cloud) * 0.9 * smoothstep(-0.04, 0.1, y);
	if (bolt > 0.0 && y < at.y) {
		float down = at.y - y;
		float w = way(y, 0.0) - way(at.y, 0.0);
		float line = exp(-abs(x - w) * 420.0) + 0.3 * exp(-abs(x - w) * 45.0);
		for (int i = 1; i < 5; i++) {
			// ветки отходят в сторону и гаснут
			float k = float(i);
			float from = at.y * (0.95 - 0.17 * k);
			float len = 0.1 + 0.14 * h1(k + 3.0);
			float t = from - y;
			if (t > 0.0 && t < len) {
				float bx = way(from, 0.0) - way(at.y, 0.0) + (way(y, k) - way(from, k)) * 0.7 + t * (h1(k) > 0.5 ? 0.9 : -0.9);
				line += (1.0 - t / len) * 0.6 * exp(-abs(x - bx) * 600.0);
			}
		}
		c += line * 2.2 * smoothstep(0.0, 0.02, down) * bolt;
	}
	ALBEDO = (color + vec3(0.35) * smoothstep(1.2, 2.4, c)) * c * flash;
}
