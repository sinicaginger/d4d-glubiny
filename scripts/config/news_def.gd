@tool
class_name NewsDef
extends Resource
## ОПОВЕЩЕНИЯ: короткие плашки, когда в меню что-то обновилось, и точка на вкладке, где есть новое. Файл — res://config/news.tres,
## правится и при запущенной игре. {name} — о ком или о чём речь; близкие по времени складываются в одну плашку через запятую.
## Пустой текст — об этом не сообщать (точка на вкладке всё равно появится).

@export var enabled := true                               ## выкл — плашек и точек нет, о новом пишет журнал слева внизу, как раньше
@export var dots := true                                  ## точка на вкладке меню, пока её не открыли
@export var tab_opens := false                            ## выкл — Tab всегда открывает инвентарь. Вкл — пока плашка видна (и ещё open_time секунд), Tab открывает её вкладку, а когда на цель всё собрано — «Крафт»
@export_range(0.0, 60.0, 1.0) var open_time := 6.0

@export_group("Тексты: бестиарий")
@export var creature_new := "Новое в бестиарии: {name}"           ## впервые увидели существо
@export var creature_friend := "Страница в бестиарии дописана: {name}"   ## подружились или приручили
@export var creature_color := "Редкий окрас отмечен в бестиарии: {name}"
@export var creature_bond := "Дружба крепче: {name}"
@export var foe_new := "Новое в бестиарии: {name}"                ## впервые встретили врага
@export var foe_won := "Повадки разгаданы: {name}"                ## впервые победили
@export var foe_step := "Найдено слабое место: {name}"            ## прибавка к урону за победы

@export_group("Тексты: остальное")
@export var chapter_new := "Новая глава: {name}"                  ## началась глава сюжета
@export var story_new := ""                                       ## новый шаг сюжета: его название и так крупно на экране, поэтому только точка
@export var quest_new := "Записано в заданиях: {name}"
@export var quest_done := "Задание выполнено: {name}"
@export var level := "Есть чему поучиться"                        ## появились очки умений и характеристик
@export var cargo_new := "Взято в дорогу: {name}"
## о новом рецепте — слова из config/craft.tres (learned)
@export var recipes := true

@export_group("Вид")
@export_enum("Слева под полосками", "Справа внизу") var place := 0
@export_range(1.0, 20.0, 0.5) var show_time := 5.0        ## сколько секунд видна плашка
@export_range(1, 6) var most := 3                         ## сколько плашек видно сразу, остальные ждут
@export_range(1, 10) var names := 3                       ## сколько имён в одной плашке, дальше «и ещё N»
@export var show_key := true                              ## подпись «Tab» на плашке
@export var dot_color := Color(1.0, 0.82, 0.4)            ## точка на вкладке и слово «новое»
@export var sound := "ui_open"                            ## звук, если у события нет своего (имя из config/audio.tres; пусто — без звука)
@export_range(-30.0, 6.0, 1.0) var sound_volume := -6.0
