@tool
class_name StoryNpcDef
extends Resource
## Житель деревни в этой истории (StoryDef.npcs): что говорит и какие дела поручает. Нет записи — житель как в старой истории.

@export_enum("hunter", "herbalist", "miner", "smith", "merchant", "keeper") var role := "hunter"
@export_multiline var hello := ""                          ## чем встречает (пусто — как раньше)
@export_multiline var hello_free := ""                     ## чем встречает, когда хоть одно захваченное место уже свободно (пусто — то же)
## какие дела поручает: hunt — охота, gather — принести, clear — пройти пещеру, delve — спуститься, deliver — отнести груз,
## free — освободить захваченное место. Пусто — как раньше
@export var gives: Array[String] = []
