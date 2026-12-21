@tool
class_name StoryDef
extends Resource
## Вводная цепочка заданий, как в MMO: ведёт нового героя от деревни по всем основным делам игры.
## Шаги — по порядку в steps (StoryStepDef). Прогресс хранится у героя. Файл: res://config/story.tres.

@export var enabled := true
@export var steps: Array[StoryStepDef] = []
@export var done_text := "Вводная история пройдена. Дальше — куда захочешь: доска заданий, пещеры, дальние земли."
