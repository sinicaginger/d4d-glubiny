extends Control
# РЕДАКТОР УРОВНЕЙ. Рисуешь клетками, сохраняешь в res://levels/*.txt и сразу играешь.
#   ЛКМ — рисовать выбранным, ПКМ — стереть (стена), Shift+ЛКМ (тянуть) — прямоугольник,
#   G — заливка области, Ctrl+Z — отменить, колесо — сменить кисть, Esc — в меню.
# Формат файла и все символы — в scripts/data/level_file.gd.
#   «+ В игру» — добавляет уровень в локацию target_location (res://config/locations/<id>.tres → levels).
#   «→ Сцена» — сохраняет уровень ещё и как сцену levels/<имя>.tscn: дальше её можно править в редакторе Godot (GridMap).

const LevelFile = preload("res://scripts/data/level_file.gd")
const UiDraw = preload("res://scripts/common/ui_draw.gd")
const W := 64
const H := 64
const ACC := Color(0.55, 0.8, 1.0)

var lv: Dictionary = {}
var grid: Array = []        # массив строк длиной W
var path := "res://levels/my_level.txt"
var brush := "."
var undo: Array = []
var msg := ""
var msg_t := 0.0
var cs := 9.0
var origin := Vector2(8, 46)
var painting := 0            # 1 — рисуем, 2 — стираем
var rect_start := Vector2i(-1, -1)
var hover_cell := Vector2i(-1, -1)
var buttons: Array = []      # [Rect2, id]
var open_list: Array = []    # файлы для «Открыть»
@export var target_location := "tower"   ## куда «+ В игру» добавляет уровень
var name_edit: LineEdit
var path_edit: LineEdit

func _ready() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # окно автора: всегда по-русски
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Название уровня"
	name_edit.text_changed.connect(func(t: String) -> void: lv["name"] = t)
	add_child(name_edit)
	path_edit = LineEdit.new()
	path_edit.text_changed.connect(func(t: String) -> void: path = t)
	add_child(path_edit)
	if Game.has_meta("edit_path"):
		path = String(Game.get_meta("edit_path"))
	if FileAccess.file_exists(path):
		_load(path)
	else:
		_new()

func _new() -> void:
	lv = LevelFile.empty_level()
	_from_rows(lv["rows"])
	undo.clear()
	_sync_fields()
	_say("Новый уровень. Нарисуй пол, поставь старт (P) и выход (X).")

func _from_rows(rows: Array) -> void:
	grid.clear()
	for y in H:
		var r: String = rows[y] if y < rows.size() else ""
		r = r.substr(0, W)
		while r.length() < W:
			r += "#"
		grid.append(r)

func _sync_fields() -> void:
	name_edit.text = String(lv.get("name", ""))
	path_edit.text = path

func _load(p: String) -> void:
	var l := LevelFile.load_level(p)
	if l.is_empty():
		_say("Не удалось открыть " + p)
		return
	lv = l
	path = p
	_from_rows(lv["rows"])
	undo.clear()
	_sync_fields()
	_say("Открыт " + p)

func _rows_to_save() -> Array:
	var maxx := 1
	var maxy := 1
	for y in H:
		for x in W:
			if grid[y][x] != "#":
				maxx = maxi(maxx, x)
				maxy = maxi(maxy, y)
	var out: Array = []
	for y in range(mini(H, maxy + 2)):
		out.append(String(grid[y]).substr(0, mini(W, maxx + 2)))
	return out

func _save() -> bool:
	lv["rows"] = _rows_to_save()
	var p := path
	if not p.ends_with(".txt"):
		p += ".txt"
	if not LevelFile.save_level(p, lv):
		var alt := "user://levels/" + p.get_file()
		if LevelFile.save_level(alt, lv):
			p = alt
		else:
			_say("Не удалось сохранить " + p)
			return false
	path = p
	path_edit.text = p
	Game.set_meta("edit_path", p)
	_say("Сохранено: " + p)
	return true

