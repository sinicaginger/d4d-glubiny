extends Control
## ОКНО ЗАДАНИЙ (scenes/ui/quest_panel.tscn): доска, взятые, журнал. Слева список, справа подробности.
## Открывается у доски заданий / в таверне (можно брать и сдавать) и клавишей J в поле (только смотреть).
## Само ничего не решает: кнопки дают сигнал action, задания ведёт подземелье (12b_world.gd).

signal action(what: String, index: int)   # what: "take", "turn_in", "abandon"; index — в списке текущей вкладки
signal tab_changed(tab: int)
signal closed

const TABS := ["Доска", "Текущие", "Журнал"]
var _rows: Array = []
var _tab := 0
var _sel := -1

func _ready() -> void:
	for t: String in TABS:
		%Tabs.add_tab(t)
	%Tabs.tab_changed.connect(func(t: int) -> void:
		_tab = t
		tab_changed.emit(t))
	%List.item_selected.connect(_select)
	%Take.pressed.connect(func() -> void: action.emit("take", _at()))
	%TurnIn.pressed.connect(func() -> void: action.emit("turn_in", _at()))
	%Abandon.pressed.connect(func() -> void: action.emit("abandon", _at()))
	%Close.pressed.connect(func() -> void: closed.emit())

## tab — вкладка; rows — [{title, giver, desc, progress (0..1, <0 — без полосы), progress_text, reward,
## done, can_take, can_turn, can_abandon, kind, at (номер для action, если в списке есть и другое), story (сюжет: не сдать и не бросить)}]
## или {head} — подзаголовок в списке; info — строка внизу (золото, сколько взято)
func show_quests(tab: int, rows: Array, info: String, keep_sel := false) -> void:
	_tab = tab
	if %Tabs.current_tab != tab:
		%Tabs.set_block_signals(true)
		%Tabs.current_tab = tab
		%Tabs.set_block_signals(false)
	_rows = rows
	%Info.text = info
	var old := _sel
	%List.clear()
	for r: Dictionary in rows:
		if r.has("head"):
			var h: int = %List.add_item(String(r["head"]), null, false)
			%List.set_item_disabled(h, true)
			%List.set_item_custom_fg_color(h, Color(1.0, 0.88, 0.54))
			continue
		var mark := "✔ " if bool(r.get("done", false)) else ""
		var i: int = %List.add_item(mark + String(r.get("title", "")))
		if bool(r.get("done", false)):
			%List.set_item_custom_fg_color(i, Color(0.7, 1.0, 0.7))
	_sel = -1
	if not rows.is_empty():
		var s := clampi(old, 0, rows.size() - 1) if keep_sel and old >= 0 else 0
		while s < rows.size() - 1 and (rows[s] as Dictionary).has("head"):
			s += 1
		%List.select(s)
		_select(s)
	else:
		_show_empty()
	show()

## первая вкладка: «Доска» или имя жителя, у которого открыто окно
func set_tab0(title: String) -> void:
	%Tabs.set_tab_title(0, title)

# вкладка «Доска»/житель — только когда говоришь с жителем (по J её нет)
func set_tab0_shown(on: bool) -> void:
	%Tabs.set_block_signals(true)
	if %Tabs.current_tab == 0 and not on:
		%Tabs.current_tab = 1
	%Tabs.set_tab_hidden(0, not on)
	%Tabs.set_block_signals(false)

# номер выбранного среди заданий: строка сюжета и подзаголовки не в счёт
func _at() -> int:
	return int((_rows[_sel] as Dictionary).get("at", _sel)) if _sel >= 0 and _sel < _rows.size() else -1

func _show_empty() -> void:
	%Title.text = ""
	%Desc.text = ["Пока просить нечего. Загляни позже.", "Сейчас никто ни о чём не просит. Дела найдутся у жителей деревни.", "Здесь останется то, что уже сделано."][_tab]
	%Progress.visible = false
	%ProgressText.text = ""
	%Reward.text = ""
	%Take.visible = false
	%TurnIn.visible = false
	%Abandon.visible = false

func _select(i: int) -> void:
	_sel = i
	if i < 0 or i >= _rows.size():
		_show_empty()
		return
	var r: Dictionary = _rows[i]
	%Title.text = String(r.get("title", ""))
	var giver := String(r.get("giver", ""))
	var gt := String(r.get("giver_text", ("Просит деревня %s" % giver) if giver != "" else ""))
	%Desc.text = ("[i]%s[/i]\n\n" % gt if gt != "" else "") + String(r.get("desc", ""))
	var pr := float(r.get("progress", -1.0))
	%Progress.visible = pr >= 0.0
	%Progress.value = clampf(pr, 0.0, 1.0) * 100.0
	%ProgressText.text = String(r.get("progress_text", ""))
	%Reward.text = String(r.get("reward", ""))
	%Take.visible = bool(r.get("can_take", false)) or (_tab == 0)
	%Take.disabled = not bool(r.get("can_take", false))
	%TurnIn.visible = _tab == 1 and not r.has("story")
	%TurnIn.disabled = not bool(r.get("can_turn", false))
	%Abandon.visible = _tab == 1 and not r.has("story")
	%Abandon.disabled = not bool(r.get("can_abandon", false))
