extends Node3D
# ПОДЗЕМЕЛЬЕ — неквадратные залы, коридоры, закоулки, ловушки, сундуки, интерактивный привал с суккубами (Godot 4).
# WASD — ходьба | мышь — обзор | ЛКМ — атака (клинок отбивает снаряды!) | E — сундук/дверь | F — дверь
# Shift — рывок | H/Q — зелье | 1-4/колесо — оружие или реплики в привале | R — рестарт

@export_group("Спрайты мобов")
@export_subgroup("Grunt")
@export var grunt_sprite: Texture2D
@export var grunt_pixel_size: float = 0.11
@export var grunt_offset: Vector3 = Vector3.ZERO

@export_subgroup("Shooter")
@export var shooter_sprite: Texture2D
@export var shooter_pixel_size: float = 0.11
@export var shooter_offset: Vector3 = Vector3.ZERO

@export_subgroup("Bat")
@export var bat_sprite: Texture2D
@export var bat_pixel_size: float = 0.075
@export var bat_offset: Vector3 = Vector3.ZERO

@export_subgroup("Charger")
@export var charger_sprite: Texture2D
@export var charger_pixel_size: float = 0.11
@export var charger_offset: Vector3 = Vector3.ZERO

@export_subgroup("Caster")
@export var caster_sprite: Texture2D
@export var caster_pixel_size: float = 0.11
@export var caster_offset: Vector3 = Vector3.ZERO

@export_subgroup("Boss")
@export var boss_sprite: Texture2D
@export var boss_pixel_size: float = 0.17
@export var boss_offset: Vector3 = Vector3.ZERO

const MOVE_SPEED := 6.2
const DASH_SPEED := 15.5
const DASH_DURATION := 0.14
const DASH_COOLDOWN := 1.05
const MOUSE_SENSITIVITY := 0.0022
const MAX_HP := 8
const MAX_MANA := 80.0
const MAX_STAMINA := 100.0
const MANA_REGEN := 11.0
const STAMINA_REGEN := 17.5
const DASH_COST := 34.0
const ROOM_H := 13.0
const CORRIDOR_LEN := 10.5
const CORRIDOR_W := 4.6
const DOOR_W := 3.8
const WALL_H := 3.6
const BOSS_FLOOR := 5
const SAVE_PATH := "user://best.save"
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

const ITEMS := {
	"horn": ["Бычий рог", "+25% урона"],
	"coffee": ["Крепкий кофе", "+15% скорости"],
	"metronome": ["Метроном", "+25% скорострельности"],
	"mushroom": ["Красный гриб", "+2 макс. HP и лечение"],
	"needle": ["Игла", "снаряды пробивают +1 врага"],
	"rubber": ["Резиновые пули", "снаряды рикошетят от стен x2"],
	"lens": ["Магнит-линза", "самонаведение снарядов"],
	"fire": ["Огненное сердце", "поджигает врагов"],
	"ice": ["Ледяной шип", "замедляет врагов"],
	"bomb": ["Пороховая бочка", "снаряды взрываются"],
	"triple": ["Тройной тубус", "+2 снаряда за выстрел"],
	"fang": ["Вампирский зуб", "убийства роняют сердца"],
	"orbs": ["Орбиты", "шар-спутник бьёт врагов"],
	"thunder": ["Громовой рывок", "рывок бьёт волной"],
	"eye": ["Золотой глаз", "15% шанс крита x3"],
	"giant": ["Гигантская пуля", "снаряды крупнее и сильнее"],
	"chalice": ["Чаша маны", "+40 маны и реген"],
	"shield": ["Щит", "блок удара, до конца комнаты"],
	"rage": ["Берсерк", "чем меньше HP — тем больше урон"],
	"clover": ["Клевер", "больше дропа"]
}

const SUCCUBI: Array[Dictionary] = [
	{
		"id": "lilith",
		"name": "Лилит",
		"title": "Хранительница порога",
		"accent": Color(1.0, 0.35, 0.65),
		"intro_lose": "Снова тишина каменных плит... Не спеши вставать. Фонарь ещё тёплый, присядь рядом.",
		"intro_win": "Ты дошёл до самого дна и вернулся живым. Даже факелы в этих залах будто стали спокойнее.",
		"questions": [
			{
				"id": "q1_gaze",
				"req": "always",
				"req_label": "",
				"prompt": "Скажи честно: когда ты падаешь здесь, ты правда думаешь о шрамах — или о том, кто встретит у порога?",
				"opts": [
					{"tag": "флирт", "aff": 2, "text": "«Смотря кто держит фонарь. У тебя свет слишком отвлекает.»", "reply": "Ох, какой смелый язык для человека на грани выдоха. Не обожгись об эту дерзость — мне нравится."},
					{"tag": "история", "aff": 2, "text": "«Думаю, почему ты вообще сидишь на этом пороге столетиями.»", "reply": "Когда-то я сама спускалась в поисках выхода. Однажды поняла, что у порога слышно всё, что происходит в глубине."},
					{"tag": "хитрость", "aff": 1, "text": "«А тебе не всё равно, о чём думают те, кто возвращается?»", "reply": "Было бы всё равно — я бы давно ушла в тень. Но ты почему-то снова и снова стучишься сюда."}
				]
			},
			{
				"id": "q2_secrets",
				"req": "secret",
				"req_label": "найден секрет в закоулке",
				"prompt": "Ты отыскал тайник в боковом закоулке... Любопытный. Ты всегда заглядываешь туда, куда не зовут?",
				"opts": [
					{"tag": "флирт", "aff": 2, "text": "«Только когда чую, что там спрятано что-то интересное.»", "reply": "Осторожнее с этим чутьём. Иногда в тёмных углах прячут не только припасы, но и чужие секреты — вроде моих."},
					{"tag": "история", "aff": 2, "text": "«В тайниках остаётся то, что люди боялись нести на свет.»", "reply": "Верно. Старые строители прятали там осколки памяти, чтобы этажи не забывали прошлых гостей."},
					{"tag": "хитрость", "aff": 1, "text": "«Любопытство — не порок, если уметь вовремя сделать шаг назад.»", "reply": "Посмотрим, насколько ты ловкий, когда придётся сделать шаг не назад, а сквозь удар."}
				]
			},
			{
				"id": "q3_depth",
				"req": "floor2_or_win",
				"req_label": "дойти до 2+ этажа или победить",
				"prompt": "Глубина уже успела задеть тебя за живое. Скажи, чего ты ищешь внизу на самом деле?",
				"opts": [
					{"tag": "флирт", "aff": 3, "text": "«Может, просто хочу доказать, что заслуживаю твоего внимания.»", "reply": "Хитрый ход... Ладно, признаю: мало кто доходит так далеко и смотрит так прямо."},
					{"tag": "история", "aff": 3, "text": "«Хочу понять, кто собрал этот лабиринт и зачем ему нужен цикл.»", "reply": "Этот дом строили те, кто боялся финала. Они сделали так, чтобы спуск всегда можно было начать заново."},
					{"tag": "хитрость", "aff": 1, "text": "«Если скажу сразу — пропадёт вся интрига.»", "reply": "Тогда держи язык за зубами до следующего привала. Я подожду."}
				]
			}
		],
		"pacts": [
			{"label": "Пакт: «Дай глоток маны — хочу держать темп дольше.»", "pact": "mana_surge", "farewell": "Пей осторожно. Мана здесь помнит каждый твой замах — и каждый взгляд."},
			{"label": "Пакт: «Мне нужен оберег от первого удара.»", "pact": "iron_ward", "farewell": "Дарю щит на старт. Дальше всё решат твои глаза и ноги."},
			{"label": "Шагнуть в темноту без лишних обещаний", "pact": "none", "farewell": "Иногда чистый лист лучше любого заклятия. Возвращайся, если захочешь поговорить."}
		]
	},
	{
		"id": "vespera",
		"name": "Веспера",
		"title": "Счётчица трофеев",
		"accent": Color(0.82, 0.35, 1.0),
		"intro_lose": "Сундуки манят, а углы в подземелье слишком острые для спешки. Давай выдохнем.",
		"intro_win": "Трофеи собраны, глубина пройдена. Самое время решить, с чем пойдёшь на следующий круг.",
		"questions": [
			{
				"id": "q1_greed",
				"req": "always",
				"req_label": "",
				"prompt": "Признавайся: когда видишь блестящую крышку сундука, руки дрожат сильнее, чем перед боем?",
				"opts": [
					{"tag": "флирт", "aff": 2, "text": "«Руки дрожат только рядом с тобой, когда ты так смотришь.»", "reply": "Ой, ну перестань... Я всего лишь считаю трофеи, а ты уже пытаешься сбить мне счёт."},
					{"tag": "история", "aff": 2, "text": "«В сундуках часто лежит то, что спасло чью-то прошлую попытку.»", "reply": "Когда-то я собирала каждую безделушку, думая, что в них есть смысл. Смысл оказался в том, кто их находит."},
					{"tag": "хитрость", "aff": 1, "text": "«Жадность бывает аккуратной, если не лезть на рожон.»", "reply": "Аккуратная жадность звучит почти как искусство. Продолжай в том же духе."}
				]
			},
			{
				"id": "q2_chests",
				"req": "chests2",
				"req_label": "вскрыть 2+ сундука",
				"prompt": "Ты вскрыл не один замок в этом спуске. Что тебе дороже — новая пушка или сам азарт открытия?",
				"opts": [
					{"tag": "флирт", "aff": 2, "text": "«Азарт. Особенно когда приз в конце разговора.»", "reply": "Какой самоуверенный гость... Смотри, чтобы я не заперла этот приз на тяжёлый замок."},
					{"tag": "история", "aff": 2, "text": "«Каждый замок хранит чей-то старый арсенал и чужую историю.»", "reply": "Некоторые сундуки принадлежали тем, кто так и не вернулся. Бери их вещи — им они уже не нужны."},
					{"tag": "хитрость", "aff": 1, "text": "«Беру то, что помогает выжить. Остальное — детали.»", "reply": "Практично. Сухие расчёты в этом месте ценят не меньше стали."}
				]
			},
			{
				"id": "q3_arsenal",
				"req": "weapon2_or_kills8",
				"req_label": "найти 2-е оружие или убить 8+ врагов",
				"prompt": "В твоих руках уже чувствуется вес боя. Какая сила тебе ближе — холодный расчёт или чистый кураж?",
				"opts": [
					{"tag": "флирт", "aff": 3, "text": "«Кураж — но только пока ты рядом, чтобы вернуть меня в чувство.»", "reply": "Ну вот... Теперь мне придётся следить за тобой ещё внимательнее. Не разочаруй меня."},
					{"tag": "история", "aff": 3, "text": "«Расчёт помогает дожить, а кураж — пробить стену, когда сил нет.»", "reply": "Именно так ломались прежние печати. Когда воля становится острее клинка, коридоры отступают."},
					{"tag": "хитрость", "aff": 1, "text": "«Пусть враги гадают, что сработает в следующую секунду.»", "reply": "Пусть гадают. Мне нравится наблюдать, как они ошибаются."}
				]
			}
		],
		"pacts": [
			{"label": "Пакт: «Заточи клинок — хочу бить ощутимее.»", "pact": "sharp_edge", "farewell": "Острота уже ждёт в ладони. Не подпускай врагов слишком близко, когда бьёшь наотмашь."},
			{"label": "Пакт: «Оставь зелье про запас.»", "pact": "extra_potion", "farewell": "Лишний глоток жизни не помешает, когда ловушки бьют в спину."},
			{"label": "Шагнуть в темноту без лишних обещаний", "pact": "none", "farewell": "Лёгкие карманы тоже бывают кстати. Удачи в коридорах."}
		]
	},
	{
		"id": "morgana",
		"name": "Моргана",
		"title": "Голос из глубины",
		"accent": Color(1.0, 0.52, 0.35),
		"intro_lose": "Дыши ровнее. Даже падение — это только точка перед следующим шагом, а не конец.",
		"intro_win": "Ты прошёл сквозь туман и не потерял себя. Посидим ещё чуть-чуть, прежде чем идти дальше.",
		"questions": [
			{
				"id": "q1_silence",
				"req": "always",
				"req_label": "",
				"prompt": "Когда затихают шаги, ты слышишь шёпот стен — или тебе уютнее в тишине рядом со мной?",
				"opts": [
					{"tag": "флирт", "aff": 2, "text": "«В тишине рядом с тобой гораздо теплее, чем в шёпоте камней.»", "reply": "Тихий комплимент в полумраке... Знаешь, я редко позволяю себе улыбаться так просто."},
					{"tag": "история", "aff": 2, "text": "«Стены повторяют чужие голоса, а ты говоришь своим.»", "reply": "Когда-то здесь звучало слишком много приказов и криков. Теперь я храню только те слова, в которых есть правда."},
					{"tag": "хитрость", "aff": 1, "text": "«Иногда тишина говорит громче любых объяснений.»", "reply": "Согласна. Побудь в ней столько, сколько нужно."}
				]
			},
			{
				"id": "q2_pace",
				"req": "kills8",
				"req_label": "убить 8+ врагов за забег",
				"prompt": "Ты оставил за собой немало теней в этом спуске. Не устаёшь быть тем, кто ломает тишину?",
				"opts": [
					{"tag": "флирт", "aff": 2, "text": "«Если награда за это — разговор с тобой, я готов повторить.»", "reply": "Опасное обещание. Смотри, как бы я не привыкла ждать тебя после каждой бури."},
					{"tag": "история", "aff": 2, "text": "«Тени здесь не живые — они лишь отголоски старой тревоги.»", "reply": "Ты угадал. Каждый поверженный силуэт — это ещё один узел, который глубина пытается затянуть."},
					{"tag": "хитрость", "aff": 1, "text": "«Пока я стою на ногах — усталость подождёт.»", "reply": "Только не забывай вовремя переводить дух."}
				]
			},
			{
				"id": "q3_fog",
				"req": "victory",
				"req_label": "пройти 5-й этаж и выйти через портал",
				"prompt": "Ты дошёл до самого конца тумана. Что ты почувствовал, когда увидел свет выхода?",
				"opts": [
					{"tag": "флирт", "aff": 3, "text": "«Что всё равно вернусь сюда — слишком уж хорошо здесь встречают.»", "reply": "Тогда дверь привала всегда будет приоткрыта. Ты мне нравишься, странник."},
					{"tag": "история", "aff": 3, "text": "«Что конец одного круга — это только начало другого.»", "reply": "Именно так устроена глубина. Она не держит силой, но манит тех, кто ищет смысл."},
					{"tag": "хитрость", "aff": 1, "text": "«Спокойствие. Без лишнего шума.»", "reply": "Самое честное чувство после долгой дороги."}
				]
			}
		],
		"pacts": [
			{"label": "Пакт: «Сделай шаги легче — хочу быстрее уходить от атак.»", "pact": "swift_step", "farewell": "Шаги станут легче, но не трать выносливость впустую."},
			{"label": "Пакт: «Укрепи запас сил перед стартом.»", "pact": "vital_boon", "farewell": "Немного лишней прочности — и ты выдержишь дольше."},
			{"label": "Шагнуть в темноту без лишних обещаний", "pact": "none", "farewell": "Слушай пространство вокруг. Оно подскажет, когда пора двигаться."}
		]
	}
]

