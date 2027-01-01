extends "res://scripts/dungeon/13b_voxel_sprites.gd"
# ГЛУБИНЫ · подземелье · ОПОВЕЩЕНИЯ: плашка «в бестиарии новое» и точка на вкладке меню
# Цепочка файлов: 01_data → … → 13_hud → 13b_voxel_sprites → 13b2_news → 13c_menu → dungeon.gd (каждый расширяет предыдущий).
#
# Сообщить о новом:  if not _news("foe_new", "album", имя, ключ, раздел): _log(...)
#   первое — поле с текстом в config/news.tres, второе — вкладка меню. false — оповещения выключены, пиши в журнал.
# Только точка на вкладке, без плашки (на экране уже есть своя надпись):  _news_mark("map")
# Плашки ждут, пока открыто окно или карта; открыли вкладку — её плашки и точка больше не нужны.

const NEWS_FILE := "res://config/news.tres"
const NEWS_CARD := "res://scenes/ui/news_card.tscn"
const NEWS_QUIET := ["creature_new", "foe_new", "foe_won", "foe_step"]   # у этих событий нет своего звука

var menu_new := {}     # вкладка → {keys: {ключ: true}, sub}: чего ещё не видели
var menu_fresh := {}   # вкладка → {ключ: true}: что пометить «новое», пока она открыта
var _news_list: Array = []   # плашки по порядку: {kind, tab, text, names, t, node}
var _news_box: VBoxContainer
var _news_at := ""     # какая вкладка открыта
var _news_tab := ""    # куда ведёт Tab
var _news_tab_t := 0.0
var _news_d: NewsDef
var _news_md := {}
var _news_hot_t := 0.0

func _newsd() -> NewsDef:
	if _news_d == null:
		_news_d = load(NEWS_FILE) as NewsDef
		if _news_d == null:
			_news_d = NewsDef.new()
	return _news_d

# что на вкладке новое, пока она открыта
func _news_fresh(tab: String) -> Dictionary:
	return menu_fresh.get(tab, {})

func _news_on() -> bool:
	return _newsd().enabled

# sub — раздел внутри вкладки (бестиарий: 0 существа, 1 враги; рецепты: котелок, поделки, наковальня), −1 — любой
func _news_mark(tab: String, key := "", sub := -1) -> void:
	if not _newsd().enabled or _news_at == tab:
		return
	if not menu_new.has(tab):
		menu_new[tab] = {"keys": {}, "sub": -1}
	menu_new[tab]["keys"][key] = true
	if sub >= 0:
		menu_new[tab]["sub"] = sub

func _news(kind: String, tab: String, name_ := "", key := "", sub := -1, text := "") -> bool:
	var d := _newsd()
	if not d.enabled:
		return false
	_news_mark(tab, key, sub)
	if text == "":
		text = String(d.get(kind))
	if text == "":
		return true
	for n: Dictionary in _news_list:
		if n["kind"] == kind:   # такая плашка ещё висит — дописываем в неё
			if name_ != "" and not (n["names"] as Array).has(name_):
				(n["names"] as Array).append(name_)
			n["t"] = minf(float(n["t"]), 0.3)
			_news_text(n)
			return true
	_news_list.append({"kind": kind, "tab": tab, "text": text, "names": [name_] if name_ != "" else [], "t": 0.0, "node": null})
	return true

# плашка картинками: первая → остальные; одна картинка — просто перед словом
func _news_pics(tab: String, pics: Array, text := "", key := "", sub := -1) -> void:
	if not _newsd().enabled:
		return
	_news_mark(tab, key, sub)
	_news_list.append({"kind": "pics", "tab": tab, "text": text, "names": [], "pics": pics, "t": 0.0, "node": null})

func _news_row(n: Dictionary) -> void:
	var row := (n["node"] as Node).get_node("Row")
	var all: Array = n["pics"]
	for i in all.size():
		var t := TextureRect.new()
		IconVox.put(t, all[i])
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(40, 40)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(t)
		row.move_child(t, i if i == 0 else i + 1)
		if i == 0 and all.size() > 1:
			var a := Label.new()
			a.text = "→"
			a.add_theme_font_size_override("font_size", 28)
			row.add_child(a)
			row.move_child(a, 1)
	var l := row.get_node("%Text") as Label
	l.visible = String(n["text"]) != ""
	l.custom_minimum_size.x = 0.0
	l.autowrap_mode = TextServer.AUTOWRAP_OFF

