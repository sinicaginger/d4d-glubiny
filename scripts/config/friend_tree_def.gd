@tool
class_name FriendTreeDef
extends Resource
## БОЛЬШОЕ УМЕНИЕ ДРУГА И ЕГО ВЕТКИ. Файлы — res://config/friend_trees/, по одному на вид. Правка видна сразу.
## Большое умение друг делает, когда его просят: колесо на C или короткое нажатие C. Общие правила — config/creatures.tres → «Попросить друга».

@export var id := "puhl"                                    ## чей файл: id из config/creatures
@export var title := "Большой шар"                          ## как называется большое умение
@export_multiline var text := ""                            ## что делает
@export var cry := ""                                       ## слово над другом, когда делает
@export_enum("Нет:0", "Комета: падает с неба на врагов:1", "Восходящий вихрь: подкидывает тебя вверх:2", "Вспышка: ослепляет всех вокруг:3", "Полёт: несёт тебя по воздуху:4", "Волна: везёт тебя на гребне:5", "Ледяная дорога: вода замерзает под ногами:6", "Санки: едешь на нём:7", "Росток: поднимает тебя на листе:8", "Таран: пробегает насквозь:9", "Облако: на нём подпрыгивают:10", "Большой шар: катишься на нём:11", "Гроза: молнии с неба:12", "Прыжок молнией:13", "Рывок ветра: длинный прыжок:14") var ask := 0
@export_range(2.0, 120.0, 1.0) var every := 20.0            ## сколько секунд потом отдыхает
@export_range(0.0, 8.0, 0.1) var power := 2.0               ## урон: во сколько раз сильнее удара твоего лучшего оружия
@export_range(0.5, 20.0, 0.1) var wide := 4.0               ## докуда достаёт вокруг, м
@export_range(0.0, 60.0, 0.1) var far := 14.0               ## дальность, м. У вихря, ростка и облака — высота
@export_range(0.0, 60.0, 0.1) var time := 6.0               ## сколько действует или стоит, с
@export_range(0.0, 40.0, 0.5) var speed := 12.0             ## скорость, если везёт тебя, м/с
@export_range(0.0, 10.0, 0.1) var stun := 0.0               ## оглушает, с

@export_group("Ветки")
@export var left_name := "Бой"
@export var left: Array[FriendNodeDef] = []                 ## снизу вверх: следующее открывается после предыдущего
@export var right_name := "Дорога"
@export var right: Array[FriendNodeDef] = []

func nodes() -> Array[FriendNodeDef]:
	var out: Array[FriendNodeDef] = []
	out.append_array(left)
	out.append_array(right)
	return out