enum GameState { PLAYING, BLESSING_PICK, SUCCUBUS_SCREEN }

var state := GameState.PLAYING
var floor_level := 1
var score := 0
var kills := 0
var best_score := 0
var secrets_found := 0
var chests_opened := 0
var runs_completed := 0
var player_hp := MAX_HP
var max_hp_current := MAX_HP
var mana := MAX_MANA
var max_mana := MAX_MANA
var stamina := MAX_STAMINA
var potions := 1
var keys_held := 0
var shield := 0
var shield_max := 0
var boss_alive := false

# Состояние привала, близости и разблокированных вопросов
var next_run_pact := ""
var last_was_victory := false
var active_succubus: Dictionary = {}
var dialogue_full_text := ""
var dialogue_chars := 0.0
var pact_menu_open := false
var active_question: Dictionary = {}
var answered_questions: Array[String] = []
var affection_by_id: Dictionary = {"lilith": 0, "vespera": 0, "morgana": 0}
var portrait_tex: ImageTexture

var weapon_bonus_dmg := 0
var regen_mult := 1.0
var dmg_mult := 1.0
var rate_mult := 1.0
var speed_mult := 1.0
var size_mult := 1.0
var pierce := 0
var bounce := 0
var homing := 0.0
var burn := false
var chill := false
var explode := false
var extra_pellets := 0
var crit := 0.0
var lifesteal := 0.0
var orbs := 0
var dash_nova := false
var berserk := false
var luck := 0.0
var owned_items: Array[String] = []
var offered: Array[String] = []

var all_weapon_order: Array[String] = ["blade", "wand", "scatter"]
var owned_weapons: Array[String] = ["blade"]
var active_weapon := 0
var weapons: Dictionary = {
	"blade": {"name": "Клинок", "type": "melee", "mana": 0.0, "cd": 0.30, "range": 3.5, "dmg": 4, "push": 11.5, "color": Color(0.92, 0.96, 1.0)},
	"wand": {"name": "Посох", "type": "ranged", "mana": 16.0, "cd": 0.30, "speed": 34.0, "dmg": 3, "pellets": 1, "spread": 0.0, "color": Color(0.35, 0.88, 1.0)},
	"scatter": {"name": "Веер", "type": "ranged", "mana": 28.0, "cd": 0.72, "speed": 25.0, "dmg": 2, "pellets": 5, "spread": 28.0, "color": Color(1.0, 0.72, 0.25)}
}

var themes: Array[Dictionary] = [
	{"wall": Color(0.48, 0.35, 0.33), "floor": Color(0.32, 0.24, 0.21), "light": Color(1.0, 0.78, 0.55), "bg": Color(0.06, 0.04, 0.04)},
	{"wall": Color(0.28, 0.42, 0.44), "floor": Color(0.17, 0.26, 0.28), "light": Color(0.6, 0.9, 1.0), "bg": Color(0.03, 0.05, 0.07)},
	{"wall": Color(0.42, 0.3, 0.52), "floor": Color(0.24, 0.17, 0.32), "light": Color(0.85, 0.6, 1.0), "bg": Color(0.05, 0.03, 0.07)},
	{"wall": Color(0.52, 0.28, 0.28), "floor": Color(0.3, 0.15, 0.15), "light": Color(1.0, 0.5, 0.4), "bg": Color(0.07, 0.02, 0.02)},
	{"wall": Color(0.55, 0.42, 0.2), "floor": Color(0.3, 0.22, 0.1), "light": Color(1.0, 0.85, 0.4), "bg": Color(0.07, 0.05, 0.02)}
]

var player: CharacterBody3D
var head: Node3D
var cam: Camera3D
var vm: MeshInstance3D
var vm_id := ""
var vm_kick := 0.0
var env: Environment
var world_root: Node3D
var sprite_cache: Dictionary = {}

var hp_bar: ProgressBar
var mana_bar: ProgressBar
var stam_bar: ProgressBar
var hud_label: Label
var info_label: Label
var banner: Label
var center_label: Label
var vn_speaker_label: Label
var vn_body_label: Label
var vn_choices_label: Label
var items_label: Label
var overlay: Control

var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var secrets: Array[Dictionary] = []
var traps: Array[Dictionary] = []
var chests: Array[Dictionary] = []
var boost_pads: Array[Dictionary] = []
var doors: Array[Dictionary] = []
var walkable_polys: Array[PackedVector2Array] = []
var fx: Array[Dictionary] = []
var obstacles: Array[Rect2] = []
var torch_lights: Array[OmniLight3D] = []
var orb_nodes: Array[Sprite3D] = []
var blessing_choices: Array[Dictionary] = []
var rooms: Dictionary = {}
var cur_room := Vector2i.ZERO
var portal_node: Sprite3D

var dash_timer := 0.0
var dash_cd := 0.0
var attack_cd := 0.0
var door_toggle_cd := 0.0
var interact_cd := 0.0
var iframes := 0.0
var extra_vel := Vector3.ZERO
var shake := 0.0
var hurt_flash := 0.0
var pick_flash := 0.0
var banner_t := 0.0
var banner_text := ""
var orb_ang := 0.0
var _t := 0.0

var blessing_pool: Array[Dictionary] = [
	{"id": "dmg", "text": "+1 к урону всех атак"},
	{"id": "hp", "text": "+2 к макс. HP и полное лечение"},
	{"id": "regen", "text": "+35% к регену маны и стамины"},
	{"id": "potion", "text": "+1 зелье и +35 маны"},
	{"id": "shield", "text": "+1 заряд щита"},
	{"id": "speed", "text": "+10% к скорости"}
]

func _ready() -> void:
	randomize()
	portrait_tex = _make_succubus_portrait(24)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f:
			best_score = f.get_32()
	_init_player_and_env()
	_init_hud()
	_new_run()

func _save_best() -> void:
	if score > best_score:
		best_score = score
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f:
			f.store_32(best_score)

func _make_succubus_portrait(size := 24) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var half := float(size - 1) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := absf(float(x) - half)
			var horn_l := y >= 2 and y <= 7 and absf(x - (half - 6.5 + float(y - 2) * 0.35)) < 1.2
			var horn_r := y >= 2 and y <= 7 and absf(x - (half + 6.5 - float(y - 2) * 0.35)) < 1.2
			var face := sqrt(dx * dx + pow((float(y) - half * 1.15) * 1.1, 2.0)) <= half * 0.68
			var eye_l := absf(x - (half - 3.2)) < 1.1 and absf(y - (half * 1.05)) < 1.0
			var eye_r := absf(x - (half + 3.2)) < 1.1 and absf(y - (half * 1.05)) < 1.0
			if eye_l or eye_r:
				img.set_pixel(x, y, Color(1.0, 0.96, 0.45, 1.0))
			elif horn_l or horn_r:
				img.set_pixel(x, y, Color(0.95, 0.82, 0.92, 1.0))
			elif face:
				var shade := clampf(1.05 - dx / (half * 0.9), 0.65, 1.05)
				img.set_pixel(x, y, Color(shade, shade * 0.85, shade * 0.95, 1.0))
	return ImageTexture.create_from_image(img)

func _get_enemy_config(kind: String, default_shape: String, default_col: Color, default_size: float) -> Dictionary:
	var tex: Texture2D = null
	var psize := default_size
	var offset := Vector3.ZERO
	match kind:
		"grunt":
			tex = grunt_sprite
			psize = grunt_pixel_size
			offset = grunt_offset
		"shooter":
			tex = shooter_sprite
			psize = shooter_pixel_size
			offset = shooter_offset
		"bat":
			tex = bat_sprite
			psize = bat_pixel_size
			offset = bat_offset
		"charger":
			tex = charger_sprite
			psize = charger_pixel_size
			offset = charger_offset
		"caster":
			tex = caster_sprite
			psize = caster_pixel_size
			offset = caster_offset
		"boss":
			tex = boss_sprite
			psize = boss_pixel_size
			offset = boss_offset
	if tex != null:
		return {"tex": tex, "modulate": Color.WHITE, "pixel_size": psize, "offset": offset}
	return {"tex": _make_pixel_tex(default_shape, 16), "modulate": default_col, "pixel_size": psize, "offset": offset}

func _make_enemy_sprite(kind: String, fallback_shape: String, col: Color, default_size: float) -> Sprite3D:
	var cfg := _get_enemy_config(kind, fallback_shape, col, default_size)
	var sp := Sprite3D.new()
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.texture = cfg["tex"]
	sp.modulate = cfg["modulate"]
	sp.pixel_size = float(cfg["pixel_size"])
	return sp

func _make_pixel_tex(shape: String, size := 16) -> ImageTexture:
	var key := "%s_%d" % [shape, size]
	if sprite_cache.has(key):
		return sprite_cache[key]
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var half := float(size - 1) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := absf(float(x) - half)
			var dy := absf(float(y) - half)
			var draw := false
			var shade := 1.0
			match shape:
				"circle", "orb":
					var r := sqrt(dx * dx + dy * dy)
					if r <= half:
						draw = true
						shade = clampf(1.15 - r / (half * 1.35), 0.55, 1.15)
				"boss":
					var crown := y < 3 and dx < half * 0.75
					var body := y >= 2 and dx <= half * 0.88 and dy <= half * 0.85
					if crown or body:
						draw = true
						shade = 0.75 + 0.35 * sin(float(x) * 0.7 + float(y) * 0.5)
				"bat":
					var wing := dy < half * 0.45 and dx <= half * 0.96
					var core := sqrt(dx * dx + dy * dy) <= half * 0.52
					if wing or core:
						draw = true
				"charger":
					var horn := y < 3 and (absf(dx - half * 0.55) < 1.3)
					var box := y >= 2 and dx <= half * 0.85 and dy <= half * 0.82
					if horn or box:
						draw = true
				"key":
					var head_k := y < size * 0.45 and sqrt(dx * dx + pow(float(y) - size * 0.25, 2.0)) <= half * 0.48
					var shaft := y >= size * 0.35 and dx <= 1.4
					var tooth := y > size * 0.72 and y < size * 0.9 and x > size / 2 and x < size / 2 + 4
					if head_k or shaft or tooth:
						draw = true
				"portal":
					var dist := sqrt(dx * dx + dy * dy)
					var ring := absf(dist - half * 0.72) < 1.6
					var swirl := sin(atan2(float(y) - half, float(x) - half) * 3.0 + dist * 0.7) > 0.1 and dist < half * 0.85
					if ring or swirl:
						draw = true
				_:
					if dx <= half * 0.82 and dy <= half * 0.82:
						draw = true
						shade = 0.8 + 0.25 * (1.0 - (dx + dy) / (half * 2.0))
			if draw:
				img.set_pixel(x, y, Color(shade, shade, shade, 1.0))
	var tex := ImageTexture.create_from_image(img)
	sprite_cache[key] = tex
	return tex

func _make_billboard_sprite(shape: String, col: Color, pixel_size := 0.08, size := 16) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = _make_pixel_tex(shape, size)
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.modulate = col
	sp.pixel_size = pixel_size
	return sp

func _init_player_and_env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.22, 0.30)
	env.fog_enabled = true
	env.fog_density = 0.024
	env.glow_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)

	world_root = Node3D.new()
	add_child(world_root)

	player = CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.5
	col.shape = cap
	player.add_child(col)
	head = Node3D.new()
	head.position = Vector3(0.0, 0.65, 0.0)
	player.add_child(head)
	cam = Camera3D.new()
	cam.fov = 84.0
	cam.far = 220.0
	head.add_child(cam)
	vm = MeshInstance3D.new()
	cam.add_child(vm)
	add_child(player)

func _mk_label(pos: Vector2, fsize: int, parent: Node) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l

func _init_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	layer.add_child(overlay)

	hp_bar = ProgressBar.new()
	hp_bar.position = Vector2(20, 16)
	hp_bar.size = Vector2(240, 22)
	layer.add_child(hp_bar)
	mana_bar = ProgressBar.new()
	mana_bar.position = Vector2(20, 44)
	mana_bar.size = Vector2(240, 14)
	mana_bar.show_percentage = false
	layer.add_child(mana_bar)
	stam_bar = ProgressBar.new()
	stam_bar.position = Vector2(20, 64)
	stam_bar.size = Vector2(240, 14)
	stam_bar.max_value = MAX_STAMINA
	stam_bar.show_percentage = false
	layer.add_child(stam_bar)

	hud_label = _mk_label(Vector2(20, 86), 16, layer)
	info_label = _mk_label(Vector2(20, 144), 15, layer)
	items_label = _mk_label(Vector2(20, 400), 15, layer)
	items_label.modulate = Color(1, 1, 1, 0.85)
	banner = _mk_label(Vector2(0, 110), 26, layer)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.size = Vector2(900, 60)
	center_label = _mk_label(Vector2(0, 170), 26, layer)
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_label.size = Vector2(940, 320)

	vn_speaker_label = _mk_label(Vector2(60, 420), 20, layer)
	vn_body_label = _mk_label(Vector2(60, 452), 18, layer)
	vn_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vn_choices_label = _mk_label(Vector2(60, 522), 16, layer)
	vn_choices_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _say(text: String, t := 2.6) -> void:
	banner_text = text
	banner_t = t

# ───────────────────────── ПРИВАЛ, ВОПРОСЫ И УСЛОВИЯ ДАНЖА ─────────────────────────

func _set_vn_line(text: String) -> void:
	dialogue_full_text = text
	dialogue_chars = 0.0

func _is_req_met(req: String) -> bool:
	match req:
		"always": return true
		"secret": return secrets_found >= 1
		"chests2": return chests_opened >= 2
		"floor2_or_win": return floor_level >= 2 or last_was_victory
		"weapon2_or_kills8": return owned_weapons.size() >= 2 or kills >= 8
		"kills8": return kills >= 8
		"victory": return last_was_victory
		_: return true

