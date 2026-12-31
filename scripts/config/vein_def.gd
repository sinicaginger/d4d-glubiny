@tool
class_name VeinDef
extends Resource
## КАКАЯ БЫВАЕТ ЖИЛА: что в ней, какая кирка нужна и где она стоит. Файлы — в res://config/veins/ (берутся все).
## Нужна ещё одна руда — продублируй файл и материал в config/materials. Общее для всех жил — config/mining.tres.

@export var enabled := true                                  ## есть в мире
@export var title := "Медная жила"                           ## название на карте
@export var material := "copper"                             ## что в ней: id из config/materials
@export_range(1, 3) var need := 1                            ## крепость породы: 1 — простая кирка, 2 — медная, 3 — железная
@export_range(1, 30) var hits := 7                           ## ударов до конца киркой, которая как раз. Кирка получше быстрее (better в config/mining.tres)
@export var amount := Vector2i(5, 7)                         ## сколько всего даёт: от и до

@export_group("Где стоит")
@export_enum("В поле", "У логова зоны", "У угольной шахты") var where := 0
@export var land := ""                                       ## в какой земле: имя файла из config/surface_biomes. Есть она в мире — жила стоит только там (остальное про место не важно). Пусто или такой земли нет — как сказано ниже и выше
@export_range(0, 50) var least := 4                          ## сколько в мире, даже маленьком (хватит ли места — другое дело). У логов и шахт — не больше стольких
@export_range(0.0, 60.0, 1.0) var per_km := 10.0             ## и сколько на квадратный километр в большом мире (только в поле)
@export_range(20.0, 600.0, 10.0) var gap := 90.0             ## между такими же жилами не меньше, м
@export_range(10.0, 600.0, 10.0) var from_home := 50.0       ## не ближе к месту старта, м
@export_range(1, 200) var from_level := 1                    ## где враги не слабее этого уровня. Нет таких мест — встанет там, где они сильнее всего
@export_range(0, 200) var to_level := 0                      ## и не сильнее этого (0 — без предела)

@export_group("С врагов")
@export var boss_drop := Vector2i(0, 0)                      ## сколько падает с хозяина зоны (где уровень не меньше from_level): от и до

@export_group("Вид")
@export var color := Color(0.95, 0.5, 0.25)                  ## цвет самородков
@export_range(0.0, 3.0, 0.1) var glow := 0.0                 ## светится сама
@export_range(0.5, 2.5, 0.05) var size := 1.0                ## размер
