@tool
class_name RecipeDef
extends Resource
## РЕЦЕПТ: из чего и что получится. Файлы — в res://config/recipes/ (берутся все, новый рецепт = копия файла).
## Общие правила и галочки — config/craft.tres. Материалы — config/materials (в «из чего» пишется их id).

@export var enabled := true                                 ## есть в игре
@export var title := "Каша"
@export_multiline var description := ""                     ## пара слов под названием
@export_enum("Костёр: котелок", "Костёр: поделки", "Кузнец", "Нигде: такое только находят") var where := 0   ## где делают
@export var known := true                                   ## известен сразу. Выкл — его расскажут, или герой догадается сам (config/craft.tres → guess)
@export var hint := ""                                      ## намёк, пока рецепт закрыт
@export var basic := false                                  ## главная поделка: видна в «Крафте» из меню, даже когда остальные поделки выключены
@export var simple := false                                 ## простая вещь из полена, слизи и цветов: видна в «Крафте» из меню, пока включено simple_on (config/craft.tres)
@export var junk := false                                   ## из хлама: есть, только пока в config/craft.tres включено junk_on

@export_group("Из чего")
## id материала (config/materials), имя файла мусора (config/litter, например 01_banka) или имя файла еды из этой папки (например kola)
@export var need_1 := "herb"
@export_range(0, 50) var count_1 := 1                       ## сколько штук
@export var need_2 := ""                                    ## второй материал (пусто — не нужен)
@export_range(0, 50) var count_2 := 1                       ## сколько штук второго
@export var need_3 := ""                                    ## третий материал (пусто — не нужен)
@export_range(0, 50) var count_3 := 1                       ## сколько штук третьего
@export var need_4 := ""                                    ## четвёртый материал (пусто — не нужен)
@export_range(0, 50) var count_4 := 1                       ## сколько штук четвёртого
@export_range(0, 2000) var gold := 0                        ## и сколько золота за работу

@export_group("Что получится")
@export_enum("Блюдо", "Зелье лечения", "Стрелы", "Бомбы", "Верёвка", "Факелы", "Тёплая одежда", "Оружие", "Щит или броня", "Починить посылку", "Материал", "Светящиеся палочки") var gives := 0
@export_range(1, 99) var amount := 1                        ## сколько штук. Посылке — сколько процентов целости вернётся
## тёплая одежда — имя файла из config/clothes; щит или броня — shield, head, body, feet; материал — его id; оружие — имя файла из config/weapons (пусто — того же вида, что в руке). Остальным не нужно
@export var item := ""
@export var item_name := ""                                 ## своё название для щита или брони (пусто — обычное)
@export_enum("обычный", "добротный", "редкий", "легендарный") var rarity := 1   ## каким выйдет оружие или броня. Сила — по уровню героя
@export var plain := false                                    ## оружие или щит без случайных свойств: у всех одинаковое

@export_group("Блюдо: что даёт")
## Действует одно блюдо: съешь другое — прежнее проходит. Если даёт что-то только сразу, прежнее не сбивает
@export_range(0.0, 60.0, 0.5) var minutes := 5.0            ## сколько минут действует
@export_range(0.0, 1.0, 0.05) var heal := 0.0               ## сразу: доля здоровья
@export_range(0.0, 100.0, 5.0) var rest := 0.0              ## сразу: бодрость (из 100)
@export var cure := false                                   ## сразу: снимает яд и дурман
@export_range(0.0, 1.0, 0.01) var regen := 0.0              ## доля здоровья в минуту
@export_range(0.0, 30.0, 0.5) var stamina := 0.0            ## выносливости в секунду сверх обычного: лазать, бегать, плыть
@export_range(0.0, 60.0, 1.0) var carry := 0.0              ## на столько килограммов груз легче
@export_range(0.0, 0.5, 0.01) var speed := 0.0              ## скорость (0.1 — на 10% быстрее)
@export_range(0.0, 1.0, 0.01) var damage := 0.0             ## урон (0.1 — на 10% больше)
@export_range(0.0, 50.0, 1.0) var armor := 0.0              ## броня
@export var warm := false                                   ## не мёрзнешь ни ночью, ни в снегах
@export var cool := false                                   ## не страшна жара пустыни
@export_range(0.0, 0.9, 0.05) var quiet := 0.0              ## на столько хуже видят и слышат враги (0.5 — вдвое)

@export var lure := false                                   ## этим можно угощать и приманивать существ: любят все
@export var leaves := ""                                    ## что остаётся в мешке, когда съедено: имя файла из config/litter

@export_group("Вид")
@export var icon: Texture2D                                 ## своя картинка 16×16 (пусто — картинка того, что получится)