func _affection_mood(aff: int) -> String:
	if aff >= 6: return "тепло и доверительно"
	if aff >= 3: return "игриво-любопытно"
	return "задумчиво у огня"

func _pick_next_question() -> Dictionary:
	var qs: Array = active_succubus.get("questions", [])
	for q_var: Variant in qs:
		var q: Dictionary = q_var
		var qid := str(q.get("id", ""))
		if not answered_questions.has(qid) and _is_req_met(str(q.get("req", "always"))):
			return q
	return {}

func _enter_succubus_screen(victory_mode: bool) -> void:
	last_was_victory = victory_mode
	_save_best()
	active_succubus = SUCCUBI[runs_completed % SUCCUBI.size()]
	pact_menu_open = false
	answered_questions.clear()
	var base_line: String = str(active_succubus["intro_win"] if victory_mode else active_succubus["intro_lose"])
	var run_note := ""
	if victory_mode:
		run_note = " [Этажей: %d | Секретов: %d | Счёт: %d]" % [floor_level, secrets_found, score]
	elif kills == 0:
		run_note = " [Упал на %d-м этаже без единого фрага]" % floor_level
	else:
		run_note = " [%d-й эт. | Врагов: %d | Сундуков: %d | Секретов: %d]" % [floor_level, kills, chests_opened, secrets_found]
	_set_vn_line(base_line + run_note)
	active_question = _pick_next_question()
	runs_completed += 1
	state = GameState.SUCCUBUS_SCREEN
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _handle_succubus_key(keycode: Key) -> void:
	if keycode == KEY_SPACE or keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
		if dialogue_chars < float(dialogue_full_text.length()):
			dialogue_chars = float(dialogue_full_text.length())
			return

	var pacts: Array = active_succubus.get("pacts", [])

	if pact_menu_open:
		if keycode == KEY_1 or keycode == KEY_KP_1:
			_commit_pact(0)
		elif keycode == KEY_2 or keycode == KEY_KP_2:
			_commit_pact(1)
		elif keycode == KEY_3 or keycode == KEY_KP_3:
			_commit_pact(2)
		elif keycode == KEY_4 or keycode == KEY_KP_4:
			pact_menu_open = false
			active_question = _pick_next_question()
			_set_vn_line("Ладно, посидим ещё немного. О чём хочешь поговорить?")
		return

	if active_question.is_empty():
		active_question = _pick_next_question()

	if not active_question.is_empty():
		var opts: Array = active_question.get("opts", [])
		if keycode == KEY_1 or keycode == KEY_KP_1:
			_answer_question_opt(0, opts)
		elif keycode == KEY_2 or keycode == KEY_KP_2:
			_answer_question_opt(1, opts)
		elif keycode == KEY_3 or keycode == KEY_KP_3:
			_answer_question_opt(2, opts)
		elif keycode == KEY_4 or keycode == KEY_KP_4:
			pact_menu_open = true
			_set_vn_line("Решил, с чем пойдёшь на новый спуск? Выбери слово или шаг.")
	else:
		if keycode == KEY_1 or keycode == KEY_KP_1 or keycode == KEY_2 or keycode == KEY_KP_2 or keycode == KEY_3 or keycode == KEY_KP_3:
			_set_vn_line("На этот привал мы уже разобрали всё, что открылось в спуске. Пора решать, с чем идти дальше.")
		elif keycode == KEY_4 or keycode == KEY_KP_4:
			if pacts.size() > 0:
				pact_menu_open = true
				_set_vn_line("Выбери пакт перед следующим спуском.")
			else:
				_new_run()

func _answer_question_opt(idx: int, opts: Array) -> void:
	if idx < 0 or idx >= opts.size():
		return
	var opt: Dictionary = opts[idx]
	var sid := str(active_succubus.get("id", "lilith"))
	var gain := int(opt.get("aff", 1))
	affection_by_id[sid] = int(affection_by_id.get(sid, 0)) + gain
	var qid := str(active_question.get("id", ""))
	if qid != "" and not answered_questions.has(qid):
		answered_questions.append(qid)
	var reply_txt := str(opt.get("reply", ""))
	active_question = _pick_next_question()
	if not active_question.is_empty():
		_set_vn_line("%s  —  %s" % [reply_txt, str(active_question.get("prompt", ""))])
	else:
		_set_vn_line(reply_txt)

func _commit_pact(idx: int) -> void:
	var pacts: Array = active_succubus.get("pacts", [])
	if idx < 0 or idx >= pacts.size():
		return
	var p: Dictionary = pacts[idx]
	next_run_pact = str(p.get("pact", "none"))
	var farewell: String = str(p.get("farewell", ""))
	var sname: String = str(active_succubus.get("name", "Суккуба"))
	_new_run()
	if farewell != "":
		_say("%s: «%s»" % [sname, farewell], 4.8)

# ───────────────────────── ЗАБЕГ И ЭТАЖ ─────────────────────────

func _room_center(coord: Vector2i) -> Vector3:
	var span := ROOM_H * 2.0 + CORRIDOR_LEN + 1.0
	return Vector3(float(coord.x) * span, 0.0, float(coord.y) * span)

func _room_at_world(pos: Vector3) -> Vector2i:
	var span := ROOM_H * 2.0 + CORRIDOR_LEN + 1.0
	return Vector2i(int(round(pos.x / span)), int(round(pos.z / span)))

func _new_run() -> void:
	floor_level = 1
	score = 0
	kills = 0
	secrets_found = 0
	chests_opened = 0
	max_hp_current = MAX_HP
	player_hp = max_hp_current
	max_mana = MAX_MANA
	mana = max_mana
	stamina = MAX_STAMINA
	potions = 1
	keys_held = 0
	shield = 0
	shield_max = 0
	weapon_bonus_dmg = 0
	regen_mult = 1.0
	dmg_mult = 1.0
	rate_mult = 1.0
	speed_mult = 1.0
	size_mult = 1.0
	pierce = 0
	bounce = 0
	homing = 0.0
	burn = false
	chill = false
	explode = false
	extra_pellets = 0
	crit = 0.0
	lifesteal = 0.0
	orbs = 0
	dash_nova = false
	berserk = false
	luck = 0.0
	owned_items.clear()
	offered.clear()
	owned_weapons = ["blade"]
	active_weapon = 0

	match next_run_pact:
		"mana_surge":
			max_mana += 25.0
			mana = max_mana
			regen_mult += 0.25
		"iron_ward":
			shield_max = 1
			shield = 1
		"sharp_edge":
			weapon_bonus_dmg += 1
		"extra_potion":
			potions += 1
		"swift_step":
			speed_mult += 0.12
		"vital_boon":
			max_hp_current += 2
			player_hp = max_hp_current
	next_run_pact = ""

	state = GameState.PLAYING
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_gen_and_build_floor()
	if banner_t <= 0.0:
		_say("В руках только Клинок. Ищи сундуки с оружием, ключи и остерегайся шипов [E — сундук/дверь]", 5.0)

func _new_room(t: String) -> Dictionary:
	return {
		"type": t, "cleared": t == "start", "visited": t == "start",
		"drops": [], "has_key": false, "unlocked": false, "portal": false,
		"seed": randi(), "secret_taken": false, "spawned": false,
		"chest_opened": false, "weapon_chest": ""
	}

func _roll_item() -> String:
	var pool: Array[String] = []
	for id: String in ITEMS.keys():
		if not owned_items.has(id) and not offered.has(id):
			pool.append(id)
	if pool.is_empty():
		return ""
	var pick: String = pool[randi() % pool.size()]
	offered.append(pick)
	return pick

