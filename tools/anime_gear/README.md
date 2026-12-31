# Аниме-вещи

`make.py` рисует и собирает вещи (`pip install numpy scipy pillow trimesh embreex rtree`), `kit.py` — набор: пластины, ободки, роспись, тень.

    python make.py armor helmet greaves mech     # → models/anime_gear/*.glb, около 10 секунд

Всё в метрах по мерке «Странницы»: x — влево от героя, y — вверх, z — вперёд, руки в стороны. Как вещь садится на героя и что под ней прячется — `scripts/common/anime_gear.gd` (`COVER`: новую вещь вписать туда). Мерка — `models/anime_gear/mera.json`, снята `AnimeGear.measure`; менять её — перешивать все вещи.
Части VRoid в вещах не используются: лицензия не разрешает собирать героя из них.
