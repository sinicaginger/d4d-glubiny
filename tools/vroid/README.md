# Герой на основе VRoid

`outfit.py` (Blender как библиотека: `pip install bpy numpy pillow scipy`) берёт AvatarSample_A, перекрашивает её и надевает свои вещи,
`paint.py` — вся роспись, `vrmfix.py` возвращает файлу описание VRM. Чтение в игре — `scripts/common/vrm_hero.gd`.

    python outfit.py AvatarSample_A.vrm картинки/ out/hero.glb      # AO=32 — чище тени, около минуты
    python vrmfix.py AvatarSample_A.vrm out/hero.glb ../../models/vroid/Странница.vrm

Основа: пакет npm `@v-idol/vidol-agent-sample-a` (файл model.vrm) или VRoid Hub. Картинки — изображения из неё, имена как внутри файла.
При сборке игры для других добавить в экспорт фильтр `*.vrm`.

## Герои на выбор (`heroes/`)
Каждый герой — один файл, сейчас `lisica.py` (b), `sledopyt.py` (c), `iskra.py` (b), `zvezdochet.py` (c). Лучше всего выходит, когда волосы, лицо и одежда — родные сетки основы, а своя только роспись (`rehair`, `soft_hair`, `folds`). Цвета — первые строки и `HC` (волосы) в конце.
`kit.py` — лепка прядей, ткань, ремни, роспись, тени; `parts.py` — сапоги, наручи, шарф, юбка, коса; `vrm.py` — описание VRM и сжатие картинок.

    cd heroes; PY=python SRC=папка_основ TEX=папка_картинок ./build.sh lisica b Лисица      # около 40 секунд

Основы a, b, c — пакеты npm `@v-idol/vidol-agent-sample-{a,b,c}`, распакованные в `$SRC/sa`, `sb`, `sc`; картинки из них — в `$TEX/a`, `b`, `c`.
Нужен ещё `pip install bpy`. Картинки внутри файлов — WebP, Godot их читает.

## Свой герой из частей (`maker/`)
Части для окна создания (`models/hero_maker`, читает `scripts/common/hero_maker.gd`). Основа — только модели CC0, список и права: `models/hero_maker/ПРОЧТИ.md`.
`base.py` — тело и лицо, `hair.py` — причёски по частям, `tex.py` — роспись волос и глаз, `outfit.py` + `wear.py` — одежда, `dye.py` — какие места красит игра, `post.py` — сжатие и посадка на нашу основу.

    ./build.sh                          # всё заново
    ./wear.sh jacket boy M              # одна вещь: имя, пол, основа (F, M или D), до двух минут

Новая вещь: код в `wear.py`, потом строка в таблицах TOPS, LOWS или FEET в `hero_maker.gd` и имя в `MK_NAMES` окна создания.
