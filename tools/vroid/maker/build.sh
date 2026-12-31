#!/bin/sh
# Все части «Своего героя» заново: CC=папка_CC0-моделей VR=папка_картинок ./build.sh [итог]
# Модели: https://opengameart.org/content/vroid-studio-cc0-models, каждая в своей папке.
# Картинки — изображения изнутри .vrm: $VR/HF (HairSample_Female), $VR/HM (HairSample_Male), $VR/D (AvatarSample_D). ONLY_BASE=1 — без одежды
CC=${CC:-/tmp/cc0}; VR=${VR:-/tmp/vr}; D=$(cd "$(dirname "$0")" && pwd); O=${1:-$D/../../../models/hero_maker}; W=${W:-/tmp/mk}; export CC VR AO=${AO:-8} PYTHONDONTWRITEBYTECODE=1
F=$CC/hairsample_female/HairSample_Female.vrm; M=$CC/hairsample_male/HairSample_Male.vrm; mkdir -p "$O" $W/girl $W/boy
python3 "$D/base.py" girl $F $VR/HF $W/girl/girl.glb & python3 "$D/base.py" boy $M $VR/HM $W/boy/boy.glb & wait
python3 "$D/post.py" $F $W/girl/girl.glb "$O/girl.part"; python3 "$D/post.py" $M $W/boy/boy.glb "$O/boy.part"
cp $W/girl/body_girl.tex $W/boy/body_boy.tex "$O/"; python3 "$D/hair.py" $CC $W "$O"; python3 "$D/tex.py" "$O" "$(ls $VR/HF/*EyeIris*.png | head -1)"
[ -n "$ONLY_BASE" ] && exit 0
w() { sh "$D/wear.sh" "$@"; }      # вещи кладёт сразу в models/hero_maker
(for i in corset shorts dress shoes boots scarf choker bracers ears1 ears2 ears3 tail1 tail2; do w $i girl F; done; for i in skirt vest loafers; do w $i girl D; done) &
(for i in jacket robe shirt pants breeches loafers boots scarf choker bracers ears1 ears2 ears3 tail1 tail2; do w $i boy M; done; TUCK=1 w pants boy M pants_tuck) & wait