func _check() -> String:
	var has_p := false
	var has_x := false
	for r in grid:
		has_p = has_p or String(r).contains("P")
		has_x = has_x or String(r).contains("X") or String(r).contains("Z")
	if not has_p:
		return "Нет старта игрока (P) — герой появится в первой свободной клетке."
	if not has_x:
		return "Нет выхода (X) или босса (Z) — уровень нельзя будет пройти."
	return ""

func _play() -> void:
	if not _save():
		return
	Game.start_run({"id": "editor_test", "name": String(lv.get("name", "Свой уровень")), "biome": String(lv.get("biome", "crypt")),
		"floors": 1, "tier": 0, "levels": [path], "return": Game.SCENE_EDITOR}, Game.run_cls)

# добавить уровень в локацию из game_config (по умолчанию «Башня мастера»)
func _add_to_game() -> void:
	if not _save():
		return
	for l in Game.locations():
		if l.id == target_location:
			if not l.levels.has(path):
				l.levels.append(path)
			var e := ResourceSaver.save(l)
			if e == OK:
				_say("Уровень добавлен в «%s» (этажей: %d). Выбери это место у двери таверны." % [l.title, l.levels.size()])
			else:
				_say("Добавлено до перезапуска (не удалось записать %s — запусти игру из редактора Godot)." % l.resource_path)
			return
	_say("Нет локации с id «%s» в game_config." % target_location)

# сохранить как сцену Godot (GridMap), чтобы дорабатывать в редакторе
func _export_scene() -> void:
	if not _save():
		return
	lv["rows"] = _rows_to_save()
	var root: Node = DungeonLevel.from_level_dict(lv)
	root.name = path.get_file().get_basename().to_pascal_case()
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	var out := path.get_basename() + ".tscn"
	if not out.begins_with("res://"):
		out = "res://levels/" + out.get_file()
	if ResourceSaver.save(ps, out) == OK:
		_say("Сцена сохранена: %s — открой её в Godot и рисуй дальше в GridMap." % out)
	else:
		_say("Не удалось сохранить сцену %s (нужен запуск из редактора Godot)." % out)

func _say(t: String) -> void:
	msg = t
	msg_t = 5.0

func _put(c: Vector2i, ch: String) -> void:
	if c.x <= 0 or c.y <= 0 or c.x >= W - 1 or c.y >= H - 1:
		return
	var r: String = grid[c.y]
	if r[c.x] == ch:
		return
	if ch == "P":
		for y in H:
			grid[y] = String(grid[y]).replace("P", ".")
		r = grid[c.y]
	grid[c.y] = r.substr(0, c.x) + ch + r.substr(c.x + 1)

func _push_undo() -> void:
	undo.append(grid.duplicate())
	if undo.size() > 60:
		undo.pop_front()

func _flood(c: Vector2i, ch: String) -> void:
	var from: String = grid[c.y][c.x]
	if from == ch:
		return
	var st: Array[Vector2i] = [c]
	var n := 0
	while not st.is_empty() and n < 5000:
		var p: Vector2i = st.pop_back()
		if p.x <= 0 or p.y <= 0 or p.x >= W - 1 or p.y >= H - 1 or grid[p.y][p.x] != from:
			continue
		_put(p, ch)
		n += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			st.append(p + d)

func _cell_at(mp: Vector2) -> Vector2i:
	var c := Vector2i(floori((mp.x - origin.x) / cs), floori((mp.y - origin.y) / cs))
	if c.x < 0 or c.y < 0 or c.x >= W or c.y >= H:
		return Vector2i(-1, -1)
	return c

