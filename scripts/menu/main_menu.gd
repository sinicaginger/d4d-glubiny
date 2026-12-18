extends Control
# ГЛАВНОЕ МЕНЮ: играть (таверна), редактор уровней, справка, настройки, выход.

const PixelArt = preload("res://scripts/common/pixel_art.gd")
const UiDraw = preload("res://scripts/common/ui_draw.gd")
const ACC := Color(1.0, 0.62, 0.25)

var scr := "title"
var items: Array = []
var ids: Array = []
var rects: Array[Rect2] = []
var note := ""
var _t := 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_go_title()

func _process(d: float) -> void:
	_t += d
	queue_redraw()

func _go_title() -> void:
	scr = "title"
	items = ["Играть — в таверну «Последний огонёк»", "Редактор уровней", "Как играть", "Настройки", "Выход"]
	ids = ["play", "editor", "help", "settings", "quit"]

func _go_settings() -> void:
	scr = "settings"
	var sv := Game.sv
	items = ["Чувствительность мыши: %.1f  (клик — больше)" % float(sv.get("sens", 1.0)),
		"Поле зрения: %d°  (клик — шире)" % int(sv.get("fov", 78.0)),
		"Полный экран: %s" % ("да" if bool(sv.get("full", false)) else "нет"),
		"Сбросить весь прогресс", "Назад"]
	ids = ["sens", "fov", "full", "reset", "back"]

func _pick(i: int) -> void:
	if i < 0 or i >= ids.size():
		return
	var id: String = ids[i]
	var sv := Game.sv
	match scr:
		"title":
			match id:
				"play": Game.go(Game.SCENE_TAVERN)
				"editor": Game.go(Game.SCENE_EDITOR)
				"help":
					scr = "help"
					items = ["Назад"]
					ids = ["back"]
				"settings": _go_settings()
				"quit": get_tree().quit()
		"help":
			_go_title()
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
					scr = "reset"
					items = ["Да, всё удалить", "Нет, оставить"]
					ids = ["yes", "no"]
					return
				"back":
					Game.save_game()
					_go_title()
					return
			Game.apply_settings()
			Game.save_game()
			_go_settings()
		"reset":
			if id == "yes":
				Game.reset_progress()
				note = "Прогресс сброшен."
			_go_title()

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k := int((ev as InputEventKey).physical_keycode)
		if k >= KEY_1 and k <= KEY_9:
			_pick(k - KEY_1)
		elif k == KEY_ESCAPE and scr != "title":
			_go_title()
	if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		for i in rects.size():
			if rects[i].has_point(get_local_mouse_position()):
				_pick(i)
				return

func _draw() -> void:
	var s := size
	UiDraw.bg(self, s, ACC, _t)
	match scr:
		"title":
			UiDraw.txt(self, Vector2(0, s.y * 0.06), "ГЛУБИНЫ", 76, Color(1.0, 0.85, 0.6), s.x, HORIZONTAL_ALIGNMENT_CENTER)
			UiDraw.txt(self, Vector2(0, s.y * 0.06 + 92), "рогалик-данжн-кроулер  ·  таверна  ·  карта мира  ·  свои уровни", 20, Color(0.85, 0.75, 0.65), s.x, HORIZONTAL_ALIGNMENT_CENTER)
			var mobs := ["skeleton", "goblin", "ogre", "demon", "ghost", "spider", "rat"]
			var ps := minf(s.x / 12.0, 90.0)
			for i in mobs.size():
				var tx := PixelArt.tex(mobs[i])
				var sz := tx.get_size()
				var h := ps * sz.y / 16.0 * 0.7
				var w := h * sz.x / sz.y
				var x := s.x * 0.5 + (float(i) - 3.0) * (ps + 14.0) - w * 0.5
				var y := s.y * 0.42 - h + sin(_t * 2.0 + float(i) * 0.9) * 5.0
				draw_texture_rect(tx, Rect2(x, y, w, h), false)
			rects = UiDraw.menu(self, items, s.x * 0.5 - 240.0, s.y * 0.47, 480.0, 50.0, ACC)
			var sv := Game.sv
			UiDraw.txt(self, Vector2(0, s.y - 36), "Золото: %d  ·  Пройдено локаций: %d  ·  Забегов: %d  ·  Убито врагов: %d" % [int(sv.get("gold", 0)), (sv.get("cleared", {}) as Dictionary).size(), int(sv.get("runs", 0)), int(sv.get("kills", 0))], 16, Color(0.8, 0.7, 0.6), s.x, HORIZONTAL_ALIGNMENT_CENTER)
			if note != "":
				UiDraw.txt(self, Vector2(0, s.y * 0.43), note, 16, Color(1, 0.6, 0.5), s.x, HORIZONTAL_ALIGNMENT_CENTER)
		"settings", "reset":
			UiDraw.txt(self, Vector2(0, s.y * 0.12), "НАСТРОЙКИ" if scr == "settings" else "Удалить весь прогресс: золото, улучшения, пройденные локации?", 36, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
			rects = UiDraw.menu(self, items, s.x * 0.5 - 260.0, s.y * 0.28, 520.0, 52.0, Color(0.6, 0.7, 1.0))
		"help":
			var t := "КАК ИГРАТЬ\n\nТАВЕРНА. Здесь начинается каждый поход. Подходи к торговцам и покупай постоянные улучшения за золото из подземелий. Дверь таверны ведёт на карту мира.\n\nКАРТА МИРА. Кликни по локации: герой дойдёт до неё, выбери класс и спускайся. В локации несколько этажей, на последнем — босс. Победа открывает новые места.\n\nПОДЗЕМЕЛЬЕ. Бочки и сундуки с золотом, реликвии, зелья, торговцы. Сталактиты, обвалы, плиты с валунами, двери с засадами, пропасти. V — пинок: врагов можно сбрасывать в пропасти и лаву.\n\nРЕДАКТОР УРОВНЕЙ. Рисуй свои уровни клетками и сразу играй в них. Уровни из папки levels/ можно повесить на карту мира.\n\nУПРАВЛЕНИЕ. WASD · Shift бег · мышь обзор · ЛКМ удар · ПКМ/F щит · V пинок · E действие · Tab инвентарь · M карта · Esc пауза."
			UiDraw.txt(self, Vector2(s.x * 0.08, s.y * 0.05), t, 17, Color.WHITE, s.x * 0.84)
			rects = UiDraw.menu(self, items, s.x * 0.5 - 160.0, s.y - 80.0, 320.0, 52.0, Color(0.6, 0.7, 1.0))
