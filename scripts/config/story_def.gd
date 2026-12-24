@tool
class_name StoryDef
extends Resource
## ИСТОРИЯ: цепочка шагов, что ведёт героя по миру, и то, как в ней говорят жители.
## Какая история идёт — world.tres → «Задания» → «История» (story). Их может быть сколько угодно: config/story_dream_fields.tres («Поля Грёз»),
## config/story.tres (прежняя). Шаги — по порядку в steps (StoryStepDef). Прогресс у героя свой в каждой истории: вернёшь прежнюю — продолжится с того же места.

@export var enabled := true
@export var steps: Array[StoryStepDef] = []
@export_multiline var done_text := "Вводная история пройдена. Дальше — куда захочешь: доска заданий, пещеры, дальние земли."

@export_group("Жители")
@export var npcs: Array[StoryNpcDef] = []                 ## кто что говорит и поручает (пусто — все как раньше)
@export_multiline var say_done := ""                      ## слова жителя, когда дело сделано (пусто — world.tres → npc_done)

@export_group("Просьбы жителей")
## Пусто — слова прежние. Вставки: {mob} — враг, {count} — сколько, {item} — материал, {cave} — пещера, {place} — захваченное место, {side} — в какой стороне
@export_multiline var say_hunt := ""
@export_multiline var say_gather := ""
@export_multiline var say_clear := ""
@export_multiline var say_delve := ""
@export_multiline var say_free := "Там, {side}, {place}. Пока вышка гудит, люди оттуда не вернутся."