func _gen_and_build_floor() -> void:
	_clear_floor_nodes()
	rooms.clear()
	cur_room = Vector2i.ZERO
	var count := mini(8 + floor_level + randi() % 3, 16)
	var coords: Array[Vector2i] = [Vector2i.ZERO]
	rooms[Vector2i.ZERO] = _new_room("start")
	var guard := 0
	while coords.size() < count and guard < 900:
		guard += 1
		var base: Vector2i = coords[randi() % coords.size()]
		var n: Vector2i = base + DIRS[randi() % 4]
		if rooms.has(n):
			continue
		var nb := 0
		for d: Vector2i in DIRS:
			if rooms.has(n + d):
				nb += 1
		if nb > 1 and randf() < 0.78:
			continue
		rooms[n] = _new_room("fight")
		coords.append(n)

	var dist: Dictionary = {Vector2i.ZERO: 0}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d: Vector2i in DIRS:
			var n2: Vector2i = c + d
			if rooms.has(n2) and not dist.has(n2):
				dist[n2] = int(dist[c]) + 1
				queue.append(n2)

	var ends: Array[Vector2i] = []
	for co: Vector2i in coords:
		if co == Vector2i.ZERO:
			continue
		var cnt := 0
		for d: Vector2i in DIRS:
			if rooms.has(co + d):
				cnt += 1
		if cnt == 1:
			ends.append(co)

	var boss_c := Vector2i.ZERO
	var bd := -1
	var cand: Array[Vector2i] = ends if not ends.is_empty() else coords
	for co: Vector2i in cand:
		if co != Vector2i.ZERO and int(dist[co]) > bd:
			bd = int(dist[co])
			boss_c = co
	(rooms[boss_c] as Dictionary)["type"] = "boss"

	var tre: Array[Vector2i] = []
	for co: Vector2i in ends:
		if co != boss_c:
			tre.append(co)
	if tre.is_empty():
		for co: Vector2i in coords:
			if co != boss_c and co != Vector2i.ZERO:
				tre.append(co)
	var tc: Vector2i = tre[randi() % tre.size()]
	var tr: Dictionary = rooms[tc]
	tr["type"] = "treasure"
	tr["cleared"] = true
	var t_center := _room_center(tc)
	var it := _roll_item()
	(tr["drops"] as Array).append({"kind": "item" if it != "" else "heart", "pos": t_center + Vector3(0.0, 0.95, 0.0), "id": it})

	var fight_list: Array[Vector2i] = []
	for co: Vector2i in coords:
		var rm: Dictionary = rooms[co]
		if String(rm["type"]) == "fight":
			fight_list.append(co)
	fight_list.shuffle()
	var missing_weapons: Array[String] = []
	for wid: String in all_weapon_order:
		if not owned_weapons.has(wid):
			missing_weapons.append(wid)
	for idx in range(mini(missing_weapons.size(), fight_list.size())):
		(rooms[fight_list[idx]] as Dictionary)["weapon_chest"] = missing_weapons[idx]

	if not fight_list.is_empty():
		(rooms[fight_list[fight_list.size() - 1]] as Dictionary)["has_key"] = true

	var th: Dictionary = themes[(floor_level - 1) % themes.size()]
	env.background_color = th["bg"]
	env.fog_light_color = th["bg"]

	for co: Vector2i in coords:
		_build_shaped_room(co, rooms[co], th)

	_refresh_unlocked_doors()

	player.position = Vector3(0.0, 1.0, 3.0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	extra_vel = Vector3.ZERO
	dash_timer = 0.0
	attack_cd = 0.0
	_activate_room(Vector2i.ZERO)

func _clear_floor_nodes() -> void:
	for c in world_root.get_children():
		c.queue_free()
	enemies.clear()
	projectiles.clear()
	pickups.clear()
	secrets.clear()
	traps.clear()
	chests.clear()
	boost_pads.clear()
	doors.clear()
	walkable_polys.clear()
	fx.clear()
	obstacles.clear()
	torch_lights.clear()
	portal_node = null

func _add_box(center: Vector3, size: Vector3, col: Color, collide := true, glow := 0.0) -> Node3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = glow
	m.material_override = mat
	if not collide:
		m.position = center
		world_root.add_child(m)
		return m
	var b := StaticBody3D.new()
	b.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	b.add_child(m)
	world_root.add_child(b)
	return b

func _add_wall_segment(p1: Vector2, p2: Vector2, col: Color, height := WALL_H, thickness := 1.0) -> void:
	var delta := p2 - p1
	var length := delta.length()
	if length <= 0.08:
		return
	var mid := (p1 + p2) * 0.5
	var angle := atan2(delta.x, delta.y)
	var b := StaticBody3D.new()
	b.position = Vector3(mid.x, height * 0.5, mid.y)
	b.rotation.y = angle
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(thickness, height, length + 0.12)
	cs.shape = sh
	b.add_child(cs)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(thickness, height, length + 0.12)
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	m.material_override = mat
	b.add_child(m)
	world_root.add_child(b)

func _add_poly_slab(poly: PackedVector2Array, y_pos: float, thickness: float, col: Color, is_ceiling := false) -> void:
	if poly.size() < 3:
		return
	var indices := Geometry2D.triangulate_polygon(poly)
	if indices.size() < 3:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top_y := y_pos + thickness * 0.5
	var bot_y := y_pos - thickness * 0.5
	var norm := Vector3.DOWN if is_ceiling else Vector3.UP
	for i in range(0, indices.size(), 3):
		var a: Vector2 = poly[indices[i]]
		var b: Vector2 = poly[indices[i + 1]]
		var c: Vector2 = poly[indices[i + 2]]
		var va := Vector3(a.x, top_y if not is_ceiling else bot_y, a.y)
		var vb := Vector3(b.x, top_y if not is_ceiling else bot_y, b.y)
		var vc := Vector3(c.x, top_y if not is_ceiling else bot_y, c.y)
		st.set_normal(norm)
		if is_ceiling:
			st.add_vertex(va)
			st.add_vertex(vc)
			st.add_vertex(vb)
		else:
			st.add_vertex(va)
			st.add_vertex(vb)
			st.add_vertex(vc)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mi.material_override = mat
	world_root.add_child(mi)

func _register_walkable_poly(poly: PackedVector2Array) -> void:
	if poly.size() >= 3:
		walkable_polys.append(poly)

func _add_block(x: float, z: float, sx: float, sz: float, col: Color, height := 3.2) -> void:
	_add_box(Vector3(x, height * 0.5, z), Vector3(sx, height, sz), col)
	obstacles.append(Rect2(x - sx * 0.5, z - sz * 0.5, sx, sz))

func _build_door_unit(a_coord: Vector2i, b_coord: Vector2i, d_center: Vector3, along_x: bool, wc: Color, key_lock: bool, start_open: bool) -> void:
	var jamb_offset := DOOR_W * 0.5 + 0.35
	var leaf_sz := Vector3(DOOR_W - 0.25, 3.1, 0.45) if along_x else Vector3(0.45, 3.1, DOOR_W - 0.25)
	var post_sz := Vector3(0.7, WALL_H, 1.05) if along_x else Vector3(1.05, WALL_H, 0.7)

	if along_x:
		_add_box(Vector3(d_center.x - jamb_offset, WALL_H * 0.5, d_center.z), post_sz, wc.darkened(0.25))
		_add_box(Vector3(d_center.x + jamb_offset, WALL_H * 0.5, d_center.z), post_sz, wc.darkened(0.25))
	else:
		_add_box(Vector3(d_center.x, WALL_H * 0.5, d_center.z - jamb_offset), post_sz, wc.darkened(0.25))
		_add_box(Vector3(d_center.x, WALL_H * 0.5, d_center.z + jamb_offset), post_sz, wc.darkened(0.25))

	var dcol := Color(0.9, 0.68, 0.15) if key_lock else Color(0.62, 0.14, 0.14)
	var leaf := _add_box(Vector3(d_center.x, 1.55, d_center.z), leaf_sz, dcol, true, 0.45)
	var gsz := Vector3(DOOR_W, 0.06, 1.2) if along_x else Vector3(1.2, 0.06, DOOR_W)
	var glow := _add_box(Vector3(d_center.x, 0.03, d_center.z), gsz, dcol, false, 1.0) as MeshInstance3D

	var dr := {
		"rooms": [a_coord, b_coord],
		"pos": Vector3(d_center.x, 0.0, d_center.z),
		"along_x": along_x,
		"key": key_lock,
		"open": false,
		"leaf": leaf,
		"glow": glow
	}
	doors.append(dr)
	if start_open and not key_lock:
		_set_door_open(dr, true)

func _set_door_open(dr: Dictionary, want_open: bool) -> void:
	if bool(dr["open"]) == want_open:
		return
	dr["open"] = want_open
	var leaf: Node3D = dr["leaf"]
	if is_instance_valid(leaf):
		var col_node := leaf.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col_node:
			col_node.disabled = want_open
		var slide_dir := Vector3(DOOR_W * 0.85, 0.0, 0.0) if bool(dr["along_x"]) else Vector3(0.0, 0.0, DOOR_W * 0.85)
		var base_pos: Vector3 = dr["pos"] + Vector3(0.0, 1.55, 0.0)
		var target_pos := base_pos + slide_dir if want_open else base_pos
		var tw := create_tween()
		tw.tween_property(leaf, "position", target_pos, 0.16)

	var g: MeshInstance3D = dr["glow"]
	if is_instance_valid(g):
		var gm := g.material_override as StandardMaterial3D
		if want_open:
			gm.albedo_color = Color(0.2, 1.0, 0.5)
			gm.emission = Color(0.2, 1.0, 0.5)
		else:
			var is_k := bool(dr["key"])
			var c := Color(0.9, 0.68, 0.15) if is_k else Color(0.62, 0.14, 0.14)
			gm.albedo_color = c
			gm.emission = c

func _room_shape_poly(rc: Vector3, shape_id: int) -> PackedVector2Array:
	var h := ROOM_H
	var cut := 4.8
	match shape_id:
		1:
			return PackedVector2Array([
				Vector2(rc.x - h + cut, rc.z - h),
				Vector2(rc.x + h - cut, rc.z - h),
				Vector2(rc.x + h, rc.z - h + cut),
				Vector2(rc.x + h, rc.z + h - cut),
				Vector2(rc.x + h - cut, rc.z + h),
				Vector2(rc.x - h + cut, rc.z + h),
				Vector2(rc.x - h, rc.z + h - cut),
				Vector2(rc.x - h, rc.z - h + cut)
			])
		2:
			var arm := 6.6
			return PackedVector2Array([
				Vector2(rc.x - arm, rc.z - h),
				Vector2(rc.x + arm, rc.z - h),
				Vector2(rc.x + arm, rc.z - arm),
				Vector2(rc.x + h, rc.z - arm),
				Vector2(rc.x + h, rc.z + arm),
				Vector2(rc.x + arm, rc.z + arm),
				Vector2(rc.x + arm, rc.z + h),
				Vector2(rc.x - arm, rc.z + h),
				Vector2(rc.x - arm, rc.z + arm),
				Vector2(rc.x - h, rc.z + arm),
				Vector2(rc.x - h, rc.z - arm),
				Vector2(rc.x - arm, rc.z - arm)
			])
		_:
			return PackedVector2Array([
				Vector2(rc.x - h, rc.z - h),
				Vector2(rc.x + h, rc.z - h),
				Vector2(rc.x + h, rc.z - 2.5),
				Vector2(rc.x + 5.5, rc.z - 2.5),
				Vector2(rc.x + 5.5, rc.z + 5.5),
				Vector2(rc.x + h, rc.z + 5.5),
				Vector2(rc.x + h, rc.z + h),
				Vector2(rc.x - h + 4.0, rc.z + h),
				Vector2(rc.x - h, rc.z + h - 4.0)
			])

func _emit_wall_with_openings(p1: Vector2, p2: Vector2, openings: Array[Dictionary], col: Color) -> void:
	var edge := p2 - p1
	var total_len := edge.length()
	if total_len <= 0.1:
		return
	var dir := edge / total_len
	var cuts: Array[float] = [0.0, total_len]
	for op: Dictionary in openings:
		var c_pos: float = float(op["pos"])
		var hw: float = float(op["half_w"])
		cuts.append(clampf(c_pos - hw, 0.0, total_len))
		cuts.append(clampf(c_pos + hw, 0.0, total_len))
	cuts.sort()
	for i in range(0, cuts.size() - 1, 2):
		var s0 := cuts[i]
		var s1 := cuts[i + 1]
		if s1 - s0 > 0.15:
			_add_wall_segment(p1 + dir * s0, p1 + dir * s1, col, WALL_H, 1.0)

func _build_shaped_room(coord: Vector2i, r: Dictionary, th: Dictionary) -> void:
	var rc := _room_center(coord)
	var wc: Color = th["wall"]
	var fc: Color = th["floor"]
	var lc: Color = th["light"]
	var rtype: String = r["type"]
	if rtype == "boss":
		lc = Color(1.0, 0.35, 0.3)

	var rng := RandomNumberGenerator.new()
	rng.seed = int(r["seed"])

	var shape_id := 1 if rtype == "boss" else (1 + rng.randi() % 3)
	var poly := _room_shape_poly(rc, shape_id)
	_register_walkable_poly(poly)
	_add_poly_slab(poly, -0.25, 0.5, fc, false)
	_add_poly_slab(poly, WALL_H + 0.25, 0.5, fc.darkened(0.55), true)

	var cl := OmniLight3D.new()
	cl.position = rc + Vector3(0.0, 3.0, 0.0)
	cl.light_color = lc
	cl.light_energy = 1.85
	cl.omni_range = 22.0
	world_root.add_child(cl)

	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var tp := rc + Vector3(sx * (ROOM_H - 3.5), 2.4, sz * (ROOM_H - 3.5))
			_add_box(tp, Vector3(0.35, 0.5, 0.35), lc, false, 2.0)
			var l := OmniLight3D.new()
			l.position = tp + Vector3(-sx * 0.5, 0.3, -sz * 0.5)
			l.light_color = lc
			l.light_energy = 1.95
			l.omni_range = 15.0
			world_root.add_child(l)
			torch_lights.append(l)

	var n_pts := poly.size()
	for i in range(n_pts):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n_pts]
		var mid := (a + b) * 0.5
		var rel := mid - Vector2(rc.x, rc.z)
		var edge_dir := (b - a).normalized()
		var openings: Array[Dictionary] = []

		for d: Vector2i in DIRS:
			var d_vec := Vector2(float(d.x), float(d.y))
			var normal := Vector2(edge_dir.y, -edge_dir.x)
			if normal.dot(d_vec) > 0.85 and absf(rel.dot(d_vec) - ROOM_H) < 1.2:
				var nb_coord: Vector2i = coord + d
				var has_nb := rooms.has(nb_coord)
				var make_alcove := (not has_nb) and (rtype != "boss") and (rng.randf() < 0.45)
				if has_nb or make_alcove:
					var open_w := (DOOR_W * 0.5) if has_nb else (CORRIDOR_W * 0.5)
					var along_proj := (mid - a).dot(edge_dir)
					openings.append({"pos": along_proj, "half_w": open_w})
					var anchor := Vector3(mid.x + d_vec.x * 0.5, 0.0, mid.y + d_vec.y * 0.5)
					if has_nb:
						_build_corridor_between_anchor(coord, nb_coord, d, anchor, th)
					else:
						_build_side_alcove_anchor(anchor, d, wc, fc, lc, rng, coord)

		_emit_wall_with_openings(a, b, openings, wc)

	var lay := rng.randi() % 4
	if rtype == "treasure" or rtype == "start":
		lay = 0
	elif rtype == "boss":
		lay = 1
	match lay:
		1:
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_add_block(rc.x + sx * 5.8, rc.z + sz * 5.8, 1.6, 1.6, wc)
		2:
			_add_block(rc.x, rc.z, 3.2, 3.2, wc.lightened(0.08))
			_add_block(rc.x - 6.5, rc.z + 3.5, 1.4, 4.5, wc)
			_add_block(rc.x + 6.5, rc.z - 3.5, 1.4, 4.5, wc)
		3:
			_add_block(rc.x - 4.0, rc.z - 5.0, 5.0, 1.2, wc)
			_add_block(rc.x + 4.0, rc.z + 5.0, 5.0, 1.2, wc)

	if rtype == "fight":
		var trap_count := 1 + floor_level / 2
		for _ti in range(trap_count):
			var tpos := _rand_spot_in_room(coord, rc + Vector3(100, 0, 100), 0.0)
			_spawn_trap(tpos)
		var w_chest: String = String(r.get("weapon_chest", ""))
		if w_chest != "" and not bool(r.get("chest_opened", false)):
			var cpos := _rand_spot_in_room(coord, rc, 2.0)
			_spawn_chest(cpos, "weapon", w_chest, coord)
		elif rng.randf() < 0.45 and not bool(r.get("chest_opened", false)):
			var cpos2 := _rand_spot_in_room(coord, rc, 2.0)
			_spawn_chest(cpos2, "loot", "", coord)

	if rtype == "treasure":
		_add_box(rc + Vector3(0.0, 0.3, 0.0), Vector3(1.4, 0.6, 1.4), Color(0.6, 0.55, 0.4))

	for d_item: Dictionary in r["drops"]:
		_spawn_pickup_node(d_item)
	if bool(r["portal"]):
		_spawn_portal_at(rc + Vector3(0.0, 0.85, -4.5))

func _build_corridor_between_anchor(a_coord: Vector2i, b_coord: Vector2i, d: Vector2i, anchor: Vector3, th: Dictionary) -> void:
	var wc: Color = th["wall"]
	var fc: Color = th["floor"]
	var lc: Color = th["light"]
	var along_x := d.y != 0
	var hw := CORRIDOR_W * 0.5
	var c_center := anchor + Vector3(float(d.x), 0.0, float(d.y)) * (CORRIDOR_LEN * 0.5)

	if along_x:
		var z0 := minf(anchor.z, anchor.z + float(d.y) * CORRIDOR_LEN)
		var z1 := maxf(anchor.z, anchor.z + float(d.y) * CORRIDOR_LEN)
		_register_walkable_poly(PackedVector2Array([
			Vector2(anchor.x - hw, z0),
			Vector2(anchor.x + hw, z0),
			Vector2(anchor.x + hw, z1),
			Vector2(anchor.x - hw, z1)
		]))
		_add_box(c_center + Vector3(0.0, -0.25, 0.0), Vector3(CORRIDOR_W + 0.4, 0.5, CORRIDOR_LEN + 0.4), fc.darkened(0.12))
		_add_box(c_center + Vector3(0.0, WALL_H + 0.25, 0.0), Vector3(CORRIDOR_W + 0.4, 0.5, CORRIDOR_LEN + 0.4), fc.darkened(0.55), false)
		_add_box(Vector3(anchor.x - hw - 0.5, WALL_H * 0.5, c_center.z), Vector3(1.0, WALL_H, CORRIDOR_LEN + 0.4), wc.darkened(0.1))
		_add_box(Vector3(anchor.x + hw + 0.5, WALL_H * 0.5, c_center.z), Vector3(1.0, WALL_H, CORRIDOR_LEN + 0.4), wc.darkened(0.1))
	else:
		var x0 := minf(anchor.x, anchor.x + float(d.x) * CORRIDOR_LEN)
		var x1 := maxf(anchor.x, anchor.x + float(d.x) * CORRIDOR_LEN)
		_register_walkable_poly(PackedVector2Array([
			Vector2(x0, anchor.z - hw),
			Vector2(x1, anchor.z - hw),
			Vector2(x1, anchor.z + hw),
			Vector2(x0, anchor.z + hw)
		]))
		_add_box(c_center + Vector3(0.0, -0.25, 0.0), Vector3(CORRIDOR_LEN + 0.4, 0.5, CORRIDOR_W + 0.4), fc.darkened(0.12))
		_add_box(c_center + Vector3(0.0, WALL_H + 0.25, 0.0), Vector3(CORRIDOR_LEN + 0.4, 0.5, CORRIDOR_W + 0.4), fc.darkened(0.55), false)
		_add_box(Vector3(c_center.x, WALL_H * 0.5, anchor.z - hw - 0.5), Vector3(CORRIDOR_LEN + 0.4, WALL_H, 1.0), wc.darkened(0.1))
		_add_box(Vector3(c_center.x, WALL_H * 0.5, anchor.z + hw + 0.5), Vector3(CORRIDOR_LEN + 0.4, WALL_H, 1.0), wc.darkened(0.1))

	var cl := OmniLight3D.new()
	cl.position = c_center + Vector3(0.0, 2.5, 0.0)
	cl.light_color = lc
	cl.light_energy = 1.3
	cl.omni_range = 11.0
	world_root.add_child(cl)
	torch_lights.append(cl)

	var r_a: Dictionary = rooms[a_coord]
	var r_b: Dictionary = rooms[b_coord]
	var key_lock: bool = (String(r_a["type"]) == "treasure" and not bool(r_a["unlocked"])) or (String(r_b["type"]) == "treasure" and not bool(r_b["unlocked"]))
	var start_open := bool(r_a["cleared"]) or bool(r_b["cleared"])
	var d_pos := anchor + Vector3(float(d.x), 0.0, float(d.y)) * 0.45
	_build_door_unit(a_coord, b_coord, d_pos, along_x, wc, key_lock, start_open)

