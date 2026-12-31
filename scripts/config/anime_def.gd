@tool
class_name AnimeDef
extends Resource
## ГЛАДКИЙ АНИМЕ-ВИД (config/anime.tres): люди, мобы и друзья не из кубиков, а слепленные, с мультяшным светом.
## Людей включает «Фигура» (P → «Мир» → «Герой»), мобов и друзей — галочки здесь.

## ГЕРОЙ ИЗ ФАЙЛА: имя модели из папки models/vroid (программа VRoid Studio, файл .vrm). Пусто — обычная фигура
@export var hero := ""
@export var men := PackedStringArray(["Следопыт", "Звездочёт"])   ## модели-парни: у них мужской голос, у остальных девичий
@export var mobs := false                                 ## враги гладкие, а не из кубиков
## как свет ложится на героя из файла и на слепленных мобов. Меняется сразу
@export_enum("Как было", "Аниме: чёткая тень", "Рисованный свет", "Студийный глянец") var look := 1
@export var friends := false                              ## друзья и дикие существа гладкие, а не из кубиков
@export var mouth := true                                 ## маленький рот на лицах людей
@export_range(0.0, 4.0, 0.1) var line := 1.2              ## тонкая цветная линия вокруг фигур (0 — нет)
@export_range(0.0, 1.0, 0.05) var rim := 0.35             ## светлый край фигуры
@export_range(0.01, 0.5, 0.01) var soft := 0.06           ## мягкость границы света и тени (меньше — резче, как в мультфильме)

# список файлов из папки — в выпадающем списке инспектора
func _validate_property(p: Dictionary) -> void:
	if String(p["name"]) == "hero":
		p["hint"] = PROPERTY_HINT_ENUM
		p["hint_string"] = ",%s," % HeroMaker.NAME + ",".join(VrmHero.list())
