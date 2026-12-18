# ОБЩИЕ ДАННЫЕ ИГРЫ — классы героя, постоянные улучшения таверны, биомы.
# Этот файл читают все сцены: таверна, карта мира, подземелье. Меняй цифры и тексты здесь.
# Подключается так:  const GameData = preload("res://scripts/data/game_data.gd")

# классы героя
const CLASSES := [
	{"id": "warrior", "name": "Воин", "desc": "Меч и железный щит. +10 к здоровью, +1 брони.", "icon": "sword"},
	{"id": "ranger", "name": "Следопыт", "desc": "Короткий лук и кинжал. +12% скорости, выносливость восстанавливается быстрее.", "icon": "bow"},
	{"id": "mage", "name": "Маг", "desc": "Посох льда и жезл искр. +30 маны и быстрый её реген, но меньше здоровья.", "icon": "staff"},
	{"id": "rogue", "name": "Разбойник", "desc": "Кинжал и метательные ножи. +12% крита, +25% золота, нет щита.", "icon": "dagger"}]

# постоянные улучшения (покупаются в таверне): [имя, описание, цена]
const PERKS := {
	"hp": ["Закалка", "+10 к здоровью", 80], "hp2": ["Стальное сердце", "ещё +15 к здоровью", 220],
	"gold": ["Алчность", "+25% золота", 90], "potion": ["Фляга", "+1 зелье лечения на старте", 50],
	"potion2": ["Аптечка", "ещё +1 зелье лечения на старте", 140],
	"mana": ["Источник", "+20 маны", 70], "shield": ["Оберег", "щит на уровень лучше", 110],
	"dmg": ["Заточка", "+15% урона", 120], "dmg2": ["Мастерство", "ещё +15% урона", 300],
	"map": ["Видение", "карта этажа видна сразу", 160], "spd": ["Лёгкая поступь", "+8% скорости", 90],
	"dash": ["Второе дыхание", "выносливость на 30% быстрее", 100], "relic": ["Талисман", "случайная реликвия на старте", 250],
	"luck": ["Подкова", "больше добычи", 150], "armor": ["Кольчуга", "+2 брони", 130],
	"merchant": ["Связи", "у торговцев на 20% дешевле", 120]}

# биомы: цвета, жидкость в лужах, враги и босс. Локация на карте мира ссылается на биом по id.
const BIOMES := {
	"crypt": {"id": "crypt", "name": "Забытая крипта", "wall": Color(0.42, 0.4, 0.38), "floor": Color(0.36, 0.33, 0.3), "light": Color(1.0, 0.7, 0.4),
		"fog": Color(0.06, 0.05, 0.05), "glow": Color(1.0, 0.75, 0.4), "pit": Color(0.2, 0.35, 0.6), "pn": "вода",
		"mobs": ["rat", "rat", "skeleton", "skeleton", "bat", "spider", "slime", "archer"], "boss": "skelking"},
	"shroom": {"id": "shroom", "name": "Грибные пещеры", "wall": Color(0.3, 0.38, 0.33), "floor": Color(0.26, 0.3, 0.24), "light": Color(0.6, 1.0, 0.7),
		"fog": Color(0.03, 0.07, 0.05), "glow": Color(0.4, 1.0, 0.6), "pit": Color(0.45, 0.95, 0.2), "pn": "кислота",
		"mobs": ["spider", "spider", "slime", "shroom", "shroom", "beetle", "bat", "archer"], "boss": "sporemother"},
	"flooded": {"id": "flooded", "name": "Затопленные чертоги", "wall": Color(0.28, 0.36, 0.45), "floor": Color(0.22, 0.28, 0.34), "light": Color(0.5, 0.8, 1.0),
		"fog": Color(0.03, 0.05, 0.09), "glow": Color(0.4, 0.8, 1.0), "pit": Color(0.15, 0.4, 0.75), "pn": "вода",
		"mobs": ["drowned", "drowned", "ghost", "ghost", "skeleton", "archer", "slime", "bat"], "boss": "sorrow"},
	"forge": {"id": "forge", "name": "Огненная кузня", "wall": Color(0.42, 0.26, 0.22), "floor": Color(0.3, 0.2, 0.18), "light": Color(1.0, 0.55, 0.25),
		"fog": Color(0.09, 0.03, 0.02), "glow": Color(1.0, 0.45, 0.15), "pit": Color(1.0, 0.4, 0.1), "pn": "лава",
		"mobs": ["imp", "imp", "fire_el", "fire_el", "golem", "cultist", "skeleton", "archer"], "boss": "forgelord"},
	"abyss": {"id": "abyss", "name": "Бездна", "wall": Color(0.26, 0.2, 0.34), "floor": Color(0.18, 0.14, 0.24), "light": Color(0.8, 0.45, 1.0),
		"fog": Color(0.05, 0.02, 0.08), "glow": Color(0.75, 0.35, 1.0), "pit": Color(0.1, 0.02, 0.15), "pn": "пустота",
		"mobs": ["wraith", "wraith", "cultist", "necro", "imp", "ghost", "golem", "beetle"], "boss": "abyss"},
	"forest": {"id": "forest", "name": "Тёмный лес", "wall": Color(0.17, 0.27, 0.13), "floor": Color(0.2, 0.28, 0.13), "light": Color(1.0, 0.85, 0.55),
		"fog": Color(0.04, 0.07, 0.05), "glow": Color(0.7, 1.0, 0.45), "pit": Color(0.2, 0.42, 0.55), "pn": "вода", "ceil": 1.7,
		"mobs": ["spider", "spider", "bat", "archer", "archer", "slime", "beetle", "rat"], "boss": "thornking"},
}

# у какого торговца в таверне какие улучшения (id из PERKS)
const SHOPS := {
	"smith": ["Кузнец Борг", ["dmg", "dmg2", "armor", "shield"]],
	"alchemist": ["Алхимичка Мира", ["potion", "potion2", "mana", "hp", "hp2"]],
	"scout": ["Следопыт Ян", ["map", "spd", "dash", "luck"]],
	"trader": ["Меняла Оскар", ["gold", "merchant", "relic"]],
}