func _news_text(n: Dictionary) -> void:
	if n["node"] == null:
		return
	var d := _newsd()
	var all: Array = n["names"]
	var t := ", ".join(all.slice(0, d.names))
	if all.size() > d.names:
		t += " и ещё %d" % (all.size() - d.names)
	(n["node"] as Node).get_node("%Text").text = String(n["text"]).replace("{name}", t)
	(n["node"] as Node).get_node("%Key").visible = d.show_key and d.tab_opens and bool(call("_menu_has", n["tab"]))

func _news_tick(delta: float) -> void:
	_news_hot(delta)
	_news_tab_t = maxf(0.0, _news_tab_t - delta)
	var on := scr == "play" and not big_map
	if _news_box != null:
		_news_box.visible = on
	hud_ui.log_ceil = 0.0
	if not on or _news_list.is_empty():
		return
	var d := _newsd()
	if _news_box == null:
		_news_box = VBoxContainer.new()
		_news_box.name = "News"
		_news_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_news_box.add_theme_constant_override("separation", 6)
		hud_ui.add_child(_news_box)
	var seen := mini(_news_list.size(), d.most)
	_news_tab = _news_list[seen - 1]["tab"]   # самая свежая из видимых
	_news_tab_t = d.open_time
	for i in range(seen - 1, -1, -1):
		var n: Dictionary = _news_list[i]
		if n["node"] == null:
			n["node"] = (load(NEWS_CARD) as PackedScene).instantiate()
			_news_box.add_child(n["node"])
			_news_text(n)
			if n.has("pics"):
				_news_row(n)
			if d.sound != "" and NEWS_QUIET.has(n["kind"]):
				Audio.play(d.sound, null, d.sound_volume)
		n["t"] = float(n["t"]) + delta
		var left := d.show_time - float(n["t"])
		(n["node"] as Control).modulate.a = clampf(minf(float(n["t"]) / 0.3, left / 0.6), 0.0, 1.0)
		if left <= 0.0:
			(n["node"] as Node).queue_free()
			_news_list.remove_at(i)
	# место: под полосками героя или над правым нижним углом
	_news_box.reset_size()
	if d.place == 0:
		var bars := hud_ui.get_node("%Bars") as Control
		_news_box.position = Vector2(20.0, bars.position.y + bars.get_combined_minimum_size().y + 26.0 + 20.0 * float(stat_notes.size()))   # ниже строк «+6 к здоровью»
		if not _news_list.is_empty():
			hud_ui.log_ceil = _news_box.position.y + _news_box.size.y + 8.0   # журнал слева внизу до плашек не достаёт
	else:
		_news_box.position = hud_ui.size - _news_box.size - Vector2(20.0, 24.0)

# куда открыть меню по Tab: туда, о чём только что сказала плашка ("" — как обычно); только с галочкой tab_opens
func _news_goto() -> String:
	return _news_tab if _newsd().enabled and _newsd().tab_opens and _news_tab_t > 0.0 and menu_new.has(_news_tab) else ""

# сменилось окно: новое на открытой вкладке теперь увидено. Зовётся до того, как окно заполнится
func _news_look() -> void:
	var at := scr if ["inv", "cargo", "quests", "prog", "album", "craft", "notes"].has(scr) else ("map" if scr == "play" and big_map else "")
	if at == _news_at:
		return
	menu_fresh.erase(_news_at)
	_news_at = at
	if at == "" or not menu_new.has(at):
		return
	var sub := int(menu_new[at]["sub"])
	menu_fresh[at] = menu_new[at]["keys"]
	menu_new.erase(at)
	if sub >= 0:
		if at == "album" and album_ui != null:
			album_ui.set("tab", sub)
		elif at == "craft" and _craft_tabs().has(sub):
			_craft_tab = sub
	for i in range(_news_list.size() - 1, -1, -1):
		if _news_list[i]["tab"] == at:
			if _news_list[i]["node"] != null:
				(_news_list[i]["node"] as Node).queue_free()
			_news_list.remove_at(i)

func _news_hot(delta: float) -> void:
	_news_hot_t -= delta
	if _news_hot_t > 0.0 or not OS.has_feature("editor"):
		return
	_news_hot_t = 1.0
	for f: String in [NEWS_FILE, XP_FILE]:
		var md := FileWatch.time(f)
		if _news_md.has(f) and md != _news_md[f]:
			Game.reread(f)
		_news_md[f] = md
