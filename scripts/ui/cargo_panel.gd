extends Control
## ОКНО «ПОСЫЛКИ» (scenes/ui/cargo_panel.tscn), вкладка меню. Слева взятые посылки, справа — кому, куда, сколько идти, что заплатят, и карта.
## Само ничего не решает: что показать, собирает подземелье (13c_menu.gd).

signal picked(index: int)   # выбрали в списке — окну нужна страница (detail)
signal lead(index: int)     # «идти сюда сначала»
signal closed

var _sel := -1

func _ready() -> void:
	%List.item_selected.connect(_select)
	%Lead.pressed.connect(func() -> void: lead.emit(_sel))
	%Close.pressed.connect(func() -> void: closed.emit())

## names — строки списка; первая — та, к кому ведёт карта
func show_rows(names: Array, info: String, empty: String, icons: Array = []) -> void:
	%Info.text = info
	%List.clear()
	for i in names.size():
		var ic: Texture2D = icons[i] if i < icons.size() else null
		%List.add_item(names[i], ic)
		if ic != null:
			%List.texture_filter = IconVox.filter(ic)
	%Split.visible = not names.is_empty()
	%Empty.visible = names.is_empty()
	%Empty.text = empty
	if not names.is_empty():
		%List.select(0)
		_select(0)

func _select(i: int) -> void:
	_sel = i
	picked.emit(i)

## d — {title, rows: [[подпись, значение]…], map, can_lead, note}; map — как в карточке посылки (12g _card_map), пусто — без карты
func detail(d: Dictionary) -> void:
	%Title.text = String(d["title"])
	IconVox.put(%Pic, d.get("icon"))
	%Pic.visible = %Pic.texture != null
	for c in %Rows.get_children():
		%Rows.remove_child(c)
		c.queue_free()
	for r: Array in d["rows"]:
		var k := Label.new()
		k.theme_type_variation = &"SmallLabel"
		k.text = String(r[0])
		k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		%Rows.add_child(k)
		var v := Label.new()
		v.text = String(r[1])
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		%Rows.add_child(v)
	var m: Dictionary = d["map"]
	%WayMap.visible = not m.is_empty()
	if not m.is_empty():
		%WayMap.put(m)
	%Lead.visible = bool(d["can_lead"])
	%Note.text = String(d["note"])
	%Note.visible = %Note.text != ""
