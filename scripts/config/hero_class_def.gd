@tool
class_name HeroClassDef
extends Resource
## Класс героя (выбирается при создании, если включены классы: game_config classes_on). Тот же ресурс — config/hero_start.tres:
## с чем начинают все, пока классы выключены.

@export var id := "warrior"
@export var title := "Воин"
@export_multiline var description := ""
@export var icon_sprite := "sword"              ## имя спрайта-иконки (см. sprites/templates)
@export var portrait: Texture2D                 ## картинка в окне выбора (необязательно)

@export var skill_tree: SkillTreeDef            ## дерево умений класса (config/skills/<класс>.tres), клавиши 1 2 3

@export_group("Стартовые вещи")
## названия оружия (поле title в config/weapons): Меч, Топор, Кинжал, Короткий лук, Посох льда, Жезл искр, Метательные ножи ...
@export var start_weapons: Array[String] = ["Меч"]
@export_range(-1, 2) var shield_level := 0     ## -1 без щита, 0 деревянный, 1 железный, 2 стальной
@export var spare_weapon := true               ## ещё одно случайное простое оружие в рюкзак

@export_group("Бонусы")
@export var hp_bonus := 0.0
@export var armor_bonus := 0.0
@export var mana_bonus := 0.0
@export var mana_regen_bonus := 0.0
@export_range(-0.5, 1.0, 0.01) var speed_bonus := 0.0
@export var stamina_regen_bonus := 0.0   ## + единиц выносливости в секунду (у улучшений PerkDef это доля, а не единицы)
@export_range(0.0, 1.0, 0.01) var crit_bonus := 0.0
@export_range(0.0, 2.0, 0.01) var gold_bonus := 0.0