func _build_side_alcove_anchor(anchor: Vector3, d: Vector2i, wc: Color, fc: Color, lc: Color, rng: RandomNumberGenerator, coord: Vector2i) -> void:
	var along_x := d.y != 0
	var alc_len := 6.5
	var alc_w := 4.2
	var hw := alc_w * 0.5
	var center := anchor + Vector3(float(d.x), 0.0, float(d.y)) * (alc_len * 0.5)

	if along_x:
		var z0 := minf(anchor.z, anchor.z + float(d.y) * alc_len)
		var z1 := maxf(anchor.z, anchor.z + float(d.y) * alc_len)
		_register_walkable_poly(PackedVector2Array([
			Vector2(anchor.x - hw, z0),
			Vector2(anchor.x + hw, z0),
			Vector2(anchor.x + hw, z1),
			Vector2(anchor.x - hw, z1)
		]))
		_add_box(center + Vector3(0.0, -0.25, 0.0), Vector3(alc_w + 0.4, 0.5, alc_len + 0.4), fc.darkened(0.2))
		_add_box(center + Vector3(0.0, WALL_H + 0.25, 0.0), Vector3(alc_w + 0.4, 0.5, alc_len + 0.4), fc.darkened(0.6), false)
		_add_box(Vector3(anchor.x - hw - 0.5, WALL_H * 0.5, center.z), Vector3(1.0, WALL_H, alc_len + 0.4), wc.darkened(0.15))
		_add_box(Vector3(anchor.x + hw + 0.5, WALL_H * 0.5, center.z), Vector3(1.0, WALL_H, alc_len + 0.4), wc.darkened(0.15))
		_add_box(Vector3(anchor.x, WALL_H * 0.5, anchor.z + float(d.y) * (alc_len + 0.5)), Vector3(alc_w + 2.0, WALL_H, 1.0), wc.darkened(0.15))
	else:
		var x0 := minf(anchor.x, anchor.x + float(d.x) * alc_len)
		var x1 := maxf(anchor.x, anchor.x + float(d.x) * alc_len)
		_register_walkable_poly(PackedVector2Array([
			Vector2(x0, anchor.z - hw),
			Vector2(x1, anchor.z - hw),
			Vector2(x1, anchor.z + hw),
			Vector2(x0, anchor.z + hw)
		]))
		_add_box(center + Vector3(0.0, -0.25, 0.0), Vector3(alc_len + 0.4, 0.5, alc_w + 0.4), fc.darkened(0.2))
		_add_box(center + Vector3(0.0, WALL_H + 0.25, 0.0), Vector3(alc_len + 0.4, 0.5, alc_w + 0.4), fc.darkened(0.6), false)
		_add_box(Vector3(center.x, WALL_H * 0.5, anchor.z - hw - 0.5), Vector3(alc_len + 0.4, WALL_H, 1.0), wc.darkened(0.15))
		_add_box(Vector3(center.x, WALL_H * 0.5, anchor.z + hw + 0.5), Vector3(alc_len + 0.4, WALL_H, 1.0), wc.darkened(0.15))
		_add_box(Vector3(anchor.x + float(d.x) * (alc_len + 0.5), WALL_H * 0.5, anchor.z), Vector3(1.0, WALL_H, alc_w + 2.0), wc.darkened(0.15))

	var al := OmniLight3D.new()
	al.position = center + Vector3(0.0, 2.2, 0.0)
	al.light_color = lc
	al.light_energy = 1.15
	al.omni_range = 8.5
	world_root.add_child(al)
	torch_lights.append(al)

	var spot := Vector3(center.x, 0.75, center.z)
	var r: Dictionary = rooms[coord]
	if not bool(r["secret_taken"]) and rng.randf() < 0.70:
		_spawn_secret(spot, ["potion", "mana", "heart"][rng.randi() % 3], coord)
	elif rng.randf() < 0.55:
		var kind := "potion" if rng.randf() < 0.45 else "mana"
		_spawn_pickup_node({"kind": kind, "pos": spot, "id": ""})

func _spawn_trap(pos: Vector3) -> void:
	var base := _add_box(Vector3(pos.x, 0.04, pos.z), Vector3(1.5, 0.08, 1.5), Color(0.25, 0.22, 0.22), false, 0.0) as MeshInstance3D
	var spikes := _add_box(Vector3(pos.x, 0.08, pos.z), Vector3(1.1, 0.14, 1.1), Color(0.85, 0.2, 0.2), false, 0.5) as MeshInstance3D
	spikes.visible = false
	traps.append({
		"pos": Vector3(pos.x, 0.0, pos.z),
		"spikes": spikes,
		"base": base,
		"cycle": randf() * 2.5,
		"active": false,
		"hit_cd": 0.0
	})

func _update_traps(delta: float) -> void:
	for t: Dictionary in traps:
		t["cycle"] = float(t["cycle"]) + delta
		t["hit_cd"] = maxf(0.0, float(t["hit_cd"]) - delta)
		var c := fmod(float(t["cycle"]), 2.8)
		var warn := c >= 1.2 and c < 1.85
		var armed := c >= 1.85 and c < 2.45
		t["active"] = armed
		var sp: MeshInstance3D = t["spikes"]
		var bs: MeshInstance3D = t["base"]
		if is_instance_valid(sp):
			sp.visible = armed or warn
			sp.scale = Vector3(1.0, 1.0 if armed else 0.35, 1.0)
		if is_instance_valid(bs):
			var bm := bs.material_override as StandardMaterial3D
			if armed:
				bm.albedo_color = Color(0.75, 0.12, 0.12)
			elif warn:
				bm.albedo_color = Color(0.85, 0.55, 0.15)
			else:
				bm.albedo_color = Color(0.25, 0.22, 0.22)
		if armed and float(t["hit_cd"]) <= 0.0:
			var tp: Vector3 = t["pos"]
			if Vector2(player.global_position.x - tp.x, player.global_position.z - tp.z).length() < 0.95:
				t["hit_cd"] = 0.75
				_damage_player(2)
				_say("Шипы!", 1.2)

func _spawn_chest(pos: Vector3, ctype: String, wid: String, coord: Vector2i) -> void:
	var col := Color(0.25, 0.85, 1.0) if ctype == "weapon" else Color(0.85, 0.65, 0.25)
	var mesh_node := _add_box(Vector3(pos.x, 0.45, pos.z), Vector3(1.1, 0.8, 0.8), col, true, 0.7)
	chests.append({
		"pos": Vector3(pos.x, 0.45, pos.z),
		"type": ctype,
		"weapon": wid,
		"room": coord,
		"opened": false,
		"node": mesh_node
	})

func _try_interact() -> void:
	if interact_cd > 0.0:
		return
	for ch: Dictionary in chests:
		if bool(ch["opened"]):
			continue
		var cpos: Vector3 = ch["pos"]
		if Vector2(player.global_position.x - cpos.x, player.global_position.z - cpos.z).length() < 2.2:
			interact_cd = 0.25
			ch["opened"] = true
			chests_opened += 1
			score += 80
			var rcoord: Vector2i = ch.get("room", cur_room)
			if rooms.has(rcoord):
				(rooms[rcoord] as Dictionary)["chest_opened"] = true
			var cn: Node3D = ch["node"]
			if is_instance_valid(cn):
				cn.scale = Vector3(1.0, 0.45, 1.0)
				var mi := cn.get_node_or_null("MeshInstance3D") as MeshInstance3D
				if mi and mi.material_override is StandardMaterial3D:
					var mat := mi.material_override as StandardMaterial3D
					mat.albedo_color = Color(0.35, 0.35, 0.35)
					mat.emission_energy_multiplier = 0.0
			if String(ch["type"]) == "weapon":
				var wid: String = String(ch["weapon"])
				if not owned_weapons.has(wid):
					owned_weapons.append(wid)
					active_weapon = owned_weapons.size() - 1
					var wname: String = str(weapons[wid]["name"])
					_say("Найдено оружие: %s! [1-3 / колесо]" % wname, 3.5)
					_burst(cpos + Vector3(0, 0.5, 0), weapons[wid]["color"], 18, 5.0)
				else:
					_add_drop("potion", cpos + Vector3(0, 0.5, 0))
			else:
				var it := _roll_item()
				if it != "":
					_add_drop("item", cpos + Vector3(0, 0.5, 0), it)
				else:
					_add_drop("potion", cpos + Vector3(0, 0.5, 0))
				_say("Сундук открыт!", 2.0)
			return

	_try_interact_door()

func _refresh_unlocked_doors() -> void:
	for dr: Dictionary in doors:
		if bool(dr["key"]):
			_set_door_open(dr, false)
			continue
		var any_cleared := false
		for rc_item: Variant in dr["rooms"]:
			if rooms.has(rc_item) and bool((rooms[rc_item] as Dictionary)["cleared"]):
				any_cleared = true
				break
		if any_cleared:
			_set_door_open(dr, true)

func _try_interact_door() -> void:
	if door_toggle_cd > 0.0:
		return
	var best_dr: Dictionary = {}
	var best_d := 3.4
	for dr: Dictionary in doors:
		var dpos: Vector3 = dr["pos"]
		var dist := Vector2(player.global_position.x - dpos.x, player.global_position.z - dpos.z).length()
		if dist < best_d:
			best_d = dist
			best_dr = dr
	if best_dr.is_empty():
		return
	door_toggle_cd = 0.25
	interact_cd = 0.25
	var r_list: Array = best_dr["rooms"]
	if bool(best_dr["key"]):
		if keys_held > 0:
			keys_held -= 1
			for rc_item: Variant in r_list:
				if rooms.has(rc_item):
					(rooms[rc_item] as Dictionary)["unlocked"] = true
			best_dr["key"] = false
			_set_door_open(best_dr, true)
			_say("Золотая дверь открыта!", 1.8)
		else:
			_say("Нужен ключ от сокровищницы", 1.8)
		return

	if not bool(best_dr["open"]):
		_set_door_open(best_dr, true)
		_say("Дверь открыта", 1.2)
	else:
		var combat_active := false
		for rc_item: Variant in r_list:
			if rooms.has(rc_item):
				var rm: Dictionary = rooms[rc_item]
				if bool(rm["spawned"]) and not bool(rm["cleared"]):
					combat_active = true
					break
		if combat_active:
			_say("Сначала зачисти комнату", 1.5)
		else:
			_set_door_open(best_dr, false)
			_say("Дверь закрыта", 1.2)

func _is_point_walkable(x: float, z: float, rad: float) -> bool:
	var pts: Array[Vector2] = [
		Vector2(x - rad, z - rad),
		Vector2(x + rad, z - rad),
		Vector2(x - rad, z + rad),
		Vector2(x + rad, z + rad),
		Vector2(x, z)
	]
	for pt: Vector2 in pts:
		var covered := false
		for poly: PackedVector2Array in walkable_polys:
			if Geometry2D.is_point_in_polygon(pt, poly):
				covered = true
				break
		if not covered:
			return false
	return true

func _confine(p: Vector3, rad: float) -> Vector3:
	var out := p
	if not _is_point_walkable(out.x, out.z, rad):
		var try_x := _is_point_walkable(out.x, player.global_position.z, rad)
		var try_z := _is_point_walkable(player.global_position.x, out.z, rad)
		if try_x and not try_z:
			out.z = player.global_position.z
		elif try_z and not try_x:
			out.x = player.global_position.x
		else:
			out.x = player.global_position.x
			out.z = player.global_position.z

	for ob: Rect2 in obstacles:
		var g := ob.grow(rad)
		if g.has_point(Vector2(out.x, out.z)):
			var dl := out.x - g.position.x
			var dr_x := g.end.x - out.x
			var du := out.z - g.position.y
			var dd := g.end.y - out.z
			var m := minf(minf(dl, dr_x), minf(du, dd))
			if m == dl:
				out.x = g.position.x
			elif m == dr_x:
				out.x = g.end.x
			elif m == du:
				out.z = g.position.y
			else:
				out.z = g.end.y
	return out

func _rand_spot_in_room(coord: Vector2i, from: Vector3, mind: float) -> Vector3:
	var rc := _room_center(coord)
	for t in range(45):
		var p := rc + Vector3(randf_range(-ROOM_H + 3.0, ROOM_H - 3.0), 1.0, randf_range(-ROOM_H + 3.0, ROOM_H - 3.0))
		if not _is_point_walkable(p.x, p.z, 0.6):
			continue
		if Vector2(p.x - from.x, p.z - from.z).length() < mind:
			continue
		var ok := true
		for ob: Rect2 in obstacles:
			if ob.grow(1.4).has_point(Vector2(p.x, p.z)):
				ok = false
				break
		if ok:
			return p
	return rc + Vector3(0.0, 1.0, 0.0)

func _activate_room(coord: Vector2i) -> void:
	if not rooms.has(coord):
		return
	cur_room = coord
	var r: Dictionary = rooms[coord]
	r["visited"] = true
	var rtype: String = r["type"]
	if not bool(r["cleared"]) and not bool(r["spawned"]):
		r["spawned"] = true
		_spawn_wave(coord, rtype, player.global_position)
		if rtype == "boss":
			_say("БОСС ЭТАЖА %d!" % floor_level, 3.0)
	elif rtype == "treasure" and not bool(r.get("shown_tre", false)):
		r["shown_tre"] = true
		_say("Сокровищница! Возьми предмет", 2.5)

func _spawn_wave(coord: Vector2i, rtype: String, entry: Vector3) -> void:
	var rc := _room_center(coord)
	var hb := (floor_level - 1) * 2
	if rtype == "boss":
		_spawn_enemy(rc + Vector3(0.0, 1.15, 0.0), "boss", 42 + floor_level * 15, true, coord)
		return
	var pool: Array[String] = ["grunt", "grunt", "shooter"]
	if floor_level >= 2:
		pool.append_array(["bat", "charger"])
	if floor_level >= 3:
		pool.append("caster")
	var n := mini(3 + randi() % 3 + floor_level / 2, 9)
	for i in range(n):
		var k: String = pool[randi() % pool.size()]
		var hp := 6
		match k:
			"shooter", "caster":
				hp = 7
			"bat":
				hp = 4
			"charger":
				hp = 9
		_spawn_enemy(_rand_spot_in_room(coord, entry, 6.5), k, hp + hb, false, coord)

func _spawn_secret(pos: Vector3, reward_kind: String, coord: Vector2i) -> void:
	var sp := _make_billboard_sprite("circle", Color(1.0, 0.68, 0.12), 0.08, 12)
	sp.position = Vector3(pos.x, 0.45, pos.z)
	world_root.add_child(sp)
	secrets.append({"pos": pos, "reward": reward_kind, "sprite": sp, "found": false, "room": coord})

func _spawn_boost_pad(pos: Vector3, push_dir: Vector3) -> void:
	_add_box(Vector3(pos.x, 0.06, pos.z), Vector3(1.8, 0.12, 1.8), Color(0.2, 0.55, 1.0), false, 0.85)
	boost_pads.append({"pos": pos, "dir": push_dir.normalized() if push_dir.length() > 0.01 else Vector3.RIGHT})