func _process(d: float) -> void:
	msg_t = maxf(0.0, msg_t - d)
	cs = floorf(minf((size.y - origin.y - 8.0) / float(H), (size.x - 400.0) / float(W)))
	cs = maxf(cs, 5.0)
	var px := origin.x + cs * W + 16.0
	name_edit.position = Vector2(px + 90, 52)
	name_edit.size = Vector2(size.x - px - 100, 30)
	path_edit.position = Vector2(px + 90, 88)
	path_edit.size = Vector2(size.x - px - 100, 30)
	hover_cell = _cell_at(get_local_mouse_position())
	if painting != 0 and rect_start.x < 0 and hover_cell.x >= 0:
		_put(hover_cell, brush if painting == 1 else "#")
	queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var keys: Array = LevelFile.TILES.keys()
			var i := keys.find(brush)
			brush = keys[posmod(i + (1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), keys.size())]
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if not open_list.is_empty():
				for b in buttons:
					if (b[0] as Rect2).has_point(mb.position) and String(b[1]).begins_with("file:"):
						_load(String(b[1]).substr(5))
						open_list.clear()
						return
				open_list.clear()
				return
			for b in buttons:
				if (b[0] as Rect2).has_point(mb.position):
					_button(String(b[1]))
					return
		var c := _cell_at(mb.position)
		if mb.pressed and c.x >= 0:
			_push_undo()
			if mb.button_index == MOUSE_BUTTON_LEFT and Input.is_physical_key_pressed(KEY_SHIFT):
				rect_start = c
				painting = 1
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				painting = 1
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				painting = 2
		elif not mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
			if rect_start.x >= 0 and c.x >= 0:
				for y in range(mini(rect_start.y, c.y), maxi(rect_start.y, c.y) + 1):
					for x in range(mini(rect_start.x, c.x), maxi(rect_start.x, c.x) + 1):
						_put(Vector2i(x, y), brush)
			rect_start = Vector2i(-1, -1)
			painting = 0

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if name_edit.has_focus() or path_edit.has_focus():
			if (ev as InputEventKey).keycode == KEY_ENTER or (ev as InputEventKey).keycode == KEY_ESCAPE:
				name_edit.release_focus()
				path_edit.release_focus()
			return
		var k := (ev as InputEventKey).keycode
		if k == KEY_Z and (ev as InputEventKey).ctrl_pressed:
			if not undo.is_empty():
				grid = undo.pop_back()
		elif k == KEY_G and hover_cell.x >= 0:
			_push_undo()
			_flood(hover_cell, brush)
		elif k == KEY_S and (ev as InputEventKey).ctrl_pressed:
			_save()
		elif k == KEY_ESCAPE:
			Game.go(Game.SCENE_MENU)
		else:
			var u := (ev as InputEventKey).as_text_keycode()
			var ch := char((ev as InputEventKey).unicode) if (ev as InputEventKey).unicode > 0 else ""
			if ch != "" and LevelFile.TILES.has(ch):
				brush = ch
			elif u == "":
				pass

func _button(id: String) -> void:
	match id:
		"new":
			_push_undo()
			_new()
		"open":
			open_list = _list_files()
			if open_list.is_empty():
				_say("В res://levels/ и user://levels/ пока нет уровней.")
		"save": _save()
		"play": _play()
		"addgame": _add_to_game()
		"scene": _export_scene()
		"menu": Game.go(Game.SCENE_MENU)
		"biome":
			var bs: Array = Game.biomes.keys()
			lv["biome"] = bs[(bs.find(String(lv.get("biome", "crypt"))) + 1) % bs.size()]
		"ceil-":
			lv["ceiling"] = clampf(float(lv.get("ceiling", 3.6)) - 0.4, 2.4, 12.0)
		"ceil+":
			lv["ceiling"] = clampf(float(lv.get("ceiling", 3.6)) + 0.4, 2.4, 12.0)
		"hunters":
			lv["hunters"] = 0 if int(lv.get("hunters", 0)) != 0 else 1
		"decor":
			lv["decor"] = 0 if int(lv.get("decor", 0)) != 0 else 1
		_:
			if id.begins_with("brush:"):
				brush = id.substr(6)

func _list_files() -> Array:
	var out: Array = []
	for dir in ["res://levels/", "user://levels/"]:
		var d := DirAccess.open(dir)
		if d == null:
			continue
		for f in d.get_files():
			if f.ends_with(".txt"):
				out.append(dir + f)
	return out

