@tool
class_name CalmNightDef
extends Resource
## ОБЫЧНАЯ НОЧЬ (config/calm_night.tres): не страшная, мир остаётся собой. В темноте опасно, у огня и дома спокойно, и есть то, чего днём не бывает.
## Страшная ночь — отдельно: config/dread.tres. Когда та выключена, обычная — каждая. Код — scripts/dungeon/12z9d_calm_night.gd.

@export var enabled := true                                 ## у обычной ночи есть свои дела и опасности

@export_group("Кто бродит в темноте")
@export var prowl := true                                   ## здешние враги выходят из темноты к герою. К костру, факелу, дому, палатке и деревне не подходят
@export_range(0.0, 180.0, 5.0) var first := 30.0            ## через сколько секунд в темноте приходит первый
@export var every := Vector2(30.0, 55.0)                    ## и потом новый раз в столько секунд, от и до
@export_range(1, 6) var max_alive := 2                      ## сколько их бывает рядом сразу
@export var dist := Vector2(22.0, 30.0)                     ## откуда выходят, м от героя
@export_range(0.5, 3.0, 0.05) var dmg_k := 1.25             ## ночью злее: урон, во сколько раз от дневного
@export_range(0.5, 2.0, 0.05) var speed_k := 1.1            ## и скорость
@export_range(4.0, 30.0, 0.5) var home_safe := 12.0         ## ближе этого к своему дому, приюту и палатке не подходят, м
@export var camp_wake := true                               ## в палатке без костра рядом могут разбудить. Как часто — «Палатка и костёр». Дома спят спокойно
@export var thought := "Кто-то идёт из темноты"             ## мысль героя, когда вышел первый (пусто — молчит)

@export_group("Светящиеся цветы")
@export var flowers := true                                 ## раскрываются только обычной ночью, к рассвету исчезают
@export var flower := "moonflower"                          ## какой цветок: id из config/materials
@export_range(0.0, 1.0, 0.01) var flower_share := 0.16      ## на какой доле участков 24 на 24 м растёт кучка
@export var flower_group := Vector2i(2, 4)                  ## сколько в кучке, от и до
@export_range(0.0, 8.0, 0.1) var flower_glow := 2.2         ## как ярко светятся лепестки
@export_range(0.0, 4.0, 0.1) var flower_light := 0.7        ## и трава вокруг (0 — не освещают)

@export_group("Ночные друзья")
@export var friends := true                                 ## друзей из списка ниже встретишь только ночью, а Мерцуна можно приручить и в обычную ночь: любимой едой
@export var night_only: Array[String] = ["fonarych"]        ## кто выходит только ночью: id из config/creatures. Мерцун ночной и без этого

@export_group("Друзья у костра")
@export var fire := true                                    ## ночью у костра друзья набираются опыта
@export_range(0.0, 20.0, 0.5) var fire_xp := 4.0            ## сколько в секунду каждому (1 — как пройти вместе метр)
@export_range(0.0, 3000.0, 50.0) var fire_max := 400.0      ## и не больше этого за ночь

@export_group("Сон дома")
@export var home := true                                    ## в своей кровати высыпаешься лучше, чем в палатке
@export_range(0.5, 60.0, 0.5) var home_minutes := 12.0      ## сколько минут потом бодрость
@export_range(0.0, 10.0, 0.5) var home_stamina := 2.0       ## столько выносливости в секунду сверх обычного
@export_range(0.0, 1.0, 0.05) var home_tire := 0.5          ## и настолько медленнее устаёшь (0.5 — вдвое)
@export_range(0.0, 1000.0, 10.0) var home_xp := 150.0       ## опыт друзьям, которые ночуют с тобой
@export var home_text := "Выспался дома"                    ## строка рядом с усталостью и холодом
