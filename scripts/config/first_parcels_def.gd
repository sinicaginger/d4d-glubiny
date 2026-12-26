@tool
class_name FirstParcelsDef
extends Resource
## ПЕРВЫЕ ЧЕТЫРЕ ПОСЫЛКИ — ПРИКЛЮЧЕНИЯ: на первой находится друг, за вторую дают мотоцикл, третью несут на скалу по верёвке, с четвёртой гонятся псы.
## Сняла галочку — посылки снова обычные, а мотоцикл снова чинят в сарае (уже полученный останется). Файл — res://config/first_parcels.tres.
## Слова тех, кто даёт и получает посылки, — config/cargo/12…16. Правки видны сразу; уже взятая посылка идёт как шла.
@export var enabled := true                                 ## первые четыре посылки — приключения (выкл — как раньше)
@export_group("Дорога")
@export_range(50.0, 1500.0, 10.0) var way_1 := 200.0        ## какой длины путь ищем для первой посылки, м
@export_range(50.0, 1500.0, 10.0) var way_2 := 300.0        ## для второй
@export_range(50.0, 2000.0, 10.0) var way_3 := 450.0        ## до скалы
@export_range(50.0, 3000.0, 10.0) var way_4 := 900.0        ## для погони
## Земля не сильнее героя больше чем на столько уровней. Скалу за такой землёй не берём и даём посылку без неё, почту и приют ищем ближе.
@export_range(2, 60) var rock_land := 12
@export_range(0.0, 200.0, 5.0) var find_near := 70.0        ## о неизвестной находке не дальше этого от дороги расскажут и отметят её на карте, м (0 — не говорят)
@export_multiline var find_text := "Недалеко от дороги, {side}, есть странное место. Отмечено на карте."
@export_group("1. Друг")
@export var friends: Array[String] = ["puhl", "listouh", "kaplyush"]   ## кто это: первый из списка, с кем герой ещё не дружит (имена файлов config/creatures без номера)
@export var friend_foes: Array[String] = ["hound", "hound"] ## кто его окружил
@export_range(-10, 10) var friend_foe_level := -2           ## насколько они сильнее героя
@export var friend_cry := "Впереди кто-то пищит"            ## что слышно издалека
@export_group("2. Зверь на дороге")
@export var beast := "ogre"                                 ## кто спит на дороге (id врага; пусто — никого)
@export var beast_name := "Сонный огр"
@export_range(-10, 10) var beast_level := -3                ## насколько он сильнее героя
@export_range(0.2, 5.0, 0.1) var beast_hp := 0.6            ## здоровье: во сколько раз больше обычного
@export_range(0.5, 3.0, 0.1) var beast_scale := 1.4         ## рост
@export_range(0.0, 15.0, 0.5) var beast_wake := 4.0         ## просыпается, если подойти ближе, м (крадёшься — вдвое ближе)
@export var beast_note := "На дороге кто-то храпит"
@export_multiline var moto_words := "Почтальон оставил у нас мотоцикл. Забирай, тебе ещё далеко возить."   ## добавит тот, кто получил посылку
@export var moto_text := "Мотоцикл теперь твой"             ## крупно на экране
@export_group("3. Скала")
@export_range(2.5, 20.0, 0.5) var rock_min := 5.0           ## самая низкая скала, м
@export_range(3.0, 22.0, 0.5) var rock_max := 14.0          ## самая высокая, м
@export_range(50.0, 1000.0, 10.0) var rock_look := 400.0    ## как далеко её искать, м
@export var rock_name := "скала"                            ## как место подписано на карте и справа на экране
@export var rock_card := "Наверх только по верёвке."        ## в карточке посылки
@export var rock_near := "Наверх по верёвке: подойди к скале вплотную и нажми E"   ## справа на экране у подножия
@export_multiline var castle_text := "Видишь стены {side}? Это {castle}."          ## добавит человек наверху, если рядом есть замок
@export_group("4. Погоня")
@export var chasers := "iron_dog"                           ## кто гонится (id врага; пусто — никто)
@export_range(0, 12) var chase_n := 5                       ## сколько их, если герой на колёсах или верхом
@export_range(0, 6) var chase_n_foot := 3                   ## сколько их, если пешком: от них не убежать, придётся драться
@export_range(-10, 10) var chase_level := -3                ## насколько они сильнее героя
@export_range(0.1, 2.0, 0.05) var chase_harm := 0.4        ## как больно кусают (1 — как обычные): споткнуться на дороге ещё не конец
@export_range(2.0, 30.0, 0.5) var chase_speed := 9.0        ## скорость за колёсами, м/с (32 км/ч = 9)
@export_range(45.0, 200.0, 5.0) var chase_far := 80.0       ## оторвался дальше — отстали, м
@export_range(0.0, 100.0, 5.0) var chase_home := 35.0      ## ближе этого к тому, кто ждёт посылку, псы не подходят и убегают, м
@export_range(0, 6) var chase_ahead := 2                    ## вторая встреча: сколько выбегает навстречу
@export var chase_title := "Погоня"
@export var chase_text := "Псы с вышек взяли след"
@export var chase_ahead_text := "Впереди ещё псы"
@export var chase_done := "Отстали"
@export_group("Слова")
@export_multiline var wait_text := "Сначала донеси то, что уже за спиной."          ## на почте, пока такая посылка не доставлена
@export var story_title := "Отнести четыре посылки"         ## шаг истории вместо «Отнести две посылки»
@export_multiline var story_text := "Отнеси четыре посылки. Заодно узнаешь дороги и соседей."
