extends Node3D
# ТАВЕРНА «ПОСЛЕДНИЙ ОГОНЁК» — мирная сцена между забегами.
# Ходишь по залу (WASD + мышь), подходишь к торговцам (узлы со скриптом station.gd) и жмёшь E:
# покупаешь постоянные улучшения за золото. Дверь ведёт на карту мира.
# Расстановка мебели, света и торговцев — в самой сцене scenes/tavern.tscn (двигай узлы в редакторе).

const GameData = preload("res://scripts/data/game_data.gd")
const UiDraw = preload("res://scripts/common/ui_draw.gd")
const ACC := Color(1.0, 0.65, 0.3)

const BAR_TIPS := [
	"Говорят, сталактит сначала дрожит, а потом падает. Услышал треск — отойди.",
	"Пинок (V) — лучший друг героя. Особенно у края пропасти.",
	"Двери в глубинах любят засады. Слышишь шорох — открывай с мечом наготове.",
	"Треснувший пол долго не держит. Зато это короткий путь вниз... если выживешь.",
	"Долго топчешься на этаже — приходят охотники. Не задерживайся.",
	"Хрупкие стены прячут тайники. Бей по ним — там бывают алтари с реликвиями.",
	"Зелья неопознаны: каждый поход цвет значит другое. Пробуй, когда здоровья в запасе.",
	"Лес на севере кишит пауками. Возьми лук.",
	"Кто выйдет из Бездны живым, тому я налью бесплатно. Пока никто не выходил.",
	"Кузнец Борг точит клинки так, что они режут даже скуку."]

@onready var player: CharacterBody3D = $Player
@onready var overlay: Control = $UI/Overlay

var stations: Array[Node] = []
var near: Node = null
var mode := ""          # "" — ходим, "shop" — окно торговца, "talk" — бармен, "pause" — меню
var cur: Node = null
var items: Array = []
var ids: Array = []
var rects: Array[Rect2] = []
var msg := ""
var banner := ""
var banner_t := 0.0
var _t := 0.0

func _ready() -> void:
	_collect(self)
	overlay.draw.connect(_draw_ui)
	match Game.last_result:
		"win": banner = "С возвращением, победитель! Золото в кармане — потрать его с умом."
		"lose": banner = "Тебя вытащили из глубин едва живым. Отдохни у огня и подготовься получше."
		_: banner = "Таверна «Последний огонёк». Подходи к торговцам (E), дверь ведёт на карту мира."
	Game.last_result = ""
	banner_t = 6.0

func _collect(n: Node) -> void:
	for c in n.get_children():
		if c.has_method("is_station"):
			stations.append(c)
		_collect(c)

func _process(d: float) -> void:
	_t += d
	banner_t = maxf(0.0, banner_t - d)
	if mode == "":
		near = _find_near()
	overlay.queue_redraw()

func _find_near() -> Node:
	var best: Node = null
	var bs := -99.0
	var pp := player.global_position
	var look: Vector3 = player.look_dir()
	for s: Node in stations:
		var d: Vector3 = (s as Node3D).global_position - pp
		d.y = 0.0
		var dist := d.length()
		if dist > 2.8:
			continue
		var dt := look.dot(d.normalized()) if dist > 0.01 else 1.0
		if dt < 0.5 and dist > 1.3:
			continue
		var sc := dt - dist * 0.2
		if sc > bs:
			bs = sc
			best = s
	return best

func _open(s: Node) -> void:
	cur = s
	msg = ""
	var sid: String = s.shop_id
	match sid:
		"exit":
			Game.go(Game.SCENE_MAP)
			return
		"bar":
			mode = "talk"
			msg = BAR_TIPS[randi() % BAR_TIPS.size()]
			items = ["Ещё слух", "Уйти"]
			ids = ["more", "close"]
		_:
			mode = "shop"
			_fill_shop()
	player.enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _fill_shop() -> void:
	items = []
	ids = []
	var lst: Array = GameData.SHOPS[cur.shop_id][1] if GameData.SHOPS.has(cur.shop_id) else []
	for id: String in lst:
		var p: Array = GameData.PERKS[id]
		if Game.has_perk(id):
			items.append("✓ %s — %s" % [p[0], p[1]])
		else:
			items.append("%s — %s · %d зол." % [p[0], p[1], int(p[2])])
		ids.append(id)
	items.append("Уйти")
	ids.append("close")

