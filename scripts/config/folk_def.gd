@tool
class_name FolkDef
extends Resource
## ЖИТЕЛИ ДВУХ РАС (config/folk.tres): маленькие стоянки у костра. Светлые живут на светлых полянах, тёмные — в мрачных землях. Друг с другом не воюют.
## Раса героя — в «Своём герое» («Тело» → «Раса»). Код — scripts/dungeon/12z9l_folk.gd, облики — там же, LOOKS.

@export var enabled := true                                  ## в мире есть стоянки светлых и тёмных людей

@export_group("Сколько и где")
@export_range(0, 20) var per_land := 3                       ## стоянок в каждой земле из списков ниже
@export var people := Vector2i(2, 3)                         ## людей на стоянке, от и до (не больше четырёх)
@export var light_lands: Array[String] = ["home", "meadow", "amber"]   ## где живут светлые (id из config/surface_biomes)
@export var dark_lands: Array[String] = ["mire", "wastes"]   ## где живут тёмные
@export_range(20.0, 400.0, 10.0) var from_start := 90.0      ## не ближе к началу игры, м
@export_range(50.0, 800.0, 10.0) var gap := 200.0            ## между стоянками не меньше, м
@export_range(20.0, 200.0, 5.0) var see := 70.0              ## с какого расстояния видно людей, м: дальше их нет, чтобы не тратить кадры
@export_range(0.0, 1.0, 0.05) var fire_light := 0.6         ## яркость костра у светлых: 1 — как у обычного. Ярче — лица желтеют от огня
@export_range(0.0, 1.0, 0.05) var fire_dark := 0.3          ## и у тёмных: при ярком огне пепельная кожа кажется белой

@export_group("Слова")
@export var light_words: Array[String] = ["У костра хватит места", "Раньше и тёмные сидели с нами у этого огня", "Слизни были добрыми. Они просто забыли"]   ## что говорят светлые
@export var dark_words: Array[String] = ["Огонь общий. Можно погреться", "Глаз смотрит. Мы не спим", "Светлые были нам друзьями. Мы это помним"]   ## что говорят тёмные
