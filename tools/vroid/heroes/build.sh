#!/bin/sh
# build.sh <файл героя без .py> <основа a|b|c> "<Имя>"   основы: пакеты npm @v-idol/vidol-agent-sample-{a,b,c}, картинки из них — в $TEX/<буква>
PY=${PY:-python}; SRC=${SRC:-/tmp/npmx}; TEX=${TEX:-/tmp/vr}; D=$(cd "$(dirname "$0")" && pwd); W=${W:-/tmp/heroes}/$1; mkdir -p "$W"
PYTHONDONTWRITEBYTECODE=1 $PY "$D/$1.py" $SRC/s$2/package/model.vrm $TEX/$2 "$W/hero.glb" >"$W/log.txt" 2>&1; grep "ATLAS\|TRIS\|DONE\|Error\|line " "$W/log.txt" | grep -v INFO | tail -12
$PY "$D/vrm.py" $SRC/s$2/package/model.vrm "$W/hero.glb" "$D/../../../models/vroid/$3.vrm" "$3"
