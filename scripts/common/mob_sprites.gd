@tool
class_name MobSprites
extends RefCounted
## Картинки врагов, нарисованные кодом: id врага → [спрайт из scripts/data/sprites_data.gd (или sprites/<имя>.png),
## замена цветов палитры, размер пикселя м, высота картинки пикселей, висит над полом м].
## Этим пользуются игра (10_enemies.gd → _spawn_enemy) и превью scenes/mob_preview.tscn.
## Своя картинка врага — EnemyDef → «Графика» → texture (тогда эта таблица не нужна).
const PixelArt = preload("res://scripts/common/pixel_art.gd")

const TABLE := {
	"bat": ["ghost", {"W": Color(0.4, 0.35, 0.5)}, 0.06, 16.0, 1.3],
	"galewing": ["ghost", {"W": Color(0.95, 0.9, 0.8)}, 0.075, 16.0, 1.1],
	"slime": ["ghost", {"W": Color(0.3, 0.9, 0.4)}, 0.07, 16.0, 0.0],
	"rat": ["rat", {}, 0.06, 16.0, 0.0],
	"spider": ["spider", {}, 0.065, 16.0, 0.0],
	"ghost": ["ghost", {}, 0.075, 16.0, 0.5],
	"skeleton": ["skeleton", {}, 0.075, 24.0, 0.0],
	"archer": ["goblin", {}, 0.065, 24.0, 0.0],
	"ogre": ["ogre", {}, 0.11, 24.0, 0.0],
	"shroom": ["mushroom", {"R": Color(0.75, 0.3, 0.9), "W": Color(0.95, 0.9, 0.7)}, 0.07, 16.0, 0.0],
	"beetle": ["spider", {"B": Color(0.25, 0.4, 0.3), "e": Color(1.0, 0.85, 0.2)}, 0.08, 16.0, 0.0],
	"drowned": ["skeleton", {"W": Color(0.45, 0.7, 0.65), "e": Color(0.6, 1.0, 1.0)}, 0.078, 24.0, 0.0],
	"imp": ["demon", {"S": Color(0.85, 0.25, 0.15), "C": Color(0.3, 0.08, 0.05), "e": Color(1, 0.9, 0.3)}, 0.05, 24.0, 0.0],
	"fire_el": ["orb", {"O": Color(1.0, 0.45, 0.1), "L": Color(1.0, 0.9, 0.4), "D": Color(0.6, 0.15, 0.05)}, 0.07, 16.0, 0.6],
	"golem": ["ogre", {"O": Color(0.5, 0.5, 0.52), "L": Color(0.65, 0.65, 0.68), "B": Color(0.3, 0.3, 0.32), "e": Color(1.0, 0.5, 0.1)}, 0.12, 24.0, 0.0],
	"cultist": ["goblin", {"G": Color(0.45, 0.25, 0.6), "L": Color(0.6, 0.4, 0.75), "B": Color(0.2, 0.1, 0.25), "e": Color(1.0, 0.3, 0.3)}, 0.068, 24.0, 0.0],
	"necro": ["skeleton", {"W": Color(0.7, 0.55, 0.85), "e": Color(0.4, 1.0, 0.5)}, 0.08, 24.0, 0.0],
	"stump": ["mushroom", {"R": Color(0.4, 0.27, 0.17), "W": Color(0.86, 0.68, 0.43)}, 0.07, 16.0, 0.0],
	"ember": ["orb", {"O": Color(0.9, 0.35, 0.1), "L": Color(1.0, 0.8, 0.3), "D": Color(0.15, 0.13, 0.14)}, 0.045, 16.0, 0.0],
	"wraith": ["ghost", {"W": Color(0.35, 0.3, 0.45)}, 0.085, 16.0, 0.3],
}
## враги без строки в таблице и без своей картинки рисуются скелетом
const FALLBACK := ["skeleton", {}, 0.07, 16.0, 0.0]

static func row(kind: String) -> Array:
	return TABLE.get(kind, FALLBACK)

## картинка врага для превью (в игре — то же через _tex): sprites/<id>.png, иначе нарисованная кодом
static func tex(kind: String) -> Texture2D:
	if ResourceLoader.exists("res://sprites/%s.png" % kind):
		return load("res://sprites/%s.png" % kind)
	var r := row(kind)
	return PixelArt.tex(r[0], r[1])

## рост картинки в метрах
static func height(kind: String) -> float:
	var r := row(kind)
	return float(r[2]) * float(r[3])
