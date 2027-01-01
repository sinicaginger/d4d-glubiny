@tool
class_name AudioDef
extends Resource
## ЗВУКИ И МУЗЫКА. Файл — config/audio.tres. Два способа подключить звук:
##  1) перетащи файлы (.ogg, .wav, .mp3) в нужное поле ниже — несколько файлов = случайный из них;
##  2) или просто положи файл в папку с ИМЕНЕМ события: sounds/sfx/hit.wav, sounds/sfx/hit_2.wav (варианты),
##     музыка — sounds/music/road.ogg, sounds/music/road_2.ogg…, фон — sounds/ambient/night.ogg.
## Поле важнее папки, твоя папка важнее готовых звуков (sounds/stock). Нигде нет файла — тишина.
## Какие есть имена — README, «Звуки и музыка». Или включи log_missing: в Output видно, какое событие сыграло без звука.

## Готовые звуки. Без галочки слышны только те файлы, что положены в sounds/sfx, sounds/ambient и в поля ниже
@export var stock := true

@export_group("Громкость")
@export_range(0.0, 1.0, 0.01) var master := 1.0
@export_range(0.0, 1.0, 0.01) var music_volume := 0.6
@export_range(0.0, 1.0, 0.01) var sfx_volume := 0.9
@export_range(0.0, 1.0, 0.01) var ambient_volume := 0.35
@export_range(0.0, 1.0, 0.01) var ui_volume := 0.7
@export_range(0.0, 0.5, 0.01) var pitch_random := 0.08     ## звуки чуть разные по высоте каждый раз
## громкость отдельных звуков: имя → 0…3 (1 — как есть). Например fire → 0.5, step_grass → 0
@export var one_by_one: Dictionary[String, float] = {}
@export var log_missing := false                           ## писать в Output события без звука

@export_group("Музыка: как сменяется")
@export_range(0.1, 12.0, 0.1) var crossfade := 3.0         ## плавная смена трека, с
@export_range(0.0, 20.0, 0.5) var music_hold := 4.0        ## сколько пробыть в новом месте, чтобы музыка сменилась, с (бой и босс — сразу)
@export var music_gap := Vector2(4.0, 15.0)                ## тишина между треками, с (от и до). В бою пауз нет
@export_range(0.0, 30.0, 0.5) var music_back := 5.0        ## вернулся не позже чем через столько минут — трек продолжится с того же места (0 — всегда сначала)
@export_range(5.0, 40.0, 1.0) var combat_range := 16.0     ## бой — если злой враг ближе, м
@export_range(0.0, 10.0, 0.5) var combat_linger := 4.0     ## бойная музыка держится ещё столько секунд

# Нет трека для места — играет более общий: у снегов snow, потом road, потом day. Музыка биома — файлом: sounds/music/snow.ogg, snow_night.ogg
@export_group("Музыка: треки")
@export var music_menu: Array[AudioStream] = []            ## главное меню
@export var music_village: Array[AudioStream] = []         ## в деревне
@export var music_road: Array[AudioStream] = []            ## в пути днём
@export var music_day: Array[AudioStream] = []             ## в поле днём, если нет трека дороги
@export var music_night: Array[AudioStream] = []           ## в поле ночью
@export var music_captured: Array[AudioStream] = []        ## на захваченной земле, пока вышка гудит
@export var music_heart: Array[AudioStream] = []           ## у Сердца гула; пусто — как на захваченной земле
@export var music_camp: Array[AudioStream] = []            ## сидишь у костра
@export var music_storm: Array[AudioStream] = []           ## гроза; пусто — музыка места
@export var music_cave: Array[AudioStream] = []            ## в пещере / подземелье
@export var music_combat: Array[AudioStream] = []          ## бой (враги рядом гонятся); пусто — музыка места
@export var music_boss: Array[AudioStream] = []            ## босс; пусто — как в бою

