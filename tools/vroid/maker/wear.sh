#!/bin/sh
# wear.sh вещь girl|boy модель(F|D|M) [итоговое имя]  — вещь из outfit.py → models/hero_maker/<пол>_<имя>.part. CC — папка CC0-моделей, VR — картинки из них
CC=${CC:-/tmp/cc0}; VR=${VR:-/tmp/vr}; D=$(cd "$(dirname "$0")" && pwd); N=${4:-$1}; Q=${Q:-/tmp/mk/wear}/$2_$N
case $3 in F) S=$CC/hairsample_female/HairSample_Female.vrm T=$VR/HF;; D) S=$CC/avatarsample_d_0/AvatarSample_D.vrm T=$VR/D;; M) S=$CC/hairsample_male/HairSample_Male.vrm T=$VR/HM;; esac
export PYTHONDONTWRITEBYTECODE=1; mkdir -p $Q/F $Q/W
for m in F W; do DYE=$m python3 "$D/outfit.py" $1 $2 $S $T $Q/$m/p.glb >$Q/$m.log 2>&1 & done; wait
grep -h "Error\|line [0-9]*, in\|DONE" $Q/F.log $Q/W.log | tail -6
SIZE=${SIZE:-1024} python3 "$D/post.py" $S $Q/F/p.glb "$D/../../../models/hero_maker/$2_$N.part" $Q/W/work "$D/../../../models/hero_maker/$2.part"
