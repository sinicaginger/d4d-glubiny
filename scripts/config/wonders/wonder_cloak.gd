@tool
class_name WonderCloak
extends WonderDef
## Облачный плащ: второй прыжок, прямо от воздуха.

@export_group("Числа")
@export_range(0.3, 2.0, 0.05) var high := 0.95               ## высота второго прыжка, во сколько раз от обычного
@export_range(1, 5, 1) var jumps := 1                        ## сколько раз можно оттолкнуться до земли

func power() -> String:
	return "cloak"
