# Герой на основе VRoid

`outfit.py` (Blender как библиотека: `pip install bpy numpy pillow scipy`) берёт AvatarSample_A, перекрашивает её и надевает свои вещи,
`paint.py` — вся роспись, `vrmfix.py` возвращает файлу описание VRM. Чтение в игре — `scripts/common/vrm_hero.gd`.

    python outfit.py AvatarSample_A.vrm картинки/ out/hero.glb      # AO=32 — чище тени, около минуты
    python vrmfix.py AvatarSample_A.vrm out/hero.glb ../../models/vroid/Странница.vrm

Вторая фигура: те же команды, третьим путём другая папка и в конце слово `chibi`, результат — `Кроха.vrm`.

Основа: пакет npm `@v-idol/vidol-agent-sample-a` (файл model.vrm) или VRoid Hub. Картинки — изображения из неё, имена как внутри файла.
При сборке игры для других добавить в экспорт фильтр `*.vrm`.
