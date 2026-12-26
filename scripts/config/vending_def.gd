@tool
class_name VendingDef
extends Resource
## ТОРГОВЫЙ АВТОМАТ. Файлы — в res://config/vending/ (берутся все). Нужен ещё один — продублируй файл и поменяй цвета и надписи.
## Где стоят, сколько их, ржавчина и свет — res://config/roadside.tres.

@export var enabled := true                                 ## такие автоматы встречаются
@export_enum("Бутылки", "Витрина", "Кофе") var shape := 0   ## Бутылки — круглый верх и дверца с пробками, Витрина — полки за стеклом, Кофе — окошко со стаканчиком
@export_range(0.0, 10.0, 0.5) var often := 1.0              ## как часто встречается рядом с другими
@export var title := "Кола"                                 ## что из него достаёшь
@export var sign_text := "КОЛА"                             ## крупная надпись
@export var small_text := "ЛЕДЯНАЯ"                         ## мелкая под ней (пусто — без неё)

@export_group("Цвета")
@export var body := Color(0.72, 0.07, 0.05)                 ## корпус
@export var trim := Color(0.88, 0.82, 0.68)                 ## светлые части
@export var sign_color := Color(0.75, 0.06, 0.04)           ## буквы на вывеске
@export var glow := Color(1.0, 0.86, 0.62)                  ## подсветка вывески и свет вокруг

@export_group("Покупка")
@export_range(0, 100) var price := 1                        ## цена, золота (0 — даром)
@export_range(0.0, 1.0, 0.01) var heal := 0.05              ## сколько здоровья возвращает (доля)
@export_range(0.0, 100.0, 1.0) var rest := 10.0             ## сколько бодрости добавляет (из 100)
@export_range(0.0, 100.0, 1.0) var warm := 0.0              ## сколько тепла добавляет (из 100)
@export var take_text := "Холодная. Пузырьки щиплют нос."   ## что пишет, когда взяла

@export_group("Своё")
@export var own_model: PackedScene                          ## своя модель вместо моей: 0.95×0.75 м, высота около 1.9, лицом к −Z, низ на нуле