func _close() -> void:
	mode = ""
	cur = null
	player.enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _pick(i: int) -> void:
	if i < 0 or i >= ids.size():
		return
	var id: String = ids[i]
	if id == "close":
		_close()
		return
	match mode:
		"shop":
			msg = Game.buy_perk(id)
			_fill_shop()
		"talk":
			msg = BAR_TIPS[randi() % BAR_TIPS.size()]
		"pause":
			match id:
				"map": Game.go(Game.SCENE_MAP)
				"menu": Game.go(Game.SCENE_MENU)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k := int((ev as InputEventKey).physical_keycode)
		if mode == "":
			if k == KEY_E and near != null:
				_open(near)
			elif k == KEY_ESCAPE:
				mode = "pause"
				items = ["Продолжить", "Выйти на карту мира", "Главное меню"]
				ids = ["close", "map", "menu"]
				msg = ""
				player.enabled = false
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			if k == KEY_ESCAPE or k == KEY_E:
				_close()
			elif k >= KEY_1 and k <= KEY_9:
				_pick(k - KEY_1)
	if mode != "" and ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		for i in rects.size():
			if rects[i].has_point(overlay.get_local_mouse_position()):
				_pick(i)
				return

func _draw_ui() -> void:
	var s := overlay.size
	var o := overlay
	UiDraw.txt(o, Vector2(s.x - 320, 14), "Золото: %d" % int(Game.sv["gold"]), 20, Color(1.0, 0.85, 0.3), 300.0, HORIZONTAL_ALIGNMENT_RIGHT)
	if mode == "":
		o.draw_circle(s * 0.5, 2.5, Color(1, 1, 1, 0.8))
		if near != null:
			var t: String = ("[E] " + ("Выйти на карту мира" if near.shop_id == "exit" else "Поговорить: " + near.display_name()))
			UiDraw.txt(o, Vector2(0, s.y * 0.6), t, 20, Color(1.0, 0.95, 0.75), s.x, HORIZONTAL_ALIGNMENT_CENTER)
		if banner_t > 0.0:
			UiDraw.txt(o, Vector2(s.x * 0.15, 40), banner, 20, Color(1, 1, 1, clampf(banner_t, 0.0, 1.0)), s.x * 0.7, HORIZONTAL_ALIGNMENT_CENTER)
		UiDraw.txt(o, Vector2(16, s.y - 30), "WASD — ходить · мышь — смотреть · E — говорить · Esc — меню", 14, Color(0.9, 0.85, 0.75, 0.7))
		return
	o.draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.01, 0.02, 0.55))
	var pw := minf(s.x - 80.0, 760.0)
	var px := (s.x - pw) * 0.5
	var top := s.y * 0.12
	var head := "МЕНЮ"
	var sub := ""
	if cur != null:
		head = cur.display_name()
		if mode == "shop":
			sub = "Постоянные улучшения: действуют в каждом походе. Цифра или клик — купить."
	UiDraw.panel(o, Rect2(px - 20, top - 20, pw + 40, s.y * 0.8), ACC)
	UiDraw.txt(o, Vector2(px, top), head, 30, ACC, pw, HORIZONTAL_ALIGNMENT_CENTER)
	var y := top + 48.0
	if sub != "":
		UiDraw.txt(o, Vector2(px, y), sub, 15, Color(0.85, 0.8, 0.75), pw, HORIZONTAL_ALIGNMENT_CENTER)
		y += 30.0
	if msg != "":
		UiDraw.txt(o, Vector2(px, y), ("«%s»" % msg) if mode == "talk" else msg, 18, Color(1.0, 0.95, 0.8), pw, HORIZONTAL_ALIGNMENT_CENTER)
		y += 60.0 if mode == "talk" else 32.0
	rects = UiDraw.menu(o, items, px, y, pw, minf(50.0, (s.y * 0.9 - y) / maxf(1.0, float(items.size()))), ACC)
