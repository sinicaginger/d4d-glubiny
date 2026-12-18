extends EnemyBrain
## Пример «мозга»: ударил — убежал на пару секунд — вернулся. При трети здоровья один раз зовёт подмогу.
## Подключён к врагу config/enemies/thief.tres (Воришка). Чтобы дать такое поведение другому врагу:
## открой его .tres → «Своё поведение» → brain → Load → этот файл.

@export var run_time := 2.0        ## сколько секунд убегает после удара
@export var help_id := "rat"       ## кого зовёт на помощь
@export var help_count := 2

func on_spawn(me: EnemyHandle) -> void:
	me.memory["run"] = 0.0
	me.memory["called"] = false

func think(me: EnemyHandle, delta: float) -> bool:
	if not me.memory.has("run"):
		on_spawn(me)
	if float(me.memory["run"]) > 0.0:
		me.memory["run"] = float(me.memory["run"]) - delta
		me.move_away_from_hero(delta, 1.2)
		return true
	if me.distance_to_hero() < 1.6 and me.ready_to_attack():
		me.attack()
		me.memory["run"] = run_time
		return true
	return false   # остальное время — обычный ИИ: подходит и кружит

func on_hurt(me: EnemyHandle, _damage: float) -> void:
	if me.hp_ratio() < 0.34 and not bool(me.memory.get("called", false)):
		me.memory["called"] = true
		me.say("Ко мне!", Color(1.0, 0.8, 0.3))
		me.summon(help_id, help_count)
