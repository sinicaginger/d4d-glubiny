@tool
class_name WonderMirror
extends WonderDef
## Зеркальце: домой, а потом обратно на то же место.

@export_group("Числа")
@export_range(0.0, 10.0, 0.5) var wait := 2.0                ## сколько секунд в него смотреть (задели — не вышло)
@export var with_cargo := false                              ## пускает и с посылкой
@export var text_cargo := "Посылка в зеркальце не отражается. Её можно только донести"  ## если за спиной груз

func power() -> String:
	return "mirror"
