class_name LabSound
extends RefCounted
## Пульт → «Мир» → «Звук и музыка»: что играет сейчас, послушать любой звук и сделать его тише или громче.
## Список собирается сам: поля config/audio.tres и файлы в sounds/sfx, sounds/ambient, sounds/stock.

const FILE := "res://config/audio.tres"
# подписи звуков, у которых нет своего поля в audio.tres
const NAMES := {
	"step_grass": "Шаг: трава", "step_dirt": "Шаг: просёлок и тропа", "step_sand": "Шаг: песок", "step_snow": "Шаг: снег", "step_stone": "Шаг: камень и шоссе", "step_wastes": "Шаг: щебень в пустошах",
	"step_mire": "Шаг: топь", "step_wood": "Шаг: доски", "step_water": "Шаг: по воде", "step_gear": "Ремни и одежда на бегу",
	"loot_note": "Нота при подборе (выше с каждой вещью)", "loot_rare": "Выпала редкая вещь", "shield_surf": "Катание на щите", "tent": "Палатка", "night_tall": "Ночью: Долговязый", "night_listener": "Ночью: Слухач", "night_burrower": "Ночью: Подпесочник",
	"night_frostbride": "Ночью: Стужа", "enemy_alert_rat": "Заметила крыса", "enemy_alert_slime": "Заметил слизень", "enemy_alert_skeleton": "Заметил скелет", "enemy_alert_ghost": "Заметил призрак",
	"enemy_alert_wraith": "Заметил дух", "enemy_alert_necro": "Заметил усыпитель", "enemy_alert_watcher": "Заметил наблюдатель", "enemy_alert_guard": "Заметил охранник", "enemy_alert_iron_dog": "Заметил железный пёс",
	"cr_friend": "Существо подружилось", "cr_puhl": "Голос: Пухль", "cr_listouh": "Голос: Листоух", "cr_kaplyush": "Голос: Каплюш", "cr_kamnelob": "Голос: Камнелоб",
	"cr_mertsun": "Голос: Мерцун", "cr_gromushek": "Голос: Громушек", "cr_peschen": "Голос: Песчень", "cr_snezhen": "Голос: Снежень", "cr_ogonyok": "Голос: Огонёк", "cr_molnenok": "Голос: Молнёнок", "cr_fonarych": "Голос: Фонарыч", "friend_zap": "Друг бьёт током",
	"day": "Поле днём", "night": "Поле ночью", "village": "Деревня днём", "village_night": "Деревня ночью", "desert": "Пустыня", "snow": "Снега", "wastes": "Пустоши", "snow_night": "Снега ночью", "wastes_night": "Пустоши ночью", "mire": "Топь", "beach": "Берег",
	"cave": "Пещера", "captured": "Захваченная земля", "fire": "Костёр", "tower_hum": "Гул вышки", "surf": "Прибой", "lake": "Озеро", "pump": "Насос у нефти", "rain": "Дождь", "wind": "Ветер",
	"calls_day": "Голоса: птицы", "calls_night": "Голоса: сова", "calls_village": "Голоса: деревня", "calls_village_night": "Голоса: деревня ночью", "calls_snow": "Голоса: порыв в снегах",
	"calls_snow_night": "Голоса: волки", "calls_wastes": "Голоса: ворона", "calls_beach": "Голоса: чайки", "calls_mire": "Голоса: лягушки", "calls_desert": "Голоса: порыв в пустыне",
	"calls_cave": "Голоса: капли в пещере", "calls_captured": "Голоса: далёкое железо"}

const LANDS := ["step_grass", "step_dirt", "step_sand", "step_snow", "step_stone", "step_wastes", "step_mire", "step_wood", "step_water"]

