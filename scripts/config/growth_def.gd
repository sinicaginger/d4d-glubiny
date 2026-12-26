@tool
class_name GrowthDef
extends Resource
## МЕСТА ОЖИВАЮТ: каждая доставка что-то меняет там, куда её принесли. Приюты, деревни и родная деревня.
## Файл — res://config/growth.tres, правится и при запущенной игре. Хуже места не становятся, сколько бы тебя ни было.
## Чем полезно место, когда расцветёт, — config/place_perks/*.tres; кто туда приходит жить — config/newcomers/*.tres.

@export var enabled := true                               ## места меняются от доставок. Выкл — всё как до доставок, но счёт не пропадает

@export_group("Когда что появляется")
@export_range(1, 50) var light_at := 1                    ## сколько посылок нужно, чтобы затопили печь, пошёл дым и зажглись фонари, если они включены
@export_range(1, 50) var garden_at := 3                   ## чтобы пришёл первый новый житель, прилетели светлячки и вырос сад, если он включён
@export_range(1, 100) var bloom_at := 6                   ## чтобы место расцвело: урожай, просьбы, своя польза
@export_range(0, 5) var kind_bonus := 1                   ## груз, который сам что-то растит (семена, лампы: config/cargo → «Что растит»), считается ещё за столько посылок

@export_group("Как выглядит")
@export var garden := false                               ## сад у мест: грядки, цветы вокруг, молодые деревья и посылки с семенами. Выкл — на второй ступени приходят люди и светлячки
@export var lantern_on := false                           ## фонари на столбиках вокруг доски с посылками, фонарщик и посылки с лампами. Выкл — первая посылка только топит печь
@export_range(0, 12) var lanterns := 3                    ## фонарей после первой посылки
@export_range(0, 6) var lanterns_more := 2                ## и ещё столько за каждый принесённый свет
@export_range(1, 16) var lanterns_max := 9
@export_range(0, 6) var lantern_lights := 3               ## сколько из них по-настоящему освещают землю (остальные только светятся сами)
@export var lantern_color := Color(1.0, 0.75, 0.42)
@export var smoke := true                                 ## печка с дымом
@export_range(4.0, 40.0, 1.0) var smoke_height := 14.0    ## высота дыма, м
@export_range(0, 8) var beds := 2                         ## грядок, когда появился сад
@export_range(0, 4) var beds_more := 2                    ## и ещё столько, когда место расцвело, и за каждые принесённые семена или саженец
@export_range(1, 12) var beds_max := 8
@export_range(0, 60) var flowers := 14                    ## цветов вокруг за каждую посылку, начиная с сада
@export_range(0, 400) var flowers_max := 120
@export var flower_kinds: Array[String] = ["daisy", "bluebell", "violet"]   ## какие цветы (id из config/materials)
@export_range(0, 8) var trees := 2                        ## молодых деревьев, когда место расцвело
@export_range(0, 80) var fireflies := 24                  ## светлячков ночью
@export_range(0, 4) var folk_garden := 1                  ## новых жителей вместе с садом
@export_range(0, 6) var folk_bloom := 3                   ## и всего, когда место расцвело
@export_range(40.0, 400.0, 10.0) var far := 180.0         ## дальше этого сад и цветы не рисуются, м
@export_range(40.0, 1000.0, 10.0) var far_light := 450.0  ## а огни фонарей видны отсюда, м

@export_group("Урожай")
@export_range(1.0, 240.0, 1.0) var crop_minutes := 20.0   ## через сколько минут игры созревает новый. Утром созревает сразу
@export var crop_morning := true
@export var crop_mats: Array[String] = ["herb", "bilberry", "mushroom", "daisy"]   ## что растёт (id из config/materials): каждому месту достаются два
@export var crop_desert: Array[String] = ["cactus"]       ## и ещё в жарких землях
@export var crop_snow: Array[String] = ["snowberry"]      ## и в холодных
@export var crop_n := Vector2i(3, 5)                      ## сколько каждого

@export_group("Просьбы и дорогие посылки")
@export var asks := true                                  ## расцветшее место просит принести что-нибудь особое
@export_range(1.0, 240.0, 1.0) var ask_minutes := 25.0    ## через сколько минут игры появится следующая просьба
@export var ask_mats: Array[String] = ["ore", "fang", "bone", "goo", "mushroom", "bilberry"]   ## что просят (id из config/materials)
@export var ask_n := Vector2i(3, 6)
@export_range(0, 500) var ask_gold := 60                  ## золота за просьбу
@export_range(0, 500) var ask_xp := 90                    ## и опыта. То и другое растёт с уровнем героя
@export_range(0.0, 1.0, 0.05) var ask_level := 0.15       ## на столько больше за каждый уровень
@export_range(1.0, 5.0, 0.1) var bloom_pay := 1.6         ## во сколько раз дороже посылки, которые отправляет расцветшее место
@export var old_offer := true                             ## среди посылок на выбор всегда есть одна в место, где тебя уже знают

@export_group("Карта")
@export var on_map := true                                ## точки под значком места: сколько ступеней оно прошло. Зелёная искра — созрел урожай

@export_group("Тексты")
@export_multiline var say_light := "Ну вот, и у нас теперь светло."
@export_multiline var say_smoke := "Печь затопили. Теперь и гостей звать не стыдно."   ## вместо say_light, когда фонари выключены
@export_multiline var say_garden := "Видишь грядки? Вчера тут была одна крапива. И жить к нам пришли."
@export_multiline var say_bloom := "Помнишь, как тут было? Я уже плохо помню. Приходи за урожаем, он теперь каждый день."
@export_multiline var say_folk := "Видишь, печь не остывает. И жить к нам пришли."   ## вместо say_garden, когда сад выключен
@export var title_light := "Здесь зажглись огни"
@export var title_smoke := "Здесь затопили печь"           ## вместо title_light, когда фонари выключены
@export var title_garden := "Здесь вырос сад"
@export var title_folk := "Сюда пришли жить"               ## вместо title_garden, когда сад выключен
@export var title_bloom := "Место расцвело"
@export var card_light := "Там ещё темно. Эта посылка зажжёт огни."
@export var card_smoke := "Печь там давно холодная. С этой посылкой её затопят."   ## вместо card_light, когда фонари выключены
@export var card_garden := "До сада там не хватает посылок: {n}."
@export var card_folk := "Пока туда никто не едет жить. Не хватает посылок: {n}."   ## вместо card_garden, когда сад выключен
@export var card_bloom := "Там скоро всё расцветёт. Не хватает посылок: {n}."
@export var card_kind := "Такой груз поможет месту вырасти быстрее."
@export var card_dear := "Платят дороже обычного."
@export var ripe := "Созрел урожай: {place}"
@export var crop_take := "Собрать урожай"
@export var crop_wait := "Урожай ещё зреет"
@export var ask_new := "Нужно что-нибудь особое?"
@export var ask_give := "Отдать: {what}"
@export_multiline var ask_say := "Есть одно дело. Нам бы вот чего: {what}. Не к спеху."
@export_multiline var ask_wait := "Всё ещё ждём: {what}. У тебя пока {have}."
@export_multiline var ask_none := "Пока ничего. Отдохни, загляни потом."
@export_multiline var ask_thanks := "Вот это да, спасибо! Теперь заживём ещё лучше."
