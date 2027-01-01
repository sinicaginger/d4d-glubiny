@tool
class_name WeaponDef
extends Resource
## Вид оружия: одна карточка — config/weapons/*.tres. Новое оружие: продублируй файл, поменяй title и цифры —
## оно само появится в сундуках и у торговцев. Числа — для обычной вещи 1-го уровня, дальше растут с уровнем и редкостью.
## Правится и на ходу: в игре P → «Оружие».

@export var title := "Меч"                        ## название (по нему оружие выдают классам: config/classes → start_weapons)
@export_enum("m", "f", "n", "p") var gender := "m"   ## род для прилагательных: m — ржавый, f — ржавая, n — ржавое, p — ржавые
@export var icon := "sword"                       ## картинка: sprites/<имя>.png
@export var tint := Color(0, 0, 0, 0)             ## цвет рукояти (прозрачный — обычный)
@export_enum("melee", "bow", "magic") var kind := "melee"   ## melee — ближний бой, bow — стреляет за выносливость, magic — за ману
@export_range(0, 10) var weight := 1              ## как часто находится (0 — не находится, 2 — вдвое чаще)

@export var junk := false                         ## индустриальное: попадается, только пока в config/craft.tres включено junk_on, и так часто, как там junk_weapons
## как зовётся от обычного к легендарному, четыре слова в мужском роде (пусто — Ржавый, Железный, Стальной, Мифриловый)
@export var ranks := PackedStringArray()

@export_group("Числа")
@export_range(0.5, 60.0, 0.5) var damage := 8.0   ## урон за удар. От 10 — «тяжёлое»: сбивает замах врага
@export_range(0.1, 4.0, 0.01) var cooldown := 0.7 ## секунд от удара до удара
@export_range(0.0, 60.0, 0.5) var stamina := 12.0 ## выносливости за удар или выстрел (ближний бой, лук)
@export_range(0.0, 1.0, 0.01) var crit := 0.0     ## прибавка к шансу крита (0.1 — +10%)

@export_group("Ближний бой")
## как дерётся: серия и заряженный удар (сами удары — config/weapon_styles). По картинке: копьё — укол, кинжал — быстрое,
## булава и молот — дробящее, топор — размашистое, остальное — клинок
@export_enum("По картинке", "Клинок", "Укол", "Быстрое", "Дробящее", "Размашистое", "Хлыст") var style := 0   ## как дерётся
@export_range(0.5, 8.0, 0.1) var reach := 2.7     ## как далеко достаёт, м
## насколько узко бьёт: 0.9 — тонкий укол вперёд, 0.45 — широкий взмах, 0 — всё перед собой, −1 — вокруг себя
@export_range(-1.0, 0.95, 0.05) var arc := 0.45
@export_range(0.0, 3.0, 0.05) var stun := 0.0     ## оглушает врага, с (у лука — тоже)
@export_range(0.0, 5.0, 0.1) var push := 1.0      ## отбрасывание (1 — обычное; больше 2 — враги влетают в стены)
@export_range(0.0, 5.0, 0.1) var dig := 1.0       ## как хорошо ломает стены
@export_range(0.0, 5.0, 0.1) var chop := 0.0      ## рубит деревья: 0 — нет, 1 — обычный топор, 2 — вдвое быстрее (config/axe.tres)
@export_range(0, 3) var mine := 0                 ## кирка: 0 — нет, 1 — берёт мягкую породу, 2 — и железную, 3 — любую (config/mining.tres)
@export var fish := false                         ## удочка: у воды левая кнопка забрасывает поплавок (config/fishing.tres)
@export var no_metal := false                     ## без металла: в грозу не притягивает молнию, даже если картинка как у металлического
@export var metal := Color(0, 0, 0, 0)            ## свой цвет металла у кирки (прозрачный — по редкости)

@export_group("Лук и магия")
@export_range(2.0, 80.0, 1.0) var shot_speed := 26.0   ## скорость снаряда, м/с
@export_range(0.0, 60.0, 0.5) var mana := 10.0    ## маны за выстрел (магия)
@export_enum("none", "fire", "ice", "bolt", "dark", "spark", "poison", "blood", "storm") var element := "none"   ## стихия (магия)
@export_range(0, 6) var pierce := 0               ## сквозь скольких врагов пролетает (лук)
@export_range(1, 9) var fan := 1                  ## снарядов веером (лук)
@export var no_ammo := false                      ## не тратит стрелы
@export var poison := false                       ## снаряд отравляет

# строка таблицы, как её ждёт _make_weapon (05_items.gd)
func to_dict() -> Dictionary:
	var d := {"n": title, "g": gender, "icon": icon, "type": kind, "dmg": damage, "cd": cooldown}
	if kind == "magic":
		d["mana"] = mana
		d["elem"] = element if element != "none" else "fire"
		d["speed"] = shot_speed
	elif kind == "bow":
		d["stam"] = stamina
		d["speed"] = shot_speed
		if pierce > 0:
			d["pierce"] = pierce
		if fan > 1:
			d["fan"] = fan
		if no_ammo:
			d["noammo"] = true
		if poison:
			d["poison"] = true
	else:
		d["stam"] = stamina
		d["reach"] = reach
		d["arc"] = arc
		if dig != 1.0:
			d["dig"] = dig
	if stun > 0.0:
		d["stun"] = stun
	if push != 1.0:
		d["push"] = push
	if crit > 0.0:
		d["crit"] = crit
	if tint.a > 0.0:
		d["tint"] = tint
	if ranks.size() == 4:
		d["ranks"] = ranks
	return d