static func fill(w: Control, rows: Control) -> void:
	var now: Label = w.ui._note(Audio.now_text())
	rows.add_child(now)
	var t := Timer.new()
	t.wait_time = 0.5
	t.autostart = true
	t.timeout.connect(func() -> void: now.text = Audio.now_text())
	now.add_child(t)
	rows.add_child(w.ui._note("Музыка меняется сама. Положи трек в sounds/music с одним из имён выше — и он заиграет, перезапускать игру не нужно."))
	rows.add_child(w.ui._label("Голос героя: послушать и сравнить", 17))
	var hv := HBoxContainer.new()
	for k in 3:
		var bv: Button = w.ui._button(["▶ писклявый аниме", "▶ спокойный", "▶ взрослый"][k], func() -> void: Audio.voice_try(k + 1))
		bv.set_meta("no_click", true)
		hv.add_child(bv)
	rows.add_child(hv)
	rows.add_child(w.ui._note("Удар, удар, прыжок, боль, лечение. Какой звучит в игре и как часто, выбирается в группе «Голос героя»."))
	rows.add_child(w.ui._label("Шаги: послушать и сравнить", 17))
	rows.add_child(w.ui._note("Герой пройдёт шагом, пробежит и прокрадётся. Какие звучат в игре, выбирается выше, в группе «Шаги»."))
	for land in LANDS:
		var h := HBoxContainer.new()
		var l: Label = w.ui._label(String(NAMES[land]).trim_prefix("Шаг: "), 14)
		l.custom_minimum_size.x = 190
		h.add_child(l)
		for k in 3:
			var b: Button = w.ui._button(["▶ мои", "▶ новые", "▶ вперемешку"][k], func() -> void: Audio.walk(land, k))
			b.set_meta("no_click", true)
			h.add_child(b)
		rows.add_child(h)
	var desc: Dictionary = {}
	for p: Dictionary in w.props(FILE):
		desc[p["name"]] = p["desc"]
	for part: Array in [["sfx", "Громкость каждого звука: события"], ["ambient", "Громкость каждого звука: фон и места"]]:
		rows.add_child(w.ui._label(part[1], 17))
		for id: String in _ids(part[0], w.props(FILE)):
			var own: String = desc.get(id if part[0] == "sfx" else "amb_" + id, "")
			rows.add_child(_row(w, id, part[0], NAMES.get(id, own if own != "" else id)))

static func _ids(folder: String, props: Array) -> Array:
	var out := {}
	if folder == "sfx":
		for p: Dictionary in props:
			if int(p["type"]) == TYPE_ARRAY and not String(p["name"]).begins_with("music_") and not String(p["name"]).begins_with("amb_"):
				out[p["name"]] = true
	for root: String in Audio.ROOTS:
		var dir := root % folder
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for f in DirAccess.get_files_at(dir):
			var fn := f.trim_suffix(".import")
			if Audio.EXT.has(fn.get_extension().to_lower()):
				var b := fn.get_basename()
				if b.begins_with("step_") and (b.contains("_run") or b.contains("_sneak") or b.contains("_extra")):   # их громкость — у самой земли
					continue
				var i := b.rfind("_")
				out[b.left(i) if i > 0 and b.substr(i + 1).is_valid_int() else b] = true
	return out.keys()

static func _row(w: Control, id: String, folder: String, title: String) -> Control:
	var h := HBoxContainer.new()
	var b: Button = w.ui._button("▶", func() -> void:
		Audio.preview(id, folder))
	b.set_meta("no_click", true)
	b.tooltip_text = "Послушать"
	b.disabled = Audio.streams(id, folder).is_empty()
	h.add_child(b)
	var l: Label = w.ui._label(title.left(1).to_upper() + title.substr(1), 14)
	l.custom_minimum_size.x = 190
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	l.tooltip_text = "%s\nФайл: sounds/%s/%s" % [title, folder, id]
	if b.disabled:
		l.modulate.a = 0.5
		l.tooltip_text += "\nПока нет звука"
	h.add_child(l)
	var all: Dictionary = w.val(FILE, "one_by_one")
	var s: Control = w.ui._slider({"type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "0,3,0.05"}, float(all.get(id, 1.0)), func(x: float) -> void:
		var d: Dictionary = (w.val(FILE, "one_by_one") as Dictionary).duplicate()
		if is_equal_approx(x, 1.0):
			d.erase(id)
		else:
			d[id] = x
		w.put(FILE, "one_by_one", d))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(s)
	return h
