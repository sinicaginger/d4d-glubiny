# skill_data.gd
extends Resource
class_name SkillData

enum Category { COMBAT, UTILITY, PASSIVE }

@export var id: String = "self_heal"
@export var skill_name: String = "Self Heal"
@export var icon: Texture2D
@export var max_level: int = 10
@export var category: Category = Category.COMBAT

# Для пассивок (category == PASSIVE)
@export_group("Passive Bonus")
@export var stat_type: String = "" # e.g. "max_health", "defense", "damage"
@export var bonus_per_level: float = 0.0

@export var mana_cost: float = 10.0
@export var cooldown: float = 2.0
@export var aoe_radius: float = 3.0 # Для AOE_GROUND
