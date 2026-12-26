@tool
class_name StoryNpcDef
extends Resource
## Житель деревни в этой истории (StoryDef.npcs): что говорит и какие дела поручает. Нет записи — житель как в старой истории.

@export_enum("hunter", "herbalist", "miner", "smith", "merchant", "keeper", "girl", "circle1", "circle2") var role := "hunter"
@export_multiline var hello := ""                          ## чем встречает (пусто — как раньше)
@export_multiline var hello_free := ""                     ## чем встречает, когда хоть одно захваченное место уже свободно (пусто — то же)
## какие дела поручает: hunt — охота, gather — принести, clear — пройти пещеру, delve — спуститься, deliver — отнести груз,
## free — освободить захваченное место. Пусто — как раньше
@export var gives: Array[String] = []

@export_group("Когда появляется и когда просит помочь")
## Пока столько посылок не донесено, жителя в деревне нет (0 — есть сразу). Если его ждёт шаг истории, он приходит в любом случае
@export_range(0, 50) var comes_deliveries := 0
@export_range(0, 10) var comes_towers := 0                 ## и пока не погашено столько вышек
@export_multiline var comes_text := ""                     ## что видно на экране, когда он пришёл (пусто — ничего)
## Свои дела поручает, только когда донесено столько посылок. До этого просто говорит. Задания из config/quests даёт всегда
@export_range(0, 50) var asks_after := 0
@export_multiline var early := ""                          ## чем встречает, пока дел не поручает (пусто — hello)
