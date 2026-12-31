@tool
class_name WarmLanternDef
extends Resource
## ТЁПЛЫЙ ФОНАРЬ и ЛЬДИНЫ. С фонарём мороз не страшен, а лёд рядом тает. Он лежит у хозяина Ледяной короны (config/snow_crown.tres), второго такого нет.
## В колесе (C) выбрать фонарь — зажечь или погасить. Льдины стоят в снегах, и в каждой кто-то или что-то вмёрзло.
## Файл — res://config/warm_lantern.tres, правится при запущенной игре: P → «Мир» → «Тёплый фонарь и льдины».

@export var enabled := true                                  ## фонарь есть в игре
@export var title := "Тёплый фонарь"                         ## как называется
@export var at_start := false                                ## дать сразу, не спускаясь в корону (попробовать)
@export_group("Тепло и свет")
@export_range(0.0, 1.0, 0.05) var warm := 1.0                ## сколько мороза и ночного холода снимает (1 — весь)
@export_range(0.0, 3.0, 0.1) var heat := 0.5                 ## как быстро отогревает замёрзшего героя, в секунду
@export_range(2.0, 30.0, 0.5) var light_range := 13.0        ## как далеко светит, м
@export_range(0.0, 6.0, 0.1) var light := 1.8                ## яркость
@export var color := Color(1.0, 0.72, 0.4)                   ## цвет огня
@export_group("Как качается")
@export_range(0.0, 70.0, 1.0) var swing := 26.0              ## размах, градусов: на столько отклоняется, пока ты стоишь и он качается сам (0 — висит ровно)
@export_range(0.3, 3.0, 0.1) var swing_speed := 1.0         ## как быстро качается
@export_range(0.0, 3.0, 0.1) var swing_push := 1.0          ## как сильно его раскачивают твой бег, прыжки и повороты
@export_group("Льдины")
@export var ice := true                                      ## в снегах стоят льдины
@export_range(0, 120, 1) var count := 34                     ## сколько их на весь мир (новое число — после F9)
@export_range(1.0, 10.0, 0.5) var melt_near := 4.5           ## с какого расстояния фонарь топит лёд, м
@export_range(0.5, 20.0, 0.5) var melt_time := 3.5           ## за сколько секунд тает льдина от фонаря
@export_range(0.0, 120.0, 1.0) var fire_time := 18.0         ## за сколько тает от костра или факела рядом (0 — огонь не топит)
@export var ice_color := Color(0.55, 0.8, 1.0, 0.58)       ## цвет льда и насколько он прозрачный
@export_multiline var first_note := "Во льду кто-то есть. Глаза открыты. Сюда бы огня, хоть немного"   ## что скажет герой у первой льдины
@export_group("Кто и что вмёрзло: чем больше число, тем чаще")
@export_range(0, 20, 1) var with_friend := 3                 ## зверёк: оттает и пойдёт с тобой
@export_range(0, 20, 1) var with_enemy := 4                  ## враг: оттает не в духе, но ещё сонный
@export_range(0, 20, 1) var with_loot := 5                   ## чья-то вещь
@export var friends: Array[String] = ["tyulyunya"]           ## какие зверьки (id из config/creatures)
@export var enemies: Array[String] = ["frosthorn", "snowmaw", "hound", "archer"]   ## какие враги (id из config/enemies)
@export_range(0.0, 10.0, 0.5) var sleepy := 3.0              ## сколько секунд оттаявший враг приходит в себя
