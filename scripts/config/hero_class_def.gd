@tool
class_name HeroClassDef
extends Resource
## Класс героя (выбирается при создании, если включены классы: game_config classes_on). Тот же ресурс — config/hero_start.tres:
## с чем начинают все, пока классы выключены. Весь стартовый набор, вместе с тем, что лежит в других файлах (стрелы, золото, верёвки…), —
## в пульте: P → «Мир» → «Герой» → «★ Вещи в начале игры» (scripts/ui/lab_start.gd).

@export var id := "warrior"
@export var title := "Воин"
@export_multiline var description := ""
@export var icon_sprite := "sword"              ## имя спрайта-иконки (см. sprites/templates)
@export var portrait: Texture2D                 ## картинка в окне выбора (необязательно)

@export var skill_tree: SkillTreeDef            ## дерево умений класса (config/skills/<класс>.tres), клавиши 1 2 3

@export_group("Стартовые вещи")
## названия оружия (поле title в config/weapons): Меч, Топор, Кинжал, Короткий лук, Посох льда, Жезл искр, Метательные ножи ...
@export var start_weapons: Array[String] = ["Меч"]
@export_enum("Без щита:-1", "Деревянный:0", "Железный:1", "Стальной:2") var shield_level := 0     ## щит на руке
@export var spare_weapon := true               ## ещё одно случайное простое оружие в рюкзак
@export var coat := true                       ## потёртая стёганка: простая одежда, +2 брони
@export_range(0, 9) var heals := 1             ## зелий лечения
@export_range(0, 20) var bombs := 2            ## бомб

@export_group("Бонусы")
@export var hp_bonus := 0.0   ## к здоровью
@export var armor_bonus := 0.0   ## к броне
@export var mana_bonus := 0.0   ## к запасу маны
@export var mana_regen_bonus := 0.0   ## маны возвращается больше, единиц в секунду
@export_range(-0.5, 1.0, 0.01) var speed_bonus := 0.0   ## скорость ходьбы и бега: 0.1 — на десятую быстрее
@export var stamina_regen_bonus := 0.0   ## выносливости возвращается больше, единиц в секунду (у улучшений PerkDef это доля, а не единицы)
@export_range(0.0, 1.0, 0.01) var crit_bonus := 0.0   ## шанс сильного удара: 0.1 — каждый десятый
@export_range(0.0, 2.0, 0.01) var gold_bonus := 0.0   ## золота больше: 0.5 — в полтора раза
