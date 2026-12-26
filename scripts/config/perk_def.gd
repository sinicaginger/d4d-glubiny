@tool
class_name PerkDef
extends Resource
## Постоянное улучшение, которое покупается в таверне.
## Создай новый: ПКМ в FileSystem → New Resource → PerkDef. Потом добавь его в список perks у торговца (узел Station в таверне).

@export var id := "perk"                        ## уникальный id (хранится в сохранении)
@export var title := "Улучшение"
@export_multiline var description := ""
@export var price := 100
@export var icon: Texture2D                     ## иконка в окне торговца (необязательно)

@export_group("Эффект в каждом забеге")
@export var hp_bonus := 0.0                     ## + к здоровью
@export var mana_bonus := 0.0                   ## + к мане
@export var armor_bonus := 0.0                  ## + к броне
@export_range(0.0, 2.0, 0.01) var damage_bonus := 0.0      ## 0.15 = +15% урона
@export_range(0.0, 1.0, 0.01) var speed_bonus := 0.0       ## 0.08 = +8% скорости
@export_range(0.0, 2.0, 0.01) var gold_bonus := 0.0        ## 0.25 = +25% золота
@export_range(0.0, 1.0, 0.01) var stamina_regen_bonus := 0.0  ## 0.3 = выносливость на 30% быстрее
@export_range(0.0, 1.0, 0.01) var luck_bonus := 0.0        ## больше добычи
@export_range(0.0, 0.9, 0.01) var shop_discount := 0.0     ## 0.2 = у торговцев на 20% дешевле
@export var extra_heal_potions := 0             ## зелий лечения на старте
@export var shield_upgrade := 0                 ## щит на столько уровней лучше
@export var reveal_map := false                 ## карта этажа видна сразу
@export var start_relic := false                ## случайная реликвия на старте
