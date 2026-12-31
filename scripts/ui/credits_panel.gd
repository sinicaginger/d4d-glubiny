extends Control
## Окно «Создатели» (scenes/ui/credits_panel.tscn). Тексты — config/credits.tres, вид — в сцене.
## Полные лицензии открываются второй кнопкой: они длинные и собираются только по нажатию.

signal closed

const FILE := "res://config/credits.tres"
var _full := false

func _def() -> CreditsDef:
	var d := load(FILE) as CreditsDef if ResourceLoader.exists(FILE) else null
	return d if d != null else CreditsDef.new()

func button_text() -> String:
	return _def().button

func _ready() -> void:
	%Back.pressed.connect(back)
	%Licenses.pressed.connect(func() -> void: _show(true))
	visibility_changed.connect(func() -> void:
		if visible:
			_show(false))

## «Назад»: из лицензий — к списку, из списка — в меню
func back() -> void:
	if _full:
		_show(false)
		return
	hide()
	closed.emit()

func _unhandled_input(ev: InputEvent) -> void:
	if is_visible_in_tree() and ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()

func _show(full: bool) -> void:
	_full = full
	var d := _def()
	%Header.text = d.licenses_button if full else d.title
	%Licenses.visible = not full
	%Licenses.text = d.licenses_button
	%Text.text = _licenses(d) if full else _join([d.people, d.used, d.thanks])
	%Text.scroll_to_line(0)
	_focus.call_deferred(%Back)

func _join(parts: Array) -> String:
	return "\n\n".join(parts.filter(func(s: String) -> bool: return s.strip_edges() != ""))

# в чужих текстах квадратные скобки — просто скобки
func _plain(t: String) -> String:
	return t.replace("[", "[lb]")

func _licenses(d: CreditsDef) -> String:
	var out := []
	if d.font_license.strip_edges() != "":
		out.append(_plain(d.font_license.strip_edges()))
	out.append(_plain(d.more_licenses.strip_edges()))
	if d.engine_license:
		out.append("[b]Godot Engine[/b]\nThis game uses Godot Engine, available under the following license:\n\n" + _plain(Engine.get_license_text().strip_edges()))
		var lib := PackedStringArray(["[b]Godot Engine: third-party components[/b]"])
		for c: Dictionary in Engine.get_copyright_info():
			lib.append("")
			lib.append("[b]%s[/b]" % _plain(String(c["name"])))
			for p: Dictionary in c["parts"]:
				for w: String in p["copyright"]:
					lib.append("© " + _plain(w))
				lib.append("License: " + _plain(String(p["license"])))
		out.append("\n".join(lib))
		var ls := Engine.get_license_info()
		for k: String in ls.keys():
			out.append("[b]%s[/b]\n%s" % [_plain(k), _plain(String(ls[k]).strip_edges())])
	return _join(out)

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