@export_group("Фон (ambient)")
@export var amb_day: Array[AudioStream] = []               ## ветер, птицы
@export var amb_night: Array[AudioStream] = []             ## сверчки
@export var amb_cave: Array[AudioStream] = []              ## капли, гул
@export var amb_village: Array[AudioStream] = []           ## голоса, кузница
@export var amb_captured: Array[AudioStream] = []          ## захваченная земля: гул и железо
@export var calls_every := Vector2(7.0, 20.0)              ## птица, сова, волк подают голос раз в столько секунд (от и до; 0 и 0 — молчат)
@export_range(0.0, 1.5, 0.05) var places_volume := 1.0     ## костры, прибой, озёра, гул вышек, насос
@export_range(0.0, 1.5, 0.05) var weather_volume := 1.0    ## дождь и ветер
@export_range(0.0, 1.0, 0.05) var rain_cover := 0.55       ## громкость дождя под густым деревом; под скалой ещё чуть тише (1 — как под открытым небом). Под крышей — всегда треть
@export_range(0.0, 1.0, 0.05) var cave_echo := 0.35        ## эхо в пещерах (0 — нет)

@export_group("Шаги")
## Чьи шаги. Мои — твой sounds/sfx/step.wav. Новые — записи для каждой земли, свои для ходьбы, бега и когда крадёшься. Вперемешку — то те, то другие
@export_enum("Мои", "Новые", "Вперемешку") var step_whose := 0
@export var step: Array[AudioStream] = []                  ## твой шаг
## громкость твоего шага (sounds/sfx/step.wav записан очень тихо, поэтому усилен): 1 — как в файле
@export_range(0.0, 8.0, 0.25) var step_volume := 5.0
@export_range(0.0, 3.0, 0.05) var step_new_volume := 1.0   ## громкость новых шагов
## с твоим шагом: что под ногами (трава, песок, снег, камень, доски, вода), 0 — не слышно, 1 — в полную силу
@export_range(0.0, 1.0, 0.05) var step_under := 0.0
@export_range(0.0, 1.0, 0.05) var step_vary := 0.5         ## насколько шаги разные по громкости и высоте: 0 — ровные
@export_range(0.0, 1.0, 0.01) var step_extra := 0.08       ## как часто под ногой хрустнет ветка, покатится камешек, скрипнет доска: 0.08 — примерно каждый 12-й шаг
@export_range(0.0, 1.0, 0.05) var step_gear := 0.25        ## на бегу слышно ремни и одежду
@export_range(0.0, 1.0, 0.05) var step_sneak := 0.35       ## громкость шага, когда крадёшься
@export_range(0.5, 4.0, 0.1) var step_every := 1.8         ## верхом: шаг звучит каждые N метров

# Свой голос: sounds/voice/attack.wav, jump.wav, hurt.wav, heal.wav (варианты — attack_2.wav…), он важнее готовых
@export_group("Голос героя")
@export var voice := true                                  ## герой вскрикивает при ударе, прыжке, боли и от зелья
## Какая запись у героя-девушки и какая у парня. Кто он — «Голос» при создании героя (config/hero_look.tres → voice)
@export_enum("1 Писклявый аниме:1", "2 Спокойный:2", "3 Взрослый:3") var voice_girl := 2
@export_enum("1 Писклявый аниме:1", "2 Спокойный:2", "3 Взрослый:3") var voice_boy := 3
@export_range(0.0, 2.0, 0.05) var voice_volume := 0.8      ## громкость голоса
@export_range(0.7, 1.4, 0.01) var voice_pitch := 1.0       ## выше или ниже: 1 — как записано
@export_range(0.0, 1.0, 0.05) var voice_attack := 0.5      ## как часто вскрикивает при ударе: 0.5 — через раз. Последний удар серии и сильный удар — всегда
@export_range(0.0, 1.0, 0.05) var voice_jump := 0.5        ## как часто при прыжке
@export_range(0.0, 1.0, 0.05) var voice_hurt := 0.9        ## как часто, когда ударили
@export_range(0.0, 1.0, 0.05) var voice_heal := 1.0        ## как часто, когда выпил зелье
@export_range(0.0, 5.0, 0.1) var voice_pause := 0.7        ## один и тот же вскрик не чаще, с (от боли — вдвое реже)

