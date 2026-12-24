@tool
class_name AudioDef
extends Resource
## ЗВУКИ И МУЗЫКА. Файл — config/audio.tres. Два способа подключить звук:
##  1) перетащи файлы (.ogg, .wav, .mp3) в нужное поле ниже — несколько файлов = случайный из них;
##  2) или просто положи файл в папку с ИМЕНЕМ события: sounds/sfx/hit.wav, sounds/sfx/hit_2.wav (варианты),
##     музыка — sounds/music/day.ogg, sounds/music/day_2.ogg…, фон — sounds/ambient/night.ogg.
## Поле важнее папки. Пустое поле и нет файла — тишина, игра работает как раньше.
## Включи log_missing — в Output будет видно, какое событие сыграло без звука (так видно все имена).

@export_group("Громкость")
@export_range(0.0, 1.0, 0.01) var master := 1.0
@export_range(0.0, 1.0, 0.01) var music_volume := 0.6
@export_range(0.0, 1.0, 0.01) var sfx_volume := 0.9
@export_range(0.0, 1.0, 0.01) var ambient_volume := 0.5
@export_range(0.0, 1.0, 0.01) var ui_volume := 0.7
@export_range(0.0, 0.5, 0.01) var pitch_random := 0.08     ## звуки чуть разные по высоте каждый раз
@export var log_missing := false                           ## писать в Output события без звука

@export_group("Музыка")
@export_range(0.0, 8.0, 0.1) var crossfade := 2.5          ## плавная смена трека, с
@export var music_menu: Array[AudioStream] = []            ## главное меню
@export var music_village: Array[AudioStream] = []         ## в деревне
@export var music_day: Array[AudioStream] = []             ## в поле днём
@export var music_night: Array[AudioStream] = []           ## в поле ночью
@export var music_cave: Array[AudioStream] = []            ## в пещере / подземелье
@export var music_combat: Array[AudioStream] = []          ## бой (враги рядом гонятся); пусто — музыка места
@export var music_boss: Array[AudioStream] = []            ## босс
@export_range(5.0, 40.0, 1.0) var combat_range := 16.0     ## бой — если злой враг ближе, м
@export_range(0.0, 10.0, 0.5) var combat_linger := 4.0     ## бойная музыка держится ещё столько секунд

@export_group("Фон (ambient)")
@export var amb_day: Array[AudioStream] = []               ## ветер, птицы
@export var amb_night: Array[AudioStream] = []             ## сверчки
@export var amb_cave: Array[AudioStream] = []              ## капли, гул
@export var amb_village: Array[AudioStream] = []           ## голоса, кузница

@export_group("Герой")
@export var step: Array[AudioStream] = []                  ## шаг
@export_range(0.5, 4.0, 0.1) var step_every := 1.8        ## шаг звучит каждые N метров
@export var jump: Array[AudioStream] = []
@export var land: Array[AudioStream] = []                  ## приземление
@export var land_hard: Array[AudioStream] = []             ## падение с уроном
@export var hurt: Array[AudioStream] = []                  ## героя ударили
@export var death: Array[AudioStream] = []                 ## герой погиб
@export var level_up: Array[AudioStream] = []
@export var potion: Array[AudioStream] = []                ## выпил зелье
@export var splash: Array[AudioStream] = []                ## в воду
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
@export var mount: Array[AudioStream] = []                 ## сел / слез с птицы
@export var flap: Array[AudioStream] = []                  ## взмах крыльев птицы

@export_group("Интерфейс")
@export var ui_click: Array[AudioStream] = []              ## любая кнопка
@export var ui_open: Array[AudioStream] = []               ## открыл окно (инвентарь, задания, пауза)
@export var ui_close: Array[AudioStream] = []
@export var ui_click_off := false                          ## не щёлкать кнопками
