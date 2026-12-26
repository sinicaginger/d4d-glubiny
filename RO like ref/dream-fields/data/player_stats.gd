extends Node
class_name PlayerStats

signal level_up(new_level: int, earned_skill_points: int)
signal died

var level: int = 1
var exp_amount: float = 0.0
var exp_next: float = 100.0

@export var skill_points_per_level: int = 1
@export var stat_points_per_level: int = 1

# start stats
@export var base_max_health: float = 100.0
@export var base_max_sp: float = 50.0
@export var base_damage: float = 1.0
@export var base_defense: float = 0.0
@export var base_attack_speed: float = 0.5

var max_health: float = 100.0
var max_sp: float = 50.0
var damage: float = 0.0
var defense: float = 0.0
var attack_speed: float = 0.0

# Current resources
var health: float = 100.0
var sp: float = 20.0

# Кеш для сохранения изученных скиллов и базы ресурсов
var last_learned_skills: Dictionary = {}
var last_skill_db: Array = []


# Значения по умолчанию (= {} и = []) разрешают вызов без аргументов
func recalculate_stats(learned_skills: Dictionary = {}, skill_db: Array = []) -> void:
	# Если передали новые данные — обновляем кеш
	if not learned_skills.is_empty():
		last_learned_skills = learned_skills
	if not skill_db.is_empty():
		last_skill_db = skill_db
		
	var skills_to_apply = last_learned_skills
	var db_to_apply = last_skill_db

	# 1. Сброс итогов к актуальной Базе
	damage = base_damage
	attack_speed = base_attack_speed
	max_health = base_max_health
	max_sp = base_max_sp
	
	# 2. Пересчет бонусов от навыков и атрибутов
	for skill in db_to_apply:
		var skill_key = skill.id if "id" in skill else skill.resource_name
		
		if skills_to_apply.has(skill_key):
			var lvl = skills_to_apply[skill_key]
			
			match skill.stat_type:
				"attack_speed":
					attack_speed += skill.bonus_per_level * lvl
				"damage":
					damage += skill.bonus_per_level * lvl
				"max_health":
					max_health += skill.bonus_per_level * lvl
				"max_sp":
					max_sp += skill.bonus_per_level * lvl

	# 3. Корректировка текущих ресурсов под новые максимумы
	health = min(health, max_health)
	sp = min(sp, max_sp)


func print_debug_stats(learned_skills: Dictionary = {}) -> void:
	print("--- [PLAYER STATS UPDATED] ---")
	print("Изученные скиллы/статы: ", learned_skills)
	print("Damage: ", damage)
	print("Attack Speed: ", attack_speed)
	print("Max Health: ", max_health)
	print("Max SP: ", max_sp)
	print("--------------------------------")


func use_sp(amount: float) -> bool:
	if sp >= amount:
		sp -= amount
		return true # Маны хватило, скилл кастуется
	return false # Маны не хватает!


func restore_sp(amount: float) -> void:
	sp = min(sp + amount, max_sp)


func take_damage(value: float) -> void:
	if health <= 0:
		return
		
	health = max(health - max(value - defense, 1.0), 0.0)
	
	if health <= 0:
		died.emit()

func heal(value: float) -> void:
	health = min(health + value, max_health)

func add_exp(value: float) -> void:
	exp_amount += value
	if exp_amount >= exp_next:
		exp_amount -= exp_next
		level += 1
		exp_next *= 1.2
		
		# Прирост базы при левелапе
		base_max_health += 15.0
		base_max_sp += 5.0
		
		# Теперь recalculate_stats() корректно вызовется без параметров
		# и пересчитает статы с учетом прошлых скиллов и нового base_max_health
		recalculate_stats()
		
		# При левелапе восстанавливаем HP и SP на 100%
		health = max_health
		sp = max_sp
		
		level_up.emit(level, skill_points_per_level)
