extends Control
## СУНДУК В СВОЁМ ДОМЕ (scenes/ui/home_chest.tscn): слева рюкзак, справа сундук, щелчок перекладывает.
## Само ничего не решает: сигналы take и put слушает подземелье (12x_home.gd).

signal take(slot: int)   # из сундука
signal put(slot: int)    # в сундук
signal closed

func _ready() -> void:
	%Bag.item_clicked.connect(func(i: int, _at: Vector2, b: int) -> void: _press(%Bag, i, b, put))
	%Chest.item_clicked.connect(func(i: int, _at: Vector2, b: int) -> void: _press(%Chest, i, b, take))
	%Close.pressed.connect(func() -> void: closed.emit())

func _press(l: ItemList, i: int, button: int, what: Signal) -> void:
	if button == MOUSE_BUTTON_LEFT and l.get_item_metadata(i) != null:
		what.emit.call_deferred(int(l.get_item_metadata(i)))

## строки: {title, n, icon, tip}, пустая ячейка — {}. hot — сколько первых ячеек рюкзака под рукой
func show_all(bag: Array, hot: int, chest: Array) -> void:
	_fill(%Bag, bag, hot, "Рюкзак пуст")
	_fill(%Chest, chest, 0, "Пока пусто")
	%BagN.text = "Рюкзак  ·  %d из %d" % [_count(bag), bag.size()]
	%ChestN.text = "Сундук  ·  %d из %d" % [_count(chest), chest.size()]

func note(t: String) -> void:
	%Note.text = t

func _count(a: Array) -> int:
	return a.filter(func(r: Dictionary) -> bool: return not r.is_empty()).size()

func _fill(l: ItemList, rows: Array, hot: int, none: String) -> void:
	var at := l.get_v_scroll_bar().value
	l.clear()
	for i in rows.size():
		var r: Dictionary = rows[i]
		if r.is_empty():
			continue
		var k := l.add_item(String(r["title"]) + (" ×%d" % int(r["n"]) if int(r["n"]) > 1 else ""), r["icon"])
		if r["icon"] != null:
			l.texture_filter = IconVox.filter(r["icon"])
		l.set_item_metadata(k, i)
		l.set_item_tooltip(k, String(r["tip"]))
		if i < hot:
			l.set_item_custom_fg_color(k, Color(1.0, 0.9, 0.68))
	if l.item_count == 0:
		l.set_item_disabled(l.add_item(none), true)
	l.get_v_scroll_bar().set_deferred("value", at)
