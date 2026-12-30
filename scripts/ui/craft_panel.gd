extends Control
## ОКНО КОТЕЛКА, ПОДЕЛОК И НАКОВАЛЬНИ (scenes/ui/craft_panel.tscn). Слева рецепты, справа — из чего и что даст.
## Само ничего не решает: кнопки дают сигнал make, делает подземелье (12m2_craft.gd).

signal make(index: int, now: bool)   # now — сразу съесть
signal tab_changed(tab: int)
signal closed

const OK := Color(0.75, 1.0, 0.75)
const NO := Color(1.0, 0.72, 0.6)
var _rows: Array = []
var _sel := -1
var _look := false   # вкладка меню: только смотреть

func _ready() -> void:
	%Tabs.tab_changed.connect(func(t: int) -> void: tab_changed.emit(t))
	%List.item_selected.connect(_select)
	%List.item_activated.connect(func(i: int) -> void:
		if bool(_rows[i].get("can", false)) and not _look:
			make.emit(i, false))
	%Make.pressed.connect(func() -> void: make.emit(_sel, false))
	%Now.pressed.connect(func() -> void: make.emit(_sel, true))
	%Close.pressed.connect(func() -> void: closed.emit())

## rows — [{title, icon, desc, effect, can, now, do, gold, closed, needs: [{icon, name, have, need, where}]}]
func show_rows(tabs: Array, tab: int, rows: Array, info: String, keep_sel: bool) -> void:
	%Tabs.set_block_signals(true)
	%Tabs.clear_tabs()
	for t: String in tabs:
		%Tabs.add_tab(t)
	%Tabs.current_tab = tab
	%Tabs.set_block_signals(false)
	%Header.text = tabs[tab]
	%Tabs.visible = tabs.size() > 1
	%Header.visible = tabs.size() == 1
	_rows = rows
	%Info.text = info
	var old := _sel
	var at: float = %List.get_v_scroll_bar().value
	%List.clear()
	for r: Dictionary in rows:
		var i: int = %List.add_item(String(r["title"]), r.get("icon"))
		if r.get("icon") != null:
			%List.texture_filter = IconVox.filter(r["icon"])
		if not bool(r.get("can", false)):
			%List.set_item_custom_fg_color(i, Color(1, 1, 1, 0.3 if r.has("closed") else 0.55))
			%List.set_item_icon_modulate(i, Color(1, 1, 1, 0.5))
	if rows.is_empty():
		_sel = -1
		_select(-1)
		return
	_sel = clampi(old, 0, rows.size() - 1) if keep_sel and old >= 0 else 0
	%List.select(_sel)
	_select(_sel)
	if keep_sel:
		%List.get_v_scroll_bar().set_deferred("value", at)

## true — кнопок «сделать» нет: рецепты открыты из меню, а не у костра
func look_only(on: bool, menu := false) -> void:
	_look = on
	%Close.text = "Закрыть (Esc)" if menu else "Закрыть (E)"

func note(t: String) -> void:
	%Note.text = t

func _select(i: int) -> void:
	_sel = i
	for c in %Needs.get_children():
		%Needs.remove_child(c)
		c.queue_free()
	var r: Dictionary = _rows[i] if i >= 0 and i < _rows.size() else {}
	%Title.text = String(r.get("title", ""))
	%Desc.text = String(r.get("desc", ""))
	%Effect.text = String(r.get("effect", ""))
	for n: Dictionary in r.get("needs", []):
		%Needs.add_child(_need(n))
	var gold := int(r.get("gold", 0))
	if gold > 0:
		%Needs.add_child(_need({"icon": null, "name": "Кузнецу за работу: %d золота" % gold, "have": -1, "need": 0, "where": ""}))
	%Make.visible = not _look and not r.is_empty() and not r.has("closed")
	%Make.text = String(r.get("do", "Сделать"))
	%Make.disabled = not bool(r.get("can", false))
	%Now.visible = not _look and bool(r.get("now", false))
	%Now.disabled = %Make.disabled

func _need(n: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var ic := TextureRect.new()
	IconVox.put(ic, n["icon"])
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(40, 40)
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var l := Label.new()
	l.text = String(n["name"])
	v.add_child(l)
	if String(n["where"]) != "":
		var w := Label.new()
		w.theme_type_variation = &"SmallLabel"
		w.text = String(n["where"])
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.modulate.a = 0.7
		v.add_child(w)
	if int(n["have"]) >= 0:
		var c := Label.new()
		c.text = "%d из %d" % [int(n["have"]), int(n["need"])]
		c.modulate = OK if int(n["have"]) >= int(n["need"]) else NO
		h.add_child(c)
	return h