func _btn(r: Rect2, label: String, id: String, on := false, col := ACC) -> void:
	buttons.append([r, id])
	var hov := r.has_point(get_local_mouse_position())
	draw_rect(r, Color(col.r * 0.35, col.g * 0.35, col.b * 0.35) if (hov or on) else Color(0.08, 0.07, 0.1))
	draw_rect(r, col if (hov or on) else col.darkened(0.5), false, 2.0)
	UiDraw.txt(self, r.position + Vector2(0, (r.size.y - 16.0) * 0.5 - 2.0), label, 14, Color.WHITE, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)

func _draw() -> void:
	buttons.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.06, 0.08))
	# панель кнопок
	var bx := 8.0
	for b in [["Новый", "new"], ["Открыть", "open"], ["Сохранить", "save"], ["▶ Играть", "play"], ["+ В игру", "addgame"], ["→ Сцена", "scene"], ["В меню", "menu"]]:
		_btn(Rect2(bx, 8, 98, 30), b[0], b[1], false, Color(0.5, 1.0, 0.6) if b[1] == "play" else ACC)
		bx += 103.0
	if msg_t > 0.0:
		UiDraw.txt(self, Vector2(bx + 10, 14), msg, 14, Color(1, 0.95, 0.7, clampf(msg_t, 0.0, 1.0)))
	# сетка
	var bc: Dictionary = Game.biome(String(lv.get("biome", "crypt")))
	draw_rect(Rect2(origin - Vector2(2, 2), Vector2(W, H) * cs + Vector2(4, 4)), Color(0.3, 0.3, 0.35))
	for y in H:
		var r: String = grid[y]
		for x in W:
			var ch := r[x]
			var p := origin + Vector2(x, y) * cs
			var t: Array = LevelFile.TILES.get(ch, ["?", Color.MAGENTA, ""])
			var grp: String = t[2]
			var col: Color = t[1]
			if ch == "#":
				col = (bc["wall"] as Color).darkened(0.55)
			elif ch == "." or ch == ",":
				col = (bc["floor"] as Color).lightened(0.15 if ch == "." else 0.0)
			elif ch == "~":
				col = bc["pit"]
			if grp == "Объекты" or grp == "Враги" or grp == "Ловушки":
				draw_rect(Rect2(p, Vector2(cs, cs)), (bc["floor"] as Color).lightened(0.15))
				draw_rect(Rect2(p + Vector2(1, 1), Vector2(cs - 2, cs - 2)), col)
				if cs >= 9:
					draw_string(ThemeDB.fallback_font, p + Vector2(1, cs - 1), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, int(cs) - 1, Color(0, 0, 0))
			else:
				draw_rect(Rect2(p, Vector2(cs, cs)), col)
	for i in range(0, W + 1, 8):
		draw_line(origin + Vector2(i * cs, 0), origin + Vector2(i * cs, H * cs), Color(1, 1, 1, 0.08))
		draw_line(origin + Vector2(0, i * cs), origin + Vector2(W * cs, i * cs), Color(1, 1, 1, 0.08))
	if hover_cell.x >= 0:
		draw_rect(Rect2(origin + Vector2(hover_cell) * cs, Vector2(cs, cs)), Color(1, 1, 1), false, 1.5)
		if rect_start.x >= 0:
			var a := Vector2(mini(rect_start.x, hover_cell.x), mini(rect_start.y, hover_cell.y))
			var b2 := Vector2(maxi(rect_start.x, hover_cell.x) + 1, maxi(rect_start.y, hover_cell.y) + 1)
			draw_rect(Rect2(origin + a * cs, (b2 - a) * cs), Color(1, 1, 0.5), false, 2.0)
	# правая панель
	var px := origin.x + cs * W + 16.0
	var pw := size.x - px - 10.0
	UiDraw.txt(self, Vector2(px, 56), "Название", 14, Color(0.8, 0.85, 0.9))
	UiDraw.txt(self, Vector2(px, 92), "Файл", 14, Color(0.8, 0.85, 0.9))
	var y := 128.0
	_btn(Rect2(px, y, pw, 26), "Биом: %s (клик — сменить)" % bc["name"], "biome")
	y += 30.0
	_btn(Rect2(px, y, 30, 26), "−", "ceil-")
	UiDraw.txt(self, Vector2(px + 34, y + 4), "Потолок %.1f м" % float(lv.get("ceiling", 3.6)), 14, Color.WHITE, 120.0, HORIZONTAL_ALIGNMENT_CENTER)
	_btn(Rect2(px + 158, y, 30, 26), "+", "ceil+")
	y += 30.0
	_btn(Rect2(px, y, pw * 0.5 - 3, 26), "Охотники: " + ("да" if int(lv.get("hunters", 0)) != 0 else "нет"), "hunters", int(lv.get("hunters", 0)) != 0)
	_btn(Rect2(px + pw * 0.5 + 3, y, pw * 0.5 - 3, 26), "Авто-декор: " + ("да" if int(lv.get("decor", 0)) != 0 else "нет"), "decor", int(lv.get("decor", 0)) != 0)
	y += 36.0
	# палитра
	var groups := ["Клетки", "Объекты", "Ловушки", "Враги"]
	var sw := 24.0
	var per := maxi(1, int(pw / (sw + 4.0)))
	for g in groups:
		UiDraw.txt(self, Vector2(px, y), g, 13, ACC)
		y += 18.0
		var i := 0
		for ch: String in LevelFile.TILES.keys():
			var t2: Array = LevelFile.TILES[ch]
			if t2[2] != g:
				continue
			var r2 := Rect2(px + float(i % per) * (sw + 4.0), y + float(i / per) * (sw + 4.0), sw, sw)
			buttons.append([r2, "brush:" + ch])
			draw_rect(r2, t2[1])
			draw_rect(r2, Color.WHITE if brush == ch else Color(0, 0, 0), false, 3.0 if brush == ch else 1.0)
			draw_string(ThemeDB.fallback_font, r2.position + Vector2(7, 18), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0, 0, 0) if (t2[1] as Color).get_luminance() > 0.4 else Color.WHITE)
			i += 1
		y += ceilf(float(i) / float(per)) * (sw + 4.0) + 4.0
	var bt: Array = LevelFile.TILES.get(brush, ["?"])
	UiDraw.txt(self, Vector2(px, y), "Кисть «%s»: %s" % [brush, bt[0]], 14, Color(1, 0.95, 0.7), pw)
	y += 40.0
	var hint := "ЛКМ — рисовать · ПКМ — стереть\nShift+тянуть — прямоугольник · G — заливка\nCtrl+Z — отменить · Ctrl+S — сохранить\nСимвол на клавиатуре или колесо — кисть"
	var warn := _check()
	if warn != "":
		hint = "⚠ " + warn + "\n" + hint
	UiDraw.txt(self, Vector2(px, y), hint, 12, Color(0.75, 0.78, 0.85), pw)
	if hover_cell.x >= 0:
		var hc: String = grid[hover_cell.y][hover_cell.x]
		UiDraw.txt(self, Vector2(px, size.y - 26), "Клетка %d,%d: %s" % [hover_cell.x, hover_cell.y, LevelFile.TILES.get(hc, ["?"])[0]], 13, Color(0.8, 0.8, 0.8), pw)
	# список файлов
	if not open_list.is_empty():
		var lr := Rect2(size.x * 0.25, 60, size.x * 0.5, 40.0 + 32.0 * open_list.size())
		UiDraw.panel(self, lr, ACC)
		UiDraw.txt(self, lr.position + Vector2(12, 8), "Открыть уровень (клик мимо — отмена)", 15, ACC)
		for i2 in open_list.size():
			_btn(Rect2(lr.position.x + 12, lr.position.y + 36 + 32.0 * i2, lr.size.x - 24, 28), String(open_list[i2]), "file:" + String(open_list[i2]))
