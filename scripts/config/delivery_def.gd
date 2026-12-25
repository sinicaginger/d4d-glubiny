@tool
class_name DeliveryDef
extends Resource
## ДОСТАВКА: взять груз, выбрать путь, донести целым. Файл — res://config/delivery.tres, правится и при запущенной игре.
## Сами грузы — config/cargo/*.tres (CargoDef).

@export_group("ГЛАВНОЕ")
@export var enabled := true                               ## выкл — ни почты, ни грузов, ни маршрута на карте
@export_range(0.0, 3.0, 0.05) var weight := 1.0           ## насколько вес мешает: 0 — не мешает, 1 — как задумано, 2 — вдвое сильнее
@export_range(0.0, 3.0, 0.05) var damage := 1.0           ## насколько легко испортить груз: 0 — не портится
@export_range(0.0, 10.0, 0.1) var reward := 1.0           ## во сколько раз больше плата
@export var key_drop := ","                               ## клавиша: поставить груз на землю (на русской раскладке — «Б»)

@export_group("Дорога")
@export_range(1, 5) var offers := 3                       ## сколько посылок на выбор на одной почте
@export_range(20.0, 600.0, 10.0) var dist_min := 90.0     ## не ближе, м по прямой
@export_range(50.0, 2000.0, 10.0) var dist_max := 420.0   ## и не дальше (если так близко никого нет — ближайшие)
@export var lost_parcel := true                           ## первая посылка лежит в поле, рядом с местом, где герой появляется
@export_range(4.0, 60.0, 1.0) var lost_dist := 9.0        ## в скольких метрах от героя

@export_group("Ноша")
@export_range(0.0, 0.05, 0.001) var slow_per_kg := 0.012  ## каждый килограмм замедляет шаг на эту долю (0.012 — 10 кг = на 12 %)
@export_range(0.1, 1.0, 0.05) var slow_least := 0.45      ## но не медленнее этой доли обычной скорости
@export_range(0.0, 3.0, 0.05) var run_per_kg := 0.35      ## бег с грузом: сколько выносливости в секунду уходит сверх обычного за каждый килограмм
@export_range(0.0, 60.0, 0.5) var bird_max_kg := 9.0      ## с грузом тяжелее этого птица бежит, но не взлетает

@export_group("Сохранность")
@export_range(0.5, 10.0, 0.1) var fall_from := 2.2        ## падение с этой высоты и выше бьёт груз, м
@export_range(0.0, 50.0, 0.5) var fall_per_m := 9.0       ## % за каждый метр сверх неё
@export_range(0.0, 50.0, 0.5) var hit := 6.0              ## % за удар врага, не отбитый щитом
@export_range(1.0, 30.0, 0.5) var crash_from := 5.0       ## удар машины с такой потерей скорости и сильнее бьёт груз, м/с
@export_range(0.0, 20.0, 0.5) var crash_per := 3.0        ## % за каждый м/с сверх неё
@export_range(0.0, 100.0, 1.0) var death := 25.0          ## % при смерти героя; груз остаётся лежать там, где герой упал

@export_group("Плата")
@export_range(0, 500) var gold_per_100m := 14             ## золота за каждые 100 м по прямой
@export_range(0, 500) var xp_per_100m := 25               ## опыта за каждые 100 м
@export_range(0.0, 1.0, 0.05) var pay_least := 0.3        ## доля платы за почти разбитый груз (за целый — вся)

@export_group("Подарки курьеру")
@export var gifts: Array[CourierGiftDef] = []

@export_group("Карта и маршрут")
@export var route := true                                 ## на большой карте (M) можно ставить точки пути мышью
@export var beam := true                                  ## столб света над следующей точкой пути и над местом, куда нести
@export var route_color := Color(0.45, 0.9, 1.0)          ## цвет пути на карте
@export var hard_color := Color(1.0, 0.45, 0.25)          ## участок с обрывом или глубокой водой
@export var goal_color := Color(1.0, 0.8, 0.35)           ## место, куда нести
@export_range(10.0, 200.0, 5.0) var beam_height := 70.0

