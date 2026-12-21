extends Resource
class_name MobStats

signal health_changed(new_hp: float)

@export var level : int = 1
@export var max_health : float = 100.0
@export var damage : float = 10.0
@export var defense : float = 0.0 # уменьшение входящего урона
@export var attack_speed : float = 1.0
@export var exp_reward: int = 100
var health : float

func init_stats():
	health = max_health
	health_changed.emit(health)

# функция получения урона
func take_damage(value: float, _attacker = null):
	health -= max(value - defense, 1.0) # урон не может быть < 1.0
	health_changed.emit(health)
	
func heal(value: float):
	health = min(health + value, max_health)
	health_changed.emit(health)
	# min возвращает меньшее из двух чисел
	# здоровье не может быть > max
	# возьми новое здоровье но не больше максимального