func _spawn_portal_at(pos: Vector3) -> void:
	portal_node = _make_billboard_sprite("portal", Color(0.2, 0.98, 0.65), 0.14, 24)
	portal_node.position = pos
	world_root.add_child(portal_node)
	var l := OmniLight3D.new()
	l.light_color = Color(0.2, 1.0, 0.6)
	l.position = Vector3(0.0, 0.5, 0.0)
	l.omni_range = 8.0
	portal_node.add_child(l)

# ───────────────────────── ПРЕДМЕТЫ И ДРОП ─────────────────────────

func _item_color(id: String) -> Color:
	return Color.from_hsv(float(absi(hash(id)) % 360) / 360.0, 0.65, 1.0)

func _add_drop(kind: String, pos: Vector3, id := "") -> void:
	var r: Dictionary = rooms[cur_room]
	var p := _confine(Vector3(pos.x, 0.75, pos.z), 0.5)
	var d := {"kind": kind, "pos": Vector3(p.x, 0.75, p.z), "id": id}
	(r["drops"] as Array).append(d)
	_spawn_pickup_node(d)

func _spawn_pickup_node(d: Dictionary) -> void:
	var kind: String = d["kind"]
	var pos: Vector3 = d["pos"]
	var col := Color(0.25, 0.75, 1.0)
	var shape := "circle"
	match kind:
		"heart":
			col = Color(1.0, 0.2, 0.3)
		"potion":
			col = Color(0.25, 0.95, 0.45)
		"key":
			col = Color(1.0, 0.85, 0.15)
			shape = "key"
		"item":
			col = _item_color(String(d["id"]))
			shape = "square"
	var sp := _make_billboard_sprite(shape, col, 0.075 if kind == "item" else 0.06, 16)
	sp.position = pos
	world_root.add_child(sp)
	if kind == "item":
		var l := OmniLight3D.new()
		l.light_color = col
		l.omni_range = 7.0
		sp.add_child(l)
	pickups.append({"node": sp, "kind": kind, "drop": d, "base_y": pos.y, "ph": randf() * 6.0})

func _apply_item(id: String) -> void:
	owned_items.append(id)
	match id:
		"horn": dmg_mult += 0.25
		"coffee": speed_mult += 0.15
		"metronome": rate_mult += 0.25
		"mushroom":
			max_hp_current += 2
			player_hp = mini(max_hp_current, player_hp + 2)
		"needle": pierce += 1
		"rubber": bounce += 2
		"lens": homing += 4.0
		"fire": burn = true
		"ice": chill = true
		"bomb": explode = true
		"triple": extra_pellets += 2
		"fang": lifesteal += 0.12
		"orbs": orbs += 1
		"thunder": dash_nova = true
		"eye": crit += 0.15
		"giant":
			size_mult += 0.6
			dmg_mult += 0.1
		"chalice":
			max_mana += 40.0
			mana += 40.0
			regen_mult += 0.25
		"shield":
			shield_max += 1
			shield = shield_max
		"rage": berserk = true
		"clover": luck += 0.1

func _update_pickups() -> void:
	var r: Dictionary = rooms[cur_room]
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		var pn: Sprite3D = pk["node"]
		if not is_instance_valid(pn):
			pickups.remove_at(i)
			continue
		pn.position.y = float(pk["base_y"]) + sin(_t * 3.0 + float(pk["ph"])) * 0.12
		if player.global_position.distance_to(pn.global_position) > 1.65:
			continue
		var kind: String = pk["kind"]
		match kind:
			"heart":
				if player_hp >= max_hp_current:
					continue
				player_hp = mini(max_hp_current, player_hp + 2)
			"potion":
				potions += 1
			"mana":
				mana = minf(max_mana, mana + 28.0)
				stamina = minf(MAX_STAMINA, stamina + 28.0)
			"key":
				keys_held += 1
				_say("Ключ! Открывает золотую дверь", 2.0)
			"item":
				var id: String = (pk["drop"] as Dictionary)["id"]
				_apply_item(id)
				_say("%s — %s" % [ITEMS[id][0], ITEMS[id][1]], 4.0)
				pick_flash = 0.6
				_burst(pn.global_position, _item_color(id), 24, 6.0)
		(r["drops"] as Array).erase(pk["drop"])
		pn.queue_free()
		pickups.remove_at(i)

# ───────────────────────── ЭФФЕКТЫ ─────────────────────────

func _burst(pos: Vector3, col: Color, n: int, spd := 4.0) -> void:
	if fx.size() > 260:
		return
	for i in range(n):
		var sp := _make_billboard_sprite("square", col, 0.04, 8)
		sp.position = pos
		world_root.add_child(sp)
		fx.append({
			"node": sp, "life": 0.45, "max": 0.45,
			"vel": Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * spd
		})

func _update_fx(delta: float) -> void:
	for i in range(fx.size() - 1, -1, -1):
		var f: Dictionary = fx[i]
		var n: Sprite3D = f["node"]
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
		n.scale = Vector3.ONE * maxf(0.05, float(f["life"]) / float(f["max"]))

func _popup(pos: Vector3, text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.pixel_size = 0.01
	l.no_depth_test = true
	l.outline_size = 10
	l.position = pos
	world_root.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y + 1.2, 0.6)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)

func _flash(e: Dictionary) -> void:
	var sp: Sprite3D = e["node"]
	var orig: Color = e["base_color"]
	sp.modulate = Color(2.0, 2.0, 2.0, 1.0)
	var tw := create_tween()
	tw.tween_property(sp, "modulate", orig, 0.12)

func _nova(pos: Vector3, radius: float, dmg: float) -> void:
	_burst(pos, Color(1.0, 0.6, 0.2), 18, 7.0)
	shake = maxf(shake, 0.25)
	for e: Dictionary in enemies:
		var en: Node3D = e["node"]
		if not is_instance_valid(en):
			continue
		var d := en.global_position - pos
		if d.length() < radius:
			_hit_enemy(e, dmg, d, 9.0)

# ───────────────────────── ВРАГИ ─────────────────────────

func _spawn_enemy(pos: Vector3, kind: String, hp: int, is_boss: bool, coord: Vector2i) -> void:
	var col := Color(0.95, 0.3, 0.25)
	var by := 1.05
	var psize := 0.11
	var shape := "square"
	match kind:
		"boss":
			col = Color(1.0, 0.2, 0.42)
			shape = "boss"
			psize = boss_pixel_size
			by = 1.25
		"bat":
			col = Color(0.55, 0.45, 0.75)
			shape = "bat"
			psize = bat_pixel_size
			by = 1.45
		"charger":
			col = Color(1.0, 0.55, 0.15)
			shape = "charger"
			psize = charger_pixel_size
		"shooter":
			col = Color(0.85, 0.35, 0.98)
			shape = "circle"
			psize = shooter_pixel_size
		"caster":
			col = Color(0.3, 0.9, 0.7)
			shape = "circle"
			psize = caster_pixel_size
		"grunt":
			psize = grunt_pixel_size
	var cfg := _get_enemy_config(kind, shape, col, psize)
	var offset: Vector3 = cfg["offset"]
	var sp := _make_enemy_sprite(kind, shape, col, psize)
	var base_col: Color = sp.modulate
	pos = _confine(pos, 0.45)
	sp.position = Vector3(pos.x + offset.x, by + offset.y, pos.z + offset.z)
	sp.scale = Vector3.ONE * 0.05
	world_root.add_child(sp)
	_burst(sp.position, col, 8, 3.0)
	enemies.append({
		"node": sp, "base_color": base_col, "hp": hp, "max_hp": hp, "kind": kind,
		"is_boss": is_boss, "room": coord, "vel": Vector3.ZERO, "cd": 1.0,
		"spawn_t": 0.8, "burn_t": 0.0, "burn_tick": 0.0, "slow_t": 0.0,
		"state": "idle", "tt": 0.0, "dirv": Vector3.ZERO, "hit": false,
		"atk": 0, "ph": randf() * 6.0, "orb_cd": 0.0, "y": by, "offset": offset
	})

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, knock: float) -> void:
	if float(e["spawn_t"]) > 0.0:
		return
	var dmg := base
	var is_crit := false
	if randf() < crit:
		dmg *= 3.0
		is_crit = true
	if berserk:
		dmg *= 1.0 + (1.0 - float(player_hp) / float(max_hp_current)) * 0.8
	var final := maxi(1, int(round(dmg)))
	e["hp"] = int(e["hp"]) - final
	var k := Vector3(dir.x, 0.0, dir.z).normalized() * (knock * (0.2 if bool(e["is_boss"]) else 1.0))
	e["vel"] = k
	if burn:
		e["burn_t"] = 3.0
	if chill:
		e["slow_t"] = 2.5
	_flash(e)
	var en: Node3D = e["node"]
	_popup(en.global_position + Vector3(0, 1.2, 0), str(final) + ("!" if is_crit else ""),
		Color(1.0, 0.8, 0.2) if is_crit else Color.WHITE)
	_burst(en.global_position, e["base_color"], 4)

func _kill_enemy(i: int) -> void:
	var e: Dictionary = enemies[i]
	var en: Sprite3D = e["node"]
	var pos := en.global_position
	var boss := bool(e["is_boss"])
	score += 500 if boss else 30 + floor_level * 5
	kills += 1
	_burst(pos, e["base_color"], 20 if boss else 12, 6.0)
	shake = maxf(shake, 0.5 if boss else 0.15)
	if randf() < lifesteal:
		_add_drop("heart", pos)
	elif randf() < 0.10 + luck:
		_add_drop("mana", pos)
	en.queue_free()
	enemies.remove_at(i)

func _damage_player(amt: int, kb := Vector3.ZERO) -> void:
	if state != GameState.PLAYING or iframes > 0.0 or dash_timer > 0.0:
		return
	if shield > 0:
		shield -= 1
		iframes = 0.65
		_burst(player.global_position, Color(0.4, 0.9, 1.0), 14, 5.0)
		return
	player_hp = maxi(0, player_hp - amt)
	iframes = 0.75
	hurt_flash = 0.6
	shake = maxf(shake, 0.4)
	extra_vel += kb
	if player_hp <= 0:
		_enter_succubus_screen(false)

func _ai(e: Dictionary, en: Sprite3D, dir: Vector3, dist: float, delta: float, sl: float) -> void:
	var kind: String = e["kind"]
	e["cd"] = maxf(0.0, float(e["cd"]) - delta)
	var pp := player.global_position
	match kind:
		"grunt":
			if dist > 1.4:
				en.global_position += dir * 4.4 * sl * delta
			elif float(e["cd"]) <= 0.0:
				e["cd"] = 0.85
				_damage_player(2, dir * 6.5)
		"bat":
			var side := dir.rotated(Vector3.UP, sin(_t * 4.0 + float(e["ph"])))
			en.global_position += side * 6.0 * sl * delta
			if dist < 1.3 and float(e["cd"]) <= 0.0:
				e["cd"] = 0.75
				_damage_player(2, dir * 5.0)
		"shooter":
			if dist > 9.0:
				en.global_position += dir * 3.4 * sl * delta
			elif dist < 5.5:
				en.global_position -= dir * 2.9 * sl * delta
			if float(e["cd"]) <= 0.0:
				e["cd"] = 1.35
				var aim := (pp - en.global_position).rotated(Vector3.UP, randf_range(-0.08, 0.08))
				_spawn_proj(en.global_position + dir * 0.7, aim, 13.5, false, 2.0, Color(1.0, 0.25, 0.75))
		"caster":
			var sgn := 1.0 if int(float(e["ph"])) % 2 == 0 else -1.0
			en.global_position += dir.rotated(Vector3.UP, 1.5708) * 2.5 * sgn * sl * delta
			if dist < 6.0:
				en.global_position -= dir * 2.4 * sl * delta
			elif dist > 11.0:
				en.global_position += dir * 2.9 * sl * delta
			if float(e["cd"]) <= 0.0:
				e["cd"] = 1.9
				for a in [-0.3, 0.0, 0.3]:
					_spawn_proj(en.global_position + dir * 0.7, dir.rotated(Vector3.UP, a), 11.0, false, 2.0, Color(0.3, 1.0, 0.8))
		"charger":
			_charge_ai(e, en, dir, dist, delta, sl, 2.2, 2)
		"boss":
			_boss_ai(e, en, dir, dist, delta, sl)

func _charge_ai(e: Dictionary, en: Sprite3D, dir: Vector3, dist: float, delta: float, sl: float, walk: float, dmg: int) -> void:
	var st: String = e["state"]
	var bc: Color = e["base_color"]
	if st == "idle":
		if dist > 2.0:
			en.global_position += dir * walk * sl * delta
		if float(e["cd"]) <= 0.0 and dist < 12.0:
			e["state"] = "windup"
			e["tt"] = 0.7
	elif st == "windup":
		e["tt"] = float(e["tt"]) - delta
		en.modulate = Color(1.5, 1.5, 0.5) if int(_t * 16.0) % 2 == 0 else bc
		if float(e["tt"]) <= 0.0:
			e["state"] = "charge"
			e["tt"] = 0.5
			e["dirv"] = dir
			e["hit"] = false
			en.modulate = bc
	else:
		e["tt"] = float(e["tt"]) - delta
		en.global_position += (e["dirv"] as Vector3) * 16.0 * delta
		if not bool(e["hit"]) and dist < 1.7:
			e["hit"] = true
			_damage_player(dmg, (e["dirv"] as Vector3) * 8.0)
		if float(e["tt"]) <= 0.0:
			e["state"] = "idle"
			e["cd"] = 1.4

