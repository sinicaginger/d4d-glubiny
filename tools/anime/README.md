# Гладкий аниме-вид: как лепятся части

Руками модели не правятся, их собирают программы. Нужны Python с numpy, scipy, scikit-image, fast-simplification и Godot.

- Люди: `python human.py`, потом `godot --headless --script tools/anime/pack.gd -- human` → `models/anime/human.res`.
- Мобы и друзья: `godot --headless --script tools/anime/dump.gd` (снимает кубики), `python mobs.py`, `pack.gd -- mobs` → `models/anime/mobs.res`.

Появился новый моб или поменялась его форма: прогнать вторую строку заново. Пока этого не сделали, он в игре из кубиков. Цвета можно менять свободно.
