@tool
class_name LitterDef
extends Resource
## МУСОР: где валяется, как собирать и что за него дают. Какой он бывает — config/litter/*.tres.
## Лежит там, где прошли чужие: у шоссе, у автоматов, у вышек. В деревне, вокруг старта и на лугах чисто. Все поля работают сразу, пока игра запущена.

## ГЛАВНАЯ ГАЛОЧКА. Выкл — ни мусора, ни баков
@export var enabled := true

@export_group("Где лежит")
@export_range(0.0, 60.0, 0.5) var on_highway := 14.0      ## куч на километр старого шоссе, по обочинам
@export_range(0.0, 60.0, 0.5) var on_skyway := 12.0       ## куч на километр хайвея на столбах: и наверху у бортика, и под ним
@export_range(0.0, 60.0, 0.5) var on_dirt := 0.0          ## куч на километр обычных дорог
@export_range(0, 20) var at_captured := 7                 ## куч вокруг каждого захваченного места
@export_range(0, 10) var at_vending := 1                  ## куч у каждой остановки с автоматами
@export_range(0, 10) var at_station := 3                  ## куч у каждой заправки
## Вокруг родной деревни ни мусора, ни баков, м: начало игры — нетронутый светлый мир.
## Действует большее из этого и общего clear_home (world.tres → «Как далеко от деревни»)
@export_range(0.0, 700.0, 10.0) var clean_home := 150.0
@export_range(0.0, 300.0, 5.0) var clean_start := 60.0    ## и вокруг места в поле, где впервые появляется герой, м

@export_group("Куча")
@export var pieces := Vector2i(4, 9)                      ## сколько штук в куче, от и до (не больше 16)
@export_range(0.5, 8.0, 0.1) var spread := 2.4            ## как широко разбросано, м
@export_range(0.0, 1.5, 0.05) var press := 0.7            ## насколько примята трава вокруг кучи (доля spread; 0 — не примята, и мелочь в траве не видно)
@export_range(0.5, 4.0, 0.05) var size := 1.7             ## во сколько раз крупнее настоящего: 1 — банка теряется в траве
@export_range(20.0, 200.0, 5.0) var see_from := 80.0      ## с какого расстояния видно, м

@export_group("Сбор")
@export_range(0.5, 6.0, 0.1) var reach := 2.4             ## E собирает всё, что лежит не дальше, м
@export var by_itself := false                            ## собирать без E, просто проходя мимо
@export_range(1, 500) var bag := 40                       ## сколько влезает в мешок

@export_group("Сдать")
## Сдают в мусорный бак и в автомат с колой (E). За каждую вещь — её цена gold из config/litter
@export var bin_home := false                             ## бак прямо в родной деревне
@export_range(0.0, 10.0, 0.1) var bins_highway := 2.0     ## баков на километр шоссе
@export_range(0.0, 10.0, 0.1) var pay := 1.0              ## во сколько раз больше золота
@export_range(0, 100) var drink_for := 10                 ## сдано в автомат столько за раз — он выдаёт банку бесплатно (0 — не выдаёт)

@export_group("Чистое место")
## Собрана вся куча — здесь чисто навсегда
@export var flowers := true                               ## на чистом месте вырастают цветы
@export_range(0, 200) var clean_xp := 1                   ## опыт за чистое место (× уровень героя)

@export_group("Слова")
@export var text_take := "Собрать мусор"
@export var text_full := "Мешок полон. Сдать можно в бак или в автомат с колой"
@export var text_clean := "Здесь снова чисто"
@export var text_bin := "Мусорный бак"
@export var text_give := "Сдать мусор"
@export var text_empty := "мешок пуст"
@export var text_thanks := "Автомат загудел и выдал банку"
@export var sign_bin := "МУСОР"                           ## надпись на баке