func _boss_ai(e: Dictionary, en: Sprite3D, dir: Vector3, dist: float, delta: float, sl: float) -> void:
	var hpr := float(e["hp"]) / float(e["max_hp"])
	var phase := 0 if hpr > 0.66 else (1 if hpr > 0.33 else 2)
	if String(e["state"]) != "idle":
		_charge_ai(e, en, dir, dist, delta, sl, 0.0, 3)
		return
	if dist > 8.0:
		en.global_position += dir * 3.1 * sl * delta
	elif dist < 4.0:
		en.global_position -= dir * 2.4 * sl * delta
	if float(e["cd"]) > 0.0:
		return
	e["cd"] = [1.75, 1.45, 1.15][phase]
	var atk: int = int(e["atk"])
	e["atk"] = atk + 1
	var origin := en.global_position
	var aim := player.global_position - origin
	var pattern := atk % 4
	if pattern == 2 and (phase < 1 or enemies.size() >= 7):
		pattern = 0
	if pattern == 3 and phase < 1:
		pattern = 1
	match pattern:
		0:
			var n := 3 + phase * 2
			for k in range(n):
				var a := (float(k) - float(n - 1) * 0.5) * 0.22
				_spawn_proj(origin + dir * 0.9, aim.rotated(Vector3.UP, a), 13.0, false, 2.0, Color(1.0, 0.25, 0.4))
		1:
			var n2 := 12 + phase * 4
			for k in range(n2):
				var ang := TAU * float(k) / float(n2) + _t
				_spawn_proj(origin, Vector3(cos(ang), 0.0, sin(ang)), 9.0, false, 2.0, Color(1.0, 0.5, 0.2))
		2:
			_spawn_enemy(origin + Vector3(2.5, 0, 0), "grunt", 5 + floor_level * 2, false, cur_room)
			_spawn_enemy(origin + Vector3(-2.5, 0, 0), "bat", 4 + floor_level, false, cur_room)
		3:
			e["state"] = "windup"
			e["tt"] = 0.7

func _update_enemies(delta: float) -> void:
	var any_boss := false
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var en: Sprite3D = e["node"]
		if not is_instance_valid(en):
			enemies.remove_at(i)
			continue
		if float(e["burn_t"]) > 0.0:
			e["burn_t"] = float(e["burn_t"]) - delta
			e["burn_tick"] = float(e["burn_tick"]) - delta
			if float(e["burn_tick"]) <= 0.0:
				e["burn_tick"] = 0.5
				e["hp"] = int(e["hp"]) - 1
				_burst(en.global_position, Color(1.0, 0.5, 0.1), 2, 2.0)
		e["slow_t"] = maxf(0.0, float(e["slow_t"]) - delta)
		e["orb_cd"] = maxf(0.0, float(e["orb_cd"]) - delta)
		if int(e["hp"]) <= 0:
			_kill_enemy(i)
			continue
		if bool(e["is_boss"]) and Vector2(en.global_position.x - player.global_position.x, en.global_position.z - player.global_position.z).length() < 32.0:
			any_boss = true
		if float(e["spawn_t"]) > 0.0:
			e["spawn_t"] = float(e["spawn_t"]) - delta
			en.scale = Vector3.ONE * maxf(0.05, 1.0 - clampf(float(e["spawn_t"]) / 0.8, 0.0, 1.0))
			continue
		en.scale = Vector3.ONE
		en.global_position += (e["vel"] as Vector3) * delta
		e["vel"] = (e["vel"] as Vector3).move_toward(Vector3.ZERO, 20.0 * delta)
		var to_p := player.global_position - en.global_position
		to_p.y = 0.0
		var dist := to_p.length()
		var dir := to_p.normalized() if dist > 0.01 else Vector3.FORWARD
		var sl := 0.5 if float(e["slow_t"]) > 0.0 else 1.0
		if dist < 24.0:
			_ai(e, en, dir, dist, delta, sl)
		var offset: Vector3 = e.get("offset", Vector3.ZERO)
		var base_pos := en.global_position - offset
		var cp := _confine(base_pos, 0.45)
		var by: float = float(e["y"])
		if String(e["kind"]) == "bat":
			by += sin(_t * 5.0 + float(e["ph"])) * 0.25
		en.global_position = Vector3(cp.x + offset.x, by + offset.y, cp.z + offset.z)
	boss_alive = any_boss

	var r: Dictionary = rooms[cur_room]
	if not bool(r["cleared"]) and bool(r["spawned"]) and _count_enemies_in_room(cur_room) == 0:
		_on_room_cleared(cur_room)

func _count_enemies_in_room(coord: Vector2i) -> int:
	var cnt := 0
	for e: Dictionary in enemies:
		if e.get("room", Vector2i.ZERO) == coord and is_instance_valid(e["node"]):
			cnt += 1
	return cnt

func _on_room_cleared(coord: Vector2i) -> void:
	var r: Dictionary = rooms[coord]
	r["cleared"] = true
	score += 50
	shield = shield_max
	for dr: Dictionary in doors:
		if not bool(dr["key"]) and (dr["rooms"] as Array).has(coord):
			_set_door_open(dr, true)
	_say("Комната зачищена! Двери открыты", 1.8)
	var rc := _room_center(coord)
	var c := rc + Vector3(randf_range(-2, 2), 0.75, randf_range(-2, 2))
	if bool(r["has_key"]):
		_add_drop("key", c)
	var roll := randf()
	if roll < 0.25 + luck:
		_add_drop("heart", c + Vector3(1.5, 0, 0))
	elif roll < 0.45 + luck:
		_add_drop("mana", c + Vector3(1.5, 0, 0))
	elif roll < 0.60 + luck:
		_add_drop("potion", c + Vector3(1.5, 0, 0))
	if String(r["type"]) == "boss":
		score += 300
		r["portal"] = true
		_spawn_portal_at(rc + Vector3(0.0, 0.85, -4.5))
		var it := _roll_item()
		_add_drop("item" if it != "" else "heart", rc + Vector3(4.0, 0.75, 0.0), it)
		_say("Босс повержен! Возьми награду и входи в портал", 4.0)

# ───────────────────────── СНАРЯДЫ ─────────────────────────

func _spawn_proj(pos: Vector3, dir: Vector3, spd: float, from_player: bool, dmg: float, col: Color, size := 1.0) -> void:
	var sp := _make_billboard_sprite("circle", col, (0.045 if from_player else 0.055) * size, 12)
	sp.position = pos
	world_root.add_child(sp)
	projectiles.append({
		"node": sp, "vel": dir.normalized() * spd, "from_player": from_player, "dmg": dmg,
		"life": 3.0, "pierce": pierce if from_player else 0, "bounce": bounce if from_player else 0,
		"homing": homing if from_player else 0.0, "explode": explode and from_player, "size": size, "hits": []
	})

func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		var pn: Sprite3D = p["node"]
		if not is_instance_valid(pn):
			projectiles.remove_at(i)
			continue
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			pn.queue_free()
			projectiles.remove_at(i)
			continue
		var fp := bool(p["from_player"])
		var vel: Vector3 = p["vel"]
		if fp and float(p["homing"]) > 0.0:
			var best: Dictionary = {}
			var bd := 14.0
			for e: Dictionary in enemies:
				var en: Node3D = e["node"]
				if not is_instance_valid(en) or float(e["spawn_t"]) > 0.0:
					continue
				var dd := pn.global_position.distance_to(en.global_position)
				if dd < bd:
					bd = dd
					best = e
			if not best.is_empty():
				var tgt := ((best["node"] as Node3D).global_position - pn.global_position).normalized() * vel.length()
				vel = vel.lerp(tgt, clampf(float(p["homing"]) * delta, 0.0, 1.0))
				p["vel"] = vel
		pn.global_position += vel * delta
		var pos := pn.global_position
		var dead := not _is_point_walkable(pos.x, pos.z, 0.12)
		if not dead and (pos.y < 0.1 or pos.y > 3.5):
			dead = true
		if not dead:
			for ob: Rect2 in obstacles:
				if ob.has_point(Vector2(pos.x, pos.z)):
					dead = true
					break
		if dead and int(p["bounce"]) > 0:
			p["bounce"] = int(p["bounce"]) - 1
			vel = Vector3(-vel.x, vel.y, -vel.z)
			p["vel"] = vel
			pn.global_position += vel * delta * 1.5
			dead = false
		if dead:
			_burst(pos, Color(1, 1, 1), 3, 2.0)
			if bool(p["explode"]):
				_nova(pos, 3.2, float(p["dmg"]) * 0.7)
			pn.queue_free()
			projectiles.remove_at(i)
			continue
		if fp:
			var hit_r := 1.0 + 0.2 * float(p["size"])
			var consumed := false
			for e: Dictionary in enemies:
				var en2: Node3D = e["node"]
				if not is_instance_valid(en2) or float(e["spawn_t"]) > 0.0:
					continue
				var eid := en2.get_instance_id()
				if (p["hits"] as Array).has(eid):
					continue
				if pos.distance_to(en2.global_position) < hit_r:
					_hit_enemy(e, float(p["dmg"]), vel, 6.5)
					if bool(p["explode"]):
						_nova(pos, 3.2, float(p["dmg"]) * 0.7)
					(p["hits"] as Array).append(eid)
					if int(p["pierce"]) > 0:
						p["pierce"] = int(p["pierce"]) - 1
					else:
						consumed = true
					break
			if consumed:
				pn.queue_free()
				projectiles.remove_at(i)
		elif pos.distance_to(player.global_position) < 1.05:
			_damage_player(int(p["dmg"]))
			pn.queue_free()
			projectiles.remove_at(i)

# ───────────────────────── ИГРОК ─────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if state == GameState.PLAYING:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			_new_run()
			return
		if state == GameState.SUCCUBUS_SCREEN:
			_handle_succubus_key(event.keycode)
			return
		if state == GameState.BLESSING_PICK:
			if event.keycode == KEY_1 or event.keycode == KEY_KP_1:
				_apply_blessing(0)
			elif event.keycode == KEY_2 or event.keycode == KEY_KP_2:
				_apply_blessing(1)
			return
		if state == GameState.PLAYING:
			if event.keycode == KEY_1 or event.keycode == KEY_KP_1:
				if owned_weapons.size() > 0:
					active_weapon = 0
			elif event.keycode == KEY_2 or event.keycode == KEY_KP_2:
				if owned_weapons.size() > 1:
					active_weapon = 1
			elif event.keycode == KEY_3 or event.keycode == KEY_KP_3:
				if owned_weapons.size() > 2:
					active_weapon = 2
			elif event.keycode == KEY_H or event.keycode == KEY_Q:
				_use_potion()
			elif event.keycode == KEY_F:
				_try_interact_door()
			elif event.keycode == KEY_E:
				_try_interact()
			elif event.keycode == KEY_SHIFT:
				_dash()

	if state != GameState.PLAYING:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		head.rotate_x(-event.relative.y * MOUSE_SENSITIVITY)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-75), deg_to_rad(75))

	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_attack()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and owned_weapons.size() > 1:
			active_weapon = (active_weapon - 1 + owned_weapons.size()) % owned_weapons.size()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and owned_weapons.size() > 1:
			active_weapon = (active_weapon + 1) % owned_weapons.size()

func _use_potion() -> void:
	if potions <= 0 or player_hp >= max_hp_current:
		return
	potions -= 1
	player_hp = mini(max_hp_current, player_hp + 3)
	_burst(player.global_position, Color(0.3, 1.0, 0.5), 10, 3.0)

func _dash() -> void:
	if dash_cd > 0.0 or dash_timer > 0.0 or stamina < DASH_COST:
		return
	stamina -= DASH_COST
	dash_timer = DASH_DURATION
	dash_cd = DASH_COOLDOWN
	if dash_nova:
		_nova(player.global_position, 4.5, 4.0 * dmg_mult)

func _attack() -> void:
	if attack_cd > 0.0:
		return
	var wid: String = owned_weapons[active_weapon]
	var w: Dictionary = weapons[wid]
	var look: Vector3 = -cam.global_transform.basis.z

	if str(w["type"]) == "melee":
		attack_cd = float(w["cd"]) / rate_mult
		vm_kick = 1.0
		var reach: float = float(w["range"])
		var base: float = (float(w["dmg"]) + weapon_bonus_dmg) * dmg_mult
		var push: float = float(w["push"])
		var flat := Vector3(look.x, 0.0, look.z).normalized()
		_burst(player.global_position + flat * 2.2 + Vector3(0, 0.6, 0), w["color"], 6, 3.0)
		for e: Dictionary in enemies:
			var enode: Node3D = e["node"]
			if not is_instance_valid(enode):
				continue
			var to_e: Vector3 = enode.global_position - player.global_position
			to_e.y = 0.0
			if to_e.length() <= reach and to_e.normalized().dot(flat) >= 0.2:
				_hit_enemy(e, base, flat, push)
		for p: Dictionary in projectiles:
			if bool(p["from_player"]):
				continue
			var pn: Sprite3D = p["node"]
			if not is_instance_valid(pn):
				continue
			var tp := pn.global_position - player.global_position
			tp.y = 0.0
			if tp.length() <= reach + 0.8 and tp.normalized().dot(flat) > 0.0:
				p["from_player"] = true
				p["vel"] = flat * 24.0
				p["dmg"] = 3.0 * dmg_mult
				p["life"] = 2.0
				pn.modulate = Color(0.9, 1.0, 1.0)
				_burst(pn.global_position, Color(0.9, 1.0, 1.0), 5)
				_popup(pn.global_position, "ПАРИРОВАНО", Color(0.6, 1.0, 1.0))
		return

	var cost: float = float(w["mana"])
	if mana < cost:
		return
	mana -= cost
	attack_cd = float(w["cd"]) / rate_mult
	vm_kick = 0.6
	var dir := look.normalized()
	var start: Vector3 = cam.global_position + dir * 0.7
	var pellets: int = int(w["pellets"]) + extra_pellets
	var spread: float = float(w["spread"])
	if spread == 0.0 and pellets > 1:
		spread = 6.0 * float(pellets - 1)
	var spd: float = float(w["speed"])
	var dmg: float = (float(w["dmg"]) + weapon_bonus_dmg) * dmg_mult
	var col: Color = w["color"]
	for i in range(pellets):
		var d := dir
		if pellets > 1 and spread > 0.0:
			var frac: float = (float(i) / float(pellets - 1)) * 2.0 - 1.0
			d = d.rotated(Vector3.UP, deg_to_rad(frac * spread * 0.5))
		_spawn_proj(start, d, spd, true, dmg, col, size_mult)

func _open_blessing() -> void:
	state = GameState.BLESSING_PICK
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var pool: Array[Dictionary] = blessing_pool.duplicate()
	pool.shuffle()
	blessing_choices = [pool[0], pool[1]]

func _apply_blessing(idx: int) -> void:
	if idx < 0 or idx >= blessing_choices.size():
		return
	var bid: String = str(blessing_choices[idx]["id"])
	match bid:
		"dmg": weapon_bonus_dmg += 1
		"hp":
			max_hp_current += 2
			player_hp = max_hp_current
		"regen": regen_mult += 0.35
		"potion":
			potions += 1
			mana = minf(max_mana, mana + 35.0)
		"shield":
			shield_max += 1
			shield = shield_max
		"speed": speed_mult += 0.10
	floor_level += 1
	state = GameState.PLAYING
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_gen_and_build_floor()
	_say("ЭТАЖ %d" % floor_level, 2.5)

