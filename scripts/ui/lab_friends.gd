class_name LabFriends
extends RefCounted
## Пульт → «Мир» → «Существа» → «★ Кто идёт со мной»: отметить любых существ и врагов, и они сразу пойдут рядом, без ловли.
## Это проба (cr_trial в 12n2_friends.gd): дружба и свои друзья в сохранении не меняются.

const PAGE := "★ Кто идёт со мной"

static func fill(w: Control, rows: Control) -> void:
	var g: Node = w.g
	var ui: Control = w.ui
	var on: Array = g._fr_ids()
	if not g._crd().enabled:
		rows.add_child(ui._note("Существа сейчас выключены: отметь «Существа живут в мире» на странице «★ Что включено» и нажми «Записать»."))
	rows.add_child(ui._note("Появляются и уходят сразу, записывать не нужно. Сразу идут не больше %d. Дружба и твои друзья от этого не меняются, после перезапуска игры с тобой снова будут только они. Враги, которых победят пробные друзья, засчитаются как обычно." % g.FR_TRIAL_MAX))
	var n: Label = ui._label("", 15)
	rows.add_child(n)
	var h := HBoxContainer.new()
	rows.add_child(h)
	var mine: Button = ui._button("Вернуть моих друзей", func() -> void:
		g._fr_trial_end()
		w.fill())
	mine.tooltip_text = "Снять все пробные галочки: пойдут те, кто выбран в бестиарии"
	h.add_child(mine)
	h.add_child(ui._button("Никого", func() -> void:
		g._fr_trial([])
		w.fill()))
	var tell := func() -> void:
		var ids: Array = g._fr_ids()
		n.text = "Идут с тобой: %d из %d" % [ids.size(), g.FR_TRIAL_MAX] if g.cr_trial != null else "Идут твои друзья: %d" % ids.size()
		mine.disabled = g.cr_trial == null
	tell.call()
	for part: Array in [["Существа", _creatures()], ["Враги, которых можно приручить", _beasts()]]:
		rows.add_child(ui._label(part[0], 17))
		for id: String in part[1]:
			var d: CreatureDef = g._cr_def(id)
			if d == null:
				continue
			var c: CheckBox = ui._check(d.title, on.has(id), func(_v: bool) -> void: pass)
			c.toggled.connect(func(v: bool) -> void:
				if not g._fr_trial_set(id, v):
					c.set_pressed_no_signal(false)
					w._msg.text = "Сразу идут не больше %d. Сними с кого-нибудь галочку." % g.FR_TRIAL_MAX
				else:
					w._msg.text = ""
				tell.call())
			var vb := VBoxContainer.new()
			vb.add_theme_constant_override("separation", -4)
			rows.add_child(vb)
			vb.add_child(c)
			var t: String = g._cr_help_text(d, 0)
			if t != "":
				var l: Label = ui._label("       " + t, 12)
				l.modulate.a = 0.6
				l.clip_text = true
				l.mouse_filter = Control.MOUSE_FILTER_PASS
				l.tooltip_text = t
				vb.add_child(l)

static func _creatures() -> Array:
	return Game._list_res("res://config/creatures").map(func(p: String) -> String: return (load(p) as CreatureDef).id)

static func _beasts() -> Array:
	var out: Array = []
	for id: String in Game.enemy_defs:
		if (Game.enemy_defs[id] as EnemyDef).tameable:
			out.append("m:" + id)
	return out
