@tool
class_name VillagerDef
extends Resource
## ЖИТЕЛЬ. Один файл — один житель: res://config/villagers/*.tres (берутся все по порядку имён).
## Нового жителя: продублируй файл, поменяй role, слова и дела. Не нужен — сними enabled.
## Все жители сразу — world.tres → «Жители» → village_npcs. Имена — там же. Свои задания — config/quests.
## Внешность случайная, из config/hero_look.tres, если не задана своя (look).
## Мир перестроится сам или по F9 (game_config → «Правка мира на ходу»).

@export var enabled := true
## занятие, коротко латиницей; у каждого жителя своё. hunter, herbalist, miner, smith, merchant, keeper игра знает:
## smith точит оружие, merchant торгует, keeper стоит за стойкой таверны, всех шестерых упоминает история
@export var role := "villager"
@export var title_m := "житель"                            ## занятие для мужчины
@export var title_f := "жительница"                        ## и для женщины
@export_enum("Случайно", "Мужчина", "Женщина") var gender := 0
@export var own_name := ""                                 ## имя (пусто — случайное из world.tres → npc_names_f и npc_names_m)
## где живёт. «Другие деревни» — по одному такому в каждой. Торговец — только в родной, хозяйка таверны — везде, где есть таверна
@export_enum("Родная деревня", "Другие деревни", "Везде") var where := 0

@export var circle_only := false                           ## есть, только пока жители сидят кругом у кристалла (world.tres → village_circle)

@export var start_only := false                            ## только для начала с пастушкой (config/story_girl.tres): без него этого жителя нет

@export_group("Слова и дела")
## чем встречает. Если у истории (config/story_….tres → npcs) для этого жителя есть свои слова и дела, берутся они
@export_multiline var hello := "Доброго дня."
## ещё приветствия: каждый раз берётся одно случайное из них и hello (пусто — всегда hello)
@export var more_words: Array[String] = []
## какие дела поручает: hunt — охота, gather — принести, clear — пройти пещеру, delve — спуститься в пещеру.
## Пусто — случайных дел не даёт, только поговорит (и даст свои задания из config/quests, если они ему назначены)
@export var kinds: Array[String] = []

@export_group("Вид")
@export var shirt := Color(0.4, 0.42, 0.4)                 ## цвет одежды
@export var look: HeroLookDef                              ## своя внешность (пусто — случайная)
@export var picture_m: Texture2D                           ## портрет в разговоре, мужчина (пусто — снимок модели)
@export var picture_f: Texture2D                           ## портрет в разговоре, женщина