func _update_viewmodel(delta: float, walk: float) -> void:
	var wid: String = owned_weapons[active_weapon]
	if wid != vm_id:
		vm_id = wid
		var bm := BoxMesh.new()
		match wid:
			"blade": bm.size = Vector3(0.06, 0.06, 0.95)
			"wand": bm.size = Vector3(0.09, 0.09, 0.7)
			_: bm.size = Vector3(0.22, 0.14, 0.5)
		vm.mesh = bm
		var mat := StandardMaterial3D.new()
		var c: Color = weapons[wid]["color"]
		mat.albedo_color = c
		mat.emission_enabled = true
		mat.emission = c
		mat.emission_energy_multiplier = 0.6
		vm.material_override = mat
	vm_kick = maxf(0.0, vm_kick - delta * 2.4)
	vm.position = Vector3(0.42, -0.38 + sin(_t * 9.0) * 0.015 * walk, -0.8 + vm_kick * 0.4)
	vm.rotation = Vector3(vm_kick * 0.8, 0.0, -0.1 + (vm_kick * 1.2 if wid == "blade" else 0.0))

func _update_orbs(delta: float) -> void:
	while orb_nodes.size() < orbs:
		var sp := _make_billboard_sprite("orb", Color(0.4, 0.9, 1.0), 0.05, 12)
		add_child(sp)
		orb_nodes.append(sp)
	while orb_nodes.size() > orbs:
		var o: Sprite3D = orb_nodes.pop_back()
		o.queue_free()
	orb_ang += delta * 3.2
	for i in range(orb_nodes.size()):
		var a := orb_ang + TAU * float(i) / float(orb_nodes.size())
		var o2 := orb_nodes[i]
		o2.global_position = player.global_position + Vector3(cos(a) * 2.1, 0.1, sin(a) * 2.1)
		for e: Dictionary in enemies:
			var en: Node3D = e["node"]
			if is_instance_valid(en) and float(e["orb_cd"]) <= 0.0 and o2.global_position.distance_to(en.global_position) < 1.2:
				e["orb_cd"] = 0.4
				_hit_enemy(e, 2.0 * dmg_mult, en.global_position - player.global_position, 5.0)

func _update_boost_pads() -> void:
	for bp: Dictionary in boost_pads:
		var bpos: Vector3 = bp["pos"]
		if Vector2(player.global_position.x - bpos.x, player.global_position.z - bpos.z).length() < 1.5:
			extra_vel = (bp["dir"] as Vector3) * 14.0

func _update_secrets() -> void:
	for s: Dictionary in secrets:
		if bool(s["found"]):
			continue
		var spos: Vector3 = s["pos"]
		if Vector2(player.global_position.x - spos.x, player.global_position.z - spos.z).length() < 1.65:
			s["found"] = true
			var sc: Vector2i = s.get("room", cur_room)
			if rooms.has(sc):
				(rooms[sc] as Dictionary)["secret_taken"] = true
			secrets_found += 1
			score += 150
			match str(s["reward"]):
				"potion": potions += 1
				"heart": player_hp = mini(max_hp_current, player_hp + 3)
				_:
					mana = minf(max_mana, mana + 35.0)
					stamina = minf(MAX_STAMINA, stamina + 35.0)
			_say("Секрет найден!", 1.5)
			var sp: Sprite3D = s["sprite"]
			if is_instance_valid(sp):
				sp.modulate = Color(0.25, 1.0, 0.6)

func _physics_process(delta: float) -> void:
	_t += delta
	door_toggle_cd = maxf(0.0, door_toggle_cd - delta)
	interact_cd = maxf(0.0, interact_cd - delta)
	banner_t = maxf(0.0, banner_t - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta * 1.5)
	pick_flash = maxf(0.0, pick_flash - delta * 1.5)
	shake = maxf(0.0, shake - delta * 1.8)
	cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.25
	cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.25
	for i in range(torch_lights.size()):
		if is_instance_valid(torch_lights[i]):
			torch_lights[i].light_energy = 1.95 + sin(_t * 11.0 + float(i) * 1.7) * 0.3
	_update_fx(delta)

	if state == GameState.SUCCUBUS_SCREEN:
		if dialogue_chars < float(dialogue_full_text.length()):
			dialogue_chars = minf(float(dialogue_full_text.length()), dialogue_chars + delta * 44.0)
		_update_hud()
		return

	if state != GameState.PLAYING:
		_update_hud()
		return

	mana = minf(max_mana, mana + MANA_REGEN * regen_mult * delta)
	stamina = minf(MAX_STAMINA, stamina + STAMINA_REGEN * regen_mult * delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	attack_cd = maxf(0.0, attack_cd - delta)
	iframes = maxf(0.0, iframes - delta)

	var move_in := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	)
	var fwd: Vector3 = -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right: Vector3 = player.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var wish: Vector3 = fwd * (-move_in.y) + right * move_in.x
	if wish.length() > 1.0:
		wish = wish.normalized()

	var spd: float = MOVE_SPEED * speed_mult
	if dash_timer > 0.0:
		dash_timer = maxf(0.0, dash_timer - delta)
		spd = DASH_SPEED
		if wish.length_squared() < 0.01:
			wish = fwd
	cam.fov = lerpf(cam.fov, 84.0 + (12.0 if dash_timer > 0.0 else 0.0), delta * 12.0)

	extra_vel = extra_vel.move_toward(Vector3.ZERO, 24.0 * delta)
	player.velocity = wish * spd + extra_vel
	player.move_and_slide()
	var cp := _confine(player.global_position, 0.42)
	player.global_position = Vector3(cp.x, 1.0, cp.z)

	var now_room := _room_at_world(player.global_position)
	if now_room != cur_room and rooms.has(now_room):
		_activate_room(now_room)

	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_attack()

	_update_viewmodel(delta, wish.length())
	_update_traps(delta)
	_update_boost_pads()
	_update_secrets()
	_update_pickups()
	_update_projectiles(delta)
	_update_enemies(delta)
	_update_orbs(delta)

	if is_instance_valid(portal_node):
		if Vector2(player.global_position.x - portal_node.global_position.x, player.global_position.z - portal_node.global_position.z).length() < 1.8:
			if floor_level >= BOSS_FLOOR:
				score += 2000
				_enter_succubus_screen(true)
			else:
				_open_blessing()
			return

	_update_hud()

# ───────────────────────── HUD И ПРИВАЛ ─────────────────────────

func _update_hud() -> void:
	var vp := get_viewport().get_visible_rect().size
	hp_bar.max_value = max_hp_current
	hp_bar.value = player_hp
	mana_bar.max_value = max_mana
	mana_bar.value = mana
	stam_bar.value = stamina
	banner.position = Vector2(vp.x * 0.5 - 450.0, 90.0)
	banner.text = banner_text
	banner.visible = banner_t > 0.0
	center_label.position = Vector2(vp.x * 0.5 - 470.0, 120.0)
	center_label.visible = state == GameState.BLESSING_PICK

	var is_vn := state == GameState.SUCCUBUS_SCREEN
	vn_speaker_label.visible = is_vn
	vn_body_label.visible = is_vn
	vn_choices_label.visible = is_vn

	var names: Array[String] = []
	for id: String in owned_items:
		names.append(String(ITEMS[id][0]))
	items_label.text = "\n".join(names)
	items_label.position = Vector2(20.0, vp.y - 40.0 - 22.0 * float(names.size()))
	items_label.visible = not is_vn

	if is_vn:
		var sid := str(active_succubus.get("id", "lilith"))
		var aff := int(affection_by_id.get(sid, 0))
		var sname: String = str(active_succubus.get("name", "Суккуба"))
		var stitle: String = str(active_succubus.get("title", ""))
		var tag := "ПОБЕДА · " if last_was_victory else "ПРИВАЛ · "
		vn_speaker_label.position = Vector2(64.0, vp.y - 285.0)
		vn_speaker_label.text = "%s%s — %s  [Близость: %d · %s]" % [tag, sname, stitle, aff, _affection_mood(aff)]
		vn_body_label.position = Vector2(64.0, vp.y - 252.0)
		vn_body_label.size = Vector2(vp.x - 128.0, 72.0)
		vn_body_label.text = dialogue_full_text.substr(0, int(dialogue_chars))

		var lines: Array[String] = []
		if pact_menu_open:
			var pacts: Array = active_succubus.get("pacts", [])
			for i in range(pacts.size()):
				lines.append("[%d] %s" % [i + 1, str((pacts[i] as Dictionary).get("label", ""))])
			lines.append("[4] Вернуться к разговору   |   [R] — быстрый рестарт")
		elif not active_question.is_empty():
			var req_lbl := str(active_question.get("req_label", ""))
			if req_lbl != "":
				lines.append("(Открыто благодаря условию: %s)" % req_lbl)
			var opts: Array = active_question.get("opts", [])
			for i in range(opts.size()):
				var o: Dictionary = opts[i]
				lines.append("[%d] (%s) %s" % [i + 1, str(o.get("tag", "")), str(o.get("text", ""))])
			lines.append("[4] Перейти к выбору пакта и новому спуску   |   [Space] — допечатать   |   [R] — рестарт")
		else:
			lines.append("[1-3] Помолчать у огня (все открытые темы этого привала пройдены)")
			lines.append("[4] Выбрать пакт и уйти в новый спуск   |   [R] — быстрый рестарт")

		vn_choices_label.position = Vector2(64.0, vp.y - 172.0)
		vn_choices_label.size = Vector2(vp.x - 128.0, 156.0)
		vn_choices_label.text = "\n".join(lines)
	elif state == GameState.BLESSING_PICK:
		center_label.text = "ЭТАЖ %d ПРОЙДЕН!\nВыбери улучшение:\n[1] %s\n[2] %s" % [floor_level, blessing_choices[0]["text"], blessing_choices[1]["text"]]
	else:
		center_label.text = ""

	if state == GameState.PLAYING:
		var wname: String = str(weapons[owned_weapons[active_weapon]]["name"])
		hud_label.text = "Этаж %d | Счёт %d | Рекорд %d\nHP %d/%d | Мана %d | Стамина %d | Зелья [H] %d | Ключи %d | Щит %d\nОружие (%d/%d): %s | Убито: %d | Секретов: %d | Сундуков: %d" % [
			floor_level, score, best_score, player_hp, max_hp_current, int(mana), int(stamina), potions, keys_held, shield, owned_weapons.size(), all_weapon_order.size(), wname, kills, secrets_found, chests_opened]
		var goal := "Зачисть комнату и осмотри углы — двери откроются"
		if bool((rooms[cur_room] as Dictionary)["cleared"]):
			goal = "Золотая дверь — сокровищница (нужен ключ). Красная комната — босс"
		info_label.text = "%s\nЛКМ — атака | E — сундук/дверь | F — дверь | 1-3 — оружие | Shift — рывок | H — зелье | R — рестарт" % goal
	else:
		hud_label.text = ""
		info_label.text = ""
	overlay.queue_redraw()

func _draw_overlay() -> void:
	var s := overlay.size
	var c := s * 0.5
	var wc := Color(1, 1, 1, 0.85)
	overlay.draw_line(c + Vector2(-9, 0), c + Vector2(-3, 0), wc, 2.0)
	overlay.draw_line(c + Vector2(9, 0), c + Vector2(3, 0), wc, 2.0)
	overlay.draw_line(c + Vector2(0, -9), c + Vector2(0, -3), wc, 2.0)
	overlay.draw_line(c + Vector2(0, 9), c + Vector2(0, 3), wc, 2.0)
	if hurt_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0, 0, hurt_flash * 0.35))
	if pick_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 0.6, 1.0, pick_flash * 0.3))

	if state == GameState.SUCCUBUS_SCREEN:
		var acc: Color = active_succubus.get("accent", Color(1.0, 0.4, 0.7))
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.02, 0.05, 0.88))
		var glow_r := 110.0 + sin(_t * 2.2) * 10.0
		overlay.draw_circle(Vector2(s.x * 0.38, s.y * 0.42), glow_r, Color(acc.r, acc.g, acc.b, 0.09))
		overlay.draw_circle(Vector2(s.x * 0.38, s.y * 0.42), glow_r * 0.55, Color(acc.r, acc.g, acc.b, 0.14))

		if portrait_tex != null:
			var psize := Vector2(152, 152)
			var ppos := Vector2(s.x - psize.x - 68.0, s.y * 0.13 + sin(_t * 1.8) * 3.0)
			overlay.draw_rect(Rect2(ppos - Vector2(8, 8), psize + Vector2(16, 16)), Color(0.08, 0.04, 0.08, 0.94))
			overlay.draw_rect(Rect2(ppos - Vector2(8, 8), psize + Vector2(16, 16)), acc, false, 2.0)
			overlay.draw_texture_rect(portrait_tex, Rect2(ppos, psize), false, acc)

		var box := Rect2(44.0, s.y - 300.0, s.x - 88.0, 270.0)
		overlay.draw_rect(box, Color(0.06, 0.03, 0.07, 0.94))
		overlay.draw_rect(box, acc, false, 2.0)
		return

	var origin := Vector2(s.x - 130.0, 100.0)
	for coord: Vector2i in rooms.keys():
		var r: Dictionary = rooms[coord]
		var seen := bool(r["visited"])
		if not seen:
			var adj := false
			for d: Vector2i in DIRS:
				if rooms.has(coord + d) and bool((rooms[coord + d] as Dictionary)["visited"]):
					adj = true
			if not adj:
				continue
		var col := Color(0.7, 0.7, 0.75) if seen else Color(0.3, 0.3, 0.35)
		match String(r["type"]):
			"boss": col = Color(0.9, 0.2, 0.25) if seen else Color(0.45, 0.1, 0.12)
			"treasure": col = Color(1.0, 0.8, 0.2) if seen else Color(0.5, 0.4, 0.1)
			"start": col = Color(0.4, 0.8, 0.5)
		var p := origin + Vector2(coord) * 18.0
		overlay.draw_rect(Rect2(p, Vector2(15, 15)), col)
		if coord == cur_room:
			overlay.draw_rect(Rect2(p - Vector2(2, 2), Vector2(19, 19)), Color.WHITE, false, 2.0)

	for e: Dictionary in enemies:
		if bool(e["is_boss"]):
			var ratio := clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
			var bw := 420.0
			var bp := Vector2(c.x - bw * 0.5, s.y - 50.0)
			overlay.draw_rect(Rect2(bp, Vector2(bw, 14)), Color(0, 0, 0, 0.6))
			overlay.draw_rect(Rect2(bp, Vector2(bw * ratio, 14)), Color(0.9, 0.15, 0.3))
