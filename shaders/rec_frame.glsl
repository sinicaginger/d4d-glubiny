#[compute]
#version 450
// Кадр для записи видео (scripts/autoload/recorder.gd): уменьшает картинку окна и складывает её байтами RGB подряд,
// чтобы дальше её осталось только сжать. Другие пропорции окна — чёрные поля.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D src;
layout(set = 0, binding = 1, std430) writeonly buffer Out { uint px[]; } dst;

layout(push_constant, std430) uniform P {
	ivec2 size;    // размер видео; ширина кратна 4
	vec2 scale;    // какую долю видео занимает картинка
	vec2 tap;      // сдвиг выборки в долях исходной картинки
	vec2 pad;
} p;

vec3 pick(int x, int y) {
	vec2 uv = ((vec2(x, y) + 0.5) / vec2(p.size) - 0.5) / p.scale + 0.5;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0))))
		return vec3(0.0);
	vec3 c = textureLod(src, uv + p.tap * vec2(-1.0, -1.0), 0.0).rgb + textureLod(src, uv + p.tap * vec2(1.0, -1.0), 0.0).rgb
		+ textureLod(src, uv + p.tap * vec2(-1.0, 1.0), 0.0).rgb + textureLod(src, uv + p.tap, 0.0).rgb;
	return clamp(c * 0.25, 0.0, 1.0);
}

void main() {
	ivec2 g = ivec2(gl_GlobalInvocationID.xy);   // одна ячейка — четыре точки по ширине, это ровно три числа
	if (g.x * 4 >= p.size.x || g.y >= p.size.y)
		return;
	uvec3 a = uvec3(pick(g.x * 4, g.y) * 255.0 + 0.5);
	uvec3 b = uvec3(pick(g.x * 4 + 1, g.y) * 255.0 + 0.5);
	uvec3 c = uvec3(pick(g.x * 4 + 2, g.y) * 255.0 + 0.5);
	uvec3 d = uvec3(pick(g.x * 4 + 3, g.y) * 255.0 + 0.5);
	uint i = uint(g.y * (p.size.x / 4) + g.x) * 3u;
	dst.px[i] = a.r | (a.g << 8) | (a.b << 16) | (b.r << 24);
	dst.px[i + 1u] = b.g | (b.b << 8) | (c.r << 16) | (c.g << 24);
	dst.px[i + 2u] = c.b | (d.r << 8) | (d.g << 16) | (d.b << 24);
}
