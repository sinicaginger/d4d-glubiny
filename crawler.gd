extends Node3D
# ГЛУБИНЫ — рогалик-данжн-кроулер от первого лица (Barony, Delver, пещеры Minecraft, реликвии как в Isaac).
# Один скрипт на пустой Node3D (Godot 4.8). Весь пиксель-арт рисуется кодом (свои PNG можно положить в res://sprites/).
#
# 10 этажей цельного подземелья в 5 биомах, на каждом втором — босс биома. Залы, пещеры, норы, тайники
# за хрупкими стенами, бочки с золотом, сундуки, торговцы, алтари с реликвиями, кровавые алтари, фонтаны,
# колёса фортуны, святилища, ловушки. 4 класса героя, 22 вида оружия, 41 реликвия, 20 неопознанных зелий,
# 17 видов врагов и 5 боссов. Между забегами — таверна «Последний огонёк» с хозяйкой Лилит.
#
# WASD — ходьба | Shift — бег | мышь — обзор | ЛКМ — удар/выстрел | ПКМ или F (держать) — щит, вовремя = парирование
# 1-6 / колесо — хотбар (зелье в хотбаре выпивается цифрой) | Q — зелье лечения | E — действие
# Tab / I — инвентарь | M — карта | Esc — пауза

const CELL := 2.0
const MAP_W := 64
const MAP_H := 64
const ROCK := 0
const FLOOR := 1
const CRACK := 2
const CHASM := 3
const DOOR := 4
const LAST_FLOOR := 10
const MOVE_SPEED := 4.3
const SPRINT_MULT := 1.55
const MOUSE_SENS := 0.0022
const BASE_HP := 30.0
const MAX_STAMINA := 100.0
const BASE_MANA := 40.0
const STAMINA_REGEN := 15.0
const MANA_REGEN := 3.0
const SPRINT_COST := 13.0
const INV_SIZE := 24
const HOTBAR := 6
const SAVE := "user://glubiny2.save"
const SPR := "res://sprites/"
const N4: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const N8: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const EQ_SLOTS: Array[String] = ["head", "body", "feet", "shield", "ring", "amulet"]
const SLOT_NAMES := {"weapon": "Оружие", "shield": "Щит", "head": "Голова", "body": "Тело",
	"feet": "Ноги", "ring": "Кольцо", "amulet": "Амулет", "potion": "Зелье", "heal": "Зелье", "relic": "Реликвия"}
const RARITY_NAMES: Array[String] = ["обычный", "добротный", "редкий", "легендарный"]
const RARITY_COLORS: Array[Color] = [Color(0.85, 0.85, 0.85), Color(0.45, 0.95, 0.45),
	Color(0.4, 0.65, 1.0), Color(1.0, 0.65, 0.2)]

# биомы: по два этажа, на втором — босс
const BIOMES := [
	{"name": "Забытая крипта", "wall": Color(0.42, 0.4, 0.38), "floor": Color(0.36, 0.33, 0.3), "light": Color(1.0, 0.7, 0.4),
		"fog": Color(0.06, 0.05, 0.05), "glow": Color(1.0, 0.75, 0.4), "pit": Color(0.2, 0.35, 0.6), "pn": "вода",
		"mobs": ["rat", "rat", "skeleton", "skeleton", "bat", "spider", "slime", "archer"], "boss": "skelking"},
	{"name": "Грибные пещеры", "wall": Color(0.3, 0.38, 0.33), "floor": Color(0.26, 0.3, 0.24), "light": Color(0.6, 1.0, 0.7),
		"fog": Color(0.03, 0.07, 0.05), "glow": Color(0.4, 1.0, 0.6), "pit": Color(0.45, 0.95, 0.2), "pn": "кислота",
		"mobs": ["spider", "spider", "slime", "shroom", "shroom", "beetle", "bat", "archer"], "boss": "sporemother"},
	{"name": "Затопленные чертоги", "wall": Color(0.28, 0.36, 0.45), "floor": Color(0.22, 0.28, 0.34), "light": Color(0.5, 0.8, 1.0),
		"fog": Color(0.03, 0.05, 0.09), "glow": Color(0.4, 0.8, 1.0), "pit": Color(0.15, 0.4, 0.75), "pn": "вода",
		"mobs": ["drowned", "drowned", "ghost", "ghost", "skeleton", "archer", "slime", "bat"], "boss": "sorrow"},
	{"name": "Огненная кузня", "wall": Color(0.42, 0.26, 0.22), "floor": Color(0.3, 0.2, 0.18), "light": Color(1.0, 0.55, 0.25),
		"fog": Color(0.09, 0.03, 0.02), "glow": Color(1.0, 0.45, 0.15), "pit": Color(1.0, 0.4, 0.1), "pn": "лава",
		"mobs": ["imp", "imp", "fire_el", "fire_el", "golem", "cultist", "skeleton", "archer"], "boss": "forgelord"},
	{"name": "Бездна", "wall": Color(0.26, 0.2, 0.34), "floor": Color(0.18, 0.14, 0.24), "light": Color(0.8, 0.45, 1.0),
		"fog": Color(0.05, 0.02, 0.08), "glow": Color(0.75, 0.35, 1.0), "pit": Color(0.1, 0.02, 0.15), "pn": "пустота",
		"mobs": ["wraith", "wraith", "cultist", "necro", "imp", "ghost", "golem", "beetle"], "boss": "abyss"}]

# классы героя
const CLASSES := [
	{"id": "warrior", "name": "Воин", "desc": "Меч и железный щит. +10 к здоровью, +1 брони.", "icon": "sword"},
	{"id": "ranger", "name": "Следопыт", "desc": "Короткий лук и кинжал. +12% скорости, выносливость восстанавливается быстрее.", "icon": "bow"},
	{"id": "mage", "name": "Маг", "desc": "Посох льда и жезл искр. +30 маны и быстрый её реген, но меньше здоровья.", "icon": "staff"},
	{"id": "rogue", "name": "Разбойник", "desc": "Кинжал и метательные ножи. +12% крита, +25% золота, нет щита.", "icon": "dagger"}]

# постоянные улучшения лагеря: [имя, описание, цена]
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

# реликвии — пассивные предметы забега, как в Isaac: [имя, описание, иконка, цвет]
const RELICS := {
	"horn": ["Бычий рог", "+25% урона", "horn", Color(1, 1, 1)],
	"coffee": ["Крепкий кофе", "+15% скорости", "potion", Color(0.45, 0.28, 0.12)],
	"metronome": ["Метроном", "+20% скорости атаки", "orb", Color(1.0, 0.85, 0.3)],
	"mushroom": ["Красный гриб", "+10 к здоровью и лечение", "mushroom", Color(1, 1, 1)],
	"needle": ["Игла", "снаряды пробивают +1 врага", "dagger", Color(1, 1, 1)],
	"rubber": ["Резиновый мячик", "снаряды отскакивают от стен", "orb", Color(1.0, 0.45, 0.7)],
	"lens": ["Магнит-линза", "снаряды сами ищут цель", "gem", Color(0.75, 0.45, 1.0)],
	"fire": ["Огненное сердце", "удары и снаряды поджигают", "orb", Color(1.0, 0.35, 0.15)],
	"ice": ["Ледяной шип", "удары и снаряды замедляют", "gem", Color(0.55, 0.95, 1.0)],
	"bomb": ["Пороховой мешочек", "снаряды взрываются", "skull", Color(1.0, 0.6, 0.2)],
	"triple": ["Тройной тубус", "+2 снаряда за выстрел", "gem", Color(1.0, 0.9, 0.3)],
	"fang": ["Вампирский зуб", "вампиризм 8%", "horn", Color(1.0, 0.4, 0.4)],
	"orbs": ["Орбита", "шар-спутник бьёт врагов рядом", "orb", Color(0.4, 0.7, 1.0)],
	"eye": ["Золотой глаз", "+15% шанс крита", "eye", Color(1, 1, 1)],
	"giant": ["Гигантская пуля", "снаряды крупнее и сильнее", "orb", Color(0.45, 1.0, 0.45)],
	"chalice": ["Чаша маны", "+30 маны и быстрый реген", "potion", Color(0.3, 0.5, 1.0)],
	"rage": ["Берсерк", "чем меньше здоровья — тем больше урон", "heart", Color(0.6, 0.1, 0.15)],
	"clover": ["Клевер", "больше добычи из бочек и сундуков", "clover", Color(1, 1, 1)],
	"feather": ["Пёрышко", "бег не тратит выносливость", "gem", Color(1.0, 1.0, 1.0)],
	"grimoire": ["Гримуар", "магия стоит на 40% меньше маны", "book", Color(1, 1, 1)],
	"heart2": ["Второе сердце", "один раз спасает от смерти", "heart", Color(1, 1, 1)],
	"whisper": ["Череп-шептун", "убийства дают ману", "skull", Color(1, 1, 1)],
	"coin": ["Счастливая монета", "+50% золота", "coin", Color(1, 1, 1)],
	"chaos": ["Кубик хаоса", "случайно меняет твои силы...", "orb", Color(1.0, 0.3, 1.0)],
	"thorns": ["Шипастый панцирь", "кто бьёт тебя — получает урон", "chest", Color(1, 1, 1)],
	"contract": ["Кровавый контракт", "+40% урона, но −20% здоровья", "book", Color(0.8, 0.1, 0.1)],
	"magnet": ["Магнит", "золото летит к тебе издалека", "ring", Color(0.8, 0.2, 0.2)],
	"hourglass": ["Песочные часы", "враги на 15% медленнее", "gem", Color(1.0, 0.85, 0.5)],
	"storm": ["Глаз бури", "убийство бьёт молнией соседа", "eye", Color(1, 1, 1)],
	"venom": ["Ядовитый клык", "удары отравляют врагов", "horn", Color(0.4, 1.0, 0.3)],
	"double": ["Двойной удар", "25% шанс ударить дважды", "sword", Color(1, 1, 1)],
	"spirit": ["Дух-хранитель", "раз в 12 с поглощает удар", "orb", Color(0.9, 0.95, 1.0)],
	"crystal": ["Кристалл маны", "попадания возвращают ману", "gem", Color(0.3, 0.5, 1.0)],
	"tmap": ["Карта сокровищ", "сундуки и алтари видны на карте", "book", Color(0.85, 0.7, 0.4)],
	"greed": ["Корона жадности", "+100% золота, но враги крепче", "coin", Color(1, 1, 1)],
	"glass": ["Стеклянная пушка", "+80% урона, но половина здоровья", "gem", Color(0.8, 1.0, 1.0)],
	"bloodbath": ["Кровавая баня", "убийства лечат на 2", "heart", Color(0.8, 0.2, 0.3)],
	"trophy": ["Трофейный череп", "каждое убийство +1% урона", "skull", Color(1.0, 0.85, 0.6)],
	"bigheart": ["Большое сердце", "+25 к здоровью", "heart", Color(1.0, 0.5, 0.6)],
	"sharp": ["Точильный камень", "+30% урона в ближнем бою", "axe", Color(1, 1, 1)],
	"quiver": ["Бездонный колчан", "луки без выносливости и +1 пробивание", "bow", Color(1, 1, 1)]
}
# неопознанные зелья: каждый забег 15 цветов получают 15 случайных эффектов из 20
const POTION_COLORS := [["синее", Color(0.25, 0.4, 1.0)], ["зелёное", Color(0.3, 0.9, 0.3)], ["жёлтое", Color(1.0, 0.9, 0.2)],
	["фиолетовое", Color(0.7, 0.3, 1.0)], ["оранжевое", Color(1.0, 0.55, 0.15)], ["бирюзовое", Color(0.2, 0.95, 0.85)],
	["розовое", Color(1.0, 0.5, 0.75)], ["чёрное", Color(0.15, 0.12, 0.18)], ["белое", Color(0.95, 0.95, 0.95)], ["бурое", Color(0.5, 0.33, 0.2)],
	["серебряное", Color(0.75, 0.78, 0.85)], ["золотое", Color(1.0, 0.75, 0.1)], ["кровавое", Color(0.55, 0.0, 0.08)],
	["изумрудное", Color(0.0, 0.6, 0.35)], ["дымчатое", Color(0.45, 0.45, 0.5)]]
const POTION_FX := {
	"heal_big": ["Зелье исцеления", "полностью лечит"], "poison": ["Яд", "отравляет на 6 секунд"],
	"speed": ["Зелье скорости", "+40% скорости на 20 секунд"], "strength": ["Зелье силы", "+50% урона на 20 секунд"],
	"stone": ["Каменная кожа", "+12 брони на 20 секунд"], "invis": ["Невидимость", "враги не видят тебя 15 секунд"],
	"confuse": ["Дурман", "управление перепутано 10 секунд"], "blind": ["Тьма", "темнеет в глазах на 12 секунд"],
	"xp": ["Эликсир опыта", "+1 уровень"], "gold": ["Золотой дождь", "с потолка сыплется золото"],
	"fire": ["Огненная волна", "вспышка огня вокруг"], "summon": ["Зов бездны", "призывает врагов"],
	"teleport": ["Телепорт", "переносит в случайное место"], "map": ["Ясновидение", "открывает карту этажа"],
	"mana": ["Эликсир маны", "полная мана и быстрый реген"], "regen": ["Регенерация", "лечит 2 здоровья в секунду 12 секунд"],
	"berserk": ["Ярость", "+100% урона, но и сам получаешь +50% — 12 секунд"], "slowtime": ["Вязкое время", "враги вдвое медленнее 10 секунд"],
	"maxhp": ["Эликсир жизни", "+5 к максимуму здоровья на забег"], "curse": ["Проклятие", "теряешь часть золота"]
}
const SPR_ROWS := {
	"sword": [".............kk.", "............kWBk", "...........kWBk.", "..........kWBk..", ".........kWBk...", "........kWBk....", ".......kWBk.....", "..kk..kWBk......", "..kGkkWBk.......", "...kGWBk........", "....kGGk........", "...kHkkGk.......", "..kHk..kGk......", ".kHk....kk......", "kPk.............", ".k.............."],
	"dagger": ["................", "................", "................", "................", "..........kk....", ".........kWBk...", "........kWBk....", ".......kWBk.....", "......kWBk......", "...kk.kBk.......", "...kGkkk........", "....kGGk........", "...kHkkGk.......", "..kHk..kk.......", ".kPk............", "..k............."],
	"axe": ["........kkkk....", ".......kWWBBk...", "......kWBBBBBk..", "......kWBBBBBk..", ".......kkBBBk...", "........kHkBk...", ".......kHk.kk...", "......kHk.......", ".....kHk........", "....kHk.........", "...kHk..........", "..kHk...........", ".kHk............", "kHk.............", "kk..............", "................"],
	"mace": [".........k.k.k..", "........kBkBkBk.", ".......kBWBBBBBk", "......kkWBBBBBk.", ".......kBBBBBBBk", "......kkBBBBBBk.", ".......kBkBkBk..", "......kHk.k.k...", ".....kHk........", "....kHk.........", "...kHk..........", "..kHk...........", ".kHk............", "kPk.............", ".k..............", "................"],
	"hammer": [".......kkkk.....", "......kWBBBk....", ".....kWBBBBBk...", "....kWBBBBBBBk..", "....kBBBBBBBBBk.", ".....kBBBBBBBk..", "......kBBkBBk...", ".......kkHkk....", ".......kHk......", "......kHk.......", ".....kHk........", "....kHk.........", "...kHk..........", "..kHk...........", ".kPk............", "..k............."],
	"spear": [".............kk.", "............kWBk", "...........kWBBk", "..........kBBBk.", "...........kBk..", "..........kHk...", ".........kHk....", "........kHk.....", ".......kHk......", "......kHk.......", ".....kHk........", "....kHk.........", "...kHk..........", "..kHk...........", ".kHk............", ".kk............."],
	"bow": ["..........kkk...", ".........kHHHk..", ".........kkkHHk.", ".....k......kHk.", "....kSk......kHk", ".....kSk.....kHk", "......kSk....kHk", ".......kSk...kHk", "........kSk..kHk", ".........kSk.kHk", "..........kSkkHk", "...........kSkHk", "............kSHk", ".............kHk", "............kHk.", "............kk.."],
	"crossbow": [".......kkkkk....", "......kHHHHHk...", ".....kHkkkkkHk..", "....kHk.kSk.kHk.", "....kk..kSk..kk.", "........kSk.....", ".......kWWWk....", ".......kWBBk....", ".......kWBBk....", ".......kWBBk....", ".......kWBBk....", ".......kWBBk....", "........kBBk....", "........kGGk....", "........kGGk....", ".........kk....."],
	"staff": ["...........kkk..", "..........kOOOk.", ".........kOLOOOk", ".........kOOOOOk", ".........kOOOOOk", "..........kOOOk.", ".........kGkkk..", "........kHGk....", ".......kHk......", "......kHk.......", ".....kHk........", "....kHk.........", "...kHk..........", "..kHk...........", ".kHk............", ".kk............."],
	"wand": ["................", "................", "................", "................", "...........k....", "..........kOk...", ".........kOLOk..", "..........kOk...", ".........kGk....", "........kHk.....", ".......kHk......", "......kHk.......", ".....kHk........", "....kHk.........", "....kk..........", "................"],
	"shield": ["................", "..kkkkkkkkkkkk..", ".kWWWWWWWWWWWWk.", ".kWBBBBGGBBBBWk.", ".kWBBBBGGBBBBWk.", ".kWBBBBGGBBBBWk.", ".kWGGGGGGGGGGWk.", ".kWGGGGGGGGGGWk.", ".kWBBBBGGBBBBWk.", ".kWBBBBGGBBBBWk.", "..kWBBBGGBBBWk..", "..kWBBBGGBBBWk..", "...kWBBGGBBWk...", "....kWWGGWWk....", ".....kkWWkk.....", ".......kk......."],
	"helmet": ["................", "................", ".....kkkkkk.....", "....kWWBBBBk....", "...kWBBBBBBBk...", "..kWBBBBBBBBBk..", "..kWBBBBBBBBBk..", "..kBBkkkkkkBBk..", "..kBk......kBk..", "..kBk.kkkk.kBk..", "..kBk.kBBk.kBk..", "..kBBkkBBkkBBk..", "...kBBBBBBBBk...", "....kkkkkkkk....", "................", "................"],
	"chest": ["................", "...kkk....kkk...", "..kWBBk..kBBBk..", ".kWBBBBkkBBBBBk.", ".kWBBBBBBBBBBBk.", ".kkkBBBBBBBBkkk.", "...kWBBBBBBBk...", "...kWBBGGBBBk...", "...kWBBBBBBBk...", "...kWBBBBBBBk...", "...kWBBBBBBBk...", "...kGGGGGGGGk...", "...kWBBBBBBBk...", "...kWBBkkBBBk...", "....kkk..kkk....", "................"],
	"boots": ["................", "................", "................", "...kkkk..kkkk...", "...kWBk..kWBk...", "...kWBk..kWBk...", "...kWBk..kWBk...", "...kWBk..kWBk...", "...kWBk..kWBk...", "...kWBk..kWBk...", "..kWWBk.kWWBk...", ".kWBBBk.kWBBBk..", "kWBBBBkkWBBBBk..", "kGGGGGkkGGGGGk..", ".kkkkk..kkkkk...", "................"],
	"ring": ["................", "................", "................", "......kkkk......", ".....kRLRRk.....", "......kRRk......", ".....kGkkGk.....", "....kGk..kGk....", "...kGk....kGk...", "...kGk....kGk...", "...kGk....kGk...", "....kGk..kGk....", ".....kGGGGk.....", "......kkkk......", "................", "................"],
	"amulet": ["................", "...kk......kk...", "..kGk......kGk..", "..kGk......kGk..", "...kGk....kGk...", "....kGk..kGk....", ".....kGkkGk.....", "......kGGk......", ".....kkkkkk.....", "....kRRLRRRk....", "...kRLRRRRRRk...", "...kRRRRRRRRk...", "....kRRRRRRk....", ".....kRRRRk.....", "......kkkk......", "................"],
	"potion": ["................", "......kkkk......", "......kCCk......", ".......kk.......", "......kGGk......", "......kGGk......", ".....kGLLGk.....", "....kGLLLLGk....", "...kGLLLLLLGk...", "...kGWLLLLLGk...", "...kGWLLLLLGk...", "...kGLLLLLLGk...", "...kGLLLLLLGk...", "....kGLLLLGk....", ".....kkkkkk.....", "................"],
	"coin": ["................", "................", "................", ".....kkkkkk.....", "....kYYYYYYk....", "...kYWYYYYOYk...", "...kYWYOOYOYk...", "...kYYYOYYOYk...", "...kYYYOOYOYk...", "...kYYYYYOOYk...", "...kYOYOOYOYk...", "....kYYYYYYk....", ".....kkkkkk.....", "................", "................", "................"],
	"gem": ["................", "................", "......kkkk......", ".....kWLLLk.....", "....kWLLLLLk....", "...kkkkkkkkkk...", "...kLWLLLLLLk...", "....kLWLLLLk....", ".....kLWLLk.....", "......kLLk......", ".......kk.......", "................", "................", "................", "................", "................"],
	"mushroom": ["................", "................", ".....kkkkkk.....", "...kkRRWRRRkk...", "..kRRWWRRRRRRk..", ".kRRRRRRRWWRRRk.", ".kRWWRRRRWWRRRk.", ".kkkkkkkkkkkkkk.", "......kWWk......", "......kWWk......", "......kWWk......", ".....kWWWWk.....", "......kkkk......", "................", "................", "................"],
	"horn": ["................", ".............k..", "............kWk.", "...........kWBk.", "..........kWBBk.", ".........kWBBk..", "........kWBBBk..", ".......kWBBBk...", "......kWBBBk....", "....kkWBBBk.....", "...kGGGBBk......", "..kGGGGkk.......", "..kGGGk.........", "...kkk..........", "................", "................"],
	"eye": ["................", "................", "................", ".....kkkkkk.....", "...kkWWWWWWkk...", "..kWWWWIIWWWWk..", ".kWWWWIPPIWWWWk.", ".kWWWWIPPIWWWWk.", "..kWWWWIIWWWWk..", "...kkWWWWWWkk...", ".....kkkkkk.....", "................", "................", "................", "................", "................"],
	"clover": ["................", "................", "....kkk..kkk....", "...kGGGkkGGGk...", "...kGLGGGGLGk...", "....kGGGGGGk....", "..kkkGGGGGGkkk..", ".kGGGGGGGGGGGGk.", ".kGLGGGkkGGGLGk.", "..kGGGk..kGGGk..", "...kkk.kk.kkk...", ".......kSk......", "........kSk.....", ".........kk.....", "................", "................"],
	"heart": ["................", "................", "...kkk...kkk....", "..kRWRk.kRRRk...", ".kRWRRRkRRRRRk..", ".kRRRRRRRRRRRk..", ".kRRRRRRRRRRRk..", "..kRRRRRRRRRk...", "...kRRRRRRRk....", "....kRRRRRk.....", ".....kRRRk......", "......kRk.......", ".......k........", "................", "................", "................"],
	"skull": ["................", "................", ".....kkkkkk.....", "....kWWWWWWk....", "...kWWWWWWWWk...", "...kWWWWWWWWk...", "...kWkkWWkkWk...", "...kWkkWWkkWk...", "...kWWWkkWWWk...", "....kWWWWWWk....", ".....kWkWkk.....", ".....kkkkk......", "................", "................", "................", "................"],
	"orb": ["................", "................", ".....kkkkkk.....", "....kOOOOOOk....", "...kOLLOOOOOk...", "..kOLLOOOOOODk..", "..kOLOOOOOOODk..", "..kOOOOOOOOODk..", "..kOOOOOOOODDk..", "...kOOOOOODDk...", "....kODDDDDk....", ".....kkkkkk.....", "................", "................", "................", "................"],
	"book": ["................", "................", "...kkkkkkkkkk...", "..kRRRRRRRRRWk..", "..kRRRGGRRRRWk..", "..kRRGRRGRRRWk..", "..kRRRGGRRRRWk..", "..kRRRRRRRRRWk..", "..kRRRRRRRRRWk..", "..kRRRRRRRRRWk..", "..kRRRRRRRRRWk..", "..kRRRRRRRRRWk..", "..kkkkkkkkkkkk..", "................", "................", "................"],
	"rat": ["................", "................", "................", "................", "................", "................", "................", "................", "......kkkkk.....", "....kkBBBBBkkk..", "...kBBBBBBBBkek.", "..kBBBBBBBBBBBpk", ".kBBBBBBBBBBBkk.", "kTkBBkkkkBBkk...", "T..kk....kk.....", "................"],
	"skeleton": [".....kkkkkk.....", "....kWWWWWWk....", "....kWkkWkkk....", "....kWeeWeek....", "....kWWWWWWk....", ".....kWkWkk.....", "......kWWk......", "...kkkWWWWkkk...", "..kWkWkWWkWkWk..", "..kWkkWWWWkkWk..", "..kWkWkWWkWkWk..", "..kWkkWWWWkkWk..", "..kk.kWkkWk.kk..", ".....kWWWWk.....", ".....kWkkWk.....", ".....kWk.kWk....", ".....kWk.kWk....", ".....kWk.kWk....", ".....kWk..kWk...", "....kWWk..kWWk..", "....kkkk..kkkk..", "................", "................", "................"],
	"goblin": ["................", "................", ".....kkkkkk.....", "kk..kGGGGGGk..kk", "kGkkGGGGGGGGkkGk", ".kGGGGeGGeGGGGk.", "..kkGGGGGGGGkk..", "....kGGkkGGk....", ".....kGGGGk.....", "....kkLLLLkk....", "...kGkLLLLkGk...", "...kGkLBBLkGk...", "...kGkLLLLkGk...", "....kkLLLLkk....", ".....kLLLLk.....", ".....kBkkBk.....", ".....kGk.kGk....", ".....kGk.kGk....", "....kBBk.kBBk...", "....kkkk.kkkk...", "................", "................", "................", "................"],
	"ogre": ["................", ".....kkkkkk.....", "....kOOOOOOk....", "...kOOOOOOOOk...", "...kOeOOOOeOk...", "...kOOOOOOOOk...", "...kOkWkkWkOk...", "..kkkOOOOOOkkk..", ".kOOkkOOOOkkOOk.", "kOOOOOOOOOOOOOOk", "kOOkOOOOOOOOkOOk", "kOOkOOOOOOOOkOOk", "kOOkLLLLLLLLkOOk", "kOOkLLLLLLLLkOOk", ".kkkLLLBBLLLkkk.", "...kLLLLLLLLk...", "...kOOOkkOOOk...", "...kOOOk.kOOOk..", "...kOOOk.kOOOk..", "...kOOOk.kOOOk..", "..kBBBBk.kBBBBk.", "..kkkkkk.kkkkkk.", "................", "................"],
	"ghost": ["................", ".....kkkkkk.....", "....kWWWWWWk....", "...kWWWWWWWWk...", "..kWWWWWWWWWWk..", "..kWWkkWWkkWWk..", "..kWWkkWWkkWWk..", "..kWWWWWWWWWWk..", "..kWWWWkkWWWWk..", "..kWWWWkkWWWWk..", "..kWWWWWWWWWWk..", "..kWWWWWWWWWWk..", "..kWWWWWWWWWWk..", "..kWWWWWWWWWWk..", "..kWkWWkWWkWWk..", "..kk.kk.kk.kkk.."],
	"spider": ["................", "................", "................", "................", "................", ".k....kkkk....k.", ".k...kBBBBk...k.", "..k.kBBBBBBk.k..", "...kBBBBBBBBk...", ".kkkBBBBBBBBkkk.", "k..kBeBBBBeBk..k", "..kkBBBBBBBBkk..", ".k..kBBBBBBk..k.", ".k...kkkkkk...k.", "k..............k", "................"],
	"demon": ["..kk........kk..", "..kHk......kHk..", "...kHkkkkkkHk...", "....kSSSSSSk....", "...kSSSSSSSSk...", "...kSeSSSSeSk...", "...kSSSSSSSSk...", "....kSkWWkSk....", ".....kSSSSk.....", "..kkkkCCCCkkkk..", ".kSSkCCCCCCkSSk.", ".kSkkCCCCCCkkSk.", ".kSk.kCCCCk.kSk.", ".kSk.kCCCCk.kSk.", ".kk.kCCCCCCk.kk.", "...kCCCCCCCCk...", "...kCCCCCCCCk...", "....kSSkkSSk....", "....kSSk.kSSk...", "....kSSk.kSSk...", "...kSSSk.kSSSk..", "...kkkkk.kkkkk..", "................", "................"],
	"merchant": ["................", "......kkkk......", ".....kPPPPk.....", "....kPPPPPPk....", "...kPPPPPPPPk...", "..kkkkkkkkkkkk..", "....kSSSSSSk....", "....kSkSSkSk....", "....kSSSSSSk....", ".....kSWWSk.....", "....kPPWWPPk....", "...kPPPWWPPPk...", "..kPPkPWWPkPPk..", "..kSkPPPPPPkSk..", "..kk.kPPPPPk.kk.", ".....kPPPPPPk...", ".....kPPPPPPk...", "....kPPPPPPPPk..", "....kPPPPPPPPk..", "....kkkkkkkkkk..", "................", "................", "................", "................"],
}
const SPR_PAL := {
	"sword": {"W": Color(0.922, 0.941, 0.980), "B": Color(0.627, 0.667, 0.745), "G": Color(0.784, 0.627, 0.235), "H": Color(0.431, 0.275, 0.157), "P": Color(0.784, 0.627, 0.235)},
	"dagger": {"W": Color(0.922, 0.941, 0.980), "B": Color(0.627, 0.667, 0.745), "G": Color(0.784, 0.627, 0.235), "H": Color(0.431, 0.275, 0.157), "P": Color(0.784, 0.627, 0.235)},
	"axe": {"W": Color(0.922, 0.941, 0.980), "B": Color(0.588, 0.627, 0.686), "H": Color(0.471, 0.306, 0.165)},
	"mace": {"W": Color(0.902, 0.902, 0.922), "B": Color(0.471, 0.490, 0.549), "H": Color(0.431, 0.275, 0.157), "P": Color(0.353, 0.353, 0.392)},
	"hammer": {"W": Color(0.784, 0.784, 0.824), "B": Color(0.431, 0.451, 0.490), "H": Color(0.392, 0.255, 0.137), "P": Color(0.784, 0.627, 0.235)},
	"spear": {"W": Color(0.922, 0.941, 0.980), "B": Color(0.627, 0.667, 0.745), "H": Color(0.510, 0.353, 0.196)},
	"bow": {"H": Color(0.588, 0.392, 0.216), "S": Color(0.902, 0.882, 0.784)},
	"crossbow": {"H": Color(0.471, 0.314, 0.176), "S": Color(0.902, 0.882, 0.784), "W": Color(0.686, 0.490, 0.294), "B": Color(0.490, 0.333, 0.196), "G": Color(0.353, 0.353, 0.392)},
	"staff": {"O": Color(0.353, 0.784, 1.000), "L": Color(0.941, 0.980, 1.000), "G": Color(0.863, 0.706, 0.275), "H": Color(0.431, 0.275, 0.157)},
	"wand": {"O": Color(0.353, 0.784, 1.000), "L": Color(0.941, 0.980, 1.000), "G": Color(0.863, 0.706, 0.275), "H": Color(0.431, 0.275, 0.157)},
	"shield": {"W": Color(0.549, 0.549, 0.588), "B": Color(0.549, 0.353, 0.196), "G": Color(0.784, 0.627, 0.235)},
	"helmet": {"W": Color(0.863, 0.882, 0.922), "B": Color(0.549, 0.569, 0.627)},
	"chest": {"W": Color(0.863, 0.882, 0.922), "B": Color(0.549, 0.569, 0.627), "G": Color(0.784, 0.627, 0.235)},
	"boots": {"W": Color(0.627, 0.451, 0.294), "B": Color(0.431, 0.294, 0.176), "G": Color(0.275, 0.196, 0.137)},
	"ring": {"R": Color(0.902, 0.235, 0.353), "L": Color(1.000, 0.863, 0.902), "G": Color(0.902, 0.745, 0.275)},
	"amulet": {"R": Color(0.902, 0.235, 0.353), "L": Color(1.000, 0.863, 0.902), "G": Color(0.902, 0.745, 0.275)},
	"potion": {"C": Color(0.549, 0.373, 0.216), "G": Color(0.784, 0.863, 0.922), "L": Color(0.902, 0.157, 0.275), "W": Color(1.000, 1.000, 1.000)},
	"coin": {"Y": Color(1.000, 0.804, 0.235), "O": Color(0.804, 0.549, 0.118), "W": Color(1.000, 0.980, 0.824)},
	"gem": {"W": Color(1.000, 1.000, 1.000), "L": Color(0.471, 0.863, 1.000)},
	"mushroom": {"R": Color(0.863, 0.157, 0.196), "W": Color(0.961, 0.941, 0.882)},
	"horn": {"W": Color(0.980, 0.941, 0.863), "B": Color(0.824, 0.745, 0.627), "G": Color(0.588, 0.353, 0.196)},
	"eye": {"W": Color(0.980, 0.980, 0.961), "I": Color(0.941, 0.706, 0.157), "P": Color(0.078, 0.039, 0.078)},
	"clover": {"G": Color(0.235, 0.706, 0.275), "L": Color(0.549, 0.902, 0.471), "S": Color(0.157, 0.471, 0.196)},
	"heart": {"R": Color(0.902, 0.157, 0.275), "W": Color(1.000, 0.784, 0.824)},
	"skull": {"W": Color(0.922, 0.902, 0.843)},
	"orb": {"O": Color(0.471, 0.627, 1.000), "L": Color(0.941, 0.961, 1.000), "D": Color(0.275, 0.353, 0.745)},
	"book": {"R": Color(0.510, 0.196, 0.627), "G": Color(0.902, 0.745, 0.275), "W": Color(0.941, 0.922, 0.843)},
	"rat": {"B": Color(0.431, 0.353, 0.314), "e": Color(0.941, 0.157, 0.157), "p": Color(0.941, 0.588, 0.627), "T": Color(0.863, 0.588, 0.588)},
	"skeleton": {"W": Color(0.902, 0.882, 0.824), "e": Color(0.431, 0.863, 1.000)},
	"goblin": {"G": Color(0.392, 0.627, 0.275), "e": Color(1.000, 0.863, 0.157), "L": Color(0.510, 0.353, 0.216), "B": Color(0.314, 0.216, 0.137)},
	"ogre": {"O": Color(0.510, 0.627, 0.353), "e": Color(1.000, 0.314, 0.157), "W": Color(0.980, 0.961, 0.863), "L": Color(0.471, 0.314, 0.196), "B": Color(0.275, 0.196, 0.137)},
	"ghost": {"W": Color(0.784, 0.882, 1.000)},
	"spider": {"B": Color(0.235, 0.196, 0.275), "e": Color(1.000, 0.235, 0.235)},
	"demon": {"H": Color(0.941, 0.882, 0.784), "S": Color(0.784, 0.314, 0.353), "e": Color(1.000, 0.902, 0.235), "W": Color(1.000, 1.000, 1.000), "C": Color(0.353, 0.118, 0.235)},
	"merchant": {"P": Color(0.353, 0.235, 0.471), "S": Color(0.902, 0.745, 0.627), "W": Color(0.941, 0.941, 0.941)},
}

# ───────────────────────── СОСТОЯНИЕ ─────────────────────────

var scr := "title"
var sv: Dictionary = {}
var cls := 0
var biome: Dictionary = {}
var end_won := false
var end_stats := ""
var menu_from := "title"
var menu: Array[String] = []
var menu_ids: Array[String] = []
var rects: Array[Rect2] = []
var dlg := ""
var dchars := 0.0
var tcache: Dictionary = {}

var floor_level := 1
var kills := 0
var run_gold := 0
var level := 1
var xp := 0
var player_hp := BASE_HP
var max_hp := BASE_HP
var stamina := MAX_STAMINA
var mana := BASE_MANA
var max_mana := BASE_MANA
var armor := 0.0
var dmg_bonus := 0.0
var crit := 0.03
var speed_bonus := 0.0
var lifesteal := 0.0
var stam_regen_bonus := 0.0
var S: Dictionary = {}
var relics: Array[String] = []
var timed: Dictionary = {}
var potion_map: Dictionary = {}
var identified: Dictionary = {}

var inv: Array[Dictionary] = []
var equip: Dictionary = {}
var hot_sel := 0
var held: Dictionary = {}
var shop_offers: Array[Dictionary] = []

# карта
var grid := PackedByteArray()
var ceil_h := PackedFloat32Array()
var cave_map := PackedByteArray()
var pool_map := PackedByteArray()
var explored := PackedByteArray()
var flow := PackedInt32Array()
var feats: Array[Dictionary] = []
var start_cell := Vector2i.ZERO
var stairs_cell := Vector2i(-1, -1)
var merchant_cell := Vector2i(-1, -1)
var crack_nodes: Dictionary = {}
var gen_rng := RandomNumberGenerator.new()
var theme: Dictionary = {}

# сцена
var player: CharacterBody3D
var head: Node3D
var cam: Camera3D
var lantern: OmniLight3D
var env: Environment
var world_root: Node3D
var fx_mesh: BoxMesh
var orb_nodes: Array[Sprite3D] = []
var orb_ang := 0.0

var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var barrels: Array[Dictionary] = []
var interacts: Array[Dictionary] = []
var fx: Array[Dictionary] = []
var torch_lights: Array[OmniLight3D] = []

# игрок
var attack_cd := 0.0
var swing_t := 0.0
var swing_pending := false
var blocking := false
var block_t := 0.0
var block_vis := 0.0
var guard_break := 0.0
var iframes := 0.0
var knock := Vector3.ZERO
var bob := 0.0
var shake := 0.0
var hurt_flash := 0.0
var gold_flash := 0.0
var relic_flash := 0.0
var banner_t := 0.0
var banner_text := ""
var focus_enemy: Dictionary = {}
var focus_t := 0.0
var cur_interact: Dictionary = {}
var reveal_t := 0.0
var flow_t := 0.0
var flow_from := Vector2i(-999, -999)
var big_map := false
var crack_hint_t := 0.0
var pool_tick := 0.0
var poison_tick := 0.0
var _t := 0.0

# интерфейс
var overlay: Control
var hud_layer: CanvasLayer
var hot_slots: Array[Dictionary] = []
var inv_root: Control
var inv_title: Label
var stats_label: Label
var detail_label: Label
var inv_hint: Label
var slot_w: Dictionary = {}
var shop_panel: Control
var shop_slots: Array[Dictionary] = []
var held_icon: TextureRect
var relic_box: HFlowContainer
var tex_bat: Texture2D
var tex_slime: Texture2D
var help_from := "title"
var pool_hint_t := 0.0
var traps: Array[Dictionary] = []
var spirit_t := 0.0
var mouse_sens := MOUSE_SENS
var boss_alive := false
var hole_map := PackedByteArray()
var ore_map := PackedByteArray()
var chunk_nodes: Dictionary = {}
var geo_mat: StandardMaterial3D
var coll_body: StaticBody3D
var rock_hp: Dictionary = {}
var doors: Dictionary = {}
var plates: Array[Dictionary] = []
var boulders: Array[Dictionary] = []
var stalactites: Array[Dictionary] = []
var weak_floors: Dictionary = {}
var falling_rocks: Array[Dictionary] = []
var cavein_t := 30.0
var hunt_t := 80.0
var hunt_n := 3
var floor_time := 0.0
var kick_cd := 0.0
var kick_t := 0.0
var falling := 0.0
var compass_on := false
var pend_k := 0
var tav_portrait: Texture2D
var bridge_cells: Array = []

# ───────────────────────── СТАРТ И СОХРАНЕНИЕ ─────────────────────────

func _ready() -> void:
	randomize()
	_load()
	if ResourceLoader.exists("res://bat.png"):
		tex_bat = load("res://bat.png")
	if ResourceLoader.exists("res://test_slime.png"):
		tex_slime = load("res://test_slime.png")
	_init_scene()
	_init_hud()
	_init_inventory()
	_apply_settings()
	_go_title()

func _default_save() -> Dictionary:
	return {"gold": 40, "perks": {}, "best": 0, "runs": 0, "wins": 0, "kills": 0, "sens": 1.0, "fov": 78.0, "full": false, "seen": {}}

func _apply_settings() -> void:
	mouse_sens = MOUSE_SENS * float(sv.get("sens", 1.0))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if bool(sv.get("full", false)) else DisplayServer.WINDOW_MODE_WINDOWED)

func _load() -> void:
	sv = _default_save()
	if FileAccess.file_exists(SAVE):
		var f := FileAccess.open(SAVE, FileAccess.READ)
		if f:
			var d: Variant = f.get_var()
			if d is Dictionary:
				for k in (d as Dictionary).keys():
					sv[k] = (d as Dictionary)[k]

func _save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_var(sv)

# ───────────────────────── ПИКСЕЛЬ-АРТ ─────────────────────────

func _tex(sname: String, over: Dictionary = {}) -> Texture2D:
	var key := sname
	for k in over.keys():
		key += "|" + str(k) + (over[k] as Color).to_html()
	if tcache.has(key):
		return tcache[key]
	var path := SPR + sname + ".png"
	if over.is_empty() and ResourceLoader.exists(path):
		tcache[key] = load(path)
		return tcache[key]
	var rows: Array = SPR_ROWS[sname]
	var pal: Dictionary = SPR_PAL[sname]
	var w := String(rows[0]).length()
	var img := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		var r: String = rows[y]
		for x in w:
			var ch := r[x]
			if ch == ".":
				continue
			var c := Color(0.1, 0.047, 0.118)
			if ch != "k":
				c = over.get(ch, pal.get(ch, Color.MAGENTA))
			img.set_pixel(x, y, c)
	var tx := ImageTexture.create_from_image(img)
	tcache[key] = tx
	return tx

func _item_tex(it: Dictionary) -> Texture2D:
	if it.is_empty():
		return null
	return _tex(String(it.get("icon", "gem")), it.get("ov", {}))

func _relic_tex(id: String) -> Texture2D:
	var r: Array = RELICS[id]
	var icon: String = r[2]
	var c: Color = r[3]
	var ov := {}
	if c != Color(1, 1, 1):
		match icon:
			"orb": ov = {"O": c, "L": c.lightened(0.6), "D": c.darkened(0.4)}
			"gem": ov = {"L": c, "W": c.lightened(0.7)}
			"potion": ov = {"L": c}
			"horn": ov = {"B": c, "W": c.lightened(0.5)}
			"skull": ov = {"W": c}
			"heart": ov = {"R": c}
			"dagger", "chest", "sword", "axe": ov = {"B": c}
			"ring": ov = {"R": c}
			"coin": ov = {"Y": c}
			"eye": ov = {"I": c}
			"book": ov = {"R": c}
			"bow": ov = {"H": c}
	return _tex(icon, ov)

# ───────────────────────── СЦЕНА ─────────────────────────

func _init_scene() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.28, 0.33)
	env.ambient_light_energy = 0.9
	env.fog_enabled = true
	env.fog_density = 0.035
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	world_root = Node3D.new()
	add_child(world_root)
	player = CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.6
	col.shape = cap
	player.add_child(col)
	head = Node3D.new()
	head.position = Vector3(0.0, 0.6, 0.0)
	player.add_child(head)
	cam = Camera3D.new()
	cam.fov = 78.0
	cam.near = 0.05
	head.add_child(cam)
	lantern = OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.82, 0.6)
	lantern.light_energy = 1.5
	lantern.omni_range = 12.0
	lantern.omni_attenuation = 1.1
	lantern.position = Vector3(0.0, 0.1, 0.3)
	head.add_child(lantern)
	add_child(player)
	fx_mesh = BoxMesh.new()
	fx_mesh.size = Vector3(0.12, 0.12, 0.12)

func _mk_label(pos: Vector2, fsize: int, parent: Node, col := Color.WHITE, outline := true) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	if outline:
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _slot_style(sel: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.55, 0.55, 0.57) if not sel else Color(0.72, 0.72, 0.74)
	sb.border_color = Color(0.22, 0.22, 0.24) if not sel else Color(1, 1, 1)
	sb.set_border_width_all(3 if sel else 2)
	return sb

func _mk_slot(parent: Control, pos: Vector2, sz: float, interactive: bool) -> Dictionary:
	var p := Panel.new()
	p.position = pos
	p.size = Vector2(sz, sz)
	p.add_theme_stylebox_override("panel", _slot_style(false))
	p.mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var ic := TextureRect.new()
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(5, 5)
	ic.size = Vector2(sz - 10, sz - 10)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ic)
	var lb := _mk_label(Vector2(2, sz - 21), 14, p)
	lb.size = Vector2(sz - 6, 18)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var hint := _mk_label(Vector2(0, 0), 10, p, Color(0.2, 0.2, 0.22), false)
	hint.size = Vector2(sz, 14)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return {"p": p, "ic": ic, "lb": lb, "hint": hint}

func _init_hud() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.draw.connect(_draw_overlay)
	hud_layer.add_child(overlay)
	for i in HOTBAR:
		var s := _mk_slot(overlay, Vector2.ZERO, 50.0, false)
		hot_slots.append(s)

func _init_inventory() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	inv_root = Control.new()
	inv_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	inv_root.visible = false
	inv_root.gui_input.connect(_inv_bg_input)
	layer.add_child(inv_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inv_root.add_child(dim)
	var win := Panel.new()
	win.name = "win"
	win.size = Vector2(760, 490)
	var ws := StyleBoxFlat.new()
	ws.bg_color = Color(0.78, 0.78, 0.78)
	ws.border_color = Color(0.1, 0.1, 0.1)
	ws.set_border_width_all(3)
	ws.set_corner_radius_all(4)
	win.add_theme_stylebox_override("panel", ws)
	inv_root.add_child(win)
	var dark := Color(0.22, 0.22, 0.24)
	inv_title = _mk_label(Vector2(16, 8), 20, win, dark, false)
	var pos_eq := {"head": Vector2(16, 44), "body": Vector2(16, 100), "feet": Vector2(16, 156),
		"shield": Vector2(74, 44), "ring": Vector2(74, 100), "amulet": Vector2(74, 156)}
	for s: String in EQ_SLOTS:
		var w := _mk_slot(win, pos_eq[s], 52.0, true)
		(w["p"] as Panel).gui_input.connect(_slot_input.bind("eq", s))
		(w["p"] as Panel).mouse_entered.connect(_slot_hover.bind("eq", s))
		slot_w["eq:" + s] = w
	stats_label = _mk_label(Vector2(140, 40), 13, win, dark, false)
	stats_label.size = Vector2(250, 220)
	var rl := _mk_label(Vector2(16, 216), 14, win, dark, false)
	rl.text = "Реликвии забега:"
	relic_box = HFlowContainer.new()
	relic_box.position = Vector2(16, 238)
	relic_box.size = Vector2(370, 64)
	relic_box.add_theme_constant_override("h_separation", 3)
	relic_box.add_theme_constant_override("v_separation", 3)
	win.add_child(relic_box)
	var bl := _mk_label(Vector2(400, 20), 14, win, dark, false)
	bl.text = "Рюкзак"
	for i in range(HOTBAR, INV_SIZE):
		var k := i - HOTBAR
		var w2 := _mk_slot(win, Vector2(400 + (k % 6) * 56, 44 + (k / 6) * 56), 52.0, true)
		(w2["p"] as Panel).gui_input.connect(_slot_input.bind("inv", i))
		(w2["p"] as Panel).mouse_entered.connect(_slot_hover.bind("inv", i))
		slot_w["inv:%d" % i] = w2
	var hl := _mk_label(Vector2(400, 216), 14, win, dark, false)
	hl.text = "Хотбар (клавиши 1-6)"
	for i in HOTBAR:
		var w3 := _mk_slot(win, Vector2(400 + i * 56, 238), 52.0, true)
		(w3["p"] as Panel).gui_input.connect(_slot_input.bind("inv", i))
		(w3["p"] as Panel).mouse_entered.connect(_slot_hover.bind("inv", i))
		(w3["hint"] as Label).text = str(i + 1)
		slot_w["inv:%d" % i] = w3
	shop_panel = Control.new()
	shop_panel.position = Vector2(140, 36)
	shop_panel.size = Vector2(250, 180)
	win.add_child(shop_panel)
	var shl := _mk_label(Vector2(0, 0), 14, shop_panel, dark, false)
	shl.text = "Товары торговца (клик — купить):"
	for i in 8:
		var w4 := _mk_slot(shop_panel, Vector2((i % 4) * 58, 24 + (i / 4) * 74), 52.0, true)
		(w4["p"] as Panel).gui_input.connect(_slot_input.bind("shop", i))
		(w4["p"] as Panel).mouse_entered.connect(_slot_hover.bind("shop", i))
		var price := _mk_label(Vector2(0, 52), 12, w4["p"], Color(0.45, 0.3, 0.0), false)
		price.size = Vector2(52, 16)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w4["price"] = price
		shop_slots.append(w4)
	detail_label = _mk_label(Vector2(16, 310), 14, win, dark, false)
	detail_label.size = Vector2(728, 130)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	inv_hint = _mk_label(Vector2(16, 450), 12, win, Color(0.3, 0.3, 0.32), false)
	inv_hint.size = Vector2(728, 34)
	inv_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	held_icon = TextureRect.new()
	held_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	held_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	held_icon.size = Vector2(44, 44)
	held_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inv_root.add_child(held_icon)

func _say(text: String, t := 2.5) -> void:
	banner_text = text
	banner_t = t

# ───────────────────────── ПРЕДМЕТЫ ─────────────────────────

const METALS := [
	{"W": Color(0.78, 0.6, 0.48), "B": Color(0.55, 0.38, 0.28)},
	{"W": Color(0.86, 0.88, 0.92), "B": Color(0.55, 0.58, 0.65)},
	{"W": Color(0.97, 0.98, 1.0), "B": Color(0.72, 0.77, 0.88)},
	{"W": Color(0.85, 1.0, 1.0), "B": Color(0.35, 0.78, 0.95)}]
const ARMOR_TINT := [
	{"W": Color(0.62, 0.46, 0.3), "B": Color(0.45, 0.3, 0.18)},
	{"W": Color(0.86, 0.88, 0.92), "B": Color(0.55, 0.58, 0.65)},
	{"W": Color(0.97, 0.98, 1.0), "B": Color(0.62, 0.68, 0.82)},
	{"W": Color(1.0, 0.92, 0.6), "B": Color(0.85, 0.65, 0.2)}]
const ELEM := {"fire": Color(1.0, 0.45, 0.15), "ice": Color(0.55, 0.92, 1.0), "bolt": Color(1.0, 0.95, 0.35),
	"dark": Color(0.7, 0.35, 1.0), "spark": Color(0.4, 1.0, 0.8), "poison": Color(0.45, 1.0, 0.2),
	"blood": Color(0.85, 0.1, 0.2), "storm": Color(0.6, 0.85, 1.0)}
const ELEM_DESC := {"fire": "огненный шар со взрывом", "ice": "ледяной осколок, замедляет", "bolt": "молния, бьёт соседей",
	"dark": "тёмная сфера, ищет цель", "spark": "веер из трёх искр", "poison": "ядовитый плевок, отравляет",
	"blood": "кровавая игла, лечит тебя", "storm": "шаровая молния, цепь из 4 врагов"}
const ENCH := {"fire": "Пылающий", "ice": "Морозный", "poison": "Ядовитый", "blood": "Кровавый", "bolt": "Грозовой"}

func _adj(word: String, g: String) -> String:
	if g == "m":
		return word
	if g == "p":
		if word.ends_with("ий") or word.ends_with("ый") or word.ends_with("ой"):
			return word.substr(0, word.length() - 2) + ("ие" if word.ends_with("ий") else "ые")
		return word
	var stem := word.substr(0, word.length() - 2)
	if word.ends_with("ий") and not word.ends_with("кий") and not word.ends_with("гий"):
		return stem + ("яя" if g == "f" else "ее")
	return stem + ("ая" if g == "f" else "ое")

func _tier_bonus() -> int:
	return 0

func _roll_rarity(bonus: int) -> int:
	var r := randf() + float(bonus) * 0.14 + float(floor_level - 1) * 0.05 + float(_tier_bonus()) * 0.06 + float(S.get("luck", 0.0))
	if r > 1.08:
		return 3
	if r > 0.9:
		return 2
	if r > 0.6:
		return 1
	return 0

func _power() -> float:
	return 1.0 + 0.16 * float(floor_level - 1)

func _make_weapon(rar: int, kind := "") -> Dictionary:
	var m := _power() + 0.22 * float(rar)
	var w: Array[Dictionary] = [
		{"n": "Кинжал", "g": "m", "icon": "dagger", "type": "melee", "dmg": 5.0, "cd": 0.45, "reach": 2.3, "stam": 7.0, "arc": 0.55},
		{"n": "Рапира", "g": "f", "icon": "sword", "type": "melee", "dmg": 6.0, "cd": 0.5, "reach": 2.9, "stam": 8.0, "arc": 0.75},
		{"n": "Меч", "g": "m", "icon": "sword", "type": "melee", "dmg": 8.0, "cd": 0.72, "reach": 2.7, "stam": 12.0, "arc": 0.45},
		{"n": "Топор", "g": "m", "icon": "axe", "type": "melee", "dmg": 12.0, "cd": 1.0, "reach": 2.6, "stam": 17.0, "arc": 0.35},
		{"n": "Булава", "g": "f", "icon": "mace", "type": "melee", "dmg": 10.0, "cd": 0.88, "reach": 2.5, "stam": 15.0, "arc": 0.45, "stun": 0.5},
		{"n": "Молот", "g": "m", "icon": "hammer", "type": "melee", "dmg": 16.0, "cd": 1.3, "reach": 2.6, "stam": 24.0, "arc": 0.3, "stun": 0.8},
		{"n": "Копьё", "g": "n", "icon": "spear", "type": "melee", "dmg": 9.0, "cd": 0.82, "reach": 3.5, "stam": 13.0, "arc": 0.8},
		{"n": "Короткий лук", "g": "m", "icon": "bow", "type": "bow", "dmg": 6.0, "cd": 0.7, "stam": 6.0, "speed": 26.0},
		{"n": "Длинный лук", "g": "m", "icon": "bow", "type": "bow", "dmg": 10.0, "cd": 1.1, "stam": 10.0, "speed": 34.0, "pierce": 1},
		{"n": "Арбалет", "g": "m", "icon": "crossbow", "type": "bow", "dmg": 15.0, "cd": 1.6, "stam": 8.0, "speed": 42.0, "pierce": 1},
		{"n": "Посох огня", "g": "m", "icon": "staff", "type": "magic", "elem": "fire", "dmg": 10.0, "cd": 1.0, "mana": 12.0, "speed": 15.0},
		{"n": "Посох льда", "g": "m", "icon": "staff", "type": "magic", "elem": "ice", "dmg": 7.0, "cd": 0.6, "mana": 7.0, "speed": 20.0},
		{"n": "Посох молний", "g": "m", "icon": "staff", "type": "magic", "elem": "bolt", "dmg": 9.0, "cd": 0.8, "mana": 10.0, "speed": 40.0},
		{"n": "Жезл тьмы", "g": "m", "icon": "wand", "type": "magic", "elem": "dark", "dmg": 5.0, "cd": 0.38, "mana": 5.0, "speed": 14.0},
		{"n": "Жезл искр", "g": "m", "icon": "wand", "type": "magic", "elem": "spark", "dmg": 3.5, "cd": 0.5, "mana": 6.0, "speed": 22.0},
		{"n": "Сабля", "g": "f", "icon": "sword", "type": "melee", "dmg": 7.0, "cd": 0.55, "reach": 2.7, "stam": 9.0, "arc": 0.4, "tint": Color(0.95, 0.85, 0.5)},
		{"n": "Двуручный меч", "g": "m", "icon": "sword", "type": "melee", "dmg": 14.0, "cd": 1.15, "reach": 3.1, "stam": 20.0, "arc": 0.2, "tint": Color(0.6, 0.6, 0.7)},
		{"n": "Коса", "g": "f", "icon": "axe", "type": "melee", "dmg": 11.0, "cd": 1.05, "reach": 3.2, "stam": 18.0, "arc": 0.05, "tint": Color(0.5, 0.5, 0.55)},
		{"n": "Кистень", "g": "m", "icon": "mace", "type": "melee", "dmg": 12.0, "cd": 0.95, "reach": 2.9, "stam": 16.0, "arc": 0.35, "stun": 0.6, "tint": Color(0.45, 0.45, 0.5)},
		{"n": "Метательные ножи", "g": "p", "icon": "dagger", "type": "bow", "dmg": 4.0, "cd": 0.45, "stam": 5.0, "speed": 24.0, "fan": 3},
		{"n": "Посох яда", "g": "m", "icon": "staff", "type": "magic", "elem": "poison", "dmg": 5.0, "cd": 0.55, "mana": 6.0, "speed": 18.0},
		{"n": "Посох крови", "g": "m", "icon": "staff", "type": "magic", "elem": "blood", "dmg": 7.0, "cd": 0.65, "mana": 8.0, "speed": 26.0},
		{"n": "Посох бури", "g": "m", "icon": "staff", "type": "magic", "elem": "storm", "dmg": 12.0, "cd": 1.3, "mana": 16.0, "speed": 10.0},
		{"n": "Кирка", "g": "f", "icon": "axe", "type": "melee", "dmg": 5.0, "cd": 0.7, "reach": 2.4, "stam": 9.0, "arc": 0.45, "dig": 1, "tint": Color(0.55, 0.5, 0.45)}]
	var t: Dictionary = w[randi() % w.size()]
	if kind != "":
		for c: Dictionary in w:
			if String(c["n"]) == kind:
				t = c
	var it: Dictionary = {"slot": "weapon", "rarity": rar}
	it.merge(t)
	it["dmg"] = snappedf(float(t["dmg"]) * m, 0.1)
	var typ: String = t["type"]
	var mats: Array[String] = ["Ржавый", "Железный", "Стальной", "Мифриловый"]
	if typ == "magic":
		mats = ["Кривой", "Резной", "Рунный", "Древний"]
		var ec: Color = ELEM[t["elem"]]
		it["ov"] = {"O": ec, "L": ec.lightened(0.7)}
	elif String(t["n"]) == "Метательные ножи":
		mats = ["Ржавые", "Железные", "Стальные", "Мифриловые"]
		it["ov"] = (METALS[rar] as Dictionary).duplicate()
	elif typ == "bow":
		mats = ["Простой", "Охотничий", "Эльфийский", "Древний"]
		var woods := [Color(0.55, 0.38, 0.22), Color(0.6, 0.4, 0.2), Color(0.75, 0.75, 0.6), Color(0.9, 0.7, 0.3)]
		it["ov"] = {"H": woods[rar], "W": (woods[rar] as Color).lightened(0.2)}
	else:
		var mt: Dictionary = METALS[rar]
		it["ov"] = mt.duplicate()
		if t.has("tint"):
			it["ov"]["H"] = t["tint"]
		if String(t["n"]) == "Рапира":
			it["ov"]["G"] = Color(0.9, 0.9, 0.95)
	it["name"] = _adj(mats[rar], String(t["g"])) + " " + String(t["n"]).to_lower()
	if String(t["g"]) == "p":
		it["name"] = mats[rar] + " " + String(t["n"]).to_lower()
	_add_affix(it, rar)
	# зачарованный клинок
	if typ == "melee" and rar >= 1 and randf() < 0.18 + 0.12 * float(rar):
		var ek: Array = ENCH.keys()
		var el: String = ek[randi() % ek.size()]
		it["ench"] = el
		it["name"] = _adj(String(ENCH[el]), String(t["g"])) + " " + String(t["n"]).to_lower()
		it["ov"]["W"] = (ELEM[el] as Color).lightened(0.4)
	it["value"] = int(18.0 * m * (1.0 + float(rar) * 1.6))
	return it

func _add_affix(it: Dictionary, rar: int) -> void:
	if rar < 2:
		return
	var extras: Array[String] = ["crit", "hp", "speed", "steal"]
	match extras[randi() % extras.size()]:
		"crit": it["crit"] = float(it.get("crit", 0.0)) + 0.05
		"hp": it["hp"] = float(it.get("hp", 0.0)) + 6.0
		"speed": it["speed_b"] = float(it.get("speed_b", 0.0)) + 0.06
		"steal": it["steal"] = float(it.get("steal", 0.0)) + 0.04

func _make_item(slot: String, bonus := 0) -> Dictionary:
	var rar := _roll_rarity(bonus)
	if slot == "weapon":
		return _make_weapon(rar)
	var m := _power() + 0.22 * float(rar)
	var it: Dictionary = {"slot": slot, "rarity": rar}
	match slot:
		"shield":
			var s: Array[Dictionary] = [
				{"n": "Баклер", "block": 0.6, "angle": 65.0, "smult": 1.0, "slow": 0.8, "armor": 1.0},
				{"n": "Деревянный щит", "block": 0.75, "angle": 80.0, "smult": 1.25, "slow": 0.65, "armor": 1.0},
				{"n": "Железный щит", "block": 0.88, "angle": 85.0, "smult": 1.0, "slow": 0.6, "armor": 2.0},
				{"n": "Башенный щит", "block": 1.0, "angle": 105.0, "smult": 0.8, "slow": 0.45, "armor": 3.0}]
			var ts: Dictionary = s[randi() % s.size()]
			it.merge(ts)
			it["block"] = minf(1.0, float(ts["block"]) + 0.03 * float(rar))
			it["smult"] = float(ts["smult"]) * (1.0 - 0.1 * float(rar))
			it["armor"] = snappedf(float(ts["armor"]) * m, 0.1)
			var sn: String = ts["n"]
			it["name"] = sn if rar == 0 else (["", "Крепкий", "Окованный", "Зачарованный"][rar] + " " + sn.to_lower())
			_shield_look(it)
		"head", "body", "feet":
			var opts: Dictionary = {
				"head": [{"n": "Капюшон", "g": "m", "armor": 1.0}, {"n": "Шлем", "g": "m", "armor": 2.5}, {"n": "Шапель", "g": "f", "armor": 2.0, "crit": 0.03}],
				"body": [{"n": "Стёганка", "g": "f", "armor": 2.5}, {"n": "Кольчуга", "g": "f", "armor": 4.5}, {"n": "Латы", "g": "p", "armor": 7.0, "speed_b": -0.06}],
				"feet": [{"n": "Сапоги", "g": "p", "armor": 1.0, "speed_b": 0.04}, {"n": "Поножи", "g": "p", "armor": 2.5}, {"n": "Сапоги-скороходы", "g": "p", "armor": 0.5, "speed_b": 0.12}]}
			var arr: Array = opts[slot]
			var ta: Dictionary = arr[randi() % arr.size()]
			it.merge(ta)
			it["armor"] = snappedf(float(ta["armor"]) * m, 0.1)
			var adjs: Array[String] = ["Потёртый", "Крепкий", "Добротный", "Королевский"]
			it["name"] = _adj(adjs[rar], String(ta["g"])) + " " + String(ta["n"]).to_lower()
			it["icon"] = {"head": "helmet", "body": "chest", "feet": "boots"}[slot]
			it["ov"] = (ARMOR_TINT[rar] as Dictionary).duplicate()
			if slot == "feet":
				it["ov"] = {"W": (ARMOR_TINT[rar]["W"] as Color), "B": (ARMOR_TINT[rar]["B"] as Color), "G": (ARMOR_TINT[rar]["B"] as Color).darkened(0.4)}
		"ring":
			var rr: Array[Dictionary] = [{"n": "Кольцо силы", "dmgp": 0.1, "c": Color(0.95, 0.3, 0.3)}, {"n": "Кольцо жизни", "hp": 8.0, "c": Color(0.3, 0.95, 0.4)}, {"n": "Кольцо точности", "crit": 0.07, "c": Color(0.4, 0.7, 1.0)}]
			var tr: Dictionary = rr[randi() % rr.size()]
			it.merge(tr)
			for k: String in ["dmgp", "hp", "crit"]:
				if it.has(k):
					it[k] = snappedf(float(it[k]) * m, 0.01)
			it["name"] = String(tr["n"]) + (" +%d" % rar if rar > 0 else "")
			it["icon"] = "ring"
			it["ov"] = {"R": tr["c"]}
			it.erase("c")
		"amulet":
			var aa: Array[Dictionary] = [{"n": "Амулет мага", "mana_b": 25.0, "c": Color(0.4, 0.5, 1.0)}, {"n": "Амулет стойкости", "sregen": 5.0, "c": Color(1.0, 0.8, 0.3)}, {"n": "Клык вампира", "steal": 0.06, "c": Color(0.85, 0.1, 0.2)}]
			var tam: Dictionary = aa[randi() % aa.size()]
			it.merge(tam)
			for k2: String in ["mana_b", "sregen", "steal"]:
				if it.has(k2):
					it[k2] = snappedf(float(it[k2]) * m, 0.01)
			it["name"] = String(tam["n"]) + (" +%d" % rar if rar > 0 else "")
			it["icon"] = "amulet"
			it["ov"] = {"R": tam["c"]}
			it.erase("c")
	_add_affix(it, rar)
	it.erase("n")
	it.erase("g")
	it["value"] = int(18.0 * m * (1.0 + float(rar) * 1.6))
	return it

func _shield_look(it: Dictionary) -> void:
	var b := float(it["block"])
	it["icon"] = "shield"
	if b < 0.7:
		it["ov"] = {"B": Color(0.55, 0.58, 0.65), "W": Color(0.4, 0.42, 0.48), "G": Color(0.8, 0.8, 0.85)}
	elif b < 0.8:
		it["ov"] = {"B": Color(0.55, 0.36, 0.2), "W": Color(0.4, 0.4, 0.45), "G": Color(0.45, 0.3, 0.16)}
	elif b < 0.95:
		it["ov"] = {"B": Color(0.6, 0.62, 0.7), "W": Color(0.35, 0.36, 0.42), "G": Color(0.85, 0.7, 0.3)}
	else:
		it["ov"] = {"B": Color(0.55, 0.15, 0.2), "W": Color(0.85, 0.7, 0.3), "G": Color(0.95, 0.85, 0.5)}

func _make_heal(n := 1) -> Dictionary:
	return {"slot": "heal", "name": "Зелье лечения", "rarity": 0, "count": n, "icon": "potion", "ov": {}, "value": 16}

func _make_potion() -> Dictionary:
	var pc := randi() % POTION_COLORS.size()
	var col: Color = POTION_COLORS[pc][1]
	return {"slot": "potion", "pc": pc, "rarity": 1, "count": 1, "icon": "potion", "ov": {"L": col}, "value": 20}

func _potion_name(it: Dictionary) -> String:
	var pc: int = it["pc"]
	var cname: String = POTION_COLORS[pc][0]
	if identified.has(pc):
		return "%s (%s)" % [POTION_FX[potion_map[pc]][0], cname]
	return "Мутное %s зелье" % cname

func _iname(it: Dictionary) -> String:
	if String(it.get("slot", "")) == "potion":
		return _potion_name(it)
	return String(it.get("name", "?"))

func _random_slot() -> String:
	var pool: Array[String] = ["weapon", "weapon", "weapon", "shield", "head", "body", "body", "feet", "ring", "amulet"]
	return pool[randi() % pool.size()]

func _item_desc(it: Dictionary) -> String:
	if it.is_empty():
		return ""
	var slot: String = it["slot"]
	if slot == "relic":
		return "Реликвия: %s — %s\nЦена %d зол." % [RELICS[it["id"]][0], RELICS[it["id"]][1], int(it["value"])]
	if slot == "heal":
		return "Зелье лечения ×%d — восстанавливает 45%% здоровья. Пить: Q, правый клик или цифра в хотбаре." % int(it["count"])
	if slot == "potion":
		var pc: int = it["pc"]
		if identified.has(pc):
			return "%s ×%d — %s." % [_potion_name(it), int(it["count"]), POTION_FX[potion_map[pc]][1]]
		return "%s ×%d — неизвестно, что будет. Выпей и узнаешь (правый клик или цифра в хотбаре)." % [_potion_name(it), int(it["count"])]
	var lines: Array[String] = []
	lines.append("%s  (%s, %s)" % [it["name"], SLOT_NAMES[slot], RARITY_NAMES[int(it["rarity"])]])
	if it.has("dmg"):
		var typ: String = it.get("type", "melee")
		var tname := "ближний бой"
		if typ == "magic":
			tname = "магия: %s, мана %d" % [ELEM_DESC[it["elem"]], int(it["mana"])]
		elif typ == "bow":
			tname = "стрельба, выносливость %d" % int(it["stam"])
		lines.append("Урон %.1f | Перезарядка %.2f с | %s" % [float(it["dmg"]), float(it["cd"]), tname])
		if it.has("reach"):
			lines.append("Дальность %.1f м | Выносливость за удар %d" % [float(it["reach"]), int(it["stam"])])
		if it.has("stun"):
			lines.append("Оглушает врагов")
		if it.has("pierce"):
			lines.append("Пробивает врагов насквозь")
		if it.has("fan"):
			lines.append("Веер из %d снарядов" % int(it["fan"]))
		if it.has("ench"):
			lines.append("Зачарование: %s" % String(ENCH[it["ench"]]).to_lower())
	if it.has("block"):
		lines.append("Блок %d%% урона | Угол %d° | Расход выносливости x%.2f" % [int(float(it["block"]) * 100.0), int(it["angle"]), float(it["smult"])])
	if it.has("armor"):
		lines.append("Броня +%.1f" % float(it["armor"]))
	if it.has("hp"):
		lines.append("Здоровье +%d" % int(it["hp"]))
	if it.has("dmgp"):
		lines.append("Урон +%d%%" % int(float(it["dmgp"]) * 100.0))
	if it.has("crit"):
		lines.append("Шанс крита +%d%%" % int(round(float(it["crit"]) * 100.0)))
	if it.has("speed_b"):
		lines.append("Скорость %+d%%" % int(round(float(it["speed_b"]) * 100.0)))
	if it.has("mana_b"):
		lines.append("Мана +%d" % int(it["mana_b"]))
	if it.has("sregen"):
		lines.append("Восст. выносливости +%d/с" % int(it["sregen"]))
	if it.has("steal"):
		lines.append("Вампиризм %d%%" % int(round(float(it["steal"]) * 100.0)))
	lines.append("Цена %d зол." % int(it["value"]))
	return "\n".join(lines)

func _recalc() -> void:
	armor = 0.0
	dmg_bonus = float(S.get("dmg", 0.0))
	crit = 0.03 + float(S.get("crit", 0.0))
	speed_bonus = float(S.get("spd", 0.0))
	lifesteal = float(S.get("steal", 0.0))
	stam_regen_bonus = float(S.get("sregen", 0.0))
	var hp_b := float(S.get("hp", 0.0))
	var mana_b := float(S.get("mana", 0.0))
	for s: String in EQ_SLOTS:
		var it: Dictionary = equip.get(s, {})
		if it.is_empty():
			continue
		armor += float(it.get("armor", 0.0))
		hp_b += float(it.get("hp", 0.0))
		dmg_bonus += float(it.get("dmgp", 0.0))
		crit += float(it.get("crit", 0.0))
		speed_bonus += float(it.get("speed_b", 0.0))
		lifesteal += float(it.get("steal", 0.0))
		stam_regen_bonus += float(it.get("sregen", 0.0))
		mana_b += float(it.get("mana_b", 0.0))
	var w := _weapon()
	crit += float(w.get("crit", 0.0))
	lifesteal += float(w.get("steal", 0.0))
	hp_b += float(w.get("hp", 0.0))
	speed_bonus += float(w.get("speed_b", 0.0))
	if timed.has("speed"):
		speed_bonus += 0.4
	if timed.has("strength"):
		dmg_bonus += 0.5
	if timed.has("stone"):
		armor += 12.0
	armor += float(S.get("armor", 0.0))
	if timed.has("berserk"):
		dmg_bonus += 1.0
	dmg_bonus += float(S.get("trophy", 0)) * 0.01
	max_hp = (BASE_HP + float(level - 1) * 5.0 + hp_b) * float(S.get("hpmul", 1.0))
	player_hp = minf(player_hp, max_hp)
	max_mana = BASE_MANA + float(level - 1) * 3.0 + mana_b
	mana = minf(mana, max_mana)

func _weapon() -> Dictionary:
	if inv.size() > hot_sel:
		var it: Dictionary = inv[hot_sel]
		if not it.is_empty() and String(it["slot"]) == "weapon":
			return it
	return {"name": "Кулаки", "slot": "weapon", "type": "melee", "dmg": 3.0, "cd": 0.5, "reach": 2.0, "stam": 5.0, "arc": 0.5, "rarity": 0}

func _shield() -> Dictionary:
	return equip.get("shield", {})

# ───────────────────────── РЕЛИКВИИ И ЗЕЛЬЯ ─────────────────────────

func _apply_relic(id: String) -> void:
	relics.append(id)
	match id:
		"horn": S["dmg"] = float(S["dmg"]) + 0.25
		"coffee": S["spd"] = float(S["spd"]) + 0.15
		"metronome": S["rate"] = float(S["rate"]) + 0.2
		"mushroom":
			S["hp"] = float(S["hp"]) + 10.0
			_recalc()
			player_hp = minf(max_hp, player_hp + 10.0)
		"needle": S["pierce"] = int(S["pierce"]) + 1
		"rubber": S["bounce"] = int(S["bounce"]) + 2
		"lens": S["homing"] = float(S["homing"]) + 4.0
		"fire": S["burn"] = true
		"ice": S["chill"] = true
		"bomb": S["bomb"] = true
		"triple": S["pel"] = int(S["pel"]) + 2
		"fang": S["steal"] = float(S["steal"]) + 0.08
		"orbs": S["orbs"] = int(S["orbs"]) + 1
		"eye": S["crit"] = float(S["crit"]) + 0.15
		"giant":
			S["big"] = float(S["big"]) + 0.6
			S["dmg"] = float(S["dmg"]) + 0.1
		"chalice":
			S["mana"] = float(S["mana"]) + 30.0
			S["mregen"] = float(S["mregen"]) + 1.0
		"rage": S["rage"] = true
		"clover": S["luck"] = float(S["luck"]) + 0.12
		"feather": S["feather"] = true
		"grimoire": S["grimoire"] = true
		"heart2": S["revive"] = int(S["revive"]) + 1
		"whisper": S["whisper"] = true
		"coin": S["goldm"] = float(S["goldm"]) + 0.5
		"thorns": S["thorns"] = float(S.get("thorns", 0.0)) + 5.0
		"contract":
			S["dmg"] = float(S["dmg"]) + 0.4
			S["hpmul"] = float(S.get("hpmul", 1.0)) * 0.8
		"magnet": S["magnet"] = true
		"hourglass": S["eslow"] = float(S.get("eslow", 0.0)) + 0.15
		"storm": S["storm"] = true
		"venom": S["venom"] = true
		"double": S["double"] = float(S.get("double", 0.0)) + 0.25
		"spirit": S["spirit"] = true
		"crystal": S["crystal"] = float(S.get("crystal", 0.0)) + 2.0
		"tmap":
			S["tmap"] = true
			for it: Dictionary in interacts:
				var c: Vector2i = _cell_of(it["pos"])
				explored[_idx(c.x, c.y)] = 1
		"greed":
			S["goldm"] = float(S["goldm"]) + 1.0
			S["ehp"] = float(S.get("ehp", 0.0)) + 0.25
		"glass":
			S["dmg"] = float(S["dmg"]) + 0.8
			S["hpmul"] = float(S.get("hpmul", 1.0)) * 0.5
		"bloodbath": S["bloodbath"] = true
		"trophy": S["trophy_on"] = true
		"bigheart":
			S["hp"] = float(S["hp"]) + 25.0
			_recalc()
			player_hp = minf(max_hp, player_hp + 25.0)
		"sharp": S["melee"] = float(S.get("melee", 0.0)) + 0.3
		"quiver":
			S["quiver"] = true
			S["pierce"] = int(S["pierce"]) + 1
		"chaos":
			var txt: Array[String] = []
			for k in range(2):
				match randi() % 5:
					0:
						var d := randf_range(-0.2, 0.4)
						S["dmg"] = float(S["dmg"]) + d
						txt.append("урон %+d%%" % int(d * 100.0))
					1:
						var sp := randf_range(-0.1, 0.2)
						S["spd"] = float(S["spd"]) + sp
						txt.append("скорость %+d%%" % int(sp * 100.0))
					2:
						var h := randf_range(-8.0, 16.0)
						S["hp"] = float(S["hp"]) + h
						txt.append("здоровье %+d" % int(h))
					3:
						S["crit"] = float(S["crit"]) + 0.1
						txt.append("крит +10%")
					_:
						S["pel"] = int(S["pel"]) + 1
						txt.append("+1 снаряд")
			_say("Кубик хаоса: " + ", ".join(txt), 3.5)
	_recalc()

func _roll_relic() -> String:
	var pool: Array[String] = []
	for id: String in RELICS.keys():
		if not relics.has(id) or id == "chaos":
			pool.append(id)
	if pool.is_empty():
		return "chaos"
	return pool[randi() % pool.size()]

func _drink(it: Dictionary) -> void:
	var slot: String = it["slot"]
	if slot == "heal":
		if player_hp >= max_hp:
			_say("Здоровье и так полное", 1.0)
			return
		player_hp = minf(max_hp, player_hp + max_hp * 0.45)
		_burst(player.global_position + _look_flat(), Color(1.0, 0.3, 0.4), 10, 2.0)
	elif slot == "potion":
		var pc: int = it["pc"]
		var eff: String = potion_map[pc]
		var first := not identified.has(pc)
		identified[pc] = true
		_potion_effect(eff)
		var nm: String = POTION_FX[eff][0]
		_say(("Это было: %s!\n%s" if first else "%s\n%s") % [nm, POTION_FX[eff][1]], 3.0)
	else:
		return
	it["count"] = int(it["count"]) - 1
	if int(it["count"]) <= 0:
		for i in inv.size():
			if is_same(inv[i], it):
				inv[i] = {}
	_recalc()

func _potion_effect(eff: String) -> void:
	var pp := player.global_position
	match eff:
		"heal_big": player_hp = max_hp
		"poison": timed["poison"] = 6.0
		"speed": timed["speed"] = 20.0
		"strength": timed["strength"] = 20.0
		"stone": timed["stone"] = 20.0
		"invis":
			timed["invis"] = 15.0
			for e: Dictionary in enemies:
				e["aggro"] = false
		"confuse": timed["confuse"] = 10.0
		"blind": timed["blind"] = 12.0
		"xp": _gain_xp(_xp_need() - xp)
		"gold":
			for k in range(8):
				_drop_gold(pp + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), randi_range(2, 6) * floor_level)
		"fire":
			_burst(pp, Color(1.0, 0.5, 0.15), 30, 8.0)
			for e: Dictionary in enemies.duplicate():
				var en: Node3D = e["node"]
				if en.global_position.distance_to(pp) < 6.0:
					_hit_enemy(e, 15.0 * _power(), en.global_position - pp, 8.0)
					e["burn_t"] = 4.0
		"summon":
			for k in range(3):
				var c := _cell_of(pp) + Vector2i(randi_range(-3, 3), randi_range(-3, 3))
				if _walk(c):
					_spawn_enemy(_cc(c), ["rat", "spider", "skeleton"][randi() % 3])
					enemies[enemies.size() - 1]["aggro"] = true
		"teleport":
			for t in range(200):
				var c2 := Vector2i(randi_range(1, MAP_W - 2), randi_range(1, MAP_H - 2))
				if _walk(c2) and _wall_neighbors(c2) == 0:
					var p2 := _cc(c2)
					player.position = Vector3(p2.x, 1.0, p2.z)
					break
		"map":
			for i in explored.size():
				if grid[i] != ROCK:
					explored[i] = 1
		"mana":
			mana = max_mana
			timed["mana"] = 20.0
		"regen": timed["regen"] = 12.0
		"berserk": timed["berserk"] = 12.0
		"slowtime": timed["slowtime"] = 10.0
		"maxhp":
			S["hp"] = float(S["hp"]) + 5.0
			_recalc()
			player_hp += 5.0
		"curse":
			var lost := mini(int(sv["gold"]), 20 + floor_level * 5)
			sv["gold"] = int(sv["gold"]) - lost
			run_gold -= lost
			_popup(pp + _look_flat() * 1.5 + Vector3(0, 0.8, 0), "−%d зол." % lost, Color(0.7, 0.5, 0.2))

# ───────────────────────── ИНВЕНТАРЬ (как в Minecraft) ─────────────────────────

func _stackable(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	var sa: String = a["slot"]
	if sa != String(b["slot"]):
		return false
	if sa == "heal":
		return true
	if sa == "potion":
		return int(a["pc"]) == int(b["pc"])
	return false

func _add_to_inv(it: Dictionary) -> bool:
	for i in INV_SIZE:
		if _stackable(inv[i], it) and int(inv[i]["count"]) + int(it["count"]) <= 9:
			inv[i]["count"] = int(inv[i]["count"]) + int(it["count"])
			return true
	var slot: String = it["slot"]
	var order: Array[int] = []
	if slot == "weapon" or slot == "heal" or slot == "potion":
		for i in INV_SIZE:
			order.append(i)
	else:
		for i in range(HOTBAR, INV_SIZE):
			order.append(i)
		for i in HOTBAR:
			order.append(i)
	for i: int in order:
		if inv[i].is_empty():
			inv[i] = it
			return true
	return false

func _get_slot(kind: String, key: Variant) -> Dictionary:
	match kind:
		"inv": return inv[int(key)]
		"eq": return equip.get(String(key), {})
		"shop":
			var k := int(key)
			return shop_offers[k] if k < shop_offers.size() else {}
	return {}

func _set_slot(kind: String, key: Variant, it: Dictionary) -> void:
	if kind == "inv":
		inv[int(key)] = it
	elif kind == "eq":
		if it.is_empty():
			equip.erase(String(key))
		else:
			equip[String(key)] = it

func _accepts(kind: String, key: Variant, it: Dictionary) -> bool:
	if kind == "inv":
		return true
	if kind == "eq":
		return String(it["slot"]) == String(key)
	return false

func _open_inv(shop: bool) -> void:
	scr = "shop" if shop else "inv"
	inv_root.visible = true
	blocking = false
	held = {}
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	detail_label.text = "Наведи на предмет, чтобы увидеть характеристики."
	_refresh_inv()

func _close_inv() -> void:
	if not held.is_empty():
		if not _add_to_inv(held):
			_drop_item(player.global_position + _look_flat(), held, true)
		held = {}
	inv_root.visible = false
	_recalc()
	scr = "play"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _fill_slot(w: Dictionary, it: Dictionary, sel := false) -> void:
	var ic: TextureRect = w["ic"]
	var lb: Label = w["lb"]
	ic.texture = _item_tex(it)
	lb.text = str(int(it["count"])) if (not it.is_empty() and it.has("count") and int(it["count"]) > 1) else ""
	var p: Panel = w["p"]
	var st := _slot_style(sel)
	if not it.is_empty() and int(it.get("rarity", 0)) >= 1 and not sel:
		st.border_color = (RARITY_COLORS[int(it["rarity"])] as Color).darkened(0.25)
	p.add_theme_stylebox_override("panel", st)

func _refresh_inv() -> void:
	var win: Panel = inv_root.get_node("win")
	var vp := get_viewport().get_visible_rect().size
	win.position = ((vp - win.size) * 0.5).floor()
	var shop := scr == "shop"
	inv_title.text = ("Торговец  ·  золото: %d" % int(sv["gold"])) if shop else "Персонаж и инвентарь  ·  золото: %d" % int(sv["gold"])
	for s: String in EQ_SLOTS:
		var w: Dictionary = slot_w["eq:" + s]
		var it: Dictionary = equip.get(s, {})
		_fill_slot(w, it)
		(w["hint"] as Label).text = "" if not it.is_empty() else SLOT_NAMES[s]
	for i in INV_SIZE:
		_fill_slot(slot_w["inv:%d" % i], inv[i], i == hot_sel)
	stats_label.visible = not shop
	shop_panel.visible = shop
	if shop:
		for i in shop_slots.size():
			var o: Dictionary = shop_offers[i] if i < shop_offers.size() else {}
			_fill_slot(shop_slots[i], o)
			(shop_slots[i]["price"] as Label).text = ("%d з." % int(o["value"])) if not o.is_empty() else ""
	var w := _weapon()
	stats_label.text = "%s\nУровень %d  (опыт %d/%d)\nЗдоровье %d/%d · Мана %d/%d\nБроня %.1f (−%d%% урона)\nОружие: %s\nУрон %.1f  (+%d%%)\nКрит %d%% · Скорость %+d%%\nВампиризм %d%%\nЭтаж %d/%d · Убито %d" % [
		biome["name"], level, xp, _xp_need(), int(player_hp), int(max_hp), int(mana), int(max_mana),
		armor, int(100.0 - 1000.0 / (10.0 + armor)), _iname(w), float(w["dmg"]), int(dmg_bonus * 100.0),
		int(round(crit * 100.0)), int(round(speed_bonus * 100.0)), int(round(lifesteal * 100.0)), floor_level, LAST_FLOOR, kills]
	for c in relic_box.get_children():
		c.queue_free()
	for id: String in relics:
		var tr := TextureRect.new()
		tr.texture = _relic_tex(id)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.custom_minimum_size = Vector2(30, 30)
		tr.tooltip_text = "%s — %s" % [RELICS[id][0], RELICS[id][1]]
		tr.mouse_entered.connect(func() -> void: detail_label.text = "Реликвия: %s — %s" % [RELICS[id][0], RELICS[id][1]])
		relic_box.add_child(tr)
	if shop:
		inv_hint.text = "Клик по товару — купить. ПКМ по своей вещи — продать за полцены. Tab/Esc — закрыть."
	else:
		inv_hint.text = "ЛКМ — взять/положить/поменять (как в Minecraft). Shift+ЛКМ — быстро переложить. ПКМ — надеть/снять или выпить. Вынести предмет за окно — выбросить. Tab/Esc — закрыть."
	held_icon.texture = _item_tex(held)
	held_icon.visible = not held.is_empty()

func _slot_hover(kind: String, key: Variant) -> void:
	var it := _get_slot(kind, key)
	if it.is_empty():
		detail_label.text = SLOT_NAMES.get(String(key), "Пустая ячейка") if kind == "eq" else "Пустая ячейка"
		return
	var t := _item_desc(it)
	if kind == "shop" and String(it.get("slot", "")) == "relic":
		t = "Реликвия: %s — %s\nЦена %d зол." % [RELICS[it["id"]][0], RELICS[it["id"]][1], int(it["value"])]
	if kind != "eq" and EQ_SLOTS.has(String(it.get("slot", ""))):
		var cur: Dictionary = equip.get(String(it["slot"]), {})
		if not cur.is_empty():
			t += "\nСейчас надето: " + _item_desc(cur).replace("\n", " · ")
	detail_label.text = t

func _slot_input(ev: InputEvent, kind: String, key: Variant) -> void:
	if not (ev is InputEventMouseButton) or not (ev as InputEventMouseButton).pressed:
		return
	var mb := ev as InputEventMouseButton
	if kind == "shop":
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_buy(int(key))
		_refresh_inv()
		return
	var cur := _get_slot(kind, key)
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if held.is_empty():
			if cur.is_empty():
				return
			if mb.shift_pressed:
				_quick_move(kind, key, cur)
			else:
				held = cur
				_set_slot(kind, key, {})
		else:
			if not _accepts(kind, key, held):
				detail_label.text = "Сюда это не надеть."
				return
			if cur.is_empty():
				_set_slot(kind, key, held)
				held = {}
			elif _stackable(cur, held) and int(cur["count"]) + int(held["count"]) <= 9:
				cur["count"] = int(cur["count"]) + int(held["count"])
				held = {}
			else:
				_set_slot(kind, key, held)
				held = cur
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		if cur.is_empty():
			return
		var slot: String = cur["slot"]
		if scr == "shop" and kind == "inv":
			var price := int(cur["value"]) / 2
			sv["gold"] = int(sv["gold"]) + price
			if cur.has("count") and int(cur["count"]) > 1:
				cur["count"] = int(cur["count"]) - 1
			else:
				_set_slot(kind, key, {})
			detail_label.text = "Продано за %d зол." % price
		elif slot == "heal" or slot == "potion":
			_drink(cur)
		elif kind == "eq":
			if _add_to_inv(cur):
				equip.erase(String(key))
		else:
			_quick_move(kind, key, cur)
	_recalc()
	_refresh_inv()

func _quick_move(kind: String, key: Variant, cur: Dictionary) -> void:
	var slot: String = cur["slot"]
	if kind == "eq":
		if _add_to_inv(cur):
			equip.erase(String(key))
		return
	if EQ_SLOTS.has(slot):
		var old: Dictionary = equip.get(slot, {})
		equip[slot] = cur
		inv[int(key)] = old
		return
	var i := int(key)
	var rng: Array = range(HOTBAR, INV_SIZE) if i < HOTBAR else range(HOTBAR)
	for j: int in rng:
		if inv[j].is_empty():
			inv[j] = cur
			inv[i] = {}
			return

func _inv_bg_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		held_icon.position = (ev as InputEventMouseMotion).position - Vector2(22, 22)
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and not held.is_empty():
		var win: Panel = inv_root.get_node("win")
		if not Rect2(win.position, win.size).has_point((ev as InputEventMouseButton).position):
			_drop_item(player.global_position + _look_flat() * 1.2, held, true)
			detail_label.text = "Выброшено: %s" % _iname(held)
			held = {}
			_refresh_inv()

func _buy(i: int) -> void:
	if i >= shop_offers.size():
		return
	var o: Dictionary = shop_offers[i]
	var price: int = o["value"]
	if int(sv["gold"]) < price:
		detail_label.text = "Не хватает золота (нужно %d)." % price
		return
	if String(o["slot"]) == "relic":
		sv["gold"] = int(sv["gold"]) - price
		_apply_relic(String(o["id"]))
		shop_offers.remove_at(i)
		detail_label.text = "Куплено: %s — %s" % [RELICS[o["id"]][0], RELICS[o["id"]][1]]
		return
	var it := o.duplicate(true)
	if it.has("count"):
		it["count"] = 1
	if not _add_to_inv(it):
		detail_label.text = "Инвентарь полон."
		return
	sv["gold"] = int(sv["gold"]) - price
	if not o.has("count"):
		shop_offers.remove_at(i)
	detail_label.text = "Куплено: %s" % _iname(it)

# ───────────────────────── ЗАБЕГ ─────────────────────────

func _new_run(c: int) -> void:
	cls = c
	var cid: String = CLASSES[c]["id"]
	floor_level = 1
	kills = 0
	run_gold = 0
	level = 1
	xp = 0
	hot_sel = 0
	relics.clear()
	timed.clear()
	iframes = 0.0
	attack_cd = 0.0
	swing_t = 0.0
	swing_pending = false
	blocking = false
	guard_break = 0.0
	knock = Vector3.ZERO
	big_map = false
	spirit_t = 0.0
	identified.clear()
	held = {}
	S = {"dmg": 0.0, "rate": 1.0, "spd": 0.0, "pierce": 0, "bounce": 0, "homing": 0.0, "burn": false, "chill": false,
		"bomb": false, "pel": 0, "crit": 0.0, "steal": 0.0, "orbs": 0, "mana": 0.0, "mregen": 0.0, "rage": false, "luck": 0.0,
		"feather": false, "grimoire": false, "revive": 0, "whisper": false, "goldm": 1.0, "hp": 0.0, "big": 1.0, "sregen": 0.0,
		"map": false, "armor": 0.0, "hpmul": 1.0, "melee": 0.0, "trophy": 0, "shop": 1.0}
	# каждый забег 15 цветов зелий получают 15 случайных эффектов из 20
	var effs: Array = POTION_FX.keys()
	effs.shuffle()
	potion_map.clear()
	for i in POTION_COLORS.size():
		potion_map[i] = effs[i]
	inv.clear()
	for i in INV_SIZE:
		inv.append({})
	equip.clear()
	var pk: Dictionary = sv["perks"]
	var sh_lvl := 1 if pk.has("shield") else 0
	match cid:
		"warrior":
			var sw := _make_weapon(0, "Меч")
			sw["name"] = "Солдатский меч"
			inv[0] = sw
			sh_lvl += 1
			S["hp"] = 10.0
			S["armor"] = 1.0
		"ranger":
			inv[0] = _make_weapon(0, "Короткий лук")
			inv[1] = _make_weapon(0, "Кинжал")
			S["spd"] = 0.12
			S["sregen"] = 5.0
		"mage":
			inv[0] = _make_weapon(0, "Посох льда")
			inv[1] = _make_weapon(0, "Жезл искр")
			S["mana"] = 30.0
			S["mregen"] = 1.0
			S["hp"] = -6.0
		"rogue":
			inv[0] = _make_weapon(0, "Кинжал")
			inv[1] = _make_weapon(0, "Метательные ножи")
			S["crit"] = 0.12
			S["goldm"] = 1.25
			sh_lvl = -1
	if sh_lvl >= 0:
		var shs := [{"slot": "shield", "rarity": 0, "name": "Деревянный щит", "block": 0.75, "angle": 80.0, "smult": 1.25, "slow": 0.65, "armor": 1.0, "value": 10},
			{"slot": "shield", "rarity": 1, "name": "Железный щит", "block": 0.88, "angle": 85.0, "smult": 1.0, "slow": 0.6, "armor": 2.0, "value": 30},
			{"slot": "shield", "rarity": 2, "name": "Стальной щит", "block": 0.94, "angle": 95.0, "smult": 0.85, "slow": 0.62, "armor": 3.0, "value": 60}]
		var sh: Dictionary = shs[mini(sh_lvl, 2)]
		_shield_look(sh)
		equip["shield"] = sh
	equip["body"] = {"slot": "body", "rarity": 0, "name": "Потёртая стёганка", "armor": 2.0, "value": 8, "icon": "chest", "ov": (ARMOR_TINT[0] as Dictionary).duplicate()}
	var heals := 1 + (1 if pk.has("potion") else 0) + (1 if pk.has("potion2") else 0)
	inv[2] = _make_heal(heals)
	if pk.has("hp"):
		S["hp"] = float(S["hp"]) + 10.0
	if pk.has("hp2"):
		S["hp"] = float(S["hp"]) + 15.0
	if pk.has("mana"):
		S["mana"] = float(S["mana"]) + 20.0
	if pk.has("gold"):
		S["goldm"] = float(S["goldm"]) + 0.25
	if pk.has("dmg"):
		S["dmg"] = float(S["dmg"]) + 0.15
	if pk.has("dmg2"):
		S["dmg"] = float(S["dmg"]) + 0.15
	if pk.has("map"):
		S["map"] = true
	if pk.has("spd"):
		S["spd"] = float(S["spd"]) + 0.08
	if pk.has("dash"):
		S["sregen"] = float(S["sregen"]) + STAMINA_REGEN * 0.3
	if pk.has("luck"):
		S["luck"] = float(S["luck"]) + 0.08
	if pk.has("armor"):
		S["armor"] = float(S["armor"]) + 2.0
	if pk.has("merchant"):
		S["shop"] = 0.8
	var drink := _apply_drink()
	# у каждого героя есть кирка: копать породу, руду и короткие пути
	for ki in range(3, INV_SIZE):
		if inv[ki].is_empty():
			var pick := _make_weapon(0, "Кирка")
			pick["name"] = "Старая кирка"
			inv[ki] = pick
			break
	_recalc()
	player_hp = max_hp
	mana = max_mana
	stamina = MAX_STAMINA
	sv["runs"] = int(sv.get("runs", 0)) + 1
	_save()
	_set_scr("play")
	_build_floor()
	if pk.has("relic"):
		_apply_relic(_roll_relic())
	if drink == "mystery":
		if randf() < 0.65:
			_apply_relic(_roll_relic())
		else:
			timed["confuse"] = 25.0
			_recalc()
			_say("Мутное варево ударило в голову... Похмелье!", 3.0)
			return
	_say("%s · этаж 1/%d\nИщи люк вниз. Бей бочки — в них золото. Алтари хранят реликвии." % [biome["name"], LAST_FLOOR], 6.0)

func _is_boss_floor() -> bool:
	return floor_level % 2 == 0

func _next_floor() -> void:
	floor_level += 1
	if floor_level > int(sv.get("best", 0)):
		sv["best"] = floor_level
	_build_floor()
	var bn: String = biome["name"]
	if _is_boss_floor():
		_say("%s · этаж %d/%d\nЗдесь логово: %s. Люк откроется после победы." % [bn, floor_level, LAST_FLOOR, _boss_name(String(biome["boss"]))], 5.0)
	elif floor_level % 2 == 1:
		_say("Новый биом: %s\nэтаж %d/%d" % [bn, floor_level, LAST_FLOOR], 5.0)
	else:
		_say("%s · этаж %d/%d" % [bn, floor_level, LAST_FLOOR], 4.0)

func _end_run(won: bool) -> void:
	if scr != "play" and scr != "pause" and scr != "inv" and scr != "shop":
		return
	inv_root.visible = false
	end_won = won
	sv["kills"] = int(sv.get("kills", 0)) + kills
	if floor_level > int(sv.get("best", 0)):
		sv["best"] = floor_level
	if won:
		sv["wins"] = int(sv.get("wins", 0)) + 1
	end_stats = "Класс: %s · %s, этаж %d/%d\nУровень %d · убито врагов %d · золото +%d · реликвий %d" % [
		CLASSES[cls]["name"], biome["name"], floor_level, LAST_FLOOR, level, kills, maxi(0, run_gold), relics.size()]
	_save()
	_clear_world()
	_set_scr("end")
	sv["last_end"] = "win" if won else "lose"
	_save()
	_set_menu(["В таверну «Последний огонёк»", "Сразу в новый забег", "Главное меню"], ["tavern", "again", "title"])

func _make_theme() -> Dictionary:
	var b: Dictionary = BIOMES[clampi((floor_level - 1) / 2, 0, BIOMES.size() - 1)]
	biome = b
	var wall: Color = b["wall"]
	var fl: Color = b["floor"]
	var depth := float((floor_level - 1) % 2) * 0.08
	return {"wall": wall.darkened(depth), "floor": fl.darkened(depth), "cave": wall.lerp(Color(0.35, 0.32, 0.3), 0.35).darkened(depth),
		"light": b["light"], "fog": b["fog"], "glow": b["glow"], "pit": b["pit"], "pn": b["pn"]}

# ───────────────────────── ПОСТРОЕНИЕ ЭТАЖА ─────────────────────────

func _clear_world() -> void:
	for c in world_root.get_children():
		c.queue_free()
	for o in orb_nodes:
		o.queue_free()
	orb_nodes.clear()
	enemies.clear()
	projectiles.clear()
	pickups.clear()
	barrels.clear()
	interacts.clear()
	fx.clear()
	torch_lights.clear()
	crack_nodes.clear()
	focus_enemy = {}

func _build_floor() -> void:
	_clear_world()
	gen_rng.seed = randi()
	_gen_map()
	var closets := _add_closets()
	theme = _make_theme()
	traps.clear()
	boss_alive = false
	Engine.time_scale = 1.0
	var th := theme
	_gen_pools()
	explored = PackedByteArray()
	explored.resize(MAP_W * MAP_H)
	explored.fill(0)
	if bool(S.get("map", false)) or timed.has("mapfloor"):
		for i in explored.size():
			if grid[i] != ROCK:
				explored[i] = 1
	flow_from = Vector2i(-999, -999)
	env.background_color = th["fog"]
	env.fog_light_color = th["fog"]
	var far_f: Dictionary = feats[0]
	for f: Dictionary in feats:
		if int(f["dist"]) > int(far_f["dist"]):
			far_f = f
	stairs_cell = far_f["center"]
	bridge_cells.clear()
	_gen_world_features(far_f)
	_build_geometry(th)
	_build_collision()
	if not _is_boss_floor():
		_spawn_hatch(stairs_cell)
	merchant_cell = Vector2i(-1, -1)
	var cands: Array[Dictionary] = []
	for f2: Dictionary in feats:
		if f2 != feats[0] and f2 != far_f and int(f2["dist"]) > 6:
			cands.append(f2)
	cands.shuffle()
	if not cands.is_empty() and (not _is_boss_floor() or randf() < 0.5):
		var mf: Dictionary = cands.pop_back()
		mf["merchant"] = true
		merchant_cell = _free_cell_near(mf["center"])
		_spawn_merchant(merchant_cell)
	# алтарь с реликвией на каждом этаже
	if not cands.is_empty():
		var af: Dictionary = cands.pop_back()
		var ac := _free_cell_near(af["center"])
		if ac != merchant_cell:
			_spawn_altar(ac, _roll_relic())
	# комнаты-события: кровавый алтарь, фонтан, колесо фортуны, святилище
	var evs: Array[String] = ["devil", "fountain", "wheel", "shrine"]
	evs.shuffle()
	var n_ev := 1 + (1 if randf() < 0.6 else 0) + (1 if randf() < 0.25 else 0)
	for k in range(n_ev):
		if cands.is_empty():
			break
		var ef: Dictionary = cands.pop_back()
		var ec := _free_cell_near(ef["center"])
		if ec != merchant_cell and not _has_prop(ec):
			_spawn_event(ec, evs[k % evs.size()])
	for cl: Dictionary in closets:
		var secret := bool(cl["secret"])
		if secret and randf() < 0.45:
			_spawn_altar(cl["cell"], _roll_relic())
		else:
			_spawn_chest(cl["cell"], 2 if secret else 1, -(cl["dir"] as Vector2i))
		if secret:
			_spawn_crack(cl["crack"], th)
	for f3: Dictionary in feats:
		if f3 != feats[0] and String(f3["kind"]) != "cave" and gen_rng.randf() < 0.22:
			var cc := _edge_cell_in(f3)
			if cc.x >= 0:
				_spawn_chest(cc, 0, Vector2i.ZERO)
	_spawn_bridges()
	_spawn_weak_floors()
	_spawn_doors()
	_spawn_plates()
	_spawn_stalactites()
	_decorate(th)
	_spawn_traps()
	floor_time = 0.0
	cavein_t = randf_range(10.0, 20.0)
	hunt_t = randf_range(60.0, 90.0) - float(floor_level) * 2.0
	hunt_n = 3 + floor_level / 3
	falling = 0.0
	_populate(far_f)
	var sp := _cc(start_cell)
	player.position = Vector3(sp.x, 1.0, sp.z)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	knock = Vector3.ZERO
	if bool(S.get("tmap", false)):
		for it: Dictionary in interacts:
			var ic: Vector2i = _cell_of(it["pos"])
			explored[_idx(ic.x, ic.y)] = 1
	_reveal()

func _gen_pools() -> void:
	pool_map = PackedByteArray()
	pool_map.resize(MAP_W * MAP_H)
	pool_map.fill(0)
	var noise := FastNoiseLite.new()
	noise.seed = gen_rng.randi()
	noise.frequency = 0.16
	for y in range(MAP_H):
		for x in range(MAP_W):
			var i := _idx(x, y)
			if grid[i] != FLOOR or cave_map[i] == 0:
				continue
			if Vector2i(x, y).distance_to(start_cell) < 5.0 or Vector2i(x, y).distance_to(stairs_cell) < 3.0:
				continue
			if noise.get_noise_2d(float(x), float(y)) > 0.32 and _wall_neighbors(Vector2i(x, y)) >= 1:
				pool_map[i] = 1

func _spawn_hatch(c: Vector2i) -> void:
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.z)
	world_root.add_child(root)
	_mesh_box(root, Vector3(0, 0.04, 0), Vector3(1.8, 0.08, 1.8), Color(0.25, 0.25, 0.27))
	_mesh_box(root, Vector3(0, 0.09, 0), Vector3(1.4, 0.04, 1.4), Color(0.02, 0.02, 0.02))
	for k in range(4):
		_mesh_box(root, Vector3(-0.5 + k * 0.33, 0.12, 0), Vector3(0.08, 0.03, 1.3), Color(0.35, 0.24, 0.14))
	var ring := _mesh_box(root, Vector3(0, 0.13, 0), Vector3(1.9, 0.02, 1.9), Color(0.3, 1.0, 0.6), 0.8)
	ring.transparency = 0.6
	var l := OmniLight3D.new()
	l.position = Vector3(0, 0.6, 0)
	l.light_color = Color(0.4, 1.0, 0.6)
	l.light_energy = 0.9
	l.omni_range = 5.0
	root.add_child(l)
	root.add_child(_label3d("Спуск ▼", Color(0.6, 1.0, 0.7), 1.3))
	interacts.append({"kind": "stairs", "pos": Vector3(p.x, 0.5, p.z), "node": root})

func _label3d(text: String, col: Color, y: float, size := 40) -> Label3D:
	var lab := Label3D.new()
	lab.text = text
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.font_size = size
	lab.pixel_size = 0.008
	lab.outline_size = 8
	lab.modulate = col
	lab.position = Vector3(0, y, 0)
	return lab

func _sprite3d(tex: Texture2D, px: float, y: float) -> Sprite3D:
	var spr := Sprite3D.new()
	spr.texture = tex
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.pixel_size = px
	spr.shaded = true
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.position.y = y
	return spr

func _spawn_merchant(c: Vector2i) -> void:
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.z)
	world_root.add_child(root)
	var tex := _tex("merchant")
	root.add_child(_sprite3d(tex, 0.08, 24.0 * 0.08 * 0.5))
	var lamp := _mesh_box(root, Vector3(-0.7, 0.9, 0.3), Vector3(0.18, 0.25, 0.18), Color(1.0, 0.8, 0.3), 3.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.45)
	l.light_energy = 1.4
	l.omni_range = 8.0
	lamp.add_child(l)
	_mesh_box(root, Vector3(0.75, 0.35, 0.2), Vector3(0.7, 0.7, 0.5), Color(0.45, 0.3, 0.18))
	root.add_child(_label3d("Торговец", Color(1.0, 0.85, 0.5), 2.3))
	_static_box(Vector3(p.x, 1.0, p.z), Vector3(0.9, 2.0, 0.9))
	interacts.append({"kind": "merchant", "pos": Vector3(p.x, 0.5, p.z), "node": root})
	shop_offers.clear()
	var hp := _make_heal(1)
	hp["value"] = 20 + floor_level * 5
	shop_offers.append(hp)
	var mp := _make_potion()
	mp["value"] = 15 + floor_level * 4
	shop_offers.append(mp)
	for k in range(5):
		var it := _make_item(_random_slot(), 1)
		it["value"] = int(float(it["value"]) * 1.8)
		shop_offers.append(it)
	var rid := _roll_relic()
	shop_offers.append({"slot": "relic", "id": rid, "name": RELICS[rid][0], "rarity": 3, "icon": RELICS[rid][2],
		"ov": {}, "value": 90 + floor_level * 30})
	shop_offers[shop_offers.size() - 1]["tex_relic"] = true
	for o: Dictionary in shop_offers:
		o["value"] = maxi(1, int(float(o["value"]) * float(S.get("shop", 1.0))))

func _spawn_altar(c: Vector2i, rid: String) -> void:
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.z)
	world_root.add_child(root)
	var stone: Color = (theme["wall"] as Color).lightened(0.15)
	_mesh_box(root, Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.9), stone)
	_mesh_box(root, Vector3(0, 0.74, 0), Vector3(1.05, 0.08, 1.05), stone.lightened(0.1))
	var glow: Color = theme["glow"]
	_mesh_box(root, Vector3(0, 0.79, 0), Vector3(0.7, 0.02, 0.7), glow, 2.0)
	var spr := _sprite3d(_relic_tex(rid), 0.035, 1.35)
	spr.shaded = false
	root.add_child(spr)
	var l := OmniLight3D.new()
	l.light_color = glow
	l.light_energy = 1.2
	l.omni_range = 5.0
	l.position.y = 1.3
	root.add_child(l)
	_static_box(Vector3(p.x, 0.4, p.z), Vector3(0.9, 0.8, 0.9))
	interacts.append({"kind": "altar", "pos": Vector3(p.x, 0.5, p.z), "node": root, "relic": rid, "spr": spr, "taken": false})

func _decorate(th: Dictionary) -> void:
	var rng := gen_rng
	var lc: Color = th["light"]
	var glow: Color = th["glow"]
	var torches := 0
	for f: Dictionary in feats:
		var kind: String = f["kind"]
		var r: Rect2i = f["rect"]
		var n_t := 2 + rng.randi() % 2
		if kind == "cave":
			n_t = rng.randi() % 2
		for t in range(30):
			if n_t <= 0 or torches > 46:
				break
			var c := Vector2i(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1))
			if not _walk(c):
				continue
			var dirs: Array[Vector2i] = []
			for d: Vector2i in N4:
				if _tile(c + d) == ROCK:
					dirs.append(d)
			if dirs.is_empty():
				continue
			_spawn_torch(c, dirs[rng.randi() % dirs.size()], lc)
			n_t -= 1
			torches += 1
	# лужи (лава, вода, кислота...) — светятся
	var pit: Color = th["pit"]
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = pit
	pmat.emission_enabled = true
	pmat.emission = pit
	pmat.emission_energy_multiplier = 1.2
	var pm := PlaneMesh.new()
	pm.size = Vector2(CELL, CELL)
	var lit := 0
	for y in range(MAP_H):
		for x in range(MAP_W):
			if pool_map[_idx(x, y)] == 1:
				var mi := MeshInstance3D.new()
				mi.mesh = pm
				mi.material_override = pmat
				mi.position = _cc(Vector2i(x, y)) + Vector3(0, 0.03, 0)
				world_root.add_child(mi)
				if (x + y * 3) % 7 == 0 and lit < 20:
					lit += 1
					var pl := OmniLight3D.new()
					pl.light_color = pit
					pl.light_energy = 0.8
					pl.omni_range = 4.0
					pl.position = mi.position + Vector3(0, 0.5, 0)
					world_root.add_child(pl)
	for y in range(MAP_H):
		for x in range(MAP_W):
			var c2 := Vector2i(x, y)
			if not _walk(c2) or weak_floors.has(c2) or pool_map[_idx(x, y)] == 1 or c2.distance_to(start_cell) < 2.0 or c2 == stairs_cell or c2.distance_to(merchant_cell) < 1.5:
				continue
			var wn := _wall_neighbors(c2)
			var h := ceil_h[_idx(x, y)]
			var cavey := _is_cave(x, y)
			if _has_prop(c2):
				continue
			var roll := rng.randf()
			if wn == 1 and roll < (0.05 if cavey else 0.075):
				var off := Vector3.ZERO
				for d2: Vector2i in N4:
					if _tile(c2 + d2) == ROCK:
						off += Vector3(d2.x, 0, d2.y) * 0.45
				var crate := rng.randf() < 0.35
				_spawn_barrel(c2, off, crate)
				if rng.randf() < 0.4:
					_spawn_barrel(c2, off * 0.2 + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)) * 0.6, false)
			elif cavey and roll < 0.13:
				_spawn_mushrooms(c2, glow, rng.randf() < 0.25)
			elif cavey and wn == 1 and roll < 0.17:
				_spawn_stalagmite(c2, th)
			elif roll < 0.2:
				var bone := _mesh_box(world_root, _cc(c2) + Vector3(rng.randf_range(-0.7, 0.7), 0.03, rng.randf_range(-0.7, 0.7)),
					Vector3(rng.randf_range(0.2, 0.5), 0.06, 0.08), Color(0.82, 0.8, 0.72))
				bone.rotation.y = rng.randf() * TAU
			if cavey and rng.randf() < 0.06:
				var sc := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.25
				cm.bottom_radius = 0.0
				cm.height = rng.randf_range(0.5, 1.2)
				cm.radial_segments = 6
				sc.mesh = cm
				sc.material_override = _mat((th["cave"] as Color).darkened(0.2))
				sc.position = _cc(c2) + Vector3(rng.randf_range(-0.6, 0.6), h - cm.height * 0.5, rng.randf_range(-0.6, 0.6))
				world_root.add_child(sc)

func _spawn_event(c: Vector2i, kind: String) -> void:
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.z)
	world_root.add_child(root)
	var stone: Color = (theme["wall"] as Color).lightened(0.12)
	var it := {"kind": kind, "pos": Vector3(p.x, 0.5, p.z), "node": root, "used": false}
	var lc := Color(1, 1, 1)
	match kind:
		"devil":
			lc = Color(1.0, 0.15, 0.2)
			_mesh_box(root, Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.9), Color(0.25, 0.05, 0.07))
			_mesh_box(root, Vector3(0, 0.74, 0), Vector3(1.05, 0.08, 1.05), Color(0.4, 0.08, 0.1))
			_mesh_box(root, Vector3(0, 0.79, 0), Vector3(0.7, 0.02, 0.7), lc, 2.5)
			for k in range(2):
				var hrn := _mesh_box(root, Vector3(-0.4 + 0.8 * k, 1.0, -0.4), Vector3(0.08, 0.5, 0.08), Color(0.15, 0.02, 0.03))
				hrn.rotation.z = 0.4 - 0.8 * k
			var rid := _roll_relic()
			var spr := _sprite3d(_relic_tex(rid), 0.035, 1.35)
			spr.shaded = false
			root.add_child(spr)
			it["relic"] = rid
			it["spr"] = spr
			root.add_child(_label3d("Кровавый алтарь", lc, 2.0, 34))
			_static_box(Vector3(p.x, 0.4, p.z), Vector3(0.9, 0.8, 0.9))
		"fountain":
			lc = Color(0.4, 0.8, 1.0)
			_mesh_box(root, Vector3(0, 0.25, 0), Vector3(1.4, 0.5, 1.4), stone)
			var water := _mesh_box(root, Vector3(0, 0.46, 0), Vector3(1.15, 0.06, 1.15), lc, 1.5)
			it["water"] = water
			_mesh_box(root, Vector3(0, 0.8, 0), Vector3(0.25, 0.7, 0.25), stone.lightened(0.1))
			root.add_child(_label3d("Фонтан", lc, 1.7, 34))
			_static_box(Vector3(p.x, 0.3, p.z), Vector3(1.4, 0.6, 1.4))
		"wheel":
			lc = Color(1.0, 0.85, 0.3)
			_mesh_box(root, Vector3(0, 0.5, 0), Vector3(0.9, 1.0, 0.5), Color(0.35, 0.2, 0.12))
			var wheel := Node3D.new()
			wheel.position = Vector3(0, 1.45, 0)
			root.add_child(wheel)
			for k in range(8):
				var sp := _mesh_box(wheel, Vector3.ZERO, Vector3(0.08, 0.9, 0.04), Color(1.0, 0.8, 0.2) if k % 2 == 0 else Color(0.8, 0.2, 0.2), 0.8)
				sp.rotation.z = PI * float(k) / 8.0
			it["wheel"] = wheel
			it["uses"] = 0
			root.add_child(_label3d("Колесо фортуны", lc, 2.2, 34))
			_static_box(Vector3(p.x, 0.5, p.z), Vector3(0.9, 1.0, 0.6))
		"shrine":
			lc = Color(0.9, 0.9, 1.0)
			_mesh_box(root, Vector3(0, 0.15, 0), Vector3(1.3, 0.3, 1.3), stone)
			_mesh_box(root, Vector3(0, 0.9, 0), Vector3(0.5, 1.2, 0.3), stone.lightened(0.15))
			var gem := _mesh_box(root, Vector3(0, 1.7, 0), Vector3(0.25, 0.25, 0.25), lc, 3.0)
			gem.rotation = Vector3(0.6, 0.6, 0)
			it["gem"] = gem
			root.add_child(_label3d("Святилище", lc, 2.3, 34))
			_static_box(Vector3(p.x, 0.6, p.z), Vector3(1.0, 1.2, 0.6))
	var l := OmniLight3D.new()
	l.light_color = lc
	l.light_energy = 1.2
	l.omni_range = 5.0
	l.position.y = 1.4
	root.add_child(l)
	it["light"] = l
	interacts.append(it)

func _spawn_traps() -> void:
	var n := 3 + floor_level / 2
	var tries := 0
	while n > 0 and tries < 400:
		tries += 1
		var c := Vector2i(randi_range(1, MAP_W - 2), randi_range(1, MAP_H - 2))
		if not _walk(c) or c.distance_to(start_cell) < 6.0 or c == stairs_cell or _has_prop(c) or weak_floors.has(c):
			continue
		if pool_map[_idx(c.x, c.y)] == 1 or _wall_neighbors(c) < 2:
			continue
		var p := _cc(c)
		var root := Node3D.new()
		root.position = Vector3(p.x, 0, p.z)
		world_root.add_child(root)
		_mesh_box(root, Vector3(0, 0.02, 0), Vector3(1.6, 0.04, 1.6), (theme["floor"] as Color).darkened(0.35))
		var spikes := Node3D.new()
		spikes.position.y = -0.45
		root.add_child(spikes)
		for k in range(16):
			var sp := _mesh_box(spikes, Vector3(-0.6 + float(k % 4) * 0.4, 0.25, -0.6 + float(k / 4) * 0.4), Vector3(0.07, 0.5, 0.07), Color(0.7, 0.7, 0.72))
			sp.rotation.y = 0.78
		traps.append({"cell": c, "node": spikes, "t": randf() * 3.0, "hit": false})
		n -= 1

func _update_traps(delta: float) -> void:
	var pc := _cell_of(player.global_position)
	for tr: Dictionary in traps:
		tr["t"] = float(tr["t"]) + delta
		var ph := fmod(float(tr["t"]), 3.0)
		var up := ph > 2.2 and ph < 2.9
		var sp: Node3D = tr["node"]
		sp.position.y = lerpf(sp.position.y, 0.0 if up else (-0.32 if ph > 1.8 else -0.45), clampf(delta * 18.0, 0.0, 1.0))
		if not up:
			tr["hit"] = false
		elif not bool(tr["hit"]):
			if pc == (tr["cell"] as Vector2i):
				tr["hit"] = true
				_hurt_player(4.0 + float(floor_level), player.global_position + Vector3(0, -1, 0), {}, false)
				if scr != "play":
					return
			for e: Dictionary in enemies:
				var en: Node3D = e["node"]
				if is_instance_valid(en) and _cell_of(en.global_position) == (tr["cell"] as Vector2i) and String(e["kind"]) != "bat" and String(e["kind"]) != "ghost":
					e["hp"] = float(e["hp"]) - 5.0

# ───────────────────────── ВРАГИ ─────────────────────────

func _boss_name(bk: String) -> String:
	return {"skelking": "Костяной король", "sporemother": "Матка-грибница", "sorrow": "Тоска Глубины",
		"forgelord": "Владыка кузни", "abyss": "Владыка Бездны"}.get(bk, "Страж")

func _populate(far_f: Dictionary) -> void:
	var fl := floor_level
	var mobs: Array = biome["mobs"]
	for f: Dictionary in feats:
		if f == feats[0] or f.get("merchant", false):
			continue
		var n := clampi(int(f["cells"]) / 16, 2, 5) + fl / 4
		if f == far_f and _is_boss_floor():
			_spawn_enemy(_cc(f["center"]), "boss")
			boss_alive = true
			continue
		if f == far_f and randf() < 0.6:
			var oc := _rand_cell_in(f)
			if oc.x >= 0:
				_spawn_enemy(_cc(oc), "ogre" if fl < 5 else "golem")
				enemies[enemies.size() - 1]["elite"] = true
		for i in range(n):
			var c := _rand_cell_in(f)
			if c.x < 0 or c.distance_to(start_cell) < 7.0:
				continue
			var k2: String = mobs[randi() % mobs.size()]
			# стаи мелочи: 3–5 особей
			if (k2 == "rat" or k2 == "spider" or k2 == "imp" or k2 == "bat") and randf() < 0.7:
				for pk2 in range(randi_range(2, 4)):
					var pc2 := c + Vector2i(randi_range(-1, 1), randi_range(-1, 1))
					if _walk(pc2):
						_spawn_enemy(_cc(pc2) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)), k2)
			_spawn_enemy(_cc(c), k2)
			# редкий элитный враг: крупнее, сильнее, богаче
			if randf() < 0.06 + 0.015 * float(fl):
				var el: Dictionary = enemies[enemies.size() - 1]
				el["elite"] = true
				el["hp"] = float(el["hp"]) * 2.2
				el["max_hp"] = el["hp"]
				el["dmg"] = float(el["dmg"]) * 1.4
				el["gold"] = int(el["gold"]) * 3
				el["xp"] = int(el["xp"]) * 2
				el["name"] = "Элитный: " + String(el["name"])
				(el["node"] as Node3D).scale = Vector3.ONE * 1.3
				(el["spr"] as Sprite3D).modulate = Color(1.0, 0.85, 0.5, (el["base_mod"] as Color).a)
				el["base_mod"] = (el["spr"] as Sprite3D).modulate
	for t in range(8 + fl / 2):
		var c2 := Vector2i(randi_range(1, MAP_W - 2), randi_range(1, MAP_H - 2))
		if _walk(c2) and c2.distance_to(start_cell) > 9.0 and _is_cave(c2.x, c2.y):
			_spawn_enemy(_cc(c2), mobs[randi() % 4])

func _spawn_enemy(pos: Vector3, kind: String) -> void:
	var mult := (1.0 + 0.22 * float(floor_level - 1)) * (1.0 + float(S.get("ehp", 0.0)))
	var e: Dictionary = {"kind": kind, "state": "idle", "aggro": false, "cd": randf_range(0.5, 1.5), "tt": 0.0,
		"vel": Vector3.ZERO, "home": pos, "wander": pos, "wander_t": randf() * 3.0, "ph": randf() * 6.0,
		"stun": 0.0, "think": randf() * 0.4, "y": 0.0, "rad": 0.4, "burn_t": 0.0, "burn_tick": 0.0, "slow_t": 0.0,
		"poison_t": 0.0, "face": Vector3.FORWARD, "orb_cd": 0.0, "skill_cd": randf_range(2.0, 4.0), "arm": 0.0}
	var st := {}
	match kind:
		"rat": st = {"hp": 6.0, "dmg": 3.0, "speed": 3.4, "reach": 1.3, "windup": 0.4, "xp": 3, "gold": 1, "name": "Пещерная крыса"}
		"spider": st = {"hp": 7.0, "dmg": 4.0, "speed": 3.9, "reach": 1.4, "windup": 0.35, "xp": 4, "gold": 1, "name": "Паук"}
		"bat": st = {"hp": 5.0, "dmg": 3.0, "speed": 3.6, "reach": 1.4, "windup": 0.3, "xp": 4, "gold": 1, "name": "Нетопырь"}
		"slime": st = {"hp": 18.0, "dmg": 5.0, "speed": 1.5, "reach": 1.5, "windup": 0.7, "xp": 8, "gold": 4, "name": "Слизень"}
		"ghost": st = {"hp": 12.0, "dmg": 5.0, "speed": 2.0, "reach": 9.0, "windup": 0.9, "xp": 9, "gold": 5, "name": "Призрак"}
		"skeleton": st = {"hp": 16.0, "dmg": 6.0, "speed": 2.3, "reach": 1.9, "windup": 0.6, "xp": 10, "gold": 6, "name": "Скелет"}
		"archer": st = {"hp": 11.0, "dmg": 5.0, "speed": 2.2, "reach": 12.0, "windup": 0.8, "xp": 10, "gold": 8, "name": "Гоблин-лучник"}
		"ogre": st = {"hp": 75.0, "dmg": 12.0, "speed": 1.9, "reach": 2.6, "windup": 0.95, "xp": 50, "gold": 50, "name": "Огр"}
		"shroom": st = {"hp": 9.0, "dmg": 9.0, "speed": 2.6, "reach": 1.6, "windup": 0.8, "xp": 6, "gold": 2, "name": "Гриб-пыхтун"}
		"beetle": st = {"hp": 22.0, "dmg": 6.0, "speed": 2.0, "reach": 1.6, "windup": 0.7, "xp": 12, "gold": 5, "name": "Панцирный жук", "arm": 0.5}
		"drowned": st = {"hp": 26.0, "dmg": 7.0, "speed": 1.8, "reach": 1.9, "windup": 0.75, "xp": 12, "gold": 7, "name": "Утопленник"}
		"imp": st = {"hp": 10.0, "dmg": 5.0, "speed": 3.8, "reach": 1.5, "windup": 0.35, "xp": 9, "gold": 4, "name": "Бес"}
		"fire_el": st = {"hp": 16.0, "dmg": 7.0, "speed": 1.8, "reach": 10.0, "windup": 0.8, "xp": 12, "gold": 6, "name": "Огненный дух"}
		"golem": st = {"hp": 90.0, "dmg": 14.0, "speed": 1.5, "reach": 2.6, "windup": 1.0, "xp": 45, "gold": 30, "name": "Каменный голем", "arm": 0.3}
		"cultist": st = {"hp": 15.0, "dmg": 6.0, "speed": 2.1, "reach": 11.0, "windup": 0.9, "xp": 14, "gold": 10, "name": "Культист"}
		"necro": st = {"hp": 20.0, "dmg": 5.0, "speed": 2.0, "reach": 10.0, "windup": 1.0, "xp": 20, "gold": 14, "name": "Некромант"}
		"wraith": st = {"hp": 18.0, "dmg": 8.0, "speed": 3.4, "reach": 1.8, "windup": 0.45, "xp": 16, "gold": 8, "name": "Призрачный жнец"}
		"boss":
			var bk: String = biome["boss"]
			e["bk"] = bk
			var bhp := {"skelking": 220.0, "sporemother": 260.0, "sorrow": 240.0, "forgelord": 320.0, "abyss": 420.0}
			st = {"hp": float(bhp.get(bk, 250.0)), "dmg": 12.0, "speed": 2.1, "reach": 2.8, "windup": 0.85, "xp": 150, "gold": 120, "name": _boss_name(bk)}
	st["hp"] = float(st["hp"]) * mult
	st["dmg"] = float(st["dmg"]) * (1.0 + 0.15 * float(floor_level - 1)) * 1.25
	st["speed"] = float(st["speed"]) * 1.1
	e.merge(st, true)
	e["max_hp"] = e["hp"]
	var root := Node3D.new()
	var tex: Texture2D
	var px := 0.07
	var hpx := 16.0
	var by := 0.0
	var gc: Color = biome.get("glow", Color.WHITE)
	match kind:
		"bat":
			tex = tex_bat if tex_bat != null else _tex("ghost", {"W": Color(0.4, 0.35, 0.5)})
			px = 0.035 if tex_bat != null else 0.06
			hpx = 32.0 if tex_bat != null else 16.0
			by = 1.3
		"slime":
			tex = tex_slime if tex_slime != null else _tex("ghost", {"W": Color(0.3, 0.9, 0.4)})
			px = 0.045 if tex_slime != null else 0.07
			hpx = 32.0 if tex_slime != null else 16.0
		"rat":
			tex = _tex("rat")
			px = 0.06
		"spider":
			tex = _tex("spider")
			px = 0.065
		"ghost":
			tex = _tex("ghost")
			px = 0.075
			by = 0.5
		"skeleton":
			tex = _tex("skeleton")
			px = 0.075
			hpx = 24.0
		"archer":
			tex = _tex("goblin")
			px = 0.065
			hpx = 24.0
		"ogre":
			tex = _tex("ogre")
			px = 0.11
			hpx = 24.0
			e["rad"] = 0.7
		"shroom":
			tex = _tex("mushroom", {"R": Color(0.75, 0.3, 0.9), "W": Color(0.95, 0.9, 0.7)})
			px = 0.07
		"beetle":
			tex = _tex("spider", {"B": Color(0.25, 0.4, 0.3), "e": Color(1.0, 0.85, 0.2)})
			px = 0.08
			e["rad"] = 0.5
		"drowned":
			tex = _tex("skeleton", {"W": Color(0.45, 0.7, 0.65), "e": Color(0.6, 1.0, 1.0)})
			px = 0.078
			hpx = 24.0
		"imp":
			tex = _tex("demon", {"S": Color(0.85, 0.25, 0.15), "C": Color(0.3, 0.08, 0.05), "e": Color(1, 0.9, 0.3)})
			px = 0.05
			hpx = 24.0
		"fire_el":
			tex = _tex("orb", {"O": Color(1.0, 0.45, 0.1), "L": Color(1.0, 0.9, 0.4), "D": Color(0.6, 0.15, 0.05)})
			px = 0.07
			by = 0.6
		"golem":
			tex = _tex("ogre", {"O": Color(0.5, 0.5, 0.52), "L": Color(0.65, 0.65, 0.68), "B": Color(0.3, 0.3, 0.32), "e": Color(1.0, 0.5, 0.1)})
			px = 0.12
			hpx = 24.0
			e["rad"] = 0.75
		"cultist":
			tex = _tex("goblin", {"G": Color(0.45, 0.25, 0.6), "L": Color(0.6, 0.4, 0.75), "B": Color(0.2, 0.1, 0.25), "e": Color(1.0, 0.3, 0.3)})
			px = 0.068
			hpx = 24.0
		"necro":
			tex = _tex("skeleton", {"W": Color(0.7, 0.55, 0.85), "e": Color(0.4, 1.0, 0.5)})
			px = 0.08
			hpx = 24.0
		"wraith":
			tex = _tex("ghost", {"W": Color(0.35, 0.3, 0.45)})
			px = 0.085
			by = 0.3
		"boss":
			hpx = 24.0
			e["rad"] = 0.85
			match String(e["bk"]):
				"skelking":
					tex = _tex("skeleton", {"W": Color(0.95, 0.88, 0.6), "e": Color(1.0, 0.3, 0.2)})
					px = 0.15
				"sporemother":
					tex = _tex("ogre", {"O": Color(0.4, 0.65, 0.35), "L": Color(0.6, 0.85, 0.5), "B": Color(0.25, 0.4, 0.2), "e": Color(1, 0.9, 0.3)})
					px = 0.15
				"sorrow":
					tex = _tex("ghost", {"W": Color(0.5, 0.75, 1.0)})
					px = 0.2
					hpx = 16.0
					by = 0.4
				"forgelord":
					tex = _tex("ogre", {"O": Color(0.55, 0.25, 0.15), "L": Color(0.9, 0.45, 0.2), "B": Color(0.3, 0.1, 0.05), "e": Color(1, 0.9, 0.3)})
					px = 0.16
				_:
					tex = _tex("demon", {"S": gc.darkened(0.15), "C": gc.darkened(0.6), "e": Color(1, 1, 0.6)})
					px = 0.16
	var spr := _sprite3d(tex, px, hpx * px * 0.5)
	if kind == "ghost" or kind == "wraith" or (kind == "boss" and String(e["bk"]) == "sorrow"):
		spr.modulate = Color(1, 1, 1, 0.75)
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		spr.shaded = false
	if kind == "fire_el":
		spr.shaded = false
		var fl2 := OmniLight3D.new()
		fl2.light_color = Color(1.0, 0.5, 0.2)
		fl2.light_energy = 0.8
		fl2.omni_range = 4.0
		fl2.position.y = 0.6
		root.add_child(fl2)
	root.add_child(spr)
	e["spr"] = spr
	e["base_mod"] = spr.modulate
	e["h"] = hpx * px
	e["y"] = by
	root.position = Vector3(pos.x, by, pos.z)
	world_root.add_child(root)
	e["node"] = root
	var bc := Color(0.7, 0.15, 0.15)
	match kind:
		"skeleton", "ghost", "wraith", "necro", "drowned", "golem": bc = Color(0.85, 0.85, 0.8)
		"slime", "shroom", "beetle": bc = Color(0.4, 0.8, 0.3)
		"fire_el", "imp": bc = Color(1.0, 0.5, 0.15)
	e["base_color"] = bc
	enemies.append(e)

func _flash_enemy(e: Dictionary) -> void:
	var spr: Sprite3D = e["spr"]
	spr.modulate = Color(1, 0.3, 0.3, (e["base_mod"] as Color).a)
	var tw := spr.create_tween()
	tw.tween_property(spr, "modulate", e["base_mod"], 0.15)

func _alert(e: Dictionary) -> void:
	if bool(e["aggro"]) or timed.has("invis"):
		return
	e["aggro"] = true
	var en: Node3D = e["node"]
	_popup(en.global_position + Vector3(0, float(e["h"]) + 0.3, 0), "!", Color(1.0, 0.4, 0.2))
	for o: Dictionary in enemies:
		if not bool(o["aggro"]):
			var on: Node3D = o["node"]
			if on.global_position.distance_to(en.global_position) < 7.0:
				o["aggro"] = true

func _noise_at(p: Vector3, radius: float) -> void:
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if not bool(e["aggro"]) and en.global_position.distance_to(p) < radius and _los(en.global_position, p):
			_alert(e)

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, push: float, stun := 0.0, elem := "") -> void:
	var dmg := base * (1.0 + dmg_bonus)
	if bool(S.get("rage", false)):
		dmg *= 1.0 + (1.0 - player_hp / max_hp) * 0.8
	var is_crit := randf() < crit
	if is_crit:
		dmg *= 2.0
	if not bool(e["aggro"]):
		dmg *= 1.5
		_alert(e)
	if String(e["kind"]) == "boss" and not focus_enemy.is_empty() and not is_same(focus_enemy, e):
		pass
	dmg *= 1.0 - float(e.get("arm", 0.0))
	e["hp"] = float(e["hp"]) - dmg
	var heavy := String(e["kind"]) == "ogre" or String(e["kind"]) == "boss"
	e["vel"] = Vector3(dir.x, 0, dir.z).normalized() * push * (0.2 if heavy else 1.0)
	if stun > 0.0 and not heavy:
		e["stun"] = maxf(float(e["stun"]), stun)
		e["state"] = "chase"
	if bool(S.get("burn", false)) or elem == "fire":
		e["burn_t"] = 3.0
	if bool(S.get("chill", false)) or elem == "ice":
		e["slow_t"] = 2.5
	if bool(S.get("venom", false)) or elem == "poison":
		e["poison_t"] = 4.0
	if elem == "blood":
		player_hp = minf(max_hp, player_hp + dmg * 0.2)
	if float(S.get("crystal", 0.0)) > 0.0:
		mana = minf(max_mana, mana + float(S["crystal"]))
	if lifesteal > 0.0:
		player_hp = minf(max_hp, player_hp + dmg * lifesteal)
	_flash_enemy(e)
	var en: Node3D = e["node"]
	var top := float(e["h"]) + float(e["y"])
	_popup(en.global_position + Vector3(0, top - float(e["y"]), 0), str(int(round(dmg))) + ("!" if is_crit else ""),
		Color(1.0, 0.8, 0.2) if is_crit else Color.WHITE)
	_burst(en.global_position + Vector3(0, float(e["h"]) * 0.5, 0), e["base_color"], 5)
	focus_enemy = e
	focus_t = 4.0

func _kill_enemy(i: int) -> void:
	var e: Dictionary = enemies[i]
	var en: Node3D = e["node"]
	var pos := en.global_position
	pos.y = 0.0
	kills += 1
	var fell := bool(e.get("fell", false))
	_burst(pos + Vector3(0, 0.6, 0), e["base_color"], 16, 5.0)
	var g: int = int(e["gold"])
	if g > 0 and randf() < 0.75 and not fell:
		_drop_gold(pos, randi_range(g, g * 2 + floor_level))
	var roll := randf()
	if roll < 0.05 + float(S.get("luck", 0.0)) * 0.3:
		_drop_item(pos, _make_heal())
	elif roll < 0.09 + float(S.get("luck", 0.0)) * 0.3:
		_drop_item(pos, _make_potion())
	if bool(S.get("whisper", false)):
		mana = minf(max_mana, mana + 6.0)
	var kind: String = e["kind"]
	if bool(e.get("elite", false)):
		_drop_item(pos + Vector3(0.6, 0, 0), _make_item(_random_slot(), 2))
		if randf() < 0.25:
			_drop_relic(pos + Vector3(-0.6, 0, 0), _roll_relic())
	if bool(S.get("bloodbath", false)):
		player_hp = minf(max_hp, player_hp + 2.0)
	if bool(S.get("trophy_on", false)) and int(S.get("trophy", 0)) < 40:
		S["trophy"] = int(S.get("trophy", 0)) + 1
		_recalc()
	if bool(S.get("storm", false)):
		var nx := _nearest_enemy(pos, 7.0, [en.get_instance_id()])
		if not nx.is_empty():
			var nn: Node3D = nx["node"]
			for s in range(5):
				_burst(pos.lerp(nn.global_position, float(s) / 5.0) + Vector3(0, 0.8, 0), ELEM["bolt"], 1, 0.5)
			nx["hp"] = float(nx["hp"]) - 8.0 * _power()
			_flash_enemy(nx)
	if kind == "shroom":
		_spore_cloud(pos, 2.2, false)
	if kind == "slime" and not e.has("small"):
		for s in [-0.5, 0.5]:
			_spawn_enemy(pos + Vector3(s, 0, 0), "slime")
			var ne: Dictionary = enemies[enemies.size() - 1]
			ne["small"] = true
			ne["hp"] = float(ne["hp"]) * 0.35
			ne["aggro"] = true
			(ne["node"] as Node3D).scale = Vector3.ONE * 0.6
	_gain_xp(int(e["xp"]))
	if is_same(focus_enemy, e):
		focus_enemy = {}
	enemies.remove_at(i)
	# тело отлетает по инерции удара и тает (или падает в пропасть)
	var spr: Sprite3D = e["spr"]
	var vel: Vector3 = e["vel"]
	var tw := en.create_tween()
	tw.set_parallel(true)
	if fell:
		tw.tween_property(en, "position:y", en.position.y - 9.0, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(spr, "rotation:z", 4.0, 0.9)
	else:
		var fling := Vector3(vel.x, 0, vel.z) * 0.12
		var dst := en.position + fling
		if not _walk(_cell_of(dst)):
			dst = en.position
		tw.tween_property(en, "position:x", dst.x, 0.35).set_ease(Tween.EASE_OUT)
		tw.tween_property(en, "position:z", dst.z, 0.35).set_ease(Tween.EASE_OUT)
		tw.tween_property(spr, "rotation:z", (1.4 if randf() < 0.5 else -1.4), 0.3)
		tw.tween_property(spr, "position:y", float(e["h"]) * 0.2, 0.3)
		tw.tween_property(spr, "modulate:a", 0.0, 0.6).set_delay(0.3)
	tw.chain().tween_callback(en.queue_free)
	if kind != "rat" and kind != "bat" and kind != "spider":
		_hitstop(0.035)
	if kind == "boss":
		_on_boss_dead(pos)

func _on_boss_dead(pos: Vector3) -> void:
	boss_alive = false
	shake = 0.8
	relic_flash = 1.0
	_drop_item(pos + Vector3(1.0, 0, 0), _make_item(_random_slot(), 3))
	_drop_gold(pos, 40 + floor_level * 15)
	for e: Dictionary in enemies:
		if bool(e.get("minion", false)):
			e["hp"] = 0.0
	var ac := _cell_of(pos) + Vector2i(0, 2)
	if not _walk(ac):
		ac = _free_cell_near(ac)
	_spawn_altar(ac, _roll_relic())
	if floor_level >= LAST_FLOOR:
		_say("%s повержен!\nБездна затихла. Войди в портал — ты победил." % _boss_name(String(biome["boss"])), 6.0)
		var root := Node3D.new()
		root.position = Vector3(pos.x, 0, pos.z)
		world_root.add_child(root)
		var ring := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.3
		cyl.bottom_radius = 1.3
		cyl.height = 0.1
		ring.mesh = cyl
		ring.material_override = _mat(Color(1.0, 0.9, 0.5), 2.0)
		root.add_child(ring)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.9, 0.5)
		l.position.y = 1.0
		l.omni_range = 9.0
		root.add_child(l)
		root.add_child(_label3d("Портал на поверхность", Color(1.0, 0.9, 0.5), 1.8))
		interacts.append({"kind": "exit", "pos": Vector3(pos.x, 0.5, pos.z), "node": root})
	else:
		_say("%s повержен!\nЛюк вниз открыт. Не забудь реликвию." % _boss_name(String(biome["boss"])), 5.0)
		var hc := _cell_of(pos)
		if not _walk(hc):
			hc = _free_cell_near(hc)
		_spawn_hatch(hc)

func _spore_cloud(pos: Vector3, rad: float, hurt_enemies: bool) -> void:
	_burst(pos + Vector3(0, 0.5, 0), Color(0.6, 0.9, 0.3), 22, 3.0)
	var pd := player.global_position - pos
	pd.y = 0.0
	if not hurt_enemies and pd.length() < rad:
		timed["poison"] = maxf(float(timed.get("poison", 0.0)), 4.0)
		_hurt_player(3.0 + float(floor_level), pos, {}, false)

func _gain_xp(amount: int) -> void:
	xp += amount
	var need := _xp_need()
	while xp >= need:
		xp -= need
		level += 1
		_recalc()
		player_hp = minf(max_hp, player_hp + max_hp * 0.5)
		mana = max_mana
		_say("Новый уровень: %d!\n+5 к здоровью, +3 к мане, +0.5 к урону" % level, 3.0)
		relic_flash = 0.6
		need = _xp_need()

func _xp_need() -> int:
	return 20 + level * 18

func _hurt_player(amount: float, from_pos: Vector3, src: Dictionary = {}, blockable := true) -> void:
	if scr != "play" or iframes > 0.0:
		return
	if not src.is_empty() and float(S.get("thorns", 0.0)) > 0.0:
		src["hp"] = float(src["hp"]) - float(S["thorns"]) * _power()
		_flash_enemy(src)
	if bool(S.get("spirit", false)) and spirit_t <= 0.0:
		spirit_t = 12.0
		_popup(player.global_position + _look_flat() * 1.2 + Vector3(0, 0.8, 0), "дух-хранитель", Color(0.9, 0.95, 1.0))
		_burst(player.global_position + Vector3(0, 0.6, 0), Color(0.9, 0.95, 1.0), 12, 3.0)
		iframes = 0.4
		return
	var sh := _shield()
	if blockable and blocking and not sh.is_empty():
		var to_src := from_pos - player.global_position
		to_src.y = 0.0
		var look := _look_flat()
		if look.dot(to_src.normalized()) >= cos(deg_to_rad(float(sh["angle"]) * 0.5)):
			if block_t < 0.22 and not src.is_empty():
				src["stun"] = 1.6
				src["state"] = "chase"
				src["vel"] = -to_src.normalized() * 5.0
				_popup(player.global_position + look * 1.2 + Vector3(0, 0.8, 0), "ПАРИРОВАНИЕ", Color(0.5, 1.0, 1.0))
				_burst(player.global_position + look * 0.9 + Vector3(0, 0.6, 0), Color(1.0, 1.0, 0.7), 10, 4.0)
				shake = maxf(shake, 0.15)
				return
			var cost := amount * 2.4 * float(sh["smult"])
			if stamina >= cost:
				stamina -= cost
				amount *= 1.0 - float(sh["block"])
				_burst(player.global_position + look * 0.9 + Vector3(0, 0.6, 0), Color(0.9, 0.8, 0.5), 5, 3.0)
				shake = maxf(shake, 0.12)
				knock += -to_src.normalized() * 2.5
				block_vis = 1.0
				if amount < 0.5:
					_popup(player.global_position + look * 1.2 + Vector3(0, 0.8, 0), "блок", Color(0.8, 0.8, 0.8))
					return
			else:
				stamina = 0.0
				guard_break = 1.0
				blocking = false
				amount *= 0.7
				_say("Щит пробит!", 1.2)
	var dmg := amount * 10.0 / (10.0 + armor)
	if timed.has("berserk"):
		dmg *= 1.5
	player_hp -= dmg
	iframes = 0.3
	hurt_flash = 0.6
	shake = maxf(shake, 0.3)
	var kb := player.global_position - from_pos
	kb.y = 0.0
	knock += kb.normalized() * 4.0
	if player_hp <= 0.0:
		if int(S.get("revive", 0)) > 0:
			S["revive"] = int(S["revive"]) - 1
			player_hp = max_hp * 0.5
			iframes = 2.0
			_say("Второе сердце забилось!", 2.5)
			_burst(player.global_position, Color(1.0, 0.3, 0.4), 30, 6.0)
			return
		player_hp = 0.0
		_end_run(false)

func _update_enemies(delta: float) -> void:
	var pp := player.global_position
	var invis := timed.has("invis")
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var en: Node3D = e["node"]
		if not is_instance_valid(en):
			enemies.remove_at(i)
			continue
		if float(e["burn_t"]) > 0.0:
			e["burn_t"] = float(e["burn_t"]) - delta
			e["burn_tick"] = float(e["burn_tick"]) - delta
			if float(e["burn_tick"]) <= 0.0:
				e["burn_tick"] = 0.5
				e["hp"] = float(e["hp"]) - 1.5 * _power()
				_burst(en.global_position + Vector3(0, 0.6, 0), Color(1.0, 0.5, 0.1), 2, 2.0)
		if float(e["poison_t"]) > 0.0:
			e["poison_t"] = float(e["poison_t"]) - delta
			if fmod(float(e["poison_t"]), 0.7) < delta:
				e["hp"] = float(e["hp"]) - 1.2 * _power()
				_burst(en.global_position + Vector3(0, 0.6, 0), Color(0.4, 1.0, 0.2), 2, 1.5)
		e["slow_t"] = maxf(0.0, float(e["slow_t"]) - delta)
		e["skill_cd"] = float(e["skill_cd"]) - delta
		e["orb_cd"] = maxf(0.0, float(e["orb_cd"]) - delta)
		if float(e["hp"]) <= 0.0:
			_kill_enemy(i)
			continue
		var pos := en.global_position
		var to_p := pp - pos
		to_p.y = 0.0
		var dist := to_p.length()
		if dist > 45.0:
			continue
		var dir := to_p.normalized() if dist > 0.01 else Vector3.FORWARD
		var rad: float = e["rad"]
		var kind: String = e["kind"]
		var sl := 0.5 if float(e["slow_t"]) > 0.0 else 1.0
		sl *= 1.0 - float(S.get("eslow", 0.0))
		if timed.has("slowtime"):
			sl *= 0.5
		var v: Vector3 = e["vel"]
		var flyer := kind == "bat" or kind == "ghost" or kind == "wraith" or kind == "fire_el" or kind == "boss"
		e["kicked"] = maxf(0.0, float(e.get("kicked", 0.0)) - delta)
		if v.length_squared() > 0.01:
			var want := pos + v * delta
			var np := _slide(pos, v * delta, rad)
			var fast := v.length() > 4.5 and (float(e["kicked"]) > 0.0 or float(e.get("hp", 1.0)) <= 0.0)
			if fast and not flyer and _tile(_cell_of(want + v.normalized() * rad)) == CHASM:
				# сбит в пропасть
				e["fell"] = true
				e["hp"] = 0.0
				_popup(pos + Vector3(0, 1.4, 0), "в пропасть!", Color(1.0, 0.8, 0.4))
			elif fast and np.distance_to(want) > v.length() * delta * 0.5 and float(e.get("slam_cd", 0.0)) <= 0.0:
				# удар о стену
				e["slam_cd"] = 0.5
				e["hp"] = float(e["hp"]) - (6.0 + v.length()) * _power()
				e["stun"] = maxf(float(e["stun"]), 1.1)
				_burst(np + Vector3(0, 0.8, 0) + v.normalized() * rad, Color(0.6, 0.55, 0.5), 12, 4.0)
				_popup(np + Vector3(0, 1.5, 0), "БАМ!", Color(1.0, 0.6, 0.3))
				shake = maxf(shake, 0.25)
				_flash_enemy(e)
				v = Vector3.ZERO
			pos = np
			e["vel"] = v.move_toward(Vector3.ZERO, 18.0 * delta)
		e["slam_cd"] = maxf(0.0, float(e.get("slam_cd", 0.0)) - delta)
		var ecell := _cell_of(pos)
		if not flyer:
			if _tile(ecell) == CHASM and not bool(e.get("fell", false)):
				e["fell"] = true
				e["hp"] = 0.0
				_popup(pos + Vector3(0, 1.4, 0), "в пропасть!", Color(1.0, 0.8, 0.4))
			elif pool_map.size() > 0 and _inb(ecell.x, ecell.y) and pool_map[_idx(ecell.x, ecell.y)] == 1:
				var epn: String = theme.get("pn", "")
				if epn == "лава" or epn == "кислота" or epn == "пустота":
					e["pool_t"] = float(e.get("pool_t", 0.0)) - delta
					if float(e["pool_t"]) <= 0.0:
						e["pool_t"] = 0.6
						e["hp"] = float(e["hp"]) - (3.0 + float(floor_level)) * (3.0 if float(e["kicked"]) > 0.0 else 1.0)
						_burst(pos + Vector3(0, 0.3, 0), theme["pit"], 5, 2.0)
						_flash_enemy(e)
		e["cd"] = maxf(0.0, float(e["cd"]) - delta)
		var spr: Sprite3D = e["spr"]
		if float(e["stun"]) > 0.0:
			e["stun"] = float(e["stun"]) - delta
			spr.rotation.z = sin(_t * 20.0) * 0.15
			en.global_position = Vector3(pos.x, en.global_position.y, pos.z)
			continue
		spr.rotation.z = 0.0
		if invis and bool(e["aggro"]):
			e["aggro"] = false
		e["think"] = float(e["think"]) - delta
		if not bool(e["aggro"]):
			if float(e["think"]) <= 0.0 and not invis:
				e["think"] = 0.35
				var sight := 13.0 if kind != "bat" else 9.0
				if dist < sight and _los(pos + Vector3(0, 1, 0), pp):
					var sneaky := dist > 5.0 and _look_flat().dot(-dir) < 0.0
					if not sneaky or dist < 7.0:
						_alert(e)
			e["wander_t"] = float(e["wander_t"]) - delta
			if float(e["wander_t"]) <= 0.0:
				e["wander_t"] = randf_range(2.0, 5.0)
				var h: Vector3 = e["home"]
				e["wander"] = h + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
			var wt: Vector3 = e["wander"]
			var wd := wt - pos
			wd.y = 0.0
			if wd.length() > 0.3:
				pos = _slide(pos, wd.normalized() * float(e["speed"]) * 0.35 * delta, rad)
		else:
			if dist > 32.0:
				e["aggro"] = false
			if float(e["think"]) <= 0.0:
				e["think"] = 0.3
				if not doors.is_empty() and not flyer and kind != "rat" and kind != "spider" and kind != "slime":
					for dn: Vector2i in N4:
						var dc := ecell + dn
						if doors.has(dc) and not bool((doors[dc] as Dictionary)["open"]) and dist < 18.0:
							_open_door(doors[dc], false, kind == "ogre" or kind == "golem")
							break
			_enemy_ai(e, en, pos, dir, dist, delta * sl)
			pos = en.global_position
		for o: Dictionary in enemies:
			if is_same(o, e):
				continue
			var on: Node3D = o["node"]
			if not is_instance_valid(on):
				continue
			var dd := pos - on.global_position
			dd.y = 0.0
			var md := rad + float(o["rad"])
			if dd.length() < md and dd.length() > 0.001:
				pos = _slide(pos, dd.normalized() * (md - dd.length()) * 0.5, rad)
		var y: float = e["y"]
		if kind == "bat" or kind == "ghost" or kind == "wraith" or kind == "fire_el" or (kind == "boss" and String(e["bk"]) == "sorrow"):
			y += sin(_t * (5.0 if kind == "bat" else 2.0) + float(e["ph"])) * 0.3
		elif kind == "slime":
			var sq := absf(sin(_t * 4.0 + float(e["ph"])))
			spr.scale = Vector3(1.0 + (1.0 - sq) * 0.15, 0.85 + sq * 0.15, 1.0)
		elif bool(e["aggro"]) and String(e["state"]) == "chase":
			spr.position.y = float(e["h"]) * 0.5 + absf(sin(_t * 9.0 + float(e["ph"]))) * 0.06
		en.global_position = Vector3(pos.x, y, pos.z)

func _enemy_ai(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float, delta: float) -> void:
	var kind: String = e["kind"]
	var st: String = e["state"]
	var spd: float = e["speed"]
	var rad: float = e["rad"]
	var reach: float = e["reach"]
	var pp := player.global_position
	var see := _los(pos + Vector3(0, 0.5, 0), pp)
	var spr: Sprite3D = e["spr"]
	if st != "windup":
		e["face"] = dir
	match st:
		"windup":
			e["tt"] = float(e["tt"]) - delta
			var on := int(_t * 14.0) % 2 == 0
			var bm: Color = e["base_mod"]
			spr.modulate = Color(1.0, 0.95, 0.5, bm.a) if on else bm
			spr.scale = Vector3.ONE * (1.0 + 0.08 * (1.0 - float(e["tt"]) / maxf(0.01, float(e["windup"]))))
			if kind == "bat" or kind == "rat" or kind == "spider":
				pos = _slide(pos, -dir * 0.6 * delta, rad)
			if float(e["tt"]) <= 0.0:
				spr.modulate = bm
				spr.scale = Vector3.ONE
				_enemy_strike(e, en, pos, dir, dist)
				if String(e["state"]) == "windup":
					e["state"] = "recover"
					e["tt"] = 0.6 if kind != "rat" else 0.4
		"recover":
			e["tt"] = float(e["tt"]) - delta
			if kind == "bat":
				pos = _slide(pos, (-dir).rotated(Vector3.UP, 0.8) * spd * delta, rad)
			if float(e["tt"]) <= 0.0:
				e["state"] = "chase"
				e["cd"] = randf_range(0.3, 0.85)
		"charge":
			e["tt"] = float(e["tt"]) - delta
			var cdir: Vector3 = e["cdir"]
			var np := _slide(pos, cdir * 11.0 * delta, rad)
			if np.distance_to(pos) < 0.05:
				e["tt"] = 0.0
				shake = maxf(shake, 0.25)
			pos = np
			if not bool(e.get("hit", false)) and pos.distance_to(pp) < rad + 1.0:
				e["hit"] = true
				_hurt_player(float(e["dmg"]) * 1.2, pos, e)
			if float(e["tt"]) <= 0.0:
				e["state"] = "recover"
				e["tt"] = 1.0
		_:
			var want_dist := 0.0
			if kind == "archer" or kind == "cultist":
				want_dist = 7.0
			elif kind == "ghost" or kind == "fire_el":
				want_dist = 5.0
			elif kind == "necro":
				want_dist = 8.0
			# особые умения
			if float(e["skill_cd"]) <= 0.0 and see and dist < 16.0:
				_enemy_skill(e, pos, dir, dist)
				pos = en.global_position
			var mv := Vector3.ZERO
			if see and dist < 14.0:
				mv = dir
				if want_dist > 0.0 and dist < want_dist:
					mv = -dir + dir.rotated(Vector3.UP, PI * 0.5) * sin(_t + float(e["ph"]))
				elif want_dist > 0.0 and dist < want_dist + 3.0:
					mv = dir.rotated(Vector3.UP, PI * 0.5) * sin(_t * 0.7 + float(e["ph"])) * 0.6
			else:
				mv = _path_dir(pos)
				if mv == Vector3.ZERO:
					mv = dir
			if kind == "bat":
				mv = mv.rotated(Vector3.UP, sin(_t * 3.0 + float(e["ph"])) * 0.9)
			if dist > reach * 0.8 or want_dist > 0.0:
				pos = _slide(pos, mv.normalized() * spd * delta, rad)
			var can_atk := float(e["cd"]) <= 0.0 and see
			if can_atk and want_dist > 0.0 and dist < 14.0:
				e["state"] = "windup"
				e["tt"] = float(e["windup"])
			elif can_atk and dist < reach:
				e["state"] = "windup"
				e["tt"] = float(e["windup"])
			elif can_atk and (kind == "ogre" or kind == "boss" or kind == "golem" or kind == "beetle") and dist > 4.0 and dist < 11.0 and randf() < 0.012:
				e["state"] = "windup"
				e["tt"] = 0.9
				e["pending_charge"] = true
	en.global_position = Vector3(pos.x, en.global_position.y, pos.z)

func _enemy_strike(e: Dictionary, _en: Node3D, pos: Vector3, dir: Vector3, dist: float) -> void:
	var kind: String = e["kind"]
	if bool(e.get("pending_charge", false)):
		e["pending_charge"] = false
		e["state"] = "charge"
		e["tt"] = 0.9
		e["cdir"] = dir
		e["hit"] = false
		return
	if kind == "archer" or kind == "ghost" or kind == "fire_el" or kind == "cultist" or kind == "necro":
		var from := pos + Vector3(0, 1.1, 0)
		var aim := player.global_position + Vector3(0, -0.2, 0) - from
		match kind:
			"archer": _spawn_proj(from + dir * 0.5, aim, 11.0, false, float(e["dmg"]), Color(0.9, 0.8, 0.5), 0.6, {"elem": "arrow"})
			"ghost": _spawn_proj(from + dir * 0.5, aim, 7.0, false, float(e["dmg"]), Color(0.6, 0.8, 1.0), 1.0)
			"fire_el": _spawn_proj(from + dir * 0.5, aim, 9.0, false, float(e["dmg"]), Color(1.0, 0.5, 0.15), 1.2, {"burn": true})
			"cultist": _spawn_proj(from + dir * 0.5, aim, 6.0, false, float(e["dmg"]), Color(0.7, 0.3, 1.0), 1.0, {"ehoming": 1.6})
			"necro": _spawn_proj(from + dir * 0.5, aim, 8.0, false, float(e["dmg"]), Color(0.4, 1.0, 0.5), 0.9)
		e["cd"] = randf_range(1.6, 2.6)
		return
	if kind == "shroom":
		_spore_cloud(pos, 2.6, false)
		e["hp"] = 0.0
		return
	if kind == "ogre" or kind == "boss":
		_burst(pos + dir * 1.5, Color(0.6, 0.5, 0.4), 14, 5.0)
		shake = maxf(shake, 0.3)
	var face: Vector3 = e["face"]
	if dist < float(e["reach"]) + 0.5 and face.dot(dir) > 0.4:
		_hurt_player(float(e["dmg"]), pos, e)


func _summon(pos: Vector3, kind: String, n: int) -> void:
	var cnt := 0
	for o: Dictionary in enemies:
		if bool(o.get("minion", false)):
			cnt += 1
	for k in range(n):
		if cnt >= 8:
			return
		var c := _cell_of(pos) + Vector2i(randi_range(-2, 2), randi_range(-2, 2))
		if not _walk(c):
			continue
		_spawn_enemy(_cc(c), kind)
		var m: Dictionary = enemies[enemies.size() - 1]
		m["aggro"] = true
		m["minion"] = true
		m["gold"] = 0
		_burst(_cc(c) + Vector3(0, 0.5, 0), Color(0.5, 1.0, 0.6), 10, 3.0)
		cnt += 1

func _ring(pos: Vector3, n: int, spd: float, dmg: float, col: Color, ex: Dictionary = {}) -> void:
	for k in range(n):
		var ang := TAU * float(k) / float(n) + _t
		_spawn_proj(pos + Vector3(0, 1.2, 0), Vector3(cos(ang), 0, sin(ang)), spd, false, dmg, col, 1.0, ex)

func _spray(pos: Vector3, n: int, spd: float, dmg: float, col: Color, ex: Dictionary = {}) -> void:
	var from := pos + Vector3(0, 1.2, 0)
	var aim := player.global_position - from
	for k in range(n):
		var a := (float(k) - float(n - 1) * 0.5) * 0.16
		_spawn_proj(from, aim.rotated(Vector3.UP, a), spd, false, dmg, col, 1.0, ex)

func _blink(e: Dictionary, near: float) -> void:
	var en: Node3D = e["node"]
	for t in range(20):
		var c := _cell_of(player.global_position) + Vector2i(randi_range(-3, 3), randi_range(-3, 3))
		var p := _cc(c)
		if _walk(c) and p.distance_to(player.global_position) > near and _free_at(p, float(e["rad"])):
			_burst(en.global_position + Vector3(0, 0.6, 0), Color(0.7, 0.3, 1.0), 10, 3.0)
			en.global_position = Vector3(p.x, en.global_position.y, p.z)
			_burst(p + Vector3(0, 0.6, 0), Color(0.7, 0.3, 1.0), 10, 3.0)
			return

func _enemy_skill(e: Dictionary, pos: Vector3, _dir: Vector3, dist: float) -> void:
	var kind: String = e["kind"]
	var dmg: float = e["dmg"]
	match kind:
		"imp":
			e["skill_cd"] = randf_range(3.0, 5.0)
			if dist > 3.0:
				_blink(e, 2.0)
		"necro":
			e["skill_cd"] = randf_range(6.0, 9.0)
			_summon(pos, "skeleton", 2)
		"wraith":
			e["skill_cd"] = randf_range(4.0, 6.0)
			if dist > 4.0:
				_blink(e, 2.5)
		"boss":
			var half := float(e["hp"]) < float(e["max_hp"]) * 0.5
			e["skill_cd"] = randf_range(3.0, 4.5) * (0.65 if half else 1.0)
			var gc: Color = biome["glow"]
			match String(e["bk"]):
				"skelking":
					if randf() < 0.5:
						_summon(pos, "skeleton", 2 if not half else 3)
					else:
						_ring(pos, 12, 7.0, dmg * 0.5, Color(0.95, 0.9, 0.7))
				"sporemother":
					if randf() < 0.45:
						_summon(pos, "shroom", 3)
					else:
						_spray(pos, 7 if half else 5, 8.0, dmg * 0.5, Color(0.6, 1.0, 0.3), {"poison": true})
				"sorrow":
					_ring(pos, 18 if half else 14, 6.5, dmg * 0.5, Color(0.5, 0.75, 1.0), {"slow": true})
					if randf() < 0.5:
						_blink(e, 4.0)
				"forgelord":
					_spray(pos, 9 if half else 7, 10.0, dmg * 0.55, Color(1.0, 0.45, 0.1), {"burn": true})
					if half and randf() < 0.4:
						_summon(pos, "fire_el", 2)
				_:
					var r := randf()
					if r < 0.35:
						_ring(pos, 20 if half else 16, 7.0, dmg * 0.5, gc)
					elif r < 0.65:
						for k in range(3):
							_spawn_proj(pos + Vector3(0, 1.5, 0), Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)), 5.0, false, dmg * 0.6, Color(0.7, 0.3, 1.0), 1.3, {"ehoming": 1.8})
					else:
						_summon(pos, "wraith", 2)
		_:
			e["skill_cd"] = 99.0

func _update_orbs(delta: float) -> void:
	var n := int(S.get("orbs", 0))
	while orb_nodes.size() < n:
		var s := _sprite3d(_relic_tex("orbs"), 0.03, 0.0)
		s.shaded = false
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(s)
		orb_nodes.append(s)
	while orb_nodes.size() > n:
		orb_nodes.pop_back().queue_free()
	orb_ang += delta * 3.0
	for i in orb_nodes.size():
		var a := orb_ang + TAU * float(i) / float(orb_nodes.size())
		var o := orb_nodes[i]
		o.global_position = player.global_position + Vector3(cos(a) * 1.8, 0.0, sin(a) * 1.8)
		for e: Dictionary in enemies:
			var en: Node3D = e["node"]
			if is_instance_valid(en) and float(e["orb_cd"]) <= 0.0 and Vector2(o.global_position.x - en.global_position.x, o.global_position.z - en.global_position.z).length() < 0.9:
				e["orb_cd"] = 0.5
				_hit_enemy(e, 3.0 * _power(), en.global_position - player.global_position, 4.0)

# ───────────────────────── БОЙ ИГРОКА ─────────────────────────

func _attack() -> void:
	if attack_cd > 0.0 or blocking or guard_break > 0.0:
		return
	var w := _weapon()
	var typ: String = w.get("type", "melee")
	var dmg: float = float(w["dmg"]) + float(level - 1) * 0.5
	var rate: float = maxf(0.3, float(S.get("rate", 1.0)))
	var dir := -cam.global_transform.basis.z
	var from := cam.global_position + dir * 0.6 + Vector3(0, -0.15, 0)
	match typ:
		"magic":
			var mc: float = float(w["mana"]) * (0.6 if bool(S.get("grimoire", false)) else 1.0)
			if mana < mc:
				_popup(player.global_position + _look_flat() * 1.5 + Vector3(0, 0.6, 0), "нет маны", Color(0.5, 0.7, 1.0))
				attack_cd = 0.4
				return
			mana -= mc
			attack_cd = float(w["cd"]) / rate
			swing_t = 0.6
			var elem: String = w["elem"]
			var n := 1 + int(S.get("pel", 0))
			if elem == "spark":
				n += 2
			_fire(from, dir, float(w["speed"]), dmg, ELEM[elem], 1.0, elem, int(S.get("pierce", 0)), 0.14 if elem == "spark" else 0.1, n)
			_noise_at(player.global_position, 6.0)
		"bow":
			var sc: float = w["stam"]
			if stamina < sc:
				_popup(player.global_position + _look_flat() * 1.5 + Vector3(0, 0.6, 0), "нет сил", Color(1.0, 0.9, 0.4))
				attack_cd = 0.3
				return
			if not bool(S.get("quiver", false)):
				stamina -= sc
			attack_cd = float(w["cd"]) / rate
			swing_t = 0.6
			var knives := w.has("fan")
			_fire(from, dir, float(w["speed"]), dmg, Color(0.85, 0.88, 0.95) if knives else Color(0.95, 0.9, 0.7), 0.6, "arrow",
				int(w.get("pierce", 0)) + int(S.get("pierce", 0)), 0.12 if knives else 0.08, int(w.get("fan", 1)) + int(S.get("pel", 0)))
		_:
			var cost: float = w["stam"]
			if stamina < cost * 0.4:
				_popup(player.global_position + _look_flat() * 1.5 + Vector3(0, 0.6, 0), "нет сил", Color(1.0, 0.9, 0.4))
				attack_cd = 0.4
				return
			stamina = maxf(0.0, stamina - cost)
			attack_cd = float(w["cd"]) / rate
			swing_t = 1.0
			swing_pending = true

func _fire(from: Vector3, dir: Vector3, spd: float, dmg: float, col: Color, size: float, elem: String, pierce: int, spread: float, n: int) -> void:
	for k in range(n):
		var a := (float(k) - float(n - 1) * 0.5) * spread
		var d := dir.rotated(Vector3.UP, a)
		var ex := {"elem": elem, "pierce": pierce, "bounce": int(S.get("bounce", 0)), "homing": float(S.get("homing", 0.0)),
			"bomb": bool(S.get("bomb", false))}
		if elem == "dark":
			ex["homing"] = float(ex["homing"]) + 3.0
		var big := float(S.get("big", 1.0))
		_spawn_proj(from, d, spd, true, dmg * (1.0 if n == 1 else 0.8), col, size * big, ex)

func _do_melee_hit() -> void:
	var w := _weapon()
	if String(w.get("type", "melee")) != "melee" or not w.has("reach"):
		return
	var reach: float = w["reach"]
	var arc: float = w.get("arc", 0.45)
	var dmg: float = float(w["dmg"]) + float(level - 1) * 0.5
	var stun: float = w.get("stun", 0.0)
	dmg *= 1.0 + float(S.get("melee", 0.0))
	var ench: String = w.get("ench", "")
	var look := _look_flat()
	var pp := player.global_position
	var hit_any := false
	for e: Dictionary in enemies.duplicate():
		var en: Node3D = e["node"]
		if not is_instance_valid(en):
			continue
		var to_e := en.global_position - pp
		to_e.y = 0.0
		if to_e.length() <= reach + float(e["rad"]) and look.dot(to_e.normalized()) >= arc and _los(pp, en.global_position):
			_hit_enemy(e, dmg, look, 6.0, stun, ench)
			if randf() < float(S.get("double", 0.0)):
				_hit_enemy(e, dmg * 0.7, look, 2.0, 0.0, ench)
			hit_any = true
	# клинок сбивает вражеские снаряды
	for p: Dictionary in projectiles:
		if bool(p["fp"]):
			continue
		var pn: Node3D = p["node"]
		if is_instance_valid(pn):
			var tp := pn.global_position - pp
			tp.y = 0.0
			if tp.length() < reach and look.dot(tp.normalized()) > 0.4:
				p["life"] = 0.0
				_popup(pn.global_position, "отбито", Color(0.8, 0.9, 1.0))
	for i in range(barrels.size() - 1, -1, -1):
		var b: Dictionary = barrels[i]
		var bp: Vector3 = b["pos"]
		var tb := bp - pp
		tb.y = 0.0
		if tb.length() <= reach + 0.4 and look.dot(tb.normalized()) >= 0.3:
			_break_barrel(i)
			hit_any = true
	var dist := 0.6
	var dig := int(w.get("dig", 0))
	var look3 := -cam.global_transform.basis.z
	while dist <= reach + 0.6:
		var c := _cell_of(pp + look * dist)
		var tl := _tile(c)
		if tl == CRACK:
			_break_crack(c)
			hit_any = true
			break
		if tl == DOOR:
			_hit_door(c, 1 + dig)
			hit_any = true
			break
		if tl == ROCK:
			if dig > 0 and look3.y > -0.8:
				_mine_hit(c, dig + (1 if float(w["rarity"]) >= 2 else 0))
				hit_any = true
			elif dist < 1.4:
				_burst(pp + look * (dist - 0.2) + Vector3(0, 0.6, 0), Color(0.7, 0.7, 0.7), 3, 2.0)
			break
		dist += 0.3
	if hit_any:
		shake = maxf(shake, 0.08)
	_noise_at(pp, 5.0)

func _blast(pos: Vector3, dmg: float, rad: float, col: Color) -> void:
	# взрыв игрока: ранит только врагов
	_burst(pos, col, 18, 6.0)
	shake = maxf(shake, 0.15)
	for e: Dictionary in enemies.duplicate():
		var en: Node3D = e["node"]
		if is_instance_valid(en) and en.global_position.distance_to(pos) < rad:
			_hit_enemy(e, dmg, en.global_position - pos, 6.0)
	for i in range(barrels.size() - 1, -1, -1):
		if (barrels[i]["pos"] as Vector3).distance_to(pos) < rad:
			_break_barrel(i)

# ───────────────────────── СНАРЯДЫ ─────────────────────────

func _spawn_proj(pos: Vector3, dir: Vector3, spd: float, fp: bool, dmg: float, col: Color, big := 1.0, ex: Dictionary = {}) -> void:
	var m := MeshInstance3D.new()
	var elem: String = ex.get("elem", "")
	if elem == "arrow":
		var bm := BoxMesh.new()
		bm.size = Vector3(0.04, 0.04, 0.7)
		m.mesh = bm
		m.material_override = _mat(col, 0.6)
	else:
		var sp := SphereMesh.new()
		sp.radius = 0.16
		sp.height = 0.32
		sp.radial_segments = 8
		sp.rings = 4
		m.mesh = sp
		m.material_override = _mat(col, 2.5)
	m.scale = Vector3.ONE * big
	m.position = pos
	world_root.add_child(m)
	var v := dir.normalized() * spd
	if elem == "arrow" and v.length() > 0.1:
		m.look_at_from_position(pos, pos + v, Vector3.UP if absf(v.normalized().y) < 0.99 else Vector3.RIGHT)
	var p := {"node": m, "vel": v, "fp": fp, "dmg": dmg, "life": 3.5, "col": col, "hit": [], "big": big}
	p.merge(ex)
	projectiles.append(p)

func _nearest_enemy(pos: Vector3, maxd: float, skip: Array) -> Dictionary:
	var best: Dictionary = {}
	var bd := maxd
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if not is_instance_valid(en) or skip.has(en.get_instance_id()):
			continue
		var d := en.global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = e
	return best

func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		if i >= projectiles.size():
			continue
		var p: Dictionary = projectiles[i]
		var pn: MeshInstance3D = p["node"]
		if not is_instance_valid(pn):
			projectiles.remove_at(i)
			continue
		p["life"] = float(p["life"]) - delta
		var vel: Vector3 = p["vel"]
		var fp: bool = p["fp"]
		if fp and float(p.get("homing", 0.0)) > 0.0:
			var tgt := _nearest_enemy(pn.global_position, 10.0, p["hit"])
			if not tgt.is_empty():
				var tn: Node3D = tgt["node"]
				var want := (tn.global_position + Vector3(0, float(tgt["h"]) * 0.5, 0) - pn.global_position).normalized() * vel.length()
				vel = vel.lerp(want, clampf(float(p["homing"]) * delta, 0.0, 1.0))
				p["vel"] = vel
		if not fp and float(p.get("ehoming", 0.0)) > 0.0:
			var want2 := (player.global_position - pn.global_position).normalized() * vel.length()
			vel = vel.lerp(want2, clampf(float(p["ehoming"]) * delta, 0.0, 1.0))
			p["vel"] = vel
		var old := pn.global_position
		var pos := old + vel * delta
		pn.global_position = pos
		var c := _cell_of(pos)
		var dead := float(p["life"]) <= 0.0 or pos.y < 0.05
		var tl := _tile(c)
		if (tl != FLOOR and tl != CHASM) or pos.y > ceil_h[_idx(clampi(c.x, 0, MAP_W - 1), clampi(c.y, 0, MAP_H - 1))]:
			if tl == CRACK and fp:
				_break_crack(c)
			if tl == DOOR and fp:
				_hit_door(c, 1)
			if fp and int(p.get("bounce", 0)) > 0 and tl != CRACK and pos.y > 0.05:
				p["bounce"] = int(p["bounce"]) - 1
				var oc := _cell_of(old)
				if _cell_of(Vector3(pos.x, 0, old.z)) != oc and not _walk(_cell_of(Vector3(pos.x, 0, old.z))):
					vel.x = -vel.x
				if _cell_of(Vector3(old.x, 0, pos.z)) != oc and not _walk(_cell_of(Vector3(old.x, 0, pos.z))):
					vel.z = -vel.z
				if pos.y > ceil_h[_idx(clampi(c.x, 0, MAP_W - 1), clampi(c.y, 0, MAP_H - 1))]:
					vel.y = -absf(vel.y)
				p["vel"] = vel
				pn.global_position = old
				continue
			dead = true
		var elem: String = p.get("elem", "")
		if not dead and fp:
			var hits: Array = p["hit"]
			for e: Dictionary in enemies.duplicate():
				var en: Node3D = e["node"]
				if not is_instance_valid(en) or hits.has(en.get_instance_id()):
					continue
				var d := en.global_position - pos
				var cy := en.global_position.y + float(e["h"]) * 0.5
				if Vector2(d.x, d.z).length() < float(e["rad"]) + 0.25 * float(p["big"]) and absf(cy - pos.y) < float(e["h"]) * 0.5 + 0.5:
					hits.append(en.get_instance_id())
					_hit_enemy(e, float(p["dmg"]), vel, 4.0, 0.0, elem)
					_proj_effect(p, pos, e)
					if int(p.get("pierce", 0)) > 0:
						p["pierce"] = int(p["pierce"]) - 1
					else:
						dead = true
						break
			if not dead:
				for bi in range(barrels.size() - 1, -1, -1):
					if (barrels[bi]["pos"] as Vector3).distance_to(Vector3(pos.x, 0.5, pos.z)) < 0.7:
						_break_barrel(bi)
						dead = true
						break
		elif not dead:
			var pd := player.global_position - pos
			pd.y = 0.0
			if pd.length() < 0.55 and absf(pos.y - 1.0) < 1.2:
				var hp0 := player_hp
				_hurt_player(float(p["dmg"]), pos - vel.normalized() * 2.0)
				if player_hp < hp0:
					if bool(p.get("poison", false)):
						timed["poison"] = maxf(float(timed.get("poison", 0.0)), 3.0)
					if bool(p.get("burn", false)):
						timed["burn"] = 3.0
					if bool(p.get("slow", false)):
						timed["slowed"] = 2.0
				dead = true
		if dead:
			if fp and (bool(p.get("bomb", false)) or elem == "fire") and not p.has("boomed"):
				_proj_effect(p, pos, {})
			_burst(pos, p["col"], 4, 2.0)
			pn.queue_free()
			projectiles.erase(p)

func _proj_effect(p: Dictionary, pos: Vector3, e: Dictionary) -> void:
	var elem: String = p.get("elem", "")
	if (elem == "fire" or bool(p.get("bomb", false))) and not p.has("boomed"):
		p["boomed"] = true
		_blast(pos, float(p["dmg"]) * 0.5, 2.2 * float(p["big"]), Color(1.0, 0.55, 0.15))
	if (elem == "bolt" or elem == "storm") and not e.is_empty():
		var en: Node3D = e["node"]
		var skip: Array = [en.get_instance_id()]
		var from := en.global_position
		for k in range(4 if elem == "storm" else 2):
			var nx := _nearest_enemy(from, 6.0, skip)
			if nx.is_empty():
				break
			var nn: Node3D = nx["node"]
			skip.append(nn.get_instance_id())
			for s in range(5):
				_burst(from.lerp(nn.global_position, float(s) / 5.0) + Vector3(0, 0.8, 0), ELEM["bolt"], 1, 0.5)
			_hit_enemy(nx, float(p["dmg"]) * 0.6, nn.global_position - from, 2.0, 0.3, "bolt")
			from = nn.global_position

# ───────────────────────── БОЧКИ И ЛУТ ─────────────────────────

func _break_barrel(i: int) -> void:
	if i < 0 or i >= barrels.size():
		return
	var b: Dictionary = barrels[i]
	var pos: Vector3 = b["pos"]
	var node: Node3D = b["node"]
	barrels.remove_at(i)
	if is_instance_valid(node):
		node.queue_free()
	_burst(pos, Color(0.5, 0.35, 0.2), 14, 4.0)
	_noise_at(pos, 9.0)
	if bool(b["explosive"]):
		_explode(pos)
		return
	var luck := float(S.get("luck", 0.0))
	var roll := randf() - luck
	if roll < 0.5:
		_drop_gold(pos, randi_range(2 + floor_level * 2, 6 + floor_level * 5))
		if luck > 0.0 and randf() < luck * 2.0:
			_drop_gold(pos, randi_range(2, 6))
	elif roll < 0.58:
		_drop_item(pos, _make_potion())
	elif roll < 0.63:
		_drop_item(pos, _make_heal())
	elif roll < 0.67 and bool(b["crate"]):
		_drop_item(pos, _make_item(_random_slot()))
	elif roll < 0.675 + luck * 0.1:
		_drop_relic(pos, _roll_relic())
		_say("В бочке что-то блестит!", 2.0)
	elif roll < 0.7:
		# сюрприз: крысы!
		for k in range(2):
			_spawn_enemy(_scatter(pos), "rat")
			enemies[enemies.size() - 1]["aggro"] = true
		_popup(pos + Vector3(0, 0.8, 0), "крысы!", Color(1.0, 0.5, 0.4))
	elif randf() < 0.3:
		_popup(pos + Vector3(0, 0.6, 0), "пусто", Color(0.7, 0.7, 0.7))

func _drop_gold(pos: Vector3, amount: int) -> void:
	amount = maxi(1, int(round(float(amount) * float(S.get("goldm", 1.0)))))
	var p := _scatter(pos)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0.0, p.z)
	world_root.add_child(root)
	var n := clampi(amount / 6 + 1, 1, 4)
	for k in range(n):
		var s := _sprite3d(_tex("coin"), 0.022, 0.2 + float(k) * 0.06)
		s.shaded = false
		s.position.x = randf_range(-0.15, 0.15)
		s.position.z = randf_range(-0.15, 0.15)
		root.add_child(s)
	pickups.append({"node": root, "kind": "gold", "amount": amount, "t": 0.4})

func _drop_relic(pos: Vector3, rid: String) -> void:
	var p := _scatter(pos)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0.0, p.z)
	world_root.add_child(root)
	var s := _sprite3d(_relic_tex(rid), 0.03, 0.6)
	s.shaded = false
	root.add_child(s)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.9, 0.5)
	l.light_energy = 0.8
	l.omni_range = 3.0
	l.position.y = 0.6
	root.add_child(l)
	pickups.append({"node": root, "kind": "relic", "id": rid, "t": 0.8, "spr": s})

func _drop_item(pos: Vector3, it: Dictionary, thrown := false) -> void:
	if it.is_empty():
		return
	var p := _scatter(pos)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0.0, p.z)
	world_root.add_child(root)
	var col: Color = RARITY_COLORS[int(it.get("rarity", 0))]
	var s := _sprite3d(_item_tex(it), 0.028, 0.35)
	s.shaded = false
	root.add_child(s)
	var lab := _label3d(_iname(it), col, 0.85, 30)
	lab.pixel_size = 0.006
	lab.visibility_range_end = 6.0
	root.add_child(lab)
	if int(it.get("rarity", 0)) >= 2:
		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = 0.7
		l.omni_range = 3.0
		l.position.y = 0.4
		root.add_child(l)
	var pk := {"node": root, "kind": "item", "item": it, "t": 2.5 if thrown else 0.6, "thrown": thrown, "spr": s}
	pickups.append(pk)
	interacts.append({"kind": "item", "pos": Vector3(p.x, 0.5, p.z), "node": root, "pickup": pk})

func _take_item(pk: Dictionary) -> bool:
	var item: Dictionary = pk["item"]
	if not _add_to_inv(item):
		_say("Инвентарь полон!", 1.5)
		return false
	_popup((pk["node"] as Node3D).global_position + Vector3(0, 0.9, 0), "+ " + _iname(item), RARITY_COLORS[int(item.get("rarity", 0))])
	var n: Node3D = pk["node"]
	if is_instance_valid(n):
		n.queue_free()
	pickups.erase(pk)
	for it: Dictionary in interacts:
		if it.has("pickup") and is_same(it["pickup"], pk):
			interacts.erase(it)
			break
	cur_interact = {}
	_recalc()
	return true

func _update_pickups(delta: float) -> void:
	var pp := player.global_position
	for i in range(pickups.size() - 1, -1, -1):
		if i >= pickups.size():
			continue
		var pk: Dictionary = pickups[i]
		var n: Node3D = pk["node"]
		if not is_instance_valid(n):
			pickups.remove_at(i)
			continue
		var kind: String = pk["kind"]
		pk["t"] = maxf(0.0, float(pk["t"]) - delta)
		if pk.has("spr"):
			(pk["spr"] as Node3D).position.y = (0.6 if kind == "relic" else 0.35) + sin(_t * 3.0 + float(i)) * 0.06
		var d := pp - n.global_position
		d.y = 0.0
		if float(pk["t"]) > 0.0:
			continue
		if kind == "item":
			if not bool(pk.get("thrown", false)) and d.length() < 0.9:
				if _add_to_inv_check(pk["item"]):
					_take_item(pk)
				elif not bool(pk.get("full_warned", false)):
					pk["full_warned"] = true
					_say("Инвентарь полон!", 1.5)
			continue
		var mrad := 9.0 if bool(S.get("magnet", false)) else 2.5
		if kind == "gold" and d.length() < mrad:
			n.global_position += d.normalized() * minf(d.length(), (14.0 if mrad > 3.0 else 6.0) * delta)
		if d.length() < 0.8:
			if kind == "gold":
				var a: int = pk["amount"]
				sv["gold"] = int(sv["gold"]) + a
				run_gold += a
				gold_flash = 0.4
				_popup(n.global_position + Vector3(0, 0.8, 0), "+%d зол." % a, Color(1.0, 0.85, 0.3))
			elif kind == "relic":
				var rid: String = pk["id"]
				_apply_relic(rid)
				relic_flash = 1.0
				if rid != "chaos":
					_say("%s\n%s" % [RELICS[rid][0], RELICS[rid][1]], 3.5)
			n.queue_free()
			pickups.remove_at(i)

func _add_to_inv_check(it: Dictionary) -> bool:
	for x: Dictionary in inv:
		if x.is_empty() or _stackable(x, it):
			return true
	return false

# ───────────────────────── ВЗАИМОДЕЙСТВИЕ ─────────────────────────

func _find_interact() -> Dictionary:
	var best: Dictionary = {}
	var bs := -99.0
	var look := _look_flat()
	var pp := player.global_position
	for it: Dictionary in interacts:
		var k: String = it["kind"]
		if (k == "chest" and bool(it["open"])) or (k == "altar" and bool(it["taken"])) or bool(it.get("used", false)):
			continue
		var d: Vector3 = (it["pos"] as Vector3) - pp
		d.y = 0.0
		var dist := d.length()
		if dist > 2.6:
			continue
		var dt := look.dot(d.normalized()) if dist > 0.01 else 1.0
		if dt < 0.55 and dist > 1.2:
			continue
		var sc := dt - dist * 0.2
		if sc > bs:
			bs = sc
			best = it
	return best

func _interact_text(it: Dictionary) -> String:
	match String(it["kind"]):
		"chest": return "[E] Открыть сундук"
		"stairs": return "[E] Спуститься на этаж %d" % (floor_level + 1)
		"merchant": return "[E] Торговать (золото: %d)" % int(sv["gold"])
		"exit": return "[E] Вернуться на привал с победой"
		"altar":
			var rid: String = it["relic"]
			return "[E] Взять реликвию: %s — %s" % [RELICS[rid][0], RELICS[rid][1]]
		"item":
			var item: Dictionary = (it["pickup"] as Dictionary)["item"]
			return "[E] Подобрать: %s" % _iname(item)
		"devil":
			var drid: String = it["relic"]
			return "[E] Отдать 8 здоровья навсегда за: %s — %s" % [RELICS[drid][0], RELICS[drid][1]]
		"fountain": return "[E] Испить из фонтана"
		"wheel": return "[E] Крутануть колесо фортуны (%d зол.)" % _wheel_cost()
		"shrine": return "[E] Помолиться в святилище"
		"door": return "[E] Открыть дверь  ·  [V] выбить пинком"
	return ""

func _interact() -> void:
	var it := cur_interact
	if it.is_empty():
		return
	match String(it["kind"]):
		"door":
			_open_door(it["door"], true)
		"chest":
			it["open"] = true
			var lid: Node3D = it["lid"]
			var tw := lid.create_tween()
			tw.tween_property(lid, "rotation:x", -1.9, 0.35).set_trans(Tween.TRANS_BACK)
			var q: int = it["quality"]
			var pos: Vector3 = it["pos"]
			var toward := player.global_position - pos
			toward.y = 0.0
			var drop_at := pos + toward.normalized() * 0.9
			var luck := float(S.get("luck", 0.0))
			_drop_gold(drop_at, int(randi_range(8, 18) * (1.0 + float(floor_level) * 0.5) * (1.0 + float(q) * 0.6)))
			if q >= 1 or randf() < 0.55 + luck:
				_drop_item(drop_at, _make_item(_random_slot(), q + 1))
			if randf() < 0.4 + 0.2 * float(q) + luck:
				_drop_item(drop_at, _make_potion())
			if randf() < 0.25:
				_drop_item(drop_at, _make_heal())
			if randf() < 0.06 + 0.12 * float(q) + luck * 0.5:
				_drop_relic(drop_at, _roll_relic())
			if q >= 2:
				_say("Тайник! Здесь кто-то прятал ценности", 2.5)
			elif randf() < 0.08:
				# сундук-мимик
				_spawn_enemy(_scatter(drop_at), "spider")
				enemies[enemies.size() - 1]["aggro"] = true
				_say("Из сундука выползает паук!", 1.8)
			_burst(pos + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.4), 12, 3.0)
			_noise_at(pos, 6.0)
		"item":
			_take_item(it["pickup"])
		"altar":
			it["taken"] = true
			var rid: String = it["relic"]
			var spr: Node3D = it["spr"]
			if is_instance_valid(spr):
				spr.visible = false
			_apply_relic(rid)
			relic_flash = 1.0
			_burst((it["pos"] as Vector3) + Vector3(0, 1.0, 0), theme["glow"], 20, 4.0)
			if rid != "chaos":
				_say("%s\n%s" % [RELICS[rid][0], RELICS[rid][1]], 3.5)
		"devil":
			it["used"] = true
			var drid: String = it["relic"]
			(it["spr"] as Node3D).visible = false
			S["hp"] = float(S["hp"]) - 8.0
			_apply_relic(drid)
			player_hp = minf(player_hp, max_hp)
			hurt_flash = 0.8
			relic_flash = 0.6
			_burst((it["pos"] as Vector3) + Vector3(0, 1.0, 0), Color(1.0, 0.1, 0.15), 24, 4.0)
			if drid != "chaos":
				_say("Сделка заключена.\n%s — %s" % [RELICS[drid][0], RELICS[drid][1]], 3.5)
			(it["light"] as OmniLight3D).light_energy = 0.3
		"fountain":
			it["used"] = true
			(it["water"] as Node3D).visible = false
			(it["light"] as OmniLight3D).light_energy = 0.2
			if randf() < 0.7:
				player_hp = max_hp
				mana = max_mana
				_say("Прохладная вода. Силы вернулись!", 2.5)
				_burst(player.global_position + _look_flat(), Color(0.4, 0.8, 1.0), 16, 3.0)
			else:
				var ks: Array = POTION_FX.keys()
				var eff: String = ks[randi() % ks.size()]
				_potion_effect(eff)
				_say("Вода странная на вкус...\n%s: %s" % [POTION_FX[eff][0], POTION_FX[eff][1]], 3.5)
		"wheel":
			var cost := _wheel_cost()
			if int(sv["gold"]) < cost:
				_say("Не хватает золота (нужно %d)" % cost, 1.5)
				return
			sv["gold"] = int(sv["gold"]) - cost
			run_gold -= cost
			it["uses"] = int(it["uses"]) + 1
			var wh: Node3D = it["wheel"]
			var tw2 := wh.create_tween()
			tw2.tween_property(wh, "rotation:z", wh.rotation.z + TAU * 3.0 + randf() * TAU, 1.0).set_ease(Tween.EASE_OUT)
			var at: Vector3 = (it["pos"] as Vector3) + (player.global_position - (it["pos"] as Vector3)).normalized() * 0.9
			var r := randf() - float(S.get("luck", 0.0)) * 0.5
			if r < 0.06:
				_drop_relic(at, _roll_relic())
				_say("ДЖЕКПОТ! Реликвия!", 2.5)
			elif r < 0.2:
				_drop_item(at, _make_item(_random_slot(), 2))
				_say("Выигрыш: вещь!", 2.0)
			elif r < 0.4:
				_drop_gold(at, cost * 3)
				_say("Утроил ставку!", 2.0)
			elif r < 0.55:
				_drop_item(at, _make_potion())
				_say("Выигрыш: зелье", 2.0)
			elif r < 0.68:
				_summon((it["pos"] as Vector3), String((biome["mobs"] as Array)[randi() % 4]), 2)
				_say("Колесо разгневалось!", 2.0)
			else:
				_say("Пусто. Ещё разок?", 1.5)
			if int(it["uses"]) >= 4:
				it["used"] = true
				_say("Колесо сломалось.", 2.0)
		"shrine":
			it["used"] = true
			(it["gem"] as Node3D).visible = false
			(it["light"] as OmniLight3D).light_energy = 0.2
			var bl := randi() % 6
			match bl:
				0:
					S["dmg"] = float(S["dmg"]) + 0.1
					_say("Благословение силы: +10% урона", 3.0)
				1:
					S["hp"] = float(S["hp"]) + 8.0
					_recalc()
					player_hp += 8.0
					_say("Благословение жизни: +8 к здоровью", 3.0)
				2:
					S["crit"] = float(S["crit"]) + 0.06
					_say("Благословение удачи: +6% крита", 3.0)
				3:
					S["spd"] = float(S["spd"]) + 0.07
					_say("Благословение ветра: +7% скорости", 3.0)
				4:
					S["armor"] = float(S.get("armor", 0.0)) + 1.5
					_say("Благословение камня: +1.5 брони", 3.0)
				_:
					_drop_relic((it["pos"] as Vector3) + (player.global_position - (it["pos"] as Vector3)).normalized() * 0.9, _roll_relic())
					_say("Святилище одаривает реликвией!", 3.0)
			_recalc()
			relic_flash = 0.5
		"stairs":
			_next_floor()
		"merchant":
			_open_inv(true)
		"exit":
			_end_run(true)

func _wheel_cost() -> int:
	return 10 + floor_level * 4

# ───────────────────────── ЭКРАНЫ И МЕНЮ ─────────────────────────

func _set_scr(s: String) -> void:
	scr = s
	inv_root.visible = s == "inv" or s == "shop"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if s == "play" else Input.MOUSE_MODE_VISIBLE

func _go_title() -> void:
	_set_scr("title")
	dlg = ""
	_set_menu(["Новый забег", "Таверна «Последний огонёк»", "Как играть", "Настройки", "Выход"], ["play", "tavern", "help", "settings", "quit"])

func _go_classes() -> void:
	_set_scr("classes")
	var labels: Array = []
	var ids: Array = []
	for i in CLASSES.size():
		labels.append(String(CLASSES[i]["name"]))
		ids.append(str(i))
	labels.append("Назад")
	ids.append("back")
	_set_menu(labels, ids)

func _go_camp(note := "") -> void:
	_set_scr("camp")
	dlg = note
	var pk: Dictionary = sv["perks"]
	var labels: Array = []
	var ids: Array = []
	for id: String in PERKS.keys():
		var p: Array = PERKS[id]
		if pk.has(id):
			labels.append("✓ %s — %s" % [p[0], p[1]])
		else:
			labels.append("%s — %s · %d зол." % [p[0], p[1], int(p[2])])
		ids.append(id)
	labels.append("Назад")
	ids.append("back")
	_set_menu(labels, ids)

func _go_settings() -> void:
	_set_scr("settings")
	_set_menu(["Чувствительность мыши: %.1f  (клик — больше)" % float(sv.get("sens", 1.0)),
		"Поле зрения: %d°  (клик — шире)" % int(sv.get("fov", 78.0)),
		"Полный экран: %s" % ("да" if bool(sv.get("full", false)) else "нет"),
		"Сбросить весь прогресс", "Назад"], ["sens", "fov", "full", "reset", "back"])

func _go_pause() -> void:
	_set_scr("pause")
	dlg = ""
	_set_menu(["Продолжить", "Инвентарь", "Как играть", "Настройки", "Сдаться"], ["resume", "inv", "help", "settings", "quit"])

func _pick(i: int) -> void:
	if i < 0 or i >= menu.size():
		return
	var id := menu_ids[i]
	if scr.begins_with("tav"):
		_tav_pick(id)
		return
	match scr:
		"title":
			match id:
				"play": _go_classes()
				"tavern": _go_tavern()
				"help":
					help_from = "title"
					_set_scr("help")
					_set_menu(["Назад"], ["back"])
				"settings":
					menu_from = "title"
					_go_settings()
				"quit": get_tree().quit()
		"classes":
			if id == "back":
				_go_title()
			else:
				_new_run(int(id))
		"camp":
			if id == "back":
				_go_tavern(" ")
				_tav_say("Потратил золото с умом? Тогда садись, расскажи, что купил.")
				return
			var pk: Dictionary = sv["perks"]
			var p: Array = PERKS[id]
			if pk.has(id):
				_go_camp("Это уже куплено.")
			elif int(sv["gold"]) < int(p[2]):
				_go_camp("Не хватает золота: нужно %d." % int(p[2]))
			else:
				sv["gold"] = int(sv["gold"]) - int(p[2])
				pk[id] = true
				_save()
				_go_camp("Куплено: %s — %s." % [p[0], p[1]])
		"settings":
			match id:
				"sens":
					var v := float(sv.get("sens", 1.0)) + 0.25
					sv["sens"] = 0.25 if v > 3.01 else v
				"fov":
					var fv := float(sv.get("fov", 78.0)) + 6.0
					sv["fov"] = 66.0 if fv > 102.0 else fv
				"full":
					sv["full"] = not bool(sv.get("full", false))
				"reset":
					_set_scr("reset")
					dlg = "Удалить весь прогресс: золото, улучшения, рекорды?"
					_set_menu(["Да, всё удалить", "Нет, оставить"], ["yes", "no"])
					return
				"back":
					_save()
					if menu_from == "pause":
						_go_pause()
					else:
						_go_title()
					return
			_apply_settings()
			_save()
			_go_settings()
		"help":
			if help_from == "pause":
				_go_pause()
			else:
				_go_title()
		"reset":
			if id == "yes":
				sv = _default_save()
				_save()
				_apply_settings()
			_go_title()
		"end":
			match id:
				"again": _go_classes()
				"tavern": _go_tavern()
				"title": _go_title()
		"pause":
			match id:
				"resume": _set_scr("play")
				"inv": _open_inv(false)
				"help":
					help_from = "pause"
					_set_scr("help")
					_set_menu(["Назад"], ["back"])
				"settings":
					menu_from = "pause"
					_go_settings()
				"quit":
					scr = "play"
					_end_run(false)

func _back() -> void:
	match scr:
		"classes", "reset", "end", "tavern": _go_title()
		"camp", "tav_talk", "tav_drink", "tav_reply": _go_tavern(" ")
		"help":
			if help_from == "pause":
				_go_pause()
			else:
				_go_title()
		"settings":
			_save()
			if menu_from == "pause":
				_go_pause()
			else:
				_go_title()
		"pause": _set_scr("play")

func _menu_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k := int((ev as InputEventKey).physical_keycode)
		if k >= KEY_1 and k <= KEY_9:
			_pick(k - KEY_1)
		elif k == KEY_ESCAPE:
			_back()
	if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mp := overlay.get_local_mouse_position()
		for i in rects.size():
			if rects[i].has_point(mp):
				_pick(i)
				return

# ───────────────────────── ВВОД ─────────────────────────

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: Key = (event as InputEventKey).physical_keycode
	if scr == "inv" or scr == "shop":
		if k == KEY_TAB or k == KEY_I or k == KEY_ESCAPE or (k == KEY_E and scr == "shop"):
			_close_inv()
			get_viewport().set_input_as_handled()
		elif k >= KEY_1 and k <= KEY_6:
			hot_sel = int(k - KEY_1)
			_recalc()
			_refresh_inv()
			get_viewport().set_input_as_handled()
		return
	if scr != "play":
		return
	if k == KEY_TAB or k == KEY_I:
		_open_inv(false)
		get_viewport().set_input_as_handled()
	elif k == KEY_ESCAPE:
		_go_pause()
		get_viewport().set_input_as_handled()
	elif k == KEY_Q:
		_quick_heal()
	elif k == KEY_V:
		_kick()
	elif k >= KEY_1 and k <= KEY_6:
		var n := int(k - KEY_1)
		var it: Dictionary = inv[n]
		if not it.is_empty() and (String(it["slot"]) == "heal" or String(it["slot"]) == "potion"):
			_drink(it)
		else:
			hot_sel = n
			_recalc()

func _quick_heal() -> void:
	for it: Dictionary in inv:
		if not it.is_empty() and String(it["slot"]) == "heal":
			_drink(it)
			return
	_say("Нет зелий лечения", 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if scr != "play" and scr != "inv" and scr != "shop":
		_menu_input(event)
		return
	if scr != "play":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: Key = (event as InputEventKey).physical_keycode
		if k == KEY_E:
			_interact()
		elif k == KEY_M:
			big_map = not big_map
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		player.rotate_y(-mm.relative.x * mouse_sens)
		head.rotate_x(-mm.relative.y * mouse_sens)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-80), deg_to_rad(80))
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			hot_sel = posmod(hot_sel + (1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), HOTBAR)
			_recalc()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_attack()

# ───────────────────────── ГЛАВНЫЙ ЦИКЛ ─────────────────────────

func _physics_process(delta: float) -> void:
	_t += delta
	dchars += delta * 55.0
	banner_t = maxf(0.0, banner_t - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta * 1.5)
	gold_flash = maxf(0.0, gold_flash - delta * 2.0)
	relic_flash = maxf(0.0, relic_flash - delta * 1.5)
	shake = maxf(0.0, shake - delta * 2.0)
	focus_t = maxf(0.0, focus_t - delta)
	for i in range(torch_lights.size()):
		if is_instance_valid(torch_lights[i]):
			torch_lights[i].light_energy = 1.7 + sin(_t * 9.0 + float(i) * 1.7) * 0.2 + sin(_t * 23.0 + float(i)) * 0.1
	if world_root.get_child_count() > 0:
		_update_fx(delta)
	if scr != "play":
		return
	# временные эффекты зелий
	var changed := false
	for key: String in timed.keys():
		timed[key] = float(timed[key]) - delta
		if float(timed[key]) <= 0.0:
			timed.erase(key)
			changed = true
	if changed:
		_recalc()
	spirit_t = maxf(0.0, spirit_t - delta)
	if timed.has("regen"):
		player_hp = minf(max_hp, player_hp + 2.0 * delta)
	if timed.has("burn"):
		if fmod(float(timed["burn"]), 0.5) < delta:
			player_hp = maxf(1.0, player_hp - 1.0)
			hurt_flash = maxf(hurt_flash, 0.2)
	if timed.has("poison"):
		poison_tick -= delta
		if poison_tick <= 0.0:
			poison_tick = 1.0
			player_hp = maxf(1.0, player_hp - 1.5)
			hurt_flash = maxf(hurt_flash, 0.25)
	kick_cd = maxf(0.0, kick_cd - delta)
	kick_t = maxf(0.0, kick_t - delta)
	floor_time += delta
	if not compass_on and floor_time > 50.0:
		compass_on = true
		_say("Чутьё подсказывает дорогу: стрелка вверху показывает путь к выходу.", 3.5)
	# падение в пропасть
	if falling > 0.0:
		falling += delta
		player.position.y = 1.0 - falling * falling * 18.0
		cam.rotation.z = falling * 0.6
		if falling > 0.6:
			cam.rotation.z = 0.0
			_fall_through()
		return
	env.fog_density = 0.035 + (0.25 if timed.has("blind") else 0.0)
	lantern.light_energy = 0.4 if timed.has("blind") else 1.5

	var sh := _shield()
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	guard_break = maxf(0.0, guard_break - delta)
	var want_block := (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and captured) or Input.is_physical_key_pressed(KEY_F)
	want_block = want_block and not sh.is_empty() and guard_break <= 0.0 and swing_t < 0.3
	if want_block and not blocking:
		block_t = 0.0
	blocking = want_block
	if blocking:
		block_t += delta
	attack_cd = maxf(0.0, attack_cd - delta)
	iframes = maxf(0.0, iframes - delta)
	block_vis = maxf(0.0, block_vis - delta * 4.0)

	var move_in := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if timed.has("confuse"):
		move_in = -move_in
	var fwd := _look_flat()
	var right := player.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var wish := fwd * (-move_in.y) + right * move_in.x
	if wish.length() > 1.0:
		wish = wish.normalized()
	var spd := MOVE_SPEED * (1.0 + speed_bonus)
	var pc := _cell_of(player.global_position)
	var in_pool := _inb(pc.x, pc.y) and pool_map.size() > 0 and pool_map[_idx(pc.x, pc.y)] == 1
	var pn: String = theme.get("pn", "")
	if in_pool and (pn == "вода" or pn == "чернила"):
		spd *= 0.6
	if timed.has("slowed"):
		spd *= 0.6
	var sprinting := Input.is_physical_key_pressed(KEY_SHIFT) and wish.length() > 0.1 and stamina > 1.0 and not blocking and move_in.y != 0.0
	if sprinting:
		spd *= SPRINT_MULT
		if not bool(S.get("feather", false)):
			stamina = maxf(0.0, stamina - SPRINT_COST * delta)
	elif blocking:
		spd *= float(sh["slow"])
	var regen := STAMINA_REGEN + stam_regen_bonus
	if blocking:
		regen *= 0.35
	if not sprinting and attack_cd <= 0.0:
		stamina = minf(MAX_STAMINA, stamina + regen * delta)
	var mr := MANA_REGEN + float(S.get("mregen", 0.0)) * 3.0 + (8.0 if timed.has("mana") else 0.0)
	mana = minf(max_mana, mana + mr * delta)
	var bfov := float(sv.get("fov", 78.0))
	cam.fov = lerpf(cam.fov, bfov + 6.0 if sprinting else bfov, delta * 6.0)
	# лужи: лава/кислота/пустота жгут
	if in_pool and (pn == "лава" or pn == "кислота" or pn == "пустота"):
		pool_tick -= delta
		if pool_tick <= 0.0:
			pool_tick = 0.6
			_hurt_player(2.0 + float(floor_level), player.global_position - fwd, {}, false)
			if scr != "play":
				return
			if pool_hint_t <= 0.0:
				_say("Осторожно: %s жжётся!" % pn, 1.5)
				pool_hint_t = 12.0
	pool_hint_t = maxf(0.0, pool_hint_t - delta)

	knock = knock.move_toward(Vector3.ZERO, 14.0 * delta)
	player.velocity = wish * spd + knock
	player.move_and_slide()
	player.position.y = 1.0
	if _tile(_cell_of(player.global_position)) == CHASM:
		falling = 0.001
		knock = Vector3.ZERO
		_say("А-а-а!..", 1.0)
		return
	var moving := wish.length() * (spd / MOVE_SPEED)
	bob += delta * 7.5 * moving
	cam.position = Vector3(cos(bob * 0.5) * 0.025 * minf(moving, 1.5), absf(sin(bob * 0.5)) * 0.06 * minf(moving, 1.5),
		0.0) + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.12

	if captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_attack()
	if swing_pending and swing_t < 0.78:
		swing_pending = false
		_do_melee_hit()
	swing_t = maxf(0.0, swing_t - delta * 2.2)

	_update_flow(delta)
	_update_enemies(delta)
	if scr != "play":
		return
	_update_projectiles(delta)
	_update_pickups(delta)
	_update_barrels(delta)
	_update_traps(delta)
	if scr != "play":
		return
	_update_traps2(delta)
	_update_hazards(delta)
	_update_hunts(delta)
	if scr != "play" or falling > 0.0:
		return
	_update_orbs(delta)
	cur_interact = _find_interact()
	reveal_t -= delta
	if reveal_t <= 0.0:
		reveal_t = 0.15
		_reveal()
	crack_hint_t = maxf(0.0, crack_hint_t - delta)
	if crack_hint_t <= 0.0:
		for c: Vector2i in crack_nodes.keys():
			var cp := _cc(c)
			if Vector2(cp.x - player.global_position.x, cp.z - player.global_position.z).length() < 2.6:
				_say("Эта стена выглядит хрупкой... может, её получится разбить?", 2.5)
				crack_hint_t = 15.0
				break

func _process(_d: float) -> void:
	if scr == "play" or scr == "pause":
		_layout_hud()
	if inv_root.visible and held_icon.visible:
		held_icon.position = inv_root.get_local_mouse_position() - Vector2(22, 22)
	if inv_root.visible and (not held.is_empty()) != held_icon.visible:
		held_icon.texture = _item_tex(held)
		held_icon.visible = not held.is_empty()
	overlay.queue_redraw()

# ───────────────────────── ИНТЕРФЕЙС ─────────────────────────

const TIMED_NAMES := {"poison": ["Яд", Color(0.5, 1.0, 0.3)], "speed": ["Скорость", Color(0.5, 0.9, 1.0)],
	"strength": ["Сила", Color(1.0, 0.45, 0.3)], "stone": ["Каменная кожа", Color(0.75, 0.75, 0.7)],
	"invis": ["Невидимость", Color(0.8, 0.8, 1.0)], "confuse": ["Дурман", Color(1.0, 0.5, 1.0)],
	"blind": ["Тьма", Color(0.6, 0.6, 0.6)], "mana": ["Прилив маны", Color(0.4, 0.6, 1.0)],
	"regen": ["Регенерация", Color(1.0, 0.5, 0.6)], "berserk": ["Ярость", Color(1.0, 0.2, 0.2)],
	"slowtime": ["Вязкое время", Color(0.7, 0.7, 1.0)], "burn": ["Горишь!", Color(1.0, 0.5, 0.1)], "slowed": ["Замедление", Color(0.5, 0.7, 1.0)]}

func _draw_overlay() -> void:
	var s := overlay.size
	rects.clear()
	var in_run := scr == "play" or scr == "pause" or scr == "inv" or scr == "shop"
	for hs: Dictionary in hot_slots:
		(hs["p"] as Control).visible = in_run and scr != "inv" and scr != "shop"
	if in_run:
		_draw_hud(s)
		if scr == "pause":
			overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.01, 0.04, 0.72))
			var acc: Color = biome["glow"]
			_txt(Vector2(0, s.y * 0.14), "ПАУЗА", 44, acc, s.x, HORIZONTAL_ALIGNMENT_CENTER)
			_txt(Vector2(0, s.y * 0.14 + 56), "%s · %s · этаж %d/%d" % [CLASSES[cls]["name"], biome["name"], floor_level, LAST_FLOOR], 18, Color(0.85, 0.8, 0.9), s.x, HORIZONTAL_ALIGNMENT_CENTER)
			_draw_menu(s.x * 0.5 - 200.0, s.y * 0.36, 400.0, 52.0, acc)
		return
	match scr:
		"title": _draw_title(s)
		"help": _draw_help(s)
		"classes": _draw_classes(s)
		"camp": _draw_camp(s)
		"tavern", "tav_talk", "tav_drink", "tav_reply": _draw_tavern(s)
		"settings": _draw_settings(s)
		"end": _draw_end(s)
		_: _draw_plain(s)
	_txt(Vector2(s.x - 300, 14), "Золото: %d" % int(sv["gold"]), 18, Color(1.0, 0.85, 0.3), 280.0, HORIZONTAL_ALIGNMENT_RIGHT)

const ACC := Color(1.0, 0.62, 0.25)

func _draw_title(s: Vector2) -> void:
	_draw_bg(s, ACC)
	_txt(Vector2(0, s.y * 0.06), "ГЛУБИНЫ", 76, Color(1.0, 0.85, 0.6), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(0, s.y * 0.06 + 92), "рогалик-данжн-кроулер  ·  10 этажей  ·  5 биомов  ·  5 боссов", 20, Color(0.85, 0.75, 0.65), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	var mobs := ["skeleton", "goblin", "ogre", "demon", "ghost", "spider", "rat"]
	var ps := minf(s.x / 12.0, 90.0)
	for i in mobs.size():
		var tx := _tex(mobs[i])
		var sz := tx.get_size()
		var h := ps * sz.y / 16.0 * 0.7
		var w := h * sz.x / sz.y
		var x := s.x * 0.5 + (float(i) - 3.0) * (ps + 14.0) - w * 0.5
		var y := s.y * 0.42 - h + sin(_t * 2.0 + float(i) * 0.9) * 5.0
		overlay.draw_texture_rect(tx, Rect2(x, y, w, h), false)
	_draw_menu(s.x * 0.5 - 220.0, s.y * 0.47, 440.0, 50.0, ACC)
	_txt(Vector2(0, s.y - 36), "Лучший этаж: %d  ·  Побед: %d  ·  Забегов: %d  ·  Убито врагов: %d" % [int(sv.get("best", 0)), int(sv.get("wins", 0)), int(sv.get("runs", 0)), int(sv.get("kills", 0))], 16, Color(0.8, 0.7, 0.6), s.x, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_classes(s: Vector2) -> void:
	_draw_bg(s, ACC)
	_txt(Vector2(0, 26), "Выбери героя", 34, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
	var cw := minf((s.x - 80.0) / 4.0, 270.0)
	var x0 := (s.x - cw * 4.0) * 0.5
	var y0 := s.y * 0.14
	var ch := s.y * 0.62
	var mp := overlay.get_local_mouse_position()
	for i in CLASSES.size():
		var c: Dictionary = CLASSES[i]
		var r := Rect2(x0 + cw * float(i) + 8.0, y0, cw - 16.0, ch)
		rects.append(r)
		var hov := r.has_point(mp)
		overlay.draw_rect(r, Color(0.25, 0.15, 0.08, 0.95) if hov else Color(0.08, 0.05, 0.04, 0.94))
		overlay.draw_rect(r, ACC if hov else ACC.darkened(0.55), false, 3.0 if hov else 2.0)
		var isz := r.size.x - 60.0
		overlay.draw_texture_rect(_tex(String(c["icon"])), Rect2(r.position + Vector2(30, 24 + sin(_t * 1.6 + float(i)) * 4.0), Vector2(isz, isz)), false)
		var ty := r.position.y + isz + 40.0
		_txt(Vector2(r.position.x, ty), "[%d] %s" % [i + 1, c["name"]], 26, ACC, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_txt(Vector2(r.position.x + 14, ty + 42.0), String(c["desc"]), 15, Color(0.88, 0.84, 0.8), r.size.x - 28.0, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_menu(s.x * 0.5 - 150.0, y0 + ch + 20.0, 300.0, 46.0, ACC, 4)

func _draw_camp(s: Vector2) -> void:
	_draw_bg(s, Color(0.5, 0.85, 0.5))
	_txt(Vector2(0, 20), "ДОСКА УЛУЧШЕНИЙ — постоянные навсегда", 32, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(0, 62), dlg if dlg != "" else "Золото, найденное в глубинах, остаётся навсегда. Улучшения действуют в каждом забеге.", 16, Color(0.85, 0.95, 0.8), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	var acc := Color(0.5, 0.85, 0.5)
	var mp := overlay.get_local_mouse_position()
	var cols := 2
	var cw := minf((s.x - 60.0) / 2.0, 560.0)
	var x0 := (s.x - cw * 2.0) * 0.5
	var h := minf(44.0, (s.y - 200.0) / ceilf(float(menu.size()) / 2.0))
	var pk: Dictionary = sv["perks"]
	for i in menu.size():
		var r := Rect2(x0 + float(i % cols) * cw + 4.0, 100.0 + float(i / cols) * h, cw - 8.0, h - 5.0)
		rects.append(r)
		var hov := r.has_point(mp)
		var owned := pk.has(menu_ids[i])
		overlay.draw_rect(r, Color(0.12, 0.25, 0.12, 0.95) if hov else Color(0.05, 0.08, 0.05, 0.92))
		overlay.draw_rect(r, acc if hov else acc.darkened(0.55), false, 2.0)
		_txt(r.position + Vector2(10, (h - 25.0) * 0.5), menu[i], 15, Color(0.6, 0.9, 0.6) if owned else Color(0.92, 0.92, 0.88), r.size.x - 20.0)

func _draw_settings(s: Vector2) -> void:
	_draw_bg(s, Color(0.6, 0.7, 1.0))
	_txt(Vector2(0, s.y * 0.12), "НАСТРОЙКИ", 40, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_menu(s.x * 0.5 - 260.0, s.y * 0.28, 520.0, 52.0, Color(0.6, 0.7, 1.0))

func _draw_end(s: Vector2) -> void:
	var acc := Color(1.0, 0.85, 0.35) if end_won else Color(0.9, 0.25, 0.25)
	_draw_bg(s, acc)
	_txt(Vector2(0, s.y * 0.14), "ПОБЕДА! ТЫ ВЫБРАЛСЯ ИЗ ГЛУБИН" if end_won else "ТЫ ПОГИБ", 46, acc, s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(0, s.y * 0.14 + 70), end_stats, 20, Color(0.92, 0.9, 0.88), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(0, s.y * 0.14 + 130), "Золото сохранено. Лилит ждёт в таверне — там улучшения, напитки и разговоры.", 16, Color(1.0, 0.85, 0.35), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_menu(s.x * 0.5 - 200.0, s.y * 0.48, 400.0, 52.0, acc)

func _draw_help(s: Vector2) -> void:
	_draw_bg(s, Color(0.6, 0.7, 1.0))
	var t := "КАК ИГРАТЬ\n\nЦЕЛЬ. Спустись на 10 этажей через 5 биомов: крипта, грибные пещеры, затопленные чертоги, огненная кузня и Бездна. На каждом втором этаже — босс, люк вниз открывается после победы. Заблудился — через минуту появится компас к выходу.\n\nОПАСНОСТИ. Глубина хочет тебя убить: сталактиты срываются с потолка (смотри на дрожь и тень), в пещерах бывают обвалы, нажимные плиты спускают валуны и дротики, треснувший пол проваливается. Двери бывают с засадой или руной. Пропасти ведут на этаж ниже — прыгнуть можно, но больно. Чем дольше стоишь на месте, тем чаще приходят стаи охотников.\n\nФИЗИКА. V — пинок: отбрасывает врагов в стены (оглушение и урон), в пропасти и лаву, выбивает двери, ломает бочки. Взрывы ломают породу. Кирка (есть у всех) копает стены — в жилах золото и кристаллы, иногда реликвии.\n\nТАВЕРНА. Между забегами — Лилит: разговоры, её история, напиток на следующий забег и доска постоянных улучшений за золото.\n\nУПРАВЛЕНИЕ. WASD · Shift бег · мышь обзор · ЛКМ удар/выстрел · ПКМ или F щит (вовремя — парирование) · V пинок · 1-6 / колесо хотбар · Q лечение · E действие · Tab/I инвентарь (как в Minecraft) · M карта · Esc пауза."
	_txt(Vector2(s.x * 0.08, s.y * 0.03), t, 16, Color.WHITE, s.x * 0.84)
	_draw_menu(s.x * 0.5 - 160.0, s.y - 80.0, 320.0, 52.0, Color(0.6, 0.7, 1.0))

func _bar(pos: Vector2, size: Vector2, ratio: float, col: Color, text: String) -> void:
	overlay.draw_rect(Rect2(pos - Vector2(2, 2), size + Vector2(4, 4)), Color(0, 0, 0, 0.6))
	overlay.draw_rect(Rect2(pos, Vector2(size.x * clampf(ratio, 0.0, 1.0), size.y)), col)
	if text != "":
		overlay.draw_string(ThemeDB.fallback_font, pos + Vector2(6, size.y - 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.95))

func _draw_held(s: Vector2) -> void:
	var w := _weapon()
	var typ: String = w.get("type", "melee")
	var tex: Texture2D = _item_tex(w) if w.has("icon") else null
	var sc := clampf(s.y / 720.0, 0.7, 1.6) * 15.0
	var bobv := Vector2(cos(bob * 0.5) * 8.0, absf(sin(bob * 0.5)) * 10.0)
	# щит слева
	var sh := _shield()
	if not sh.is_empty():
		var stex := _item_tex(sh)
		var up := 1.0 if blocking else 0.0
		var sp := Vector2(s.x * 0.16, s.y + 10.0).lerp(Vector2(s.x * 0.34, s.y * 0.62), up) + bobv * 0.6
		var ss := sc * (1.0 + up * 0.35)
		overlay.draw_set_transform(sp, -0.25 * (1.0 - up), Vector2(ss, ss))
		overlay.draw_texture(stex, Vector2(-8, -16))
		if block_vis > 0.0:
			overlay.draw_rect(Rect2(-8, -16, 16, 16), Color(1, 1, 1, block_vis * 0.5))
		overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# оружие справа
	var base := Vector2(s.x * 0.8, s.y - 10.0) + bobv
	var t := swing_t
	if tex == null:
		# кулак
		var fp := base + Vector2(-60.0 * sin(t * PI), -120.0 - 100.0 * sin(t * PI))
		overlay.draw_rect(Rect2(fp - Vector2(40, 40), Vector2(80, 90)), Color(0.85, 0.65, 0.55))
		overlay.draw_rect(Rect2(fp - Vector2(40, 40), Vector2(80, 90)), Color(0.3, 0.18, 0.15), false, 4.0)
		return
	var ang := -0.1
	var off := Vector2.ZERO
	if typ == "melee" and t > 0.0:
		# замах вверх-вправо, затем рубящий удар влево-вниз
		var p := 1.0 - t
		if p < 0.22:
			ang = -0.1 + 0.6 * (p / 0.22)
			off = Vector2(20.0, -30.0) * (p / 0.22)
		elif p < 0.55:
			var q := (p - 0.22) / 0.33
			ang = 0.5 - 1.9 * q
			off = Vector2(20.0 - s.x * 0.16 * q, -30.0 + s.y * 0.02 * q)
		else:
			var r := (p - 0.55) / 0.45
			ang = -1.4 + 1.3 * r
			off = Vector2(-s.x * 0.16 + 20.0, -10.0).lerp(Vector2.ZERO, r)
	elif typ != "melee":
		ang = 0.25 if typ == "bow" else -0.05
		off = Vector2(0, 40.0 * t)
	overlay.draw_set_transform(base + off, ang, Vector2(-sc, sc))
	overlay.draw_texture(tex, Vector2(-3, -15))
	overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_hud(s: Vector2) -> void:
	var c := s * 0.5
	if scr == "play":
		_draw_held(s)
	if timed.has("blind"):
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.35))
	if timed.has("invis"):
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.6, 0.7, 1.0, 0.08))
	if timed.has("poison"):
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.3, 0.8, 0.1, 0.07))
	if hurt_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 0, 0, hurt_flash * 0.3))
	if gold_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 0.85, 0.3, gold_flash * 0.12))
	if relic_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 1.0, 1.0, relic_flash * 0.25))
	if scr != "play":
		return
	overlay.draw_circle(c, 2.5, Color(1, 1, 1, 0.85))
	# полосы
	_bar(Vector2(20, 20), Vector2(260, 20), player_hp / max_hp, Color(0.75, 0.12, 0.15), "Здоровье %d / %d" % [int(ceil(player_hp)), int(max_hp)])
	_bar(Vector2(20, 48), Vector2(260, 10), stamina / MAX_STAMINA, Color(0.9, 0.75, 0.2) if guard_break <= 0.0 else Color(0.5, 0.4, 0.2), "")
	_bar(Vector2(20, 64), Vector2(260, 10), mana / max_mana, Color(0.25, 0.45, 1.0), "")
	_bar(Vector2(20, 80), Vector2(260, 5), float(xp) / float(_xp_need()), Color(0.5, 1.0, 0.4), "")
	_txt(Vector2(20, 90), "Ур. %d   Золото %d   Этаж %d/%d" % [level, int(sv["gold"]), floor_level, LAST_FLOOR], 15, Color(1.0, 0.9, 0.6))
	# реликвии
	var rx := 20.0
	var ry := 116.0
	for id: String in relics:
		overlay.draw_texture_rect(_relic_tex(id), Rect2(rx, ry, 24, 24), false)
		rx += 26.0
		if rx > 270.0:
			rx = 20.0
			ry += 26.0
	# эффекты
	var ty := ry + 32.0
	for key: String in timed.keys():
		var tn: Array = TIMED_NAMES.get(key, [key, Color.WHITE])
		_txt(Vector2(20, ty), "%s  %d с" % [tn[0], int(ceil(float(timed[key])))], 14, tn[1])
		ty += 20.0
	# хотбар
	var w := _weapon()
	_txt(Vector2(0, s.y - 104), _iname(w), 16, RARITY_COLORS[int(w.get("rarity", 0))], s.x, HORIZONTAL_ALIGNMENT_CENTER)
	if blocking:
		_txt(Vector2(0, s.y - 126), "БЛОК", 15, Color(0.8, 0.9, 1.0), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	# враг в фокусе
	if focus_t > 0.0 and not focus_enemy.is_empty() and float(focus_enemy["hp"]) > 0.0:
		var boss := String(focus_enemy["kind"]) == "boss"
		var bw := 520.0 if boss else 360.0
		var bp := Vector2(c.x - bw * 0.5, 40.0)
		_bar(bp, Vector2(bw, 14 if boss else 10), float(focus_enemy["hp"]) / float(focus_enemy["max_hp"]), biome["glow"] if boss else Color(0.8, 0.2, 0.2), "")
		_txt(Vector2(bp.x, bp.y - 24), String(focus_enemy["name"]), 16, Color(1, 0.9, 0.85), bw, HORIZONTAL_ALIGNMENT_CENTER)
	# подсказка взаимодействия
	if not cur_interact.is_empty():
		_txt(Vector2(0, s.y * 0.6), _interact_text(cur_interact), 18, Color(1.0, 0.95, 0.75), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	# пинок
	if kick_t > 0.0:
		var kp := sin(kick_t / 0.25 * PI)
		var bsz := minf(s.y * 0.42, 300.0)
		overlay.draw_texture_rect(_tex("boots"), Rect2(Vector2(c.x - bsz * 0.3, s.y - bsz * 0.35 * kp - 10.0), Vector2(bsz, bsz)), false)
	# компас к выходу (появляется, если долго бродишь)
	if compass_on:
		var tgt := Vector3.INF
		for it: Dictionary in interacts:
			if String(it["kind"]) == "stairs" or String(it["kind"]) == "exit":
				tgt = it["pos"]
		if tgt == Vector3.INF and boss_alive:
			for e: Dictionary in enemies:
				if String(e["kind"]) == "boss" and is_instance_valid(e["node"]):
					tgt = (e["node"] as Node3D).global_position
		if tgt != Vector3.INF:
			var d3 := tgt - player.global_position
			d3.y = 0.0
			var fw := _look_flat()
			var rt := player.global_transform.basis.x
			var v2 := Vector2(d3.dot(rt), -d3.dot(fw)).normalized()
			var cc := Vector2(c.x, 92.0)
			overlay.draw_circle(cc, 22.0, Color(0.05, 0.04, 0.03, 0.7))
			overlay.draw_arc(cc, 22.0, 0.0, TAU, 32, Color(0.3, 1.0, 0.5, 0.7), 2.0)
			var sd2 := Vector2(-v2.y, v2.x)
			overlay.draw_colored_polygon(PackedVector2Array([cc + v2 * 17.0, cc - v2 * 8.0 + sd2 * 8.0, cc - v2 * 4.0, cc - v2 * 8.0 - sd2 * 8.0]), Color(0.3, 1.0, 0.5))
			_txt(Vector2(cc.x - 100.0, cc.y + 24.0), "%s · %d м" % ["босс" if boss_alive and not interacts.any(func(x: Dictionary) -> bool: return String(x["kind"]) == "stairs" or String(x["kind"]) == "exit") else "выход", int(d3.length())], 13, Color(0.6, 1.0, 0.7), 200.0, HORIZONTAL_ALIGNMENT_CENTER)
	if falling > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, clampf(falling * 1.6, 0.0, 0.95)))
	if banner_t > 0.0:
		var a := clampf(banner_t, 0.0, 1.0)
		_txt(Vector2(230, 110), banner_text, 22, Color(1, 1, 1, a), s.x - 460.0, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_map(s)

func _layout_hud() -> void:
	var s := overlay.size
	var sz := 50.0
	var x0 := s.x * 0.5 - (sz + 4.0) * HOTBAR * 0.5
	for i in hot_slots.size():
		var hs: Dictionary = hot_slots[i]
		(hs["p"] as Control).position = Vector2(x0 + float(i) * (sz + 4.0), s.y - sz - 18.0)
		_fill_slot(hs, inv[i] if i < inv.size() else {}, i == hot_sel)
		(hs["hint"] as Label).text = str(i + 1)

func _draw_map(s: Vector2) -> void:
	if explored.is_empty():
		return
	var pc := _cell_of(player.global_position)
	var cell_px := 4.0
	var origin: Vector2
	var x0 := 0
	var y0 := 0
	var x1 := MAP_W
	var y1 := MAP_H
	if big_map:
		cell_px = floorf(minf(s.x, s.y) * 0.85 / float(MAP_W))
		origin = s * 0.5 - Vector2(MAP_W, MAP_H) * cell_px * 0.5
		overlay.draw_rect(Rect2(origin - Vector2(8, 8), Vector2(MAP_W, MAP_H) * cell_px + Vector2(16, 16)), Color(0.05, 0.04, 0.03, 0.85))
	else:
		var rad := 22
		x0 = maxi(0, pc.x - rad)
		y0 = maxi(0, pc.y - rad)
		x1 = mini(MAP_W, pc.x + rad + 1)
		y1 = mini(MAP_H, pc.y + rad + 1)
		var center := Vector2(s.x - 110.0, 110.0)
		origin = center - (Vector2(pc) + Vector2(0.5, 0.5)) * cell_px
		overlay.draw_rect(Rect2(center - Vector2(92, 92), Vector2(184, 184)), Color(0.05, 0.04, 0.03, 0.7))
	var clip := Rect2(Vector2(s.x - 202.0, 18.0), Vector2(184, 184))
	var pitc: Color = theme.get("pit", Color(0.3, 0.5, 1.0))
	for y in range(y0, y1):
		for x in range(x0, x1):
			var i := _idx(x, y)
			if explored[i] == 0:
				continue
			var p := origin + Vector2(x, y) * cell_px
			if not big_map and not clip.has_point(p):
				continue
			var col := Color(0.55, 0.5, 0.45) if cave_map[i] == 0 else Color(0.45, 0.4, 0.33)
			if grid[i] == CRACK:
				col = Color(0.75, 0.55, 0.3)
			elif grid[i] == CHASM:
				col = Color(0.06, 0.05, 0.05)
			elif grid[i] == DOOR:
				col = Color(0.6, 0.38, 0.18)
			elif hole_map.size() > i and hole_map[i] == 1 and grid[i] == FLOOR and not weak_floors.has(Vector2i(x, y)):
				col = Color(0.5, 0.36, 0.2)
			elif pool_map.size() > i and pool_map[i] == 1:
				col = pitc.darkened(0.2)
			overlay.draw_rect(Rect2(p, Vector2(cell_px, cell_px)), col)
	for it: Dictionary in interacts:
		var ic := _cell_of(it["pos"])
		if explored[_idx(ic.x, ic.y)] == 0:
			continue
		var p2 := origin + (Vector2(ic) + Vector2(0.5, 0.5)) * cell_px
		if not big_map and not clip.has_point(p2):
			continue
		var kc := Color(1.0, 0.85, 0.2)
		match String(it["kind"]):
			"stairs", "exit": kc = Color(0.3, 1.0, 0.5)
			"merchant": kc = Color(0.5, 0.7, 1.0)
			"item": kc = Color(0.9, 0.9, 0.9)
			"door": continue
			"altar": kc = Color(1.0, 0.4, 1.0) if not bool(it["taken"]) else Color(0.4, 0.3, 0.4)
			"chest":
				if bool(it["open"]):
					kc = Color(0.45, 0.4, 0.3)
		overlay.draw_circle(p2, maxf(2.0, cell_px * 0.6), kc)
	var pp := origin + Vector2(player.global_position.x, player.global_position.z) / CELL * cell_px
	var f := _look_flat()
	var fd := Vector2(f.x, f.z)
	var sd := Vector2(-fd.y, fd.x)
	var sz := maxf(5.0, cell_px * 1.2)
	overlay.draw_colored_polygon(PackedVector2Array([pp + fd * sz, pp - fd * sz * 0.6 + sd * sz * 0.6, pp - fd * sz * 0.6 - sd * sz * 0.6]), Color(1.0, 0.3, 0.2))
	if big_map:
		overlay.draw_string(ThemeDB.fallback_font, origin + Vector2(0, -14), "Карта (M — закрыть). Жёлтое — сундуки, розовое — алтари, зелёное — спуск, синее — торговец, чёрное — пропасть, коричневое — двери и мосты", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.8))

# ───────────────────────── КАРТА, ГЕОМЕТРИЯ, ЭФФЕКТЫ ─────────────────────────
func _idx(x: int, y: int) -> int:
	return y * MAP_W + x

func _inb(x: int, y: int) -> bool:
	return x >= 1 and y >= 1 and x < MAP_W - 1 and y < MAP_H - 1

func _tile(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= MAP_W or c.y >= MAP_H:
		return ROCK
	return grid[_idx(c.x, c.y)]

func _open(c: Vector2i) -> bool:
	return _tile(c) != ROCK

func _walk(c: Vector2i) -> bool:
	return _tile(c) == FLOOR

func _carve(x: int, y: int, ch: float, cave := false) -> void:
	if not _inb(x, y):
		return
	var i := _idx(x, y)
	if grid[i] == ROCK:
		grid[i] = FLOOR
		ceil_h[i] = ch
		cave_map[i] = 1 if cave else 0
	else:
		ceil_h[i] = maxf(ceil_h[i], ch)

func _is_cave(x: int, y: int) -> bool:
	return cave_map[_idx(x, y)] == 1

func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

func _cc(c: Vector2i) -> Vector3:
	return Vector3((float(c.x) + 0.5) * CELL, 0.0, (float(c.y) + 0.5) * CELL)

func _gen_map() -> void:
	var rng := gen_rng
	grid = PackedByteArray()
	grid.resize(MAP_W * MAP_H)
	grid.fill(ROCK)
	ceil_h = PackedFloat32Array()
	ceil_h.resize(MAP_W * MAP_H)
	ceil_h.fill(3.6)
	cave_map = PackedByteArray()
	cave_map.resize(MAP_W * MAP_H)
	cave_map.fill(0)
	feats.clear()
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.09
	var want := 12 + mini(floor_level, 4)
	var tries := 0
	var boss_floor := floor_level % 2 == 0
	while feats.size() < want and tries < 400:
		tries += 1
		var kinds: Array[String] = ["hall", "hall", "round", "cave", "cave", "pillars", "cross"]
		var kind: String = kinds[rng.randi() % kinds.size()]
		if feats.is_empty():
			kind = "hall"
		var w := rng.randi_range(5, 9)
		var h := rng.randi_range(5, 9)
		if kind == "cave":
			w = rng.randi_range(10, 17)
			h = rng.randi_range(10, 17)
		elif kind == "round":
			w = rng.randi_range(7, 11)
			h = w
		elif kind == "pillars":
			w = rng.randi_range(8, 11)
			h = rng.randi_range(7, 10)
		if boss_floor and feats.size() == want - 1:
			kind = "round"
			w = 13
			h = 13
		var x := rng.randi_range(2, MAP_W - w - 3)
		var y := rng.randi_range(2, MAP_H - h - 3)
		var r := Rect2i(x, y, w, h)
		var ok := true
		for f: Dictionary in feats:
			if (f["rect"] as Rect2i).grow(1).intersects(r):
				ok = false
				break
		if not ok:
			continue
		var f2 := {"rect": r, "kind": kind, "center": r.position + r.size / 2, "cells": 0}
		_carve_feature(f2, noise)
		feats.append(f2)

	# соединяем: минимальное остовное дерево + пара петель
	var connected: Array[int] = [0]
	var rest: Array[int] = []
	for i in range(1, feats.size()):
		rest.append(i)
	while not rest.is_empty():
		var best_a := 0
		var best_b := 0
		var bd := 1e9
		for a: int in connected:
			for b: int in rest:
				var d := Vector2(feats[a]["center"] - feats[b]["center"]).length()
				if d < bd:
					bd = d
					best_a = a
					best_b = b
		_carve_tunnel(feats[best_a]["center"], feats[best_b]["center"], noise)
		connected.append(best_b)
		rest.erase(best_b)
	for k in range(2 + rng.randi() % 3):
		var a2 := rng.randi() % feats.size()
		var b2 := rng.randi() % feats.size()
		if a2 != b2:
			_carve_tunnel(feats[a2]["center"], feats[b2]["center"], noise)

	# убираем недостижимые клетки
	start_cell = feats[0]["center"]
	_carve(start_cell.x, start_cell.y, 4.0)
	var dist := _bfs(start_cell, 9999)
	for y2 in range(MAP_H):
		for x2 in range(MAP_W):
			if grid[_idx(x2, y2)] != ROCK and dist[_idx(x2, y2)] < 0:
				grid[_idx(x2, y2)] = ROCK
	# пересчитываем клетки фич
	for f3: Dictionary in feats:
		var cnt := 0
		var fr: Rect2i = f3["rect"]
		for yy in range(fr.position.y, fr.end.y):
			for xx in range(fr.position.x, fr.end.x):
				if grid[_idx(xx, yy)] == FLOOR:
					cnt += 1
		f3["cells"] = cnt
		f3["dist"] = dist[_idx(int(f3["center"].x), int(f3["center"].y))]

func _carve_feature(f: Dictionary, noise: FastNoiseLite) -> void:
	var r: Rect2i = f["rect"]
	var kind: String = f["kind"]
	var rng := gen_rng
	match kind:
		"hall":
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					_carve(x, y, 4.0)
			# ниши и обвалы, чтобы зал не был идеальной коробкой
			for k in range(rng.randi_range(2, 5)):
				var side: Vector2i = N4[rng.randi() % 4]
				var ax := rng.randi_range(r.position.x + 1, r.end.x - 2)
				var ay := rng.randi_range(r.position.y + 1, r.end.y - 2)
				var ec := Vector2i(ax, ay)
				if side.x != 0:
					ec.x = r.end.x if side.x > 0 else r.position.x - 1
				else:
					ec.y = r.end.y if side.y > 0 else r.position.y - 1
				_carve(ec.x, ec.y, 3.4)
				if rng.randf() < 0.5:
					var perp := Vector2i(side.y, side.x)
					_carve(ec.x + perp.x, ec.y + perp.y, 3.4)
			if rng.randf() < 0.5:
				# обвал в углу
				var cx0 := r.position.x if rng.randf() < 0.5 else r.end.x - 2
				var cy0 := r.position.y if rng.randf() < 0.5 else r.end.y - 2
				for y in range(cy0, cy0 + 2):
					for x in range(cx0, cx0 + 2):
						if rng.randf() < 0.75:
							grid[_idx(x, y)] = ROCK
		"pillars":
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					_carve(x, y, 4.8)
			for y in range(r.position.y + 2, r.end.y - 2, 3):
				for x in range(r.position.x + 2, r.end.x - 2, 3):
					grid[_idx(x, y)] = ROCK
		"cross":
			var c: Vector2i = f["center"]
			for y in range(r.position.y, r.end.y):
				for x in range(c.x - 1, c.x + 2):
					_carve(x, y, 4.0)
			for x in range(r.position.x, r.end.x):
				for y in range(c.y - 1, c.y + 2):
					_carve(x, y, 4.0)
			for y in range(c.y - 2, c.y + 3):
				for x in range(c.x - 2, c.x + 3):
					_carve(x, y, 4.4)
		"round":
			var cf := Vector2(r.position) + Vector2(r.size) * 0.5
			var rad := float(r.size.x) * 0.5
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					var d := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(cf)
					if d < rad - 0.2 + noise.get_noise_2d(float(x), float(y)) * 1.2:
						_carve(x, y, 5.2 + (1.0 - d / rad) * 1.5, true)
		"cave":
			var w := r.size.x
			var h := r.size.y
			var cells := PackedByteArray()
			cells.resize(w * h)
			var cf2 := Vector2(w, h) * 0.5
			for y in range(h):
				for x in range(w):
					var e := Vector2((float(x) - cf2.x) / cf2.x, (float(y) - cf2.y) / cf2.y).length()
					cells[y * w + x] = 1 if (e < 0.95 and rng.randf() < 0.58) else 0
			for it in range(4):
				var nxt := cells.duplicate()
				for y in range(h):
					for x in range(w):
						var n := 0
						for dy in range(-1, 2):
							for dx in range(-1, 2):
								var xx := x + dx
								var yy := y + dy
								if xx >= 0 and yy >= 0 and xx < w and yy < h and cells[yy * w + xx] == 1:
									n += 1
						nxt[y * w + x] = 1 if n >= 5 else 0
				cells = nxt
			for y in range(h):
				for x in range(w):
					if cells[y * w + x] == 1:
						var gx := r.position.x + x
						var gy := r.position.y + y
						_carve(gx, gy, 4.3 + (noise.get_noise_2d(float(gx) * 1.7, float(gy) * 1.7) + 0.5) * 2.4, true)
			var c2: Vector2i = f["center"]
			for y in range(c2.y - 1, c2.y + 2):
				for x in range(c2.x - 1, c2.x + 2):
					_carve(x, y, 4.6, true)

func _carve_tunnel(a: Vector2i, b: Vector2i, noise: FastNoiseLite) -> void:
	var rng := gen_rng
	if rng.randf() < 0.35:
		# каменный коридор с поворотом (иногда двойной ширины)
		var ch := 3.4
		var w2 := rng.randf() < 0.35
		var p := a
		var horiz_first := rng.randf() < 0.5
		var steps := 0
		while p != b and steps < 400:
			steps += 1
			_carve(p.x, p.y, ch)
			if w2:
				_carve(p.x + 1, p.y + 1, ch)
				_carve(p.x + 1, p.y, ch)
				_carve(p.x, p.y + 1, ch)
			if horiz_first:
				if p.x != b.x:
					p.x += signi(b.x - p.x)
				else:
					p.y += signi(b.y - p.y)
			else:
				if p.y != b.y:
					p.y += signi(b.y - p.y)
				else:
					p.x += signi(b.x - p.x)
		_carve(b.x, b.y, ch)
	else:
		# извилистая пещерная нора
		var pos := Vector2(a) + Vector2(0.5, 0.5)
		var tgt := Vector2(b) + Vector2(0.5, 0.5)
		var ang := (tgt - pos).angle()
		var guard := 0
		var prev := a
		var wide := rng.randf() < 0.45
		while pos.distance_to(tgt) > 1.0 and guard < 900:
			guard += 1
			var want := (tgt - pos).angle()
			ang = lerp_angle(ang, want, 0.22) + rng.randf_range(-0.7, 0.7)
			pos += Vector2.from_angle(ang) * 0.7
			pos.x = clampf(pos.x, 2.0, float(MAP_W) - 3.0)
			pos.y = clampf(pos.y, 2.0, float(MAP_H) - 3.0)
			var cx := int(pos.x)
			var cy := int(pos.y)
			var hh := 3.8 + (noise.get_noise_2d(float(cx) * 2.0, float(cy) * 2.0) + 0.5) * 1.8
			# без диагональных «щелей»: соединяем по стороне клетки
			if cx != prev.x and cy != prev.y:
				_carve(prev.x, cy, hh, true)
			_carve(cx, cy, hh, true)
			prev = Vector2i(cx, cy)
			if wide or rng.randf() < 0.3:
				var side := Vector2.from_angle(ang + PI * 0.5)
				var sx := int(pos.x + side.x)
				var sy := int(pos.y + side.y)
				if sx != cx and sy != cy:
					_carve(sx, cy, hh, true)
				_carve(sx, sy, hh, true)
		_carve(prev.x, b.y, 4.0, true)
		var py := b.y
		var px := prev.x
		while px != b.x:
			px += signi(b.x - px)
			_carve(px, py, 4.0, true)
		var qy := prev.y
		while qy != b.y:
			qy += signi(b.y - qy)
			_carve(prev.x, qy, 4.0, true)

func _bfs(from: Vector2i, maxd: int) -> PackedInt32Array:
	var d := PackedInt32Array()
	d.resize(MAP_W * MAP_H)
	d.fill(-1)
	if not _walk(from):
		return d
	d[_idx(from.x, from.y)] = 0
	var q: Array[Vector2i] = [from]
	var head_i := 0
	while head_i < q.size():
		var c: Vector2i = q[head_i]
		head_i += 1
		var cd := d[_idx(c.x, c.y)]
		if cd >= maxd:
			continue
		for n: Vector2i in N4:
			var nc := c + n
			if _walk(nc) and d[_idx(nc.x, nc.y)] < 0:
				d[_idx(nc.x, nc.y)] = cd + 1
				q.append(nc)
	return d

func _wall_neighbors(c: Vector2i) -> int:
	var n := 0
	for d: Vector2i in N4:
		if _tile(c + d) == ROCK:
			n += 1
	return n

# кладовки: маленькие комнаты-тупики с сундуком, иногда скрытые за хрупкой стеной

func _add_closets() -> Array[Dictionary]:
	var rng := gen_rng
	var out: Array[Dictionary] = []
	var want := 3 + mini(floor_level, 3)
	var tries := 0
	while out.size() < want and tries < 600:
		tries += 1
		var c := Vector2i(rng.randi_range(2, MAP_W - 3), rng.randi_range(2, MAP_H - 3))
		if not _walk(c):
			continue
		var d: Vector2i = N4[rng.randi() % 4]
		if _tile(c + d) != ROCK:
			continue
		var side := Vector2i(d.y, d.x)
		var ok := true
		# проход 1-2 клетки и комната 3x3
		var plen := rng.randi_range(1, 2)
		var room_c := c + d * (plen + 2)
		for k in range(1, plen + 1):
			var pc := c + d * k
			if not _inb(pc.x, pc.y):
				ok = false
			for s in [-1, 1]:
				if _tile(pc + side * s) != ROCK:
					ok = false
		for yy in range(-2, 3):
			for xx in range(-2, 3):
				var cc := room_c + Vector2i(xx, yy)
				if not _inb(cc.x, cc.y) or _tile(cc) != ROCK:
					ok = false
		if not ok:
			continue
		var secret := rng.randf() < 0.45
		for k in range(1, plen + 1):
			var pc2 := c + d * k
			_carve(pc2.x, pc2.y, 3.0)
		for yy in range(-1, 2):
			for xx in range(-1, 2):
				_carve(room_c.x + xx, room_c.y + yy, 3.2)
		if secret:
			var sc := c + d
			grid[_idx(sc.x, sc.y)] = CRACK
		out.append({"cell": room_c, "secret": secret, "dir": d, "crack": c + d})
	return out

func _free_cell_near(c: Vector2i) -> Vector2i:
	if _walk(c):
		return c
	for r in range(1, 6):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if _walk(c + Vector2i(x, y)):
					return c + Vector2i(x, y)
	return c

func _edge_cell_in(f: Dictionary) -> Vector2i:
	var r: Rect2i = f["rect"]
	for t in range(40):
		var c := Vector2i(gen_rng.randi_range(r.position.x, r.end.x - 1), gen_rng.randi_range(r.position.y, r.end.y - 1))
		if _walk(c) and _wall_neighbors(c) >= 1 and _wall_neighbors(c) <= 2 and c.distance_to(stairs_cell) > 2.0:
			return c
	return Vector2i(-1, -1)

func _shade(base: Color, x: int, y: int, k: int, amount: float) -> Color:
	var hsh := absi(hash(Vector3i(x, y, k))) % 1000
	var v := 1.0 + (float(hsh) / 1000.0 - 0.5) * amount
	return Color(base.r * v, base.g * v, base.b * v)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	# Godot считает лицевой стороной обход по часовой стрелке — разворачиваем при необходимости
	if (b - a).cross(c - a).dot(n) > 0.0:
		var tmp := b
		b = d
		d = tmp
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)

func _build_geometry(th: Dictionary) -> void:
	# уровень режется на куски 8x8 клеток: так и отсечение работает, и свет считается точнее
	geo_mat = StandardMaterial3D.new()
	geo_mat.vertex_color_use_as_albedo = true
	geo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	geo_mat.roughness = 0.95
	chunk_nodes.clear()
	for cy in range(0, MAP_H, 8):
		for cx in range(0, MAP_W, 8):
			_make_chunk(Vector2i(cx, cy))

func _make_chunk(key: Vector2i) -> void:
	if chunk_nodes.has(key):
		var old: Node = chunk_nodes[key]
		if is_instance_valid(old):
			old.queue_free()
		chunk_nodes.erase(key)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if _build_chunk(st, theme, key.x, key.y, 8):
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = geo_mat
		world_root.add_child(mi)
		chunk_nodes[key] = mi

func _rebuild_around(c: Vector2i, r := 1) -> void:
	var keys := {}
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var n := c + Vector2i(dx, dy)
			if _inb(n.x, n.y):
				keys[Vector2i((n.x / 8) * 8, (n.y / 8) * 8)] = true
	for key: Vector2i in keys.keys():
		_make_chunk(key)
	_build_collision()
	flow_from = Vector2i(-999, -999)

func _wall_face(st: SurfaceTool, x: int, y: int, d: Vector2i, lo: float, hi: float, cavey: bool, wcol: Color, ccol: Color, ore: int) -> void:
	var x0 := float(x) * CELL
	var z0 := float(y) * CELL
	var x1 := x0 + CELL
	var z1 := z0 + CELL
	var nrm := Vector3(-d.x, 0, -d.y)
	var band := lo
	var k := 0
	while band < hi - 0.001:
		var top := minf(hi, floorf(band + 1.0))
		if top - band < 0.05:
			top = minf(hi, band + 1.0)
		var bc := _shade(ccol if cavey else wcol, x * 4 + d.x, y * 4 + d.y, k + int(band * 3.0 + 9.0), 0.32 if cavey else 0.2)
		if not cavey and k % 2 == 1:
			bc = bc.darkened(0.06)
		if band < -0.01:
			bc = bc.darkened(clampf(-band / 7.0, 0.0, 1.0) * 0.85)
		if ore > 0 and band >= 0.0 and (k + x + y) % 2 == 0:
			bc = Color(1.0, 0.8, 0.25) if ore == 1 else Color(0.4, 0.9, 1.0)
		var ax: float
		var az: float
		var bx: float
		var bz: float
		if d.x == 1:
			ax = x1; az = z0; bx = x1; bz = z1
		elif d.x == -1:
			ax = x0; az = z1; bx = x0; bz = z0
		elif d.y == 1:
			ax = x1; az = z1; bx = x0; bz = z1
		else:
			ax = x0; az = z0; bx = x1; bz = z0
		_quad(st, Vector3(ax, band, az), Vector3(bx, band, bz), Vector3(bx, top, bz), Vector3(ax, top, az), nrm, bc)
		band = top
		k += 1

func _build_chunk(st: SurfaceTool, th: Dictionary, cx: int, cy: int, ch: int) -> bool:
	var fcol: Color = th["floor"]
	var wcol: Color = th["wall"]
	var ccol: Color = th["cave"]
	var any := false
	for y in range(cy, mini(cy + ch, MAP_H)):
		for x in range(cx, mini(cx + ch, MAP_W)):
			var i := _idx(x, y)
			if grid[i] == ROCK:
				continue
			any = true
			var h := ceil_h[i]
			var cavey := _is_cave(x, y)
			var hole := hole_map.size() > i and hole_map[i] == 1
			var x0 := float(x) * CELL
			var z0 := float(y) * CELL
			var x1 := x0 + CELL
			var z1 := z0 + CELL
			if not hole:
				# пол: в залах — плитка, в пещерах — неровный камень
				var fc := _shade(fcol, x, y, 0, 0.25)
				if not cavey and (x + y) % 2 == 0:
					fc = fc.darkened(0.08)
				_quad(st, Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1), Vector3.UP, fc)
			else:
				_quad(st, Vector3(x0, -7, z0), Vector3(x1, -7, z0), Vector3(x1, -7, z1), Vector3(x0, -7, z1), Vector3.UP, Color(0.02, 0.015, 0.02))
			var cc := _shade((ccol if cavey else wcol).darkened(0.35), x, y, 1, 0.3)
			_quad(st, Vector3(x0, h, z0), Vector3(x0, h, z1), Vector3(x1, h, z1), Vector3(x1, h, z0), Vector3.DOWN, cc)
			for d: Vector2i in N4:
				var nc := Vector2i(x, y) + d
				var nt := _tile(nc)
				var nhole := _inb(nc.x, nc.y) and hole_map.size() > 0 and hole_map[_idx(nc.x, nc.y)] == 1
				if hole and not nhole:
					_wall_face(st, x, y, d, -7.0, 0.0, cavey, wcol, ccol, 0)
				var lo := 0.0
				if nt != ROCK:
					var nh := ceil_h[_idx(nc.x, nc.y)]
					if nh >= h:
						continue
					lo = nh
				var ore := 0
				if nt == ROCK and _inb(nc.x, nc.y) and ore_map.size() > 0:
					ore = ore_map[_idx(nc.x, nc.y)]
				_wall_face(st, x, y, d, lo, h, cavey, wcol, ccol, ore)
	return any

func _build_collision() -> void:
	if is_instance_valid(coll_body):
		coll_body.queue_free()
	var body := StaticBody3D.new()
	coll_body = body
	world_root.add_child(body)
	for y in range(MAP_H):
		var x := 0
		while x < MAP_W:
			var c := Vector2i(x, y)
			if _tile(c) == ROCK and _touches_open(c):
				var x2 := x
				while x2 + 1 < MAP_W and _tile(Vector2i(x2 + 1, y)) == ROCK and _touches_open(Vector2i(x2 + 1, y)):
					x2 += 1
				var cs := CollisionShape3D.new()
				var sh := BoxShape3D.new()
				var span := float(x2 - x + 1) * CELL
				sh.size = Vector3(span, 8.0, CELL)
				cs.shape = sh
				cs.position = Vector3(float(x) * CELL + span * 0.5, 2.0, (float(y) + 0.5) * CELL)
				body.add_child(cs)
				x = x2 + 1
			else:
				x += 1

func _touches_open(c: Vector2i) -> bool:
	for d: Vector2i in N8:
		if _open(c + d):
			return true
	return false

func _mat(col: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _mesh_box(parent: Node3D, pos: Vector3, size: Vector3, col: Color, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = _mat(col, glow)
	m.position = pos
	parent.add_child(m)
	return m

func _static_box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	world_root.add_child(b)
	return b

func _spawn_crack(c: Vector2i, th: Dictionary) -> void:
	if _tile(c) != CRACK:
		return
	var p := _cc(c)
	var h := 4.0
	var b := _static_box(Vector3(p.x, h * 0.5, p.z), Vector3(CELL, h, CELL))
	var wc: Color = th["wall"]
	_mesh_box(b, Vector3.ZERO, Vector3(CELL, h, CELL), wc.lightened(0.06))
	for k in range(7):
		var sz := Vector3(randf_range(0.2, 0.7), 0.06, 0.06)
		var cr := _mesh_box(b, Vector3(randf_range(-0.6, 0.6), randf_range(-1.2, 0.8), 0), sz, Color(0.05, 0.04, 0.04))
		cr.rotation.z = randf_range(-1.2, 1.2)
		var cr2 := _mesh_box(b, Vector3(0, randf_range(-1.2, 0.8), randf_range(-0.6, 0.6)), Vector3(0.06, 0.06, sz.x), Color(0.05, 0.04, 0.04))
		cr2.rotation.x = randf_range(-1.2, 1.2)
		cr.position.z = (CELL * 0.5 + 0.01) * (1.0 if k % 2 == 0 else -1.0)
		cr2.position.x = (CELL * 0.5 + 0.01) * (1.0 if k % 2 == 0 else -1.0)
	crack_nodes[c] = b

func _break_crack(c: Vector2i) -> void:
	if not crack_nodes.has(c):
		return
	var b: Node3D = crack_nodes[c]
	crack_nodes.erase(c)
	grid[_idx(c.x, c.y)] = FLOOR
	var p := _cc(c) + Vector3(0, 1.5, 0)
	_burst(p, Color(0.45, 0.4, 0.36), 26, 5.0)
	shake = maxf(shake, 0.35)
	if is_instance_valid(b):
		b.queue_free()
	_say("Тайный проход!", 2.0)
	flow_from = Vector2i(-999, -999)

func _spawn_torch(c: Vector2i, d: Vector2i, col: Color) -> void:
	var p := _cc(c) + Vector3(d.x, 0, d.y) * (CELL * 0.5 - 0.12)
	var root := Node3D.new()
	root.position = Vector3(p.x, 2.1, p.z)
	world_root.add_child(root)
	var stick := _mesh_box(root, Vector3(0, -0.15, 0), Vector3(0.09, 0.45, 0.09), Color(0.3, 0.2, 0.12))
	stick.rotation = Vector3(-d.y * 0.35, 0, d.x * 0.35)
	_mesh_box(root, Vector3(-d.x * 0.08, 0.15, -d.y * 0.08), Vector3(0.16, 0.2, 0.16), col, 4.0)
	var l := OmniLight3D.new()
	l.position = Vector3(-d.x * 0.5, 0.2, -d.y * 0.5)
	l.light_color = col
	l.light_energy = 1.7
	l.omni_range = 9.0
	l.omni_attenuation = 1.2
	root.add_child(l)
	torch_lights.append(l)

func _spawn_barrel(c: Vector2i, offset: Vector3, crate := false) -> void:
	var p := _cc(c) + offset
	var explosive := not crate and randf() < 0.1
	var b := StaticBody3D.new()
	b.position = Vector3(p.x, 0.0, p.z)
	var cs := CollisionShape3D.new()
	if crate:
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.8, 0.8, 0.8)
		cs.shape = bs
		cs.position.y = 0.4
		b.add_child(cs)
		var m := _mesh_box(b, Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8), Color(0.5, 0.36, 0.2))
		m.rotation.y = randf() * TAU
		_mesh_box(m, Vector3(0, 0, 0.41), Vector3(0.82, 0.1, 0.02), Color(0.32, 0.22, 0.12))
		_mesh_box(m, Vector3(0, 0, -0.41), Vector3(0.82, 0.1, 0.02), Color(0.32, 0.22, 0.12))
	else:
		var shp := CylinderShape3D.new()
		shp.radius = 0.4
		shp.height = 1.0
		cs.shape = shp
		cs.position.y = 0.5
		b.add_child(cs)
		var m2 := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.36
		cyl.bottom_radius = 0.36
		cyl.height = 1.0
		cyl.radial_segments = 10
		m2.mesh = cyl
		m2.material_override = _mat(Color(0.6, 0.2, 0.15) if explosive else Color(0.48, 0.32, 0.18))
		m2.position.y = 0.5
		b.add_child(m2)
		for yy in [0.2, 0.8]:
			var ring := MeshInstance3D.new()
			var rc := CylinderMesh.new()
			rc.top_radius = 0.39
			rc.bottom_radius = 0.39
			rc.height = 0.07
			rc.radial_segments = 10
			ring.mesh = rc
			ring.material_override = _mat(Color(0.2, 0.18, 0.16))
			ring.position.y = yy
			b.add_child(ring)
		if explosive:
			_mesh_box(b, Vector3(0, 0.55, 0.37), Vector3(0.3, 0.3, 0.02), Color(1.0, 0.85, 0.2), 1.5)
	world_root.add_child(b)
	barrels.append({"node": b, "pos": Vector3(p.x, 0.5, p.z), "explosive": explosive, "crate": crate})

func _spawn_chest(c: Vector2i, quality: int, face: Vector2i) -> void:
	var p := _cc(c)
	var b := _static_box(Vector3(p.x, 0.35, p.z), Vector3(1.1, 0.7, 0.75))
	if face != Vector2i.ZERO:
		b.rotation.y = atan2(float(face.x), float(face.y))
	var wood := Color(0.45, 0.28, 0.14) if quality < 2 else Color(0.35, 0.2, 0.3)
	var trim := Color(0.75, 0.6, 0.25) if quality >= 1 else Color(0.3, 0.3, 0.32)
	_mesh_box(b, Vector3(0, -0.05, 0), Vector3(1.1, 0.6, 0.75), wood)
	var lid_pivot := Node3D.new()
	lid_pivot.position = Vector3(0, 0.25, -0.375)
	b.add_child(lid_pivot)
	_mesh_box(lid_pivot, Vector3(0, 0.1, 0.375), Vector3(1.14, 0.22, 0.78), wood.lightened(0.08))
	_mesh_box(lid_pivot, Vector3(0, 0.1, 0.77), Vector3(0.18, 0.2, 0.04), trim, 0.4)
	_mesh_box(b, Vector3(0.5, -0.05, 0), Vector3(0.08, 0.62, 0.78), trim)
	_mesh_box(b, Vector3(-0.5, -0.05, 0), Vector3(0.08, 0.62, 0.78), trim)
	interacts.append({"kind": "chest", "pos": Vector3(p.x, 0.5, p.z), "node": b, "lid": lid_pivot,
		"quality": quality, "open": false})

func _spawn_mushrooms(c: Vector2i, col: Color, lit: bool) -> void:
	var base := _cc(c)
	for k in range(randi_range(2, 4)):
		var p := base + Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))
		var hgt := randf_range(0.15, 0.45)
		_mesh_box(world_root, p + Vector3(0, hgt * 0.5, 0), Vector3(0.06, hgt, 0.06), Color(0.8, 0.8, 0.7))
		var cap := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = randf_range(0.1, 0.2)
		sm.height = sm.radius
		cap.mesh = sm
		cap.material_override = _mat(col, 2.5)
		cap.position = p + Vector3(0, hgt, 0)
		world_root.add_child(cap)
	if lit:
		var l := OmniLight3D.new()
		l.position = base + Vector3(0, 0.6, 0)
		l.light_color = col
		l.light_energy = 0.8
		l.omni_range = 4.5
		world_root.add_child(l)

func _spawn_stalagmite(c: Vector2i, th: Dictionary) -> void:
	var p := _cc(c)
	var off := Vector3.ZERO
	for d: Vector2i in N4:
		if _tile(c + d) == ROCK:
			off += Vector3(d.x, 0, d.y) * 0.5
	p += off
	var hgt := randf_range(0.8, 2.0)
	var b := StaticBody3D.new()
	b.position = p
	var cs := CollisionShape3D.new()
	var shp := CylinderShape3D.new()
	shp.radius = 0.35
	shp.height = hgt
	cs.shape = shp
	cs.position.y = hgt * 0.5
	b.add_child(cs)
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.42
	cm.height = hgt
	cm.radial_segments = 7
	m.mesh = cm
	m.material_override = _mat((th["cave"] as Color).darkened(0.1))
	m.position.y = hgt * 0.5
	b.add_child(m)
	world_root.add_child(b)

func _has_prop(c: Vector2i) -> bool:
	for it: Dictionary in interacts:
		if _cell_of(it["pos"]) == c:
			return true
	return false

func _los(a: Vector3, b: Vector3) -> bool:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var l := d.length()
	var steps := int(l / 0.5) + 1
	for i in range(1, steps):
		var t := float(i) / float(steps)
		var p := Vector2(a.x, a.z) + d * t
		var lt := _tile(Vector2i(floori(p.x / CELL), floori(p.y / CELL)))
		if lt != FLOOR and lt != CHASM:
			return false
	return true

func _free_at(p: Vector3, rad: float) -> bool:
	for o in [Vector2(-rad, -rad), Vector2(rad, -rad), Vector2(-rad, rad), Vector2(rad, rad)]:
		var q := Vector2(p.x, p.z) + (o as Vector2)
		if not _walk(Vector2i(floori(q.x / CELL), floori(q.y / CELL))):
			return false
	return true

func _slide(p: Vector3, mv: Vector3, rad: float) -> Vector3:
	var nx := p + Vector3(mv.x, 0, 0)
	if _free_at(nx, rad):
		p = nx
	var nz := p + Vector3(0, 0, mv.z)
	if _free_at(nz, rad):
		p = nz
	return p

func _update_flow(delta: float) -> void:
	flow_t -= delta
	var pc := _cell_of(player.global_position)
	if pc != flow_from or flow_t <= 0.0:
		flow_from = pc
		flow_t = 0.6
		flow = _bfs(pc, 30)

func _path_dir(from: Vector3) -> Vector3:
	var c := _cell_of(from)
	if flow.is_empty() or not _walk(c):
		return Vector3.ZERO
	var cur := flow[_idx(c.x, c.y)]
	if cur < 0:
		return Vector3.ZERO
	var best := c
	var bd := cur
	for d: Vector2i in N8:
		var n := c + d
		if not _walk(n):
			continue
		if d.x != 0 and d.y != 0 and (not _walk(c + Vector2i(d.x, 0)) or not _walk(c + Vector2i(0, d.y))):
			continue
		var v := flow[_idx(n.x, n.y)]
		if v >= 0 and v < bd:
			bd = v
			best = n
	if best == c:
		return Vector3.ZERO
	var t := _cc(best) - from
	t.y = 0.0
	return t.normalized()

func _explode(pos: Vector3) -> void:
	_burst(pos, Color(1.0, 0.55, 0.15), 30, 8.0)
	_burst(pos, Color(0.3, 0.3, 0.3), 14, 4.0)
	shake = maxf(shake, 0.6)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.2)
	l.light_energy = 6.0
	l.omni_range = 9.0
	l.position = pos + Vector3(0, 1, 0)
	world_root.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.4)
	tw.tween_callback(l.queue_free)
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if is_instance_valid(en) and en.global_position.distance_to(pos) < 4.0:
			_hit_enemy(e, 18.0 + floor_level * 4.0, en.global_position - pos, 10.0)
			e["kicked"] = 0.4
	var pd := player.global_position - pos
	pd.y = 0.0
	if pd.length() < 3.5:
		_hurt_player(8.0 + floor_level * 2.0, pos, {}, false)
	for b: Dictionary in barrels:
		if (b["pos"] as Vector3).distance_to(pos) < 3.5 and not b.has("boom"):
			b["boom"] = 0.25
	# взрыв прорывает соседнюю породу
	var ec := _cell_of(pos)
	var dug := false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var dc := ec + Vector2i(dx, dy)
			if _tile(dc) == ROCK and _dig(dc, true, false):
				dug = true
			elif doors.has(dc):
				_hit_door(dc, 9)
	if dug:
		_rebuild_around(ec, 2)

func _update_barrels(delta: float) -> void:
	for i in range(barrels.size() - 1, -1, -1):
		var b: Dictionary = barrels[i]
		if b.has("boom"):
			b["boom"] = float(b["boom"]) - delta
			if float(b["boom"]) <= 0.0:
				_break_barrel(i)
				return

func _scatter(pos: Vector3) -> Vector3:
	for t in range(6):
		var p := pos + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8))
		if _free_at(p, 0.2):
			return p
	return pos

func _burst(pos: Vector3, col: Color, n: int, spd := 4.0) -> void:
	if fx.size() > 240:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	for i in range(n):
		var m := MeshInstance3D.new()
		m.mesh = fx_mesh
		m.material_override = mat
		m.position = pos
		world_root.add_child(m)
		fx.append({"node": m, "life": 0.55, "max": 0.55,
			"vel": Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * spd})

func _update_fx(delta: float) -> void:
	for i in range(fx.size() - 1, -1, -1):
		var f: Dictionary = fx[i]
		var n: MeshInstance3D = f["node"]
		if not is_instance_valid(n):
			fx.remove_at(i)
			continue
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0:
			n.queue_free()
			fx.remove_at(i)
			continue
		var v: Vector3 = f["vel"]
		v.y -= 9.0 * delta
		f["vel"] = v
		n.position += v * delta
		if n.position.y < 0.05:
			n.position.y = 0.05
			f["vel"] = Vector3(v.x * 0.5, 0, v.z * 0.5)
		n.scale = Vector3.ONE * (float(f["life"]) / float(f["max"]))

func _popup(pos: Vector3, text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 44
	l.pixel_size = 0.008
	l.no_depth_test = true
	l.outline_size = 10
	l.position = pos
	world_root.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y + 0.9, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)

func _reveal() -> void:
	var pc := _cell_of(player.global_position)
	var r := 7
	for y in range(pc.y - r, pc.y + r + 1):
		for x in range(pc.x - r, pc.x + r + 1):
			if x < 0 or y < 0 or x >= MAP_W or y >= MAP_H:
				continue
			var i := _idx(x, y)
			if explored[i] == 1 or grid[i] == ROCK:
				continue
			if Vector2(x - pc.x, y - pc.y).length() > float(r):
				continue
			if _los(player.global_position, _cc(Vector2i(x, y))):
				explored[i] = 1
			elif grid[i] == CRACK:
				var a := _cc(Vector2i(x, y)) - player.global_position
				if a.length() < 6.0:
					explored[i] = 1

func _rand_cell_in(f: Dictionary) -> Vector2i:
	var r: Rect2i = f["rect"]
	for t in range(30):
		var c := Vector2i(randi_range(r.position.x, r.end.x - 1), randi_range(r.position.y, r.end.y - 1))
		if _walk(c):
			return c
	return Vector2i(-1, -1)

func _look_flat() -> Vector3:
	var l := -player.global_transform.basis.z
	l.y = 0.0
	return l.normalized()


# ───────────────────────── ЖИВОЙ МИР: ПРОПАСТИ, ДВЕРИ, ЛОВУШКИ, ОБВАЛЫ, РУДА ─────────────────────────

func _gen_world_features(far_f: Dictionary) -> void:
	hole_map = PackedByteArray()
	hole_map.resize(MAP_W * MAP_H)
	hole_map.fill(0)
	ore_map = PackedByteArray()
	ore_map.resize(MAP_W * MAP_H)
	ore_map.fill(0)
	rock_hp.clear()
	doors.clear()
	plates.clear()
	boulders.clear()
	stalactites.clear()
	weak_floors.clear()
	bridge_cells.clear()
	falling_rocks.clear()
	# руда в стенах
	for y in range(1, MAP_H - 1):
		for x in range(1, MAP_W - 1):
			var c := Vector2i(x, y)
			if _tile(c) == ROCK and _touches_open(c):
				var r := gen_rng.randf()
				if r < 0.035:
					ore_map[_idx(x, y)] = 1
				elif r < 0.045:
					ore_map[_idx(x, y)] = 2
	if _is_boss_floor() and floor_level >= LAST_FLOOR:
		return
	# пропасти и реки поперёк залов, с мостами
	for f: Dictionary in feats:
		if f == feats[0] or f == far_f or String(f["kind"]) == "cave" or String(f["kind"]) == "cross":
			continue
		if gen_rng.randf() > 0.5:
			continue
		_try_river(f, far_f)
	# проваливающийся пол в коридорах
	if not _is_boss_floor():
		var n := 2 + floor_level / 3
		for t in range(300):
			if n <= 0:
				break
			var c2 := Vector2i(gen_rng.randi_range(1, MAP_W - 2), gen_rng.randi_range(1, MAP_H - 2))
			if not _walk(c2) or _wall_neighbors(c2) < 2 or c2.distance_to(start_cell) < 8.0 or c2 == stairs_cell:
				continue
			if _in_feature(c2) or pool_map[_idx(c2.x, c2.y)] == 1:
				continue
			hole_map[_idx(c2.x, c2.y)] = 1
			weak_floors[c2] = {"t": -1.0}
			n -= 1

func _in_feature(c: Vector2i) -> bool:
	for f: Dictionary in feats:
		if (f["rect"] as Rect2i).has_point(c):
			return true
	return false

func _try_river(f: Dictionary, far_f: Dictionary) -> void:
	var r: Rect2i = f["rect"]
	var horiz := gen_rng.randf() < 0.5
	var span := r.size.y if horiz else r.size.x
	if span < 6:
		return
	var mid := (r.position.y if horiz else r.position.x) + span / 2 - 1
	var chasm := gen_rng.randf() < 0.55
	var pit: String = theme["pn"]
	var changed: Array[Vector2i] = []
	var along := r.size.x if horiz else r.size.y
	var b1 := gen_rng.randi_range(1, along - 2)
	var b2 := -1
	if along > 8 and gen_rng.randf() < 0.5:
		b2 = (b1 + along / 2) % along
	for k in range(along):
		for w in range(2):
			var c := Vector2i(r.position.x + k, mid + w) if horiz else Vector2i(mid + w, r.position.y + k)
			if not _walk(c) or c == start_cell or c == stairs_cell:
				continue
			if k == b1 or k == b2:
				continue
			changed.append(c)
	if changed.size() < 4:
		return
	var saved := []
	var before := 0
	if chasm:
		var d0 := _bfs(start_cell, 9999)
		for v in d0:
			if v >= 0:
				before += 1
	for c: Vector2i in changed:
		saved.append(grid[_idx(c.x, c.y)])
		if chasm:
			grid[_idx(c.x, c.y)] = CHASM
			hole_map[_idx(c.x, c.y)] = 1
		else:
			pool_map[_idx(c.x, c.y)] = 1
	if chasm:
		# проверка: всё, что было достижимо, достижимо и сейчас
		var dist := _bfs(start_cell, 9999)
		var after := 0
		for v2 in dist:
			if v2 >= 0:
				after += 1
		var ok := after >= before - changed.size()
		if not ok:
			for i in changed.size():
				var c2: Vector2i = changed[i]
				grid[_idx(c2.x, c2.y)] = saved[i]
				hole_map[_idx(c2.x, c2.y)] = 0
			return
	# мосты
	for k2 in [b1, b2]:
		if k2 < 0:
			continue
		for w2 in range(2):
			var bc := Vector2i(r.position.x + k2, mid + w2) if horiz else Vector2i(mid + w2, r.position.y + k2)
			if _walk(bc):
				f["bridge_" + str(bc)] = true
				bridge_cells.append([bc, horiz])
	f["river"] = "chasm" if chasm else pit

func _spawn_bridges() -> void:
	for b: Array in bridge_cells:
		var c: Vector2i = b[0]
		var horiz: bool = b[1]
		var p := _cc(c)
		var root := Node3D.new()
		root.position = Vector3(p.x, 0, p.z)
		world_root.add_child(root)
		for k in range(5):
			var off := -0.8 + float(k) * 0.4
			var pl := _mesh_box(root, Vector3(0, 0.03, off) if horiz else Vector3(off, 0.03, 0), Vector3(1.9, 0.06, 0.34) if horiz else Vector3(0.34, 0.06, 1.9), Color(0.45, 0.3, 0.17).darkened(float(k % 2) * 0.12))
			pl.rotation.y = 0.0
		for s in [-0.95, 0.95]:
			_mesh_box(root, Vector3(s, 0.45, 0) if horiz else Vector3(0, 0.45, s), Vector3(0.08, 0.9, 0.08), Color(0.35, 0.22, 0.12))

func _spawn_weak_floors() -> void:
	for c: Vector2i in weak_floors.keys():
		var p := _cc(c)
		var slab := Node3D.new()
		slab.position = Vector3(p.x, 0, p.z)
		world_root.add_child(slab)
		var fc: Color = (theme["floor"] as Color)
		for k in range(4):
			var piece := _mesh_box(slab, Vector3(-0.5 + float(k % 2), -0.06, -0.5 + float(k / 2)), Vector3(0.96, 0.12, 0.96), _shade(fc, c.x + k, c.y, 3, 0.15))
			piece.rotation.y = randf_range(-0.04, 0.04)
		for k2 in range(5):
			var cr := _mesh_box(slab, Vector3(randf_range(-0.7, 0.7), 0.005, randf_range(-0.7, 0.7)), Vector3(randf_range(0.3, 0.7), 0.01, 0.05), Color(0.05, 0.04, 0.04))
			cr.rotation.y = randf() * TAU
		weak_floors[c] = {"t": -1.0, "node": slab}

func _spawn_doors() -> void:
	var n := 4 + floor_level / 2
	var cands: Array[Vector2i] = []
	for y in range(1, MAP_H - 1):
		for x in range(1, MAP_W - 1):
			var c := Vector2i(x, y)
			if not _walk(c) or _in_feature(c) or c.distance_to(start_cell) < 4.0 or weak_floors.has(c) or pool_map[_idx(x, y)] == 1:
				continue
			var ew := _walk(c + Vector2i(1, 0)) and _walk(c + Vector2i(-1, 0)) and _tile(c + Vector2i(0, 1)) == ROCK and _tile(c + Vector2i(0, -1)) == ROCK
			var ns := _walk(c + Vector2i(0, 1)) and _walk(c + Vector2i(0, -1)) and _tile(c + Vector2i(1, 0)) == ROCK and _tile(c + Vector2i(-1, 0)) == ROCK
			if not ew and not ns:
				continue
			var near_room := false
			for d: Vector2i in N4:
				if _in_feature(c + d):
					near_room = true
			if near_room:
				cands.append(c)
	cands.shuffle()
	for c2: Vector2i in cands:
		if n <= 0:
			break
		var too_close := false
		for o: Vector2i in doors.keys():
			if o.distance_to(c2) < 4.0:
				too_close = true
		if too_close:
			continue
		_make_door(c2)
		n -= 1

func _make_door(c: Vector2i) -> void:
	var ew := _walk(c + Vector2i(1, 0))
	var p := _cc(c)
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.z)
	if ew:
		root.rotation.y = PI * 0.5
	world_root.add_child(root)
	var wood := Color(0.42, 0.27, 0.14)
	_mesh_box(root, Vector3(-0.95, 1.3, 0), Vector3(0.12, 2.6, 0.3), wood.darkened(0.3))
	_mesh_box(root, Vector3(0.95, 1.3, 0), Vector3(0.12, 2.6, 0.3), wood.darkened(0.3))
	_mesh_box(root, Vector3(0, 2.55, 0), Vector3(2.0, 0.14, 0.3), wood.darkened(0.3))
	var hinge := Node3D.new()
	hinge.position = Vector3(-0.88, 0, 0)
	root.add_child(hinge)
	var panel := _mesh_box(hinge, Vector3(0.88, 1.22, 0), Vector3(1.76, 2.44, 0.12), wood)
	for k in range(3):
		_mesh_box(panel, Vector3(0, -0.8 + float(k) * 0.8, 0.07), Vector3(1.7, 0.1, 0.02), Color(0.25, 0.25, 0.27))
	_mesh_box(panel, Vector3(0.65, 0, 0.09), Vector3(0.1, 0.1, 0.06), Color(0.8, 0.7, 0.3))
	var body := _static_box(Vector3(p.x, 1.2, p.z), Vector3(2.0 if not ew else 0.3, 2.4, 0.3 if not ew else 2.0))
	grid[_idx(c.x, c.y)] = DOOR
	var trap := ""
	if randf() < 0.18 + 0.02 * float(floor_level):
		trap = ["ambush", "rune", "ambush"][randi() % 3]
	var dd := {"cell": c, "node": root, "hinge": hinge, "body": body, "open": false, "hp": 3, "trap": trap, "ew": ew}
	doors[c] = dd
	interacts.append({"kind": "door", "pos": Vector3(p.x, 0.5, p.z), "node": root, "door": dd})

func _open_door(dd: Dictionary, by_player: bool, smash := false) -> void:
	if bool(dd["open"]):
		return
	dd["open"] = true
	var c: Vector2i = dd["cell"]
	grid[_idx(c.x, c.y)] = FLOOR
	flow_from = Vector2i(-999, -999)
	var body: Node = dd["body"]
	if is_instance_valid(body):
		body.queue_free()
	var hinge: Node3D = dd["hinge"]
	if smash:
		hinge.visible = false
		_burst(_cc(c) + Vector3(0, 1.0, 0), Color(0.42, 0.27, 0.14), 22, 6.0)
		shake = maxf(shake, 0.25)
	else:
		var tw := hinge.create_tween()
		var side := 1.0
		if by_player:
			var to_p := player.global_position - _cc(c)
			var root: Node3D = dd["node"]
			var fwd := root.global_transform.basis.z
			side = -1.0 if to_p.dot(fwd) > 0.0 else 1.0
		tw.tween_property(hinge, "rotation:y", 1.6 * side, 0.3).set_trans(Tween.TRANS_BACK)
	for it: Dictionary in interacts:
		if it.has("door") and is_same(it["door"], dd):
			interacts.erase(it)
			break
	_noise_at(_cc(c), 8.0)
	var trap: String = dd["trap"]
	if trap != "" and by_player:
		dd["trap"] = ""
		match trap:
			"ambush":
				var away := _cc(c) - player.global_position
				away.y = 0.0
				var behind := _cc(c) + away.normalized() * 2.2
				_summon(behind, String((biome["mobs"] as Array)[randi() % (biome["mobs"] as Array).size()]), 3)
				_say("Засада!", 1.5)
			"rune":
				_say("Руна на двери вспыхнула!", 1.2)
				var pos := _cc(c)
				var t := get_tree().create_timer(0.7)
				t.timeout.connect(func() -> void:
					if scr == "play" and is_instance_valid(world_root):
						_explode(pos))

func _hit_door(c: Vector2i, power: int) -> bool:
	if not doors.has(c):
		return false
	var dd: Dictionary = doors[c]
	if bool(dd["open"]):
		return false
	dd["hp"] = int(dd["hp"]) - power
	_burst(_cc(c) + Vector3(0, 1.0, 0), Color(0.42, 0.27, 0.14), 6, 3.0)
	if int(dd["hp"]) <= 0:
		_open_door(dd, true, true)
	return true

# нажимные плиты: валун или дротики
func _spawn_plates() -> void:
	var n := 2 + floor_level / 3
	for t in range(400):
		if n <= 0:
			break
		var c := Vector2i(gen_rng.randi_range(1, MAP_W - 2), gen_rng.randi_range(1, MAP_H - 2))
		if not _walk(c) or c.distance_to(start_cell) < 7.0 or _has_prop(c) or weak_floors.has(c) or pool_map[_idx(c.x, c.y)] == 1:
			continue
		var kind := ""
		var dir := Vector2i.ZERO
		var far := Vector2i.ZERO
		for d: Vector2i in N4:
			var L := 0
			while L < 14 and _walk(c + d * (L + 1)):
				L += 1
			if L >= 7:
				kind = "boulder"
				dir = d
				far = c + d * L
				break
		if kind == "":
			for d2: Vector2i in N4:
				if _tile(c + d2) == ROCK and _walk(c - d2):
					kind = "darts"
					dir = d2
					break
		if kind == "":
			continue
		var p := _cc(c)
		var plate := _mesh_box(world_root, Vector3(p.x, 0.03, p.z), Vector3(0.9, 0.06, 0.9), (theme["floor"] as Color).lightened(0.08))
		plates.append({"cell": c, "kind": kind, "dir": dir, "far": far, "node": plate, "used": false})
		n -= 1

func _trigger_plate(pl: Dictionary) -> void:
	pl["used"] = true
	var plate: Node3D = pl["node"]
	plate.position.y = 0.0
	var c: Vector2i = pl["cell"]
	var d: Vector2i = pl["dir"]
	if String(pl["kind"]) == "boulder":
		var far: Vector2i = pl["far"]
		var fp := _cc(far)
		var m := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.85
		sp.height = 1.7
		sp.radial_segments = 10
		sp.rings = 6
		m.mesh = sp
		m.material_override = _mat((theme["wall"] as Color).lightened(0.1))
		m.position = Vector3(fp.x, 3.5, fp.z)
		world_root.add_child(m)
		_burst(Vector3(fp.x, 3.0, fp.z), Color(0.5, 0.45, 0.4), 16, 3.0)
		boulders.append({"node": m, "dir": Vector3(-d.x, 0, -d.y), "t": 0.0, "drop": true})
		_say("Щёлк... Сверху что-то грохочет!", 1.5)
	else:
		var wp := _cc(c) + Vector3(d.x, 0, d.y) * (CELL * 0.5 - 0.05)
		for k in range(3):
			var tm := get_tree().create_timer(0.12 * float(k))
			tm.timeout.connect(func() -> void:
				if scr == "play" and is_instance_valid(world_root):
					_spawn_proj(wp + Vector3(0, 0.7 + 0.25 * float(k), 0), Vector3(-d.x, 0, -d.y), 16.0, false, 5.0 + float(floor_level), Color(0.5, 0.9, 0.3), 0.4, {"elem": "arrow", "poison": true}))
		_say("Щёлк!", 0.8)

func _update_traps2(delta: float) -> void:
	var pc := _cell_of(player.global_position)
	for pl: Dictionary in plates:
		if not bool(pl["used"]) and pc == (pl["cell"] as Vector2i):
			_trigger_plate(pl)
	# валуны
	for i in range(boulders.size() - 1, -1, -1):
		var b: Dictionary = boulders[i]
		var m: MeshInstance3D = b["node"]
		if not is_instance_valid(m):
			boulders.remove_at(i)
			continue
		if bool(b["drop"]):
			m.position.y = maxf(0.85, m.position.y - 12.0 * delta)
			if m.position.y <= 0.86:
				b["drop"] = false
				shake = maxf(shake, 0.4)
			continue
		var dir: Vector3 = b["dir"]
		var np := m.position + dir * 9.0 * delta
		m.rotate(dir.cross(Vector3.UP).normalized(), -9.0 * delta / 0.85)
		var ahead := _cell_of(np + dir * 0.85)
		if not _walk(ahead) and _tile(ahead) != CHASM:
			_burst(m.position, Color(0.5, 0.45, 0.4), 24, 5.0)
			shake = maxf(shake, 0.5)
			m.queue_free()
			boulders.remove_at(i)
			continue
		m.position = np
		var dp := player.global_position - m.position
		dp.y = 0.0
		if dp.length() < 1.3 and iframes <= 0.0:
			knock += dir * 10.0
			_hurt_player(22.0 + float(floor_level) * 3.0, m.position - dir, {}, false)
		var pd := dp.length()
		if pd < 12.0:
			shake = maxf(shake, 0.25 * (1.0 - pd / 12.0))
		for e: Dictionary in enemies:
			var en: Node3D = e["node"]
			if is_instance_valid(en) and Vector2(en.global_position.x - m.position.x, en.global_position.z - m.position.z).length() < 1.3 and String(e["kind"]) != "boss":
				e["hp"] = 0.0
				e["vel"] = dir * 8.0
		for bi in range(barrels.size() - 1, -1, -1):
			if (barrels[bi]["pos"] as Vector3).distance_to(Vector3(m.position.x, 0.5, m.position.z)) < 1.2:
				_break_barrel(bi)
	# проваливающийся пол
	for c: Vector2i in weak_floors.keys():
		var wf: Dictionary = weak_floors[c]
		if float(wf["t"]) < 0.0:
			if pc == c:
				wf["t"] = 0.0
				_burst(_cc(c) + Vector3(0, 0.1, 0), Color(0.5, 0.45, 0.4), 8, 2.0)
				_popup(_cc(c) + Vector3(0, 1.2, 0), "трещит!", Color(1.0, 0.8, 0.5))
		else:
			wf["t"] = float(wf["t"]) + delta
			var slab: Node3D = wf["node"]
			slab.position.y = -sin(float(wf["t"]) * 60.0) * 0.02
			if float(wf["t"]) > 0.55:
				grid[_idx(c.x, c.y)] = CHASM
				_burst(_cc(c), Color(0.45, 0.4, 0.36), 18, 3.0)
				var tw := slab.create_tween()
				tw.tween_property(slab, "position:y", -6.0, 0.6)
				tw.tween_callback(slab.queue_free)
				weak_floors.erase(c)
				flow_from = Vector2i(-999, -999)
				return

# сталактиты и обвалы
func _spawn_stalactites() -> void:
	var n := 5 + floor_level
	for t in range(300):
		if n <= 0:
			break
		var c := Vector2i(gen_rng.randi_range(1, MAP_W - 2), gen_rng.randi_range(1, MAP_H - 2))
		if not _walk(c) or c.distance_to(start_cell) < 5.0 or _has_prop(c) or not _is_cave(c.x, c.y):
			continue
		var h := ceil_h[_idx(c.x, c.y)]
		var p := _cc(c) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 0.0
		cm.height = 1.3
		cm.radial_segments = 6
		m.mesh = cm
		m.material_override = _mat((theme["cave"] as Color).darkened(0.1))
		m.position = Vector3(p.x, h - 0.65, p.z)
		world_root.add_child(m)
		stalactites.append({"node": m, "state": "idle", "t": 0.0, "base": m.position, "vy": 0.0})
		n -= 1

func _update_hazards(delta: float) -> void:
	var pp := player.global_position
	for i in range(stalactites.size() - 1, -1, -1):
		var s: Dictionary = stalactites[i]
		var m: MeshInstance3D = s["node"]
		if not is_instance_valid(m):
			stalactites.remove_at(i)
			continue
		var base: Vector3 = s["base"]
		match String(s["state"]):
			"idle":
				if Vector2(pp.x - base.x, pp.z - base.z).length() < 1.8:
					s["state"] = "shake"
					s["t"] = 0.55
					_burst(base + Vector3(0, -0.5, 0), Color(0.5, 0.45, 0.4), 5, 1.0)
			"shake":
				s["t"] = float(s["t"]) - delta
				m.position = base + Vector3(randf_range(-0.05, 0.05), 0, randf_range(-0.05, 0.05))
				if float(s["t"]) <= 0.0:
					s["state"] = "fall"
			"fall":
				s["vy"] = float(s["vy"]) + 22.0 * delta
				m.position.y -= float(s["vy"]) * delta
				if m.position.y <= 0.6:
					_rock_impact(m.position, 1.2, 14.0 + float(floor_level) * 2.0)
					m.queue_free()
					stalactites.remove_at(i)
	# обвалы в пещерах: тень на полу, затем камень
	var pc := _cell_of(pp)
	if _inb(pc.x, pc.y) and _is_cave(pc.x, pc.y):
		cavein_t -= delta
		if cavein_t <= 0.0:
			cavein_t = randf_range(14.0, 28.0) - float(floor_level)
			var tgt := pp + player.velocity * 0.7
			tgt.y = 0.0
			if _walk(_cell_of(tgt)):
				var sh := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 1.1
				cyl.bottom_radius = 1.1
				cyl.height = 0.02
				sh.mesh = cyl
				var mt := StandardMaterial3D.new()
				mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mt.albedo_color = Color(0, 0, 0, 0.55)
				mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				sh.material_override = mt
				sh.position = tgt + Vector3(0, 0.03, 0)
				sh.scale = Vector3(0.3, 1, 0.3)
				world_root.add_child(sh)
				falling_rocks.append({"shadow": sh, "t": 0.9, "pos": tgt})
				_burst(tgt + Vector3(0, ceil_h[_idx(_cell_of(tgt).x, _cell_of(tgt).y)] - 0.3, 0), Color(0.5, 0.45, 0.4), 8, 1.0)
	for i2 in range(falling_rocks.size() - 1, -1, -1):
		var fr: Dictionary = falling_rocks[i2]
		fr["t"] = float(fr["t"]) - delta
		var shn: MeshInstance3D = fr["shadow"]
		var k := clampf(1.0 - float(fr["t"]) / 0.9, 0.0, 1.0)
		shn.scale = Vector3(0.3 + 0.7 * k, 1, 0.3 + 0.7 * k)
		if float(fr["t"]) <= 0.0:
			shn.queue_free()
			_rock_impact(fr["pos"], 1.3, 10.0 + float(floor_level) * 2.0)
			var rb := _mesh_box(world_root, (fr["pos"] as Vector3) + Vector3(0, 0.2, 0), Vector3(0.6, 0.4, 0.5), (theme["cave"] as Color))
			rb.rotation.y = randf() * TAU
			falling_rocks.remove_at(i2)

func _rock_impact(pos: Vector3, rad: float, dmg: float) -> void:
	_burst(pos + Vector3(0, 0.3, 0), Color(0.5, 0.45, 0.4), 22, 5.0)
	var dp := player.global_position - pos
	dp.y = 0.0
	shake = maxf(shake, 0.45 * clampf(1.0 - dp.length() / 10.0, 0.0, 1.0))
	if dp.length() < rad:
		_hurt_player(dmg, pos, {}, false)
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if is_instance_valid(en) and Vector2(en.global_position.x - pos.x, en.global_position.z - pos.z).length() < rad:
			e["hp"] = float(e["hp"]) - dmg * 1.5
			e["stun"] = 1.0
			_flash_enemy(e)

# охота: время от времени из темноты выходит стая
func _update_hunts(delta: float) -> void:
	if boss_alive:
		return
	hunt_t -= delta
	if hunt_t > 0.0:
		return
	hunt_t = randf_range(55.0, 80.0) - float(floor_level) * 2.0
	var pp := player.global_position
	for t in range(80):
		var c := Vector2i(randi_range(1, MAP_W - 2), randi_range(1, MAP_H - 2))
		var p := _cc(c)
		if _walk(c) and p.distance_to(pp) > 18.0 and p.distance_to(pp) < 40.0 and not _los(p, pp):
			var mobs: Array = biome["mobs"]
			for k in range(hunt_n):
				var cc := c + Vector2i(randi_range(-1, 1), randi_range(-1, 1))
				if _walk(cc):
					_spawn_enemy(_cc(cc), mobs[randi() % mobs.size()])
					var e: Dictionary = enemies[enemies.size() - 1]
					e["aggro"] = true
			hunt_n = mini(hunt_n + 1, 8)
			_say("Из темноты доносится вой... Стая вышла на охоту.", 2.5)
			return

# копание киркой и взрывами
func _dig(c: Vector2i, quiet := false, rebuild := true) -> bool:
	if c.x < 1 or c.y < 1 or c.x >= MAP_W - 1 or c.y >= MAP_H - 1 or _tile(c) != ROCK:
		return false
	var i := _idx(c.x, c.y)
	grid[i] = FLOOR
	var hmin := 9.0
	for d: Vector2i in N4:
		var n := c + d
		if _open(n):
			hmin = minf(hmin, ceil_h[_idx(n.x, n.y)])
	ceil_h[i] = clampf(hmin, 2.6, 4.0)
	cave_map[i] = 1
	var ore := ore_map[i]
	ore_map[i] = 0
	var p := _cc(c)
	_burst(p + Vector3(0, 1.0, 0), (theme["cave"] as Color).lightened(0.1), 20, 4.0)
	if ore == 1:
		_drop_gold(p, randi_range(8, 15) + floor_level * 3)
		if not quiet:
			_popup(p + Vector3(0, 1.4, 0), "золотая жила!", Color(1.0, 0.85, 0.3))
	elif ore == 2:
		if randf() < 0.5:
			_drop_item(p, _make_potion())
		else:
			_gain_xp(10 + floor_level * 4)
			mana = max_mana
		if not quiet:
			_popup(p + Vector3(0, 1.4, 0), "кристалл!", Color(0.5, 0.9, 1.0))
	elif randf() < 0.04:
		_drop_relic(p, _roll_relic())
		_say("В породе что-то было замуровано!", 2.0)
	elif randf() < 0.05:
		_spawn_enemy(p, "rat" if floor_level < 5 else "beetle")
		enemies[enemies.size() - 1]["aggro"] = true
	explored[i] = 1
	if rebuild:
		_rebuild_around(c)
	return true

func _mine_hit(c: Vector2i, power: int) -> bool:
	if c.x < 1 or c.y < 1 or c.x >= MAP_W - 1 or c.y >= MAP_H - 1 or _tile(c) != ROCK:
		return false
	var hp := int(rock_hp.get(c, 3)) - power
	_burst(_cc(c) + Vector3(0, 1.0, 0) - Vector3(0, 0, 0), (theme["cave"] as Color).lightened(0.2), 5, 2.0)
	if hp <= 0:
		rock_hp.erase(c)
		_dig(c)
	else:
		rock_hp[c] = hp
	return true

# пинок (как в Barony): отбрасывает врагов в стены, пропасти и лаву, ломает двери и бочки
func _kick() -> void:
	if kick_cd > 0.0 or stamina < 10.0:
		return
	kick_cd = 0.7
	kick_t = 0.25
	stamina -= 10.0
	var look := _look_flat()
	var pp := player.global_position
	var hit := false
	for e: Dictionary in enemies.duplicate():
		var en: Node3D = e["node"]
		if not is_instance_valid(en):
			continue
		var to_e := en.global_position - pp
		to_e.y = 0.0
		if to_e.length() < 1.9 + float(e["rad"]) and look.dot(to_e.normalized()) > 0.5:
			var heavy := String(e["kind"]) == "boss" or String(e["kind"]) == "golem" or String(e["kind"]) == "ogre"
			_hit_enemy(e, 2.0 + float(level) * 0.3, look, 0.0, 0.7)
			e["vel"] = look * (3.0 if heavy else 11.0)
			e["kicked"] = 0.6
			hit = true
	for i in range(barrels.size() - 1, -1, -1):
		var tb := (barrels[i]["pos"] as Vector3) - pp
		tb.y = 0.0
		if tb.length() < 2.0 and look.dot(tb.normalized()) > 0.4:
			_break_barrel(i)
			hit = true
	var fc := _cell_of(pp + look * 1.4)
	if doors.has(fc):
		_hit_door(fc, 2)
		hit = true
	if hit:
		shake = maxf(shake, 0.15)
		_hitstop(0.05)

func _hitstop(t: float) -> void:
	Engine.time_scale = 0.08
	var tm := get_tree().create_timer(t, true, false, true)
	tm.timeout.connect(func() -> void: Engine.time_scale = 1.0)

func _fall_through() -> void:
	falling = 0.0
	var dmg := max_hp * 0.2
	_say("Ты провалился на этаж ниже!", 3.0)
	if floor_level >= LAST_FLOOR or _is_boss_floor() and boss_alive:
		player_hp = maxf(1.0, player_hp - dmg)
		var sp := _cc(start_cell)
		player.position = Vector3(sp.x, 1.0, sp.z)
		return
	_next_floor()
	_hurt_player(dmg, player.global_position + Vector3(0, -1, 0), {}, false)

# ───────────────────────── ТАВЕРНА «ПОСЛЕДНИЙ ОГОНЁК» ─────────────────────────
# Между забегами: хозяйка-суккуб Лилит, разговоры с выбором ответов, её история,
# напитки-модификаторы на следующий забег и постоянные улучшения.

const KEEPER := {"id": "lilith", "skin": Color(0.96, 0.8, 0.78), "hair": Color(0.14, 0.07, 0.17), "eye": Color(1.0, 0.35, 0.3),
	"dress": Color(0.7, 0.1, 0.2), "horn": Color(0.92, 0.82, 0.72), "hs": 0, "hn": 1}
const TAV_ACC := Color(1.0, 0.45, 0.4)

const TAV_GREET := [
	"Новое лицо у моего порога. Садись к огню, герой. Я кусаюсь только по приглашению.",
	"О, ты снова. Я почти начала скучать. Почти.",
	"Ты задержался дольше обычного. Мне это... нравится. Не воображай лишнего.",
	"Подойди ближе. Рядом с тобой даже камень этой таверны кажется тёплым."]
const TAV_LOSE := [
	"Опять тебя притащили по частям? Садись. Полы я только отмыла, так что не капай.",
	"Глубина тебя выплюнула. Значит, ты ей невкусный — это хорошая новость.",
	"Я видела, как погас твой факел внизу. Не делай так больше. У меня сердце... ну, то, что вместо него.",
	"Умер? Бывает. Здесь никто не умирает насовсем — только гордость."]
const TAV_WIN := [
	"Ты дошёл до самого дна и вернулся. Такое не забывают. Первая кружка — за мой счёт.",
	"Владыка Бездны повержен... а ты всё равно пришёл ко мне, а не к славе. Приятно."]
const TAV_TOPICS := [
	{"q": "Скажи, зачем ты лезешь в глубины? За золотом? Или тебе просто нравится, как я злюсь, когда ты возвращаешься с дырой в боку?",
		"o": [["«За тобой. Золото — приятный бонус.»", "Какая самоуверенность... Продолжай, я ещё не решила: смеяться или выставить тебя за дверь.", 2],
			["«Мне интересно, что прячется за твоей дерзостью.»", "Осторожно. За ней обычно ничего нет. Или слишком много — угадаешь?", 3],
			["«Из любопытства. Там тихо.»", "Тихо... В глубинах это слово звучит как приговор.", 1]]},
	{"q": "Внизу есть двери, за которыми ждут. Ты открываешь их сразу или сначала прислушиваешься?",
		"o": [["«Сначала пинаю. Потом прислушиваюсь.»", "Ха! Грубо, но честно. Засаде тоже неприятно получать дверью по лицу.", 2],
			["«Прислушиваюсь. Мне хочется жить.»", "Умно. Я люблю умных. Они дольше возвращаются.", 3],
			["«Я не открываю. Я выбиваю.»", "Только не мою дверь, ладно? Её мне чинил последний, кто так говорил.", 1]]},
	{"q": "Ты видел, как с потолка падают сталактиты? Говорят, это глубина плачет. Я думаю — злится.",
		"o": [["«Пусть злится. Я быстрее.»", "Быстрее камня? Посмотрим. Я поставлю на тебя пару монет.", 2],
			["«Может, ей просто одиноко?»", "...Ты странный. Хороший странный. Я подумаю над этим.", 3],
			["«Я смотрю на тени на полу. Помогает.»", "Наблюдательный. Тень всегда приходит раньше камня — как и я.", 3]]},
	{"q": "Ты видел мои глаза, когда я злюсь. Тебя не пугает стена, которую я построила вокруг себя?",
		"o": [["«Огонь тебе к лицу. А стену можно перепрыгнуть.»", "Прыгуны мне встречались. Ты, пожалуй, первый, кто приземлился.", 3],
			["«Пугает. Но я здесь не из-за страха.»", "Честно. Это ценнее любого комплимента.", 3],
			["«Это защита. Я понимаю.»", "Не смей понимать меня так быстро. ...Но спасибо.", 2]]},
	{"q": "Пропасти внизу бездонные. Падающих я слышу до самой таверны. Ты когда-нибудь прыгал сам?",
		"o": [["«Да. Это самый короткий путь вниз.»", "Безумец. Обожаю безумцев. Только приземляйся мягче — лечить тебя мне.", 2],
			["«Нет. Я хочу вернуться к тебе целым.»", "...Ладно, это было мило. Не повторяй при других.", 3],
			["«Я сбрасываю туда врагов.»", "Практично! Пинок в нужную сторону решает половину проблем. Вторую половину решаю я.", 2]]},
	{"q": "Знаешь, кем я была до таверны? Нет, не отвечай. Лучше скажи, кем ты хочешь быть после глубин?",
		"o": [["«Тем, кто сидит у твоего огня.»", "Опасный ответ. Слишком хороший, чтобы быть правдой. Но я сделаю вид, что поверила.", 3],
			["«Богатым. Очень богатым.»", "Хотя бы честно! Только не забудь, кто тебя кормил в долг.", 1],
			["«Не знаю. Пока хочу просто выжить.»", "Это лучший ответ. Те, кто знают, обычно не возвращаются.", 2]]},
	{"q": "Если я попрошу тебя не исчезать после следующего забега... что ты ответишь?",
		"o": [["«Я вернусь. Всегда.»", "Лучше бы ты не обещал. ...Но я запомню.", 2],
			["«А если я попрошу тебя пойти со мной?»", "Смелый. Подумаю. Слишком давно я сижу у этого огня.", 3],
			["«Смотря как ты попросишь.»", "Вот так, значит? Ладно. Тише, ближе. Останься.", 3]]},
	{"q": "Почему все, кто спускается, берут кирку? Камень же не враг.",
		"o": [["«Камень прячет золото. И короткие пути.»", "Хитро. Говорят, в стенах иногда замурованы реликвии... и не только они.", 2],
			["«Чтобы проложить путь к тебе, если завалит.»", "Ты сегодня в ударе. Налей себе сам — я покраснела и не встану.", 3],
			["«Просто люблю долбить стены.»", "Только не мои. Мои стены и так натерпелись.", 1]]}]
const TAV_STORY := [
	["Я стояла у порога так давно, что забыла: за ним — не пустота, а дом. Каждого, кто уходил вниз, я провожала взглядом. Никто не возвращался.", 2, 2],
	["Я решила не привязываться. Колкость — удобная броня: пока смеёшься над гостями, они не замечают, что ты просто ждёшь. Глупо, правда?", 4, 6],
	["Когда-то эта таверна стояла на дне. Я — то, что осталось от стража Бездны. Огонёк в очаге — последний кусочек моей силы. Пока он горит, вы возвращаетесь.", 7, 10],
	["Ты вернулся. Снова и снова. Знаешь, впервые за века мне перестало быть холодно у этого огня. Не потому что огонь стал ярче.", 11, 14]]
const DRINKS := {
	"ale": ["Тёмный эль", "+15 здоровья", 15],
	"fire": ["Огненная настойка", "+20% урона, −10 здоровья", 20],
	"luck": ["Слеза фортуны", "+10% удачи", 20],
	"gold": ["Медовуха должника", "+50% золота", 25],
	"stone": ["Каменный грог", "+3 брони, −8% скорости", 15],
	"mystery": ["Мутное варево", "реликвия... или похмелье", 30]}

func _tav_aff() -> int:
	return int(sv.get("aff", 0))

func _tav_tier() -> int:
	var a := _tav_aff()
	return 3 if a >= 14 else (2 if a >= 8 else (1 if a >= 3 else 0))

func _tav_story_ready() -> int:
	var seen := int(sv.get("story", 0))
	if seen >= TAV_STORY.size():
		return -1
	var ch: Array = TAV_STORY[seen]
	var need_floor: int = ch[1]
	if seen == 3 and int(sv.get("wins", 0)) < 1 and int(sv.get("best", 0)) < LAST_FLOOR:
		return -2
	if int(sv.get("best", 0)) >= need_floor and _tav_aff() >= int(ch[2]):
		return seen
	return -2

func _tav_say(t: String) -> void:
	dlg = t
	dchars = 0.0

func _go_tavern(note := "") -> void:
	_set_scr("tavern")
	if tav_portrait == null:
		tav_portrait = _make_portrait(KEEPER)
	if note != "":
		_tav_say(note)
	else:
		var last: String = sv.get("last_end", "")
		if last == "win":
			_tav_say(TAV_WIN[randi() % TAV_WIN.size()])
		elif last == "lose":
			_tav_say(TAV_LOSE[randi() % TAV_LOSE.size()])
		else:
			_tav_say(TAV_GREET[_tav_tier()])
		sv["last_end"] = ""
	var labels: Array = []
	var ids: Array = []
	if int(sv.get("talk_run", -1)) != int(sv.get("runs", 0)):
		labels.append("Поговорить с Лилит ♥")
		ids.append("talk")
	var st := _tav_story_ready()
	if st >= 0:
		labels.append("Попросить рассказать о себе (глава %d)" % (st + 1))
		ids.append("story")
	var dr: String = sv.get("drink", "")
	if dr == "":
		labels.append("Заказать напиток на удачу")
		ids.append("drink")
	else:
		labels.append("Напиток выпит: %s" % DRINKS[dr][0])
		ids.append("drunk")
	labels.append("Доска улучшений (постоянные)")
	ids.append("perks")
	labels.append("Спуститься в глубины")
	ids.append("go")
	labels.append("Главное меню")
	ids.append("title")
	_set_menu(labels, ids)

func _tav_pick(id: String) -> void:
	match scr:
		"tavern":
			match id:
				"talk":
					var ti := int(sv.get("topic", 0)) % TAV_TOPICS.size()
					var tp: Dictionary = TAV_TOPICS[ti]
					_set_scr("tav_talk")
					_tav_say(String(tp["q"]))
					var labels: Array = []
					var ids: Array = []
					for k in (tp["o"] as Array).size():
						labels.append(String(tp["o"][k][0]))
						ids.append(str(k))
					_set_menu(labels, ids)
				"story":
					var si := _tav_story_ready()
					if si < 0:
						_go_tavern()
						return
					sv["story"] = si + 1
					_save()
					_set_scr("tav_reply")
					_tav_say("«" + String(TAV_STORY[si][0]) + "»")
					_set_menu(["…"], ["ok"])
				"drink":
					_set_scr("tav_drink")
					_tav_say("Что налить? Действует один забег. Выбирай с умом — или не выбирай, у меня всё вкусное.")
					var labels2: Array = []
					var ids2: Array = []
					for k2: String in DRINKS.keys():
						var d: Array = DRINKS[k2]
						labels2.append("%s (%d зол.): %s" % [d[0], int(d[2]), d[1]])
						ids2.append(k2)
					labels2.append("Передумал")
					ids2.append("back")
					_set_menu(labels2, ids2)
				"drunk":
					_go_tavern("Хватит с тебя. Ещё одна — и ты пойдёшь в глубины на четвереньках.")
				"perks": _go_camp()
				"go": _go_classes()
				"title": _go_title()
		"tav_talk":
			var ti2 := int(sv.get("topic", 0)) % TAV_TOPICS.size()
			var op: Array = (TAV_TOPICS[ti2]["o"] as Array)[int(id)]
			var t0 := _tav_tier()
			sv["aff"] = _tav_aff() + int(op[2])
			sv["topic"] = int(sv.get("topic", 0)) + 1
			sv["talk_run"] = int(sv.get("runs", 0))
			_save()
			_set_scr("tav_reply")
			var up := "   [♥ +%d]" % int(op[2])
			if _tav_tier() > t0:
				up += "  Лилит смотрит на тебя теплее."
			_tav_say(String(op[1]) + up)
			_set_menu(["Улыбнуться"], ["ok"])
		"tav_reply":
			_go_tavern(" ")
			_tav_say("Ну что, ещё что-нибудь? Или снова вниз — геройствовать?")
		"tav_drink":
			if id == "back":
				_go_tavern(" ")
				_tav_say("Как знаешь. Вода тоже полезна. Говорят.")
				return
			var d2: Array = DRINKS[id]
			if int(sv["gold"]) < int(d2[2]):
				_go_tavern("В долг не наливаю. Ну... тебе — может быть, но не сегодня. Нужно %d золота." % int(d2[2]))
				return
			sv["gold"] = int(sv["gold"]) - int(d2[2])
			sv["drink"] = id
			_save()
			_go_tavern("«%s». До дна, герой. Эффект — до конца следующего забега." % d2[0])

func _apply_drink() -> String:
	var dr: String = sv.get("drink", "")
	sv["drink"] = ""
	match dr:
		"ale": S["hp"] = float(S["hp"]) + 15.0
		"fire":
			S["dmg"] = float(S["dmg"]) + 0.2
			S["hp"] = float(S["hp"]) - 10.0
		"luck": S["luck"] = float(S["luck"]) + 0.1
		"gold": S["goldm"] = float(S["goldm"]) + 0.5
		"stone":
			S["armor"] = float(S["armor"]) + 3.0
			S["spd"] = float(S["spd"]) - 0.08
	return dr

func _draw_tavern(s: Vector2) -> void:
	# тёплый зал: очаг, балки, свечи
	overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.07, 0.035, 0.03))
	for i in 9:
		overlay.draw_rect(Rect2(0, s.y * 0.08 * float(i) - 4.0, s.x, 8), Color(0.16, 0.09, 0.05))
	var fire := Vector2(s.x * 0.24, s.y - 8.0)
	for i in 6:
		var r := s.y * (0.3 - 0.04 * float(i)) + sin(_t * 3.0 + float(i)) * 6.0
		overlay.draw_circle(fire, r, Color(1.0, 0.45 + 0.07 * float(i), 0.15, 0.05))
	for i in 7:
		var fx := fire.x + float(i - 3) * 14.0
		var fh := 22.0 + sin(_t * 7.0 + float(i) * 1.3) * 8.0 + float(3 - absi(i - 3)) * 9.0
		overlay.draw_colored_polygon(PackedVector2Array([Vector2(fx - 12, fire.y), Vector2(fx + 12, fire.y), Vector2(fx + sin(_t * 5.0 + float(i)) * 6.0, fire.y - fh)]), Color(1.0, 0.55 + 0.05 * float(i % 3), 0.15, 0.85))
	overlay.draw_rect(Rect2(fire.x - 90, fire.y, 180, 18), Color(0.25, 0.22, 0.2))
	# портрет хозяйки
	var ps := minf(s.y * 0.5, s.x * 0.34)
	var pp := Vector2(s.x * 0.24 - ps * 0.5, s.y * 0.07 + sin(_t * 1.4) * 4.0)
	overlay.draw_rect(Rect2(pp - Vector2(8, 8), Vector2(ps + 16, ps + 16)), Color(0.2, 0.06, 0.08, 0.9))
	overlay.draw_rect(Rect2(pp - Vector2(8, 8), Vector2(ps + 16, ps + 16)), TAV_ACC, false, 3.0)
	if tav_portrait:
		overlay.draw_texture_rect(tav_portrait, Rect2(pp, Vector2(ps, ps)), false)
	_txt(Vector2(pp.x - 40, pp.y + ps + 14), "Лилит", 30, TAV_ACC, ps + 80, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(pp.x - 60, pp.y + ps + 52), "хозяйка таверны «Последний огонёк»", 15, Color(0.95, 0.8, 0.75), ps + 120, HORIZONTAL_ALIGNMENT_CENTER)
	var hearts := _tav_tier() + 1
	for i in 4:
		_heart(Vector2(pp.x + ps * 0.5 + (float(i) - 1.5) * 30.0, pp.y + ps + 84), 22.0, TAV_ACC if i < hearts else Color(0.3, 0.15, 0.18))
	# речь и выбор
	var bx := s.x * 0.46
	var bw := s.x * 0.5
	var shown := dlg.substr(0, int(dchars))
	overlay.draw_rect(Rect2(bx - 16, s.y * 0.08 - 12, bw + 32, s.y * 0.3), Color(0.12, 0.05, 0.06, 0.92))
	overlay.draw_rect(Rect2(bx - 16, s.y * 0.08 - 12, bw + 32, s.y * 0.3), TAV_ACC.darkened(0.4), false, 2.0)
	_txt(Vector2(bx, s.y * 0.08), shown, 20, Color(1.0, 0.94, 0.9), bw)
	var title := "ТАВЕРНА «ПОСЛЕДНИЙ ОГОНЁК»"
	match scr:
		"tav_talk": title = "Лилит спрашивает:"
		"tav_drink": title = "Напитки (на один забег)"
		"tav_reply": title = ""
	_txt(Vector2(bx, s.y * 0.4), title, 18, TAV_ACC.lightened(0.3), bw)
	var mh := minf(52.0, (s.y * 0.6 - 86.0) / maxf(1.0, float(menu.size())))
	_draw_menu(bx, s.y * 0.4 + 32.0, bw, mh, TAV_ACC)
	_txt(Vector2(bx, s.y - 34), "Близость: %d  ·  Лучший этаж: %d  ·  Глав истории: %d/%d" % [_tav_aff(), int(sv.get("best", 0)), int(sv.get("story", 0)), TAV_STORY.size()], 14, Color(0.85, 0.7, 0.65), bw)
func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
		img.set_pixel(x, y, c)

func _rect(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			_px(img, x, y, c)

func _ell(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
		for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
			var dx := (float(x) - cx) / rx
			var dy := (float(y) - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_px(img, x, y, c)

func _ln(img: Image, x0: float, y0: float, x1: float, y1: float, c: Color, th: int = 1) -> void:
	var n := int(maxf(absf(x1 - x0), absf(y1 - y0))) + 1
	for i in range(n + 1):
		var t := float(i) / float(n)
		var px := int(round(lerpf(x0, x1, t)))
		var py := int(round(lerpf(y0, y1, t)))
		_rect(img, px, py, px + th - 1, py + th - 1, c)

func _outline(img: Image, shade: bool) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var o := Image.create(w, h, false, Image.FORMAT_RGBA8)
	o.fill(Color(0, 0, 0, 0))
	var ol := Color(0.1, 0.04, 0.14)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				if shade and x >= w * 5 / 8 and y > h / 3:
					c = c.darkened(0.1)
				o.set_pixel(x, y, c)
			else:
				for d in N4:
					var nx := x + d.x
					var ny := y + d.y
					if nx >= 0 and nx < w and ny >= 0 and ny < h and img.get_pixel(nx, ny).a > 0.5:
						o.set_pixel(x, y, ol)
						break
	return o

func _make_portrait(g: Dictionary) -> Texture2D:
	var path := SPR + "portrait_" + str(g["id"]) + ".png"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var skin: Color = g["skin"]
	var hair: Color = g["hair"]
	var dress: Color = g["dress"]
	var eye: Color = g["eye"]
	var horn: Color = g["horn"]
	var hs: int = g["hs"]
	var hn: int = g["hn"]
	match hs:
		0:
			_ell(img, 16, 14, 11, 12, hair)
			_rect(img, 5, 14, 26, 31, hair)
		1:
			_ell(img, 16, 14, 10, 11, hair)
			_rect(img, 6, 14, 25, 22, hair)
		2:
			_ell(img, 16, 13, 10, 11, hair)
			_ell(img, 5, 19, 4, 9, hair)
			_ell(img, 27, 19, 4, 9, hair)
		3:
			_ell(img, 16, 13, 11, 11, hair)
			for i in 5:
				_ln(img, 6 + i * 5, 10, 6 + i * 5, [4, 1, 0, 1, 4][i], hair, 3)
		_:
			_ell(img, 16, 14, 12, 13, hair)
			_ell(img, 5, 24, 4, 6, hair)
			_ell(img, 27, 24, 4, 6, hair)
	_rect(img, 7, 27, 25, 31, dress)
	_ell(img, 16, 29, 10, 5, dress)
	_rect(img, 14, 21, 17, 27, skin.darkened(0.12))
	_ell(img, 16, 27, 4, 2.5, skin)
	_ell(img, 16, 15, 7, 8, skin)
	var segs: Array = []
	match hn:
		0: segs = [[10, 6, 8, 2, 2]]
		1: segs = [[10, 7, 6, 4, 2], [6, 4, 4, 8, 2], [4, 8, 6, 10, 1]]
		2: segs = [[11, 6, 9, 1, 2]]
		3: segs = [[9, 8, 4, 0, 2]]
		_: segs = [[10, 5, 8, 1, 2]]
	for sg in segs:
		_ln(img, sg[0], sg[1], sg[2], sg[3], horn, sg[4])
		_ln(img, 31 - sg[0], sg[1], 31 - sg[2], sg[3], horn, sg[4])
	if hn == 4:
		_ln(img, 16, 4, 16, 0, horn, 2)
	_ell(img, 16, 8, 8, 4, hair)
	_ell(img, 16, 11, 5, 2, skin)
	if hs == 0 or hs >= 4:
		_rect(img, 8, 11, 9, 23, hair)
		_rect(img, 22, 11, 23, 23, hair)
	for ex in [11, 18]:
		_rect(img, ex, 14, ex + 2, 16, Color.WHITE)
		_rect(img, ex + 1, 14, ex + 2, 16, eye)
		_px(img, ex + 1, 15, Color(0.1, 0.05, 0.1))
		_rect(img, ex - 1, 13, ex + 3, 13, Color(0.12, 0.05, 0.12))
	_px(img, 16, 17, skin.darkened(0.15))
	_rect(img, 15, 20, 17, 20, Color(0.82, 0.2, 0.32))
	_px(img, 14, 19, Color(0.82, 0.2, 0.32))
	_px(img, 18, 19, Color(0.82, 0.2, 0.32))
	_px(img, 10, 18, skin.lerp(Color(1, 0.4, 0.5), 0.5))
	_px(img, 22, 18, skin.lerp(Color(1, 0.4, 0.5), 0.5))
	return ImageTexture.create_from_image(_outline(img, true))

# ───────────────────────── ОТРИСОВКА МЕНЮ ─────────────────────────
func _set_menu(labels: Array, ids: Array) -> void:
	menu.clear()
	menu_ids.clear()
	for l in labels:
		menu.append(str(l))
	for i in ids:
		menu_ids.append(str(i))

func _txt(p: Vector2, s: String, sz: int = 18, col: Color = Color.WHITE, w: float = -1.0, al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := ThemeDB.fallback_font
	overlay.draw_multiline_string(f, p + Vector2(1.5, float(sz) + 1.5), s, al, w, sz, -1, Color(0, 0, 0, 0.85))
	overlay.draw_multiline_string(f, p + Vector2(0, float(sz)), s, al, w, sz, -1, col)

func _heart(p: Vector2, sz: float, col: Color) -> void:
	overlay.draw_circle(p + Vector2(-sz * 0.25, 0), sz * 0.28, col)
	overlay.draw_circle(p + Vector2(sz * 0.25, 0), sz * 0.28, col)
	overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(-sz * 0.5, sz * 0.08), p + Vector2(sz * 0.5, sz * 0.08), p + Vector2(0, sz * 0.62)]), col)

func _draw_bg(s: Vector2, acc: Color) -> void:
	overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.04, 0.025, 0.06))
	for i in 7:
		var a := _t * 0.15 + float(i) * 0.9
		overlay.draw_circle(Vector2(s.x * (0.5 + 0.45 * sin(a * 1.3 + float(i))), s.y * (0.5 + 0.4 * cos(a))), s.y * (0.2 + 0.05 * float(i % 3)), Color(acc.r, acc.g, acc.b, 0.045))
	overlay.draw_rect(Rect2(0, s.y - 6, s.x, 6), Color(acc.r, acc.g, acc.b, 0.5))

func _draw_menu(x: float, y: float, w: float, h: float, acc: Color, from: int = 0) -> void:
	var mp := overlay.get_local_mouse_position()
	for i in range(from, menu.size()):
		var r := Rect2(x, y + float(i - from) * h, w, h - 6.0)
		rects.append(r)
		var hov := r.has_point(mp)
		overlay.draw_rect(r, Color(acc.r * 0.3, acc.g * 0.3, acc.b * 0.3, 0.95) if hov else Color(0.07, 0.04, 0.09, 0.92))
		overlay.draw_rect(r, acc if hov else acc.darkened(0.55), false, 2.0)
		_txt(r.position + Vector2(14, (h - 6.0 - 20.0) * 0.5 - 2.0), "[%d] %s" % [i + 1, menu[i]], 18, Color.WHITE if hov else Color(0.88, 0.84, 0.92), w - 24.0)

func _draw_plain(s: Vector2) -> void:
	_draw_bg(s, Color(1.0, 0.3, 0.3))
	_txt(Vector2(0, s.y * 0.28), dlg, 28, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_menu(s.x * 0.5 - 200.0, s.y * 0.42, 400.0, 52.0, Color(1.0, 0.3, 0.3))

