// Как лежит картинка: сдвиг, поворот, вытянутость (config: *_shift, *_turn, *_stretch). Общее для земли, скал, дорог, камней и построек.
// lay: xy — косинус и синус поворота, zw — сдвиг в тех же единицах, что p. Без настроек lay = (1, 0, 0, 0), stretch = 1: место не меняется
vec2 lay_dir(vec2 d, vec4 lay, float stretch) {
	return vec2(lay.x * d.x + lay.y * d.y, (lay.x * d.y - lay.y * d.x) / stretch);
}
vec2 lay_at(vec2 p, vec4 lay, float stretch) {
	return lay_dir(p - lay.zw, lay, stretch);
}
// наклон с карты нормалей — обратно из повёрнутой картинки
vec2 lay_bump(vec2 b, vec4 lay) {
	return vec2(lay.x * b.x - lay.y * b.y, lay.y * b.x + lay.x * b.y);
}
// вертикальная грань. На стенах, что смотрят в разные стороны, вправо — это то +x, то −x: side = 1, если вправо — это +, иначе −1.
// Так поворот и сдвиг с любой стороны горы идут в одну сторону
vec4 lay_wall(vec4 lay, float side) {
	return vec4(lay.x, -lay.y * side, lay.z * side, lay.w);
}