@export_group("Приюты")
## места между деревнями, куда носят грузы: домик, мачта с флагом и смотритель. Сами приюты — config/shelters/*.tres
@export var shelters := true
@export_range(0, 20) var shelter_count := 6               ## сколько их на карте (на карту size_ref, больше карта — больше; не больше, чем файлов)
@export_range(10.0, 300.0, 5.0) var shelter_gap := 60.0   ## не ближе друг к другу и к деревням, м
@export_range(20.0, 300.0, 5.0) var shelter_first := 65.0 ## первый приют стоит примерно в стольких метрах от места, где герой появляется
@export var shelter_on_map := true                        ## видны на карте сразу (тускло, пока огонь не горит); выкл — только когда дойдёшь
@export_range(0.0, 300.0, 5.0) var shelter_reveal := 60.0 ## огонь на мачте открывает карту вокруг на столько метров, и места на ней тоже
@export var shelter_rest := true                          ## в приюте с огнём можно отдохнуть, а ночью переспать до утра
@export var shelter_wake := true                          ## после смерти герой приходит в себя в приюте, где отдыхал последним (выкл — всегда в таверне)
@export_range(0.0, 100.0, 5.0) var shelter_beam := 40.0   ## высота столба света над приютом с огнём, м (0 — нет)

@export_group("Места по дороге")
## чужие посылки, оброненные недалеко от прямых дорог между деревнями и приютами. Можно подобрать и отнести, можно пройти мимо
@export_range(0, 12) var drops := 3                       ## сколько их лежит в мире одновременно (0 — нет)
@export_range(0.0, 300.0, 10.0) var drop_see := 90.0      ## с какого расстояния видно столбик света и значок на карте, м
@export_range(4.0, 80.0, 1.0) var way_off := 18.0         ## как далеко в стороне от прямой дороги стоят такие места, м
## сами места (обзорные кучи камней, источники) — config/finds/*.tres с галочкой by_way

@export_group("Почта: вид")
@export var post_wood := Color(0.5, 0.36, 0.22)
@export var post_roof := Color(0.25, 0.45, 0.6)
@export var post_cloth := Color(0.25, 0.42, 0.55)         ## одежда смотрителя

@export_group("Кто ждёт груз у вышки")
@export var goal_cloth := Color(0.62, 0.36, 0.24)         ## одежда того, кто ждёт груз не в деревне и не в приюте
@export var goal_who := "Встречающий"                     ## как он подписан в разговоре

@export_group("Тексты")
@export var home_name := "Солнечная"                      ## как родную деревню называют в посылках
@export var section := "Доставка"                         ## заголовок справа на экране
@export var post_name := "Почта"
@export var post_who := "Смотритель почты"
@export_multiline var post_hello := "Всё это кого-то ждёт. Что возьмёшь?"
@export_multiline var post_busy := "У тебя уже есть ноша. Сначала донеси её."
@export_multiline var post_none := "Сегодня нести некуда. Загляни позже."
@export var post_take := "Ничего, я просто смотрю."
@export_multiline var lost_hint := "В траве лежит чей-то ящик."          ## справа, пока первую посылку не подняла
@export_multiline var idle_hint := ""                                      ## справа, когда рук ничем не заняты (пусто — ничего)
@export var lost_who := "Бирка на ящике"
@export var lost_yes := "Взять с собой"
@export var lost_no := "Оставить"
@export var goal_near := "{who} ждёт под лучом: подойди и нажми E"          ## справа, когда до места меньше 40 м (пусто — ничего)
@export var moved := "Адрес груза сменился: теперь это {to}"                 ## мир перестроили, и прежнего места больше нет
@export var state_good := "груз цел"
@export var state_mid := "груз помят"
@export var state_bad := "груз еле держится"
@export var broken := "Груз не пережил дорогу"
@export var no_travel := "С грузом так не выйдет, только своими ногами"   ## быстрый путь из таверны закрыт, пока несёшь груз
@export var bird_heavy := "Птице не поднять такую ношу"
@export var rest_day := "Отдохнуть"
@export var rest_night := "Переспать до утра"
@export_multiline var rest_dark := "Лечь тут негде: огня нет, сырость. Принеси сюда что-нибудь, тогда и поговорим."   ## приют, куда ещё ничего не донесли
@export var wake_text := "Кто-то донёс тебя до приюта."   ## после смерти
@export var shelter_lit := "На мачте горит огонь"
@export_multiline var drop_note := "Ящик лежит давно, ремень истлел. На бирке ещё можно прочесть: «{to}». Это {side}."
@export var card_captured := "Прямая дорога идёт через захваченные земли."        ## в карточке груза
@export var card_shelter := "По дороге есть ночлег: "
@export var card_fuel := "Заправок рядом с дорогой: %d."