@export_group("Герой")
@export var jump: Array[AudioStream] = []
@export var land: Array[AudioStream] = []                  ## приземление
@export var land_hard: Array[AudioStream] = []             ## падение с уроном
@export var hurt: Array[AudioStream] = []                  ## героя ударили
@export var death: Array[AudioStream] = []                 ## герой погиб
@export var level_up: Array[AudioStream] = []
@export var potion: Array[AudioStream] = []                ## выпил зелье
@export var splash: Array[AudioStream] = []                ## в воду
@export var swim: Array[AudioStream] = []                  ## гребок (раз в step_every метров)
@export var dodge: Array[AudioStream] = []                 ## кувырок, рывок
@export var dodge_perfect: Array[AudioStream] = []         ## идеальный уворот
@export var kick: Array[AudioStream] = []                  ## пинок
@export var climb: Array[AudioStream] = []                 ## лезет по скале или по верёвке (раз в метр)
@export var rope_throw: Array[AudioStream] = []            ## бросил верёвку или крюк
@export var rope_hook: Array[AudioStream] = []             ## крюк зацепился, колышек вбит
@export var rope_grab: Array[AudioStream] = []             ## взялся за верёвку
@export var rope_slide: Array[AudioStream] = []            ## съезжает по верёвке (раз в метр)

@export_group("Бой")
@export var swing: Array[AudioStream] = []                 ## взмах оружием
@export var shoot: Array[AudioStream] = []                 ## выстрел (лук, посох)
@export var hit: Array[AudioStream] = []                   ## попал по врагу
@export var crit: Array[AudioStream] = []                  ## крит
@export var kill: Array[AudioStream] = []                  ## враг погиб
@export var block: Array[AudioStream] = []                 ## удар в щит
@export var parry: Array[AudioStream] = []                 ## парирование
@export var bomb: Array[AudioStream] = []                  ## бросок бомбы
@export var explosion: Array[AudioStream] = []
@export var enemy_alert: Array[AudioStream] = []           ## враг заметил героя
@export var enemy_windup: Array[AudioStream] = []          ## враг замахивается (сильный удар)

@export_group("Захваченные места")
@export var alarm: Array[AudioStream] = []                 ## сирена: наблюдатель заметил
@export var box_off: Array[AudioStream] = []               ## щиток погас
@export var box_zap: Array[AudioStream] = []               ## пульт бьёт током: щитки ещё горят
@export var tower_off: Array[AudioStream] = []             ## вышка погасла

@export_group("Мир и предметы")
@export var pickup: Array[AudioStream] = []                ## подобрал предмет
@export var gold: Array[AudioStream] = []                  ## подобрал золото
@export var gather: Array[AudioStream] = []                ## сорвал растение / отбил руду
@export var chest: Array[AudioStream] = []                 ## открыл сундук
@export var door: Array[AudioStream] = []
@export var buy: Array[AudioStream] = []                   ## купил / продал
@export var quest_take: Array[AudioStream] = []
@export var quest_done: Array[AudioStream] = []            ## задание выполнено (можно сдавать)
@export var quest_turn_in: Array[AudioStream] = []         ## сдал задание, награда
@export var crate: Array[AudioStream] = []                 ## посылку взвалил, поставил или стукнул
@export var thunder: Array[AudioStream] = []               ## гром
@export var spark: Array[AudioStream] = []                 ## металл искрит перед молнией
@export var mount: Array[AudioStream] = []                 ## сел / слез с птицы
@export var flap: Array[AudioStream] = []                  ## взмах крыльев птицы

@export_group("Интерфейс")
@export var ui_click: Array[AudioStream] = []              ## любая кнопка
@export var ui_open: Array[AudioStream] = []               ## открыл окно (инвентарь, задания, пауза)
@export var ui_close: Array[AudioStream] = []
@export var ui_click_off := false                          ## не щёлкать кнопками
