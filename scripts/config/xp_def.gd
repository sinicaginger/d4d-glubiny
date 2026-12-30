@tool
class_name XpDef
extends Resource
## ЗА ЧТО ОПЫТ: слова для журнала слева внизу и для сообщения о новом уровне. Файл — res://config/xp.tres, правится и при запущенной игре.
## {name} — кто или что (враг, находка, земля…). Пустой текст — об этом опыте журнал молчит. Сколько опыта — в настройках самих вещей
## (враги — config/enemies, земли и биомы — world.tres → discover_xp, посылки — delivery.tres и т. д.).

@export var enabled := true                                   ## выкл — журнал не пишет, за что опыт
@export var line := "{why} · +{xp} опыта"                      ## вся строка: {why} — за что, {xp} — сколько
@export var level_up := "Новый уровень: {level} · {why}"      ## {why} — что его дало
@export_range(0.0, 30.0, 0.5) var sum_time := 5.0             ## одинаковое подряд (враги, осколки) в эти секунды складывается в одну строку
@export_range(1, 10) var names := 3                           ## сколько имён в строке, дальше «и ещё N»

@export_group("За что")
@export var foe := "Побеждено: {name}"                        ## враги (выключаются и в game_config → log_kills)
@export var tame := "Приручение: {name}"
@export var land := "Новая земля: {name}"
@export var biome := "Новые места: {name}"
@export var find_seen := "Находка: {name}"                    ## заметили загадку, камни, родник…
@export var find_done := "{name}"                             ## решили: здесь та же надпись, что крупно на экране
@export var tower := "Смотровая вышка, вся округа как на ладони"
@export var cargo := "Доставлено: {name}"
@export var quest := "Просьба исполнена: {name}"
@export var story := "Сюжет: {name}"
@export var ask := "Помощь соседям: {name}"                   ## чего просит место, куда носят посылки
@export var way := "Встреча в дороге: {name}"
@export var litter := "Здесь снова чисто"
@export var captured := "Вышка погашена: {name}"
@export var oil := "Вода снова живая: {name}"
@export var place := "Новое место: {name}"                     ## впервые в деревне, приюте, пещере… (config/purpose.tres)
@export var friend := "Новый друг: {name}"
@export var glade := "Поляна свободна: {name}"
@export var realm := "Зона зачищена: {name}"                  ## хозяин логова побеждён (config/realms.tres)
@export var potion := "Глоток чужой памяти"                   ## зелье опыта
