@tool
class_name NightTurnDef
extends Resource
## НОЧЬЮ МОБЫ И НЕ ПОЙМАННЫЕ ДРУЗЬЯ СТАНОВЯТСЯ СТРАШНЫМИ (config/night_turn.tres). Начинается на закате, проходит к рассвету.
## От них прячутся в доме или в палатке: внутрь не заходят. Код — scripts/dungeon/12z_night_turn.gd, вид — scripts/common/night_look.gd.
## Когда закат и рассвет — config/day_cycle.tres, палатка — config/camp.tres, свой дом — config/home.tres.

@export var enabled := true                                  ## всё вместе. Выключено — ночью все остаются собой, палатка есть с самого начала
@export var mobs := true                                     ## превращаются враги в полях
@export var creatures := true                                ## превращаются дикие существа, с которыми ещё не подружились. Твои друзья — никогда
@export var tent_craft := true                               ## палатку сначала мастерят: Tab → «Крафт». Выключено — она есть сразу

@export_group("Насколько опасны")
@export_range(0.5, 5.0, 0.1) var hp := 1.6                   ## здоровье, во сколько раз больше
@export_range(0.5, 5.0, 0.1) var damage := 1.5               ## урон, во сколько раз больше
@export_range(0.5, 2.0, 0.05) var speed := 1.25              ## скорость, во сколько раз быстрее
@export_range(0.5, 4.0, 0.1) var sight := 1.6                ## как далеко видят, во сколько раз дальше
@export_range(0.0, 60.0, 1.0) var hunt := 38.0               ## чуют героя с такого расстояния и идут к нему, м (0 — не идут)
@export_range(1, 12) var hunters := 4                        ## сколько сразу идут к герою
@export_range(1.0, 5.0, 0.5) var reward := 2.0               ## опыт и золото, во сколько раз больше
@export var fire_holds := false                              ## боятся костра и факела. Выключено — спасают только дом и палатка

@export_group("Друзья ночью")
@export_range(5.0, 80.0, 1.0) var wild_hp := 16.0            ## здоровье дикого существа среднего роста
@export_range(1.0, 30.0, 0.5) var wild_damage := 5.0         ## его урон

@export_group("Вид")
@export_range(1.0, 3.0, 0.05) var size := 1.35               ## во сколько раз крупнее
@export_range(0.5, 3.0, 0.1) var min_height := 1.5           ## но не ниже, м: маленькие вырастают сильнее
@export var flesh := Color(0.55, 0.05, 0.07)                 ## мобы: цвет мяса
@export var eyes := Color(1.0, 0.12, 0.05)                   ## мобы: глаза
@export_range(0.0, 8.0, 0.1) var eyes_glow := 3.0            ## мобы: как ярко горят глаза
@export var shade := Color(0.29, 0.17, 0.44)                 ## друзья: цвет тени
@export_range(0.0, 3.0, 0.1) var shade_glow := 1.0           ## друзья: как ярко светится край тени
@export var shade_eyes := Color(1.0, 0.16, 0.22)             ## друзья: глаза. У каждого вида свой оттенок рядом с этим
@export_range(0.0, 6.0, 0.1) var shade_eyes_glow := 1.4      ## друзья: как ярко горят глаза
@export var tint := Color(0.5, 0.25, 0.28)                   ## во что темнеют мобы-картинки, у которых нет модели

@export_group("Слова")
@export var name_text := "Кошмар: %s"                        ## имя над головой
@export var soon_text := "Скоро закат. Ночью все, кого ты не поймали, станут страшными. Нужен дом или палатка"   ## перед закатом, если укрыться негде
@export var soon_ready_text := "Скоро закат. Пора под крышу"          ## перед закатом, если дом или палатка есть
@export var dusk_text := "Они просыпаются…"                  ## на закате
@export var awake_text := "%s приходит в себя"               ## побеждённое существо снова обычное
@export var no_tent_text := "Палатки ещё нет. Сделай её: Tab, вкладка «Крафт»"
