@tool
class_name DeadTowerDef
extends Resource
## ЗАБРОШЕННАЯ ВЫШКА (config/dead_tower.tres) стоит там, где растёт корень кошмара (config/night_root.tres). Днём это старая опора во мху, рядом ржавые контейнеры
## и куски сетчатого забора. В страшную ночь мха нет, по проводам бежит свет, а прожектор оказывается глазом: попал в его луч — придут твари. За контейнером не видно.
## Отключают её так же, как усыпляют корень: E и продержаться в круге. Утром там всё цветёт, и она молчит всегда. Код — scripts/dungeon/12z2c_dead_tower.gd.

@export var enabled := true                                  ## над каждым корнем кошмара стоит вышка. Без галочки корень растёт один, как раньше

@export_group("Что вокруг")
@export_range(0, 4) var containers := 4                      ## сколько старых контейнеров
@export_range(0.0, 1.0, 0.05) var fence := 0.55              ## сколько сетчатого забора уцелело: 0 — нет, 1 — весь
@export var wires := true                                    ## провода и покосившиеся столбы

@export_group("Глаз на вышке")
@export var eye := true                                      ## ночью прожектор становится глазом и водит лучом
@export_range(0.2, 3.0, 0.1) var eye_speed := 1.0            ## как быстро он водит
@export_range(10.0, 45.0, 1.0) var eye_far := 32.0           ## как далеко видит, м
@export_range(0.2, 4.0, 0.1) var catch_time := 0.9           ## сколько секунд в луче, пока он тебя не узнал
@export_range(5.0, 120.0, 5.0) var catch_rest := 25.0        ## следующих тварей позовёт не раньше, чем через столько секунд
@export var close_eye := true                                ## погасли все вышки — большой глаз в небе закрывается

@export_group("Вид")
@export var metal := Color(0.47, 0.49, 0.47)                 ## краска вышки
@export var rust := Color(0.43, 0.24, 0.14)                  ## ржавчина
@export_range(0.0, 1.0, 0.05) var rusty := 0.45              ## сколько её
@export_range(0.0, 1.0, 0.05) var moss := 0.7                ## сколько мха днём
@export var moss_color := Color(0.36, 0.5, 0.2)              ## цвет мха
@export var glow_color := Color(1.0, 0.36, 0.16)             ## ночной свет: провода, луч, глаз
@export var box_1 := Color(0.24, 0.42, 0.42)                 ## контейнеры
@export var box_2 := Color(0.55, 0.3, 0.2)
@export var box_3 := Color(0.6, 0.5, 0.27)
@export_range(0.0, 1.0, 0.05) var hum := 0.6                 ## громкость гула ночью

@export_group("Слова")   # пусто — ничего не пишется
@export var map_title := "Заброшенная вышка"
@export var wake_text := "Вдалеке загорелась вышка"          ## мысль героя, когда она ожила
@export var day_text := "Старая вышка молчит"                ## рядом с ней днём
@export var start_text := "Отключить вышку"                  ## после [E]
@export var hold_text := "Вышка гаснет"                      ## пока стоишь в круге
@export var out_text := "Вышка разгорается"                  ## вышел из круга
@export var done_title := "Вышка погасла"
@export var all_title := "Все вышки погасли"                 ## утром после последней, когда их больше одной
