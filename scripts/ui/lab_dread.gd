class_name LabDread
extends RefCounted
## Пульт → «Мир» → «Страшная ночь»: всё про неё на одной странице, по разделам. Поля — config/dread.tres, выбранный вид из config/dread
## config/night_turn.tres, config/night_root.tres и config/dead_tower.tres, больше они нигде не показываются (lab_world.gd → owner_of). Общая галочка — в «Что есть в игре».
## Новое поле в этих файлах: допиши его в PARTS, иначе оно встанет в конец раздела «Ещё».

const PAGE := "★ Страшная ночь: всё в одном месте"
const D := "res://config/dread.tres"
const LOOKS := "res://config/dread/"
const N := "res://config/night_turn.tres"
const R := "res://config/night_root.tres"
const T := "res://config/dead_tower.tres"
const V := "вид"                 # вместо пути: файл выбранного вида
const KEY := "dread"
# раздел → [заголовок] или [файл, поля…]
const PARTS := {
	"Главное": [[D, "every", "strength", "no_wonders"], ["Предупреждение днём"], [D, "warn_title", "warn_title_blind", "warn_text", "warn_line"], ["Список видов"], [V, "title"]],
	"Переход": [[D, "wave_on", "wave_look"], ["Когда и как долго"], [D, "wave_hour", "wave_dawn", "wave_hush", "wave_secs", "wave_far"],
		["Крошки и пыль"], [D, "wave_cubes", "wave_size", "wave_life", "wave_lift", "wave_glow", "wave_mist", "wave_edge", "wave_edge_dawn"]],
	"Глаз в небе": [[D, "eye", "eye_look", "eye_size", "eye_high", "eye_follow", "eye_glow"], ["Цвета"], [D, "eye_color", "eye_rim", "eye_white", "eye_moon", "eye_star"]],
	"Спящие в небе": [[D, "sleepers", "sleepers_count", "sleepers_low", "sleepers_high", "sleepers_size", "sleepers_sway", "sleepers_color", "sleepers_light"]],
	"Твари": [[N, "beasts"], ["Сколько"], [N, "mobs", "share", "extra", "extra_every"], ["Кто приходит"], [N, "lash", "longarm", "gazer", "spore", "masked", "gulp"],
		["Насколько опасны"], [N, "hp", "damage", "speed", "sight", "hunt", "hunters", "reward", "fire_holds"], ["Вид"], [N, "beast_color", "beast_glow", "puff", "tint"]],
	"Летающие глаза": [[N, "tears", "tear_count", "tear_every"], ["Как просыпаются"], [N, "tear_hear", "tear_open", "tear_gather"], ["Насколько опасны"], [N, "tear_hp", "tear_damage", "tear_speed", "tear_ring"],
		["Вид"], [N, "tear_size", "tear_height", "tear_lid", "tear_glow", "tear_name"]],
	"Злые друзья": [[N, "creatures", "wild_hp", "wild_damage", "size", "min_height", "name_text", "awake_text"]],
	"Корень кошмара": [["Сколько и где"], [R, "count", "from_home", "gap"], ["Как усыпить"], [R, "lull_time", "ring", "friend_help", "slip", "waves", "wave_size", "wave_over"],
		["Что меняется утром"], [R, "bloom", "flowers", "gift", "calm"], ["Вид"], [R, "root_color", "glow_color", "beam", "beam_height", "wood_color", "petal_1", "petal_2", "petals_fall"], ["Карта"], [R, "on_map", "map_title", "map_bloom_title"],
		["Слова"], [R, "wake_title", "wake_text", "day_text", "start_text", "hold_text", "out_text", "done_title", "done_text", "bloom_title", "bloom_friend", "bloom_vein", "all_title", "hint"]],
	"Заброшенная вышка": [["Каждая следующая труднее"], [T, "harder", "two_eyes", "shore_one"], ["Детали из дневного хлама"], [T, "need_parts", "parts", "parts_more"], ["Подходящий друг помогает"], [T, "friends", "zap_help", "snow_one", "ice_time"], ["Обычная ночь"], [T, "blink", "blink_every"], ["Что вокруг"], [T, "containers", "fence", "wires"], ["Глаз на вышке"], [T, "eye", "eye_speed", "eye_far", "catch_time", "catch_rest", "close_eye"],
		["Вид"], [T, "metal", "rust", "rusty", "moss", "moss_color", "glow_color", "box_1", "box_2", "box_3", "hum"],
		["Слова"], [T, "map_title", "wake_text", "day_text", "parts_text", "start_text", "ice_text", "hold_text", "out_text", "done_title", "all_title"]],
	"Небо, туман, свет": [["Небо"], [V, "sky_top", "sky_low", "sky_energy", "cloud_top", "cloud_low", "stars"], ["Туман"], [V, "fog_color", "fog_near", "fog_far", "fog_curve", "fog_energy"],
		["Свет"], [V, "exposure", "moon_color", "moon", "ambient_color", "ambient"]],
	"Земля и лианы": [["Мёртвая земля"], [V, "dead", "dead_color", "dead_size", "grass_low", "stain", "stain_color", "stain_size"],
		["Корни и лианы"], [V, "vine", "vine_color", "vine_size", "stalks", "stalk_tall", "stalk_thick", "stalk_move"], ["Остальной мир"], [V, "fade", "water_color", "water"]],
	"Споры и зарницы": [["Споры и пепел в воздухе"], [V, "ash", "ash_color", "ash_size", "ash_fall", "ash_drift"], ["Зарницы"], [V, "storm", "storm_color", "storm_power", "storm_bolt"]],
	"Укрытие": [[N, "tent_craft", "no_tent_text"], ["Где земля остаётся спокойной"], [D, "calm_home", "calm_tent", "calm_fire", "calm_village", "calm_speed"],
		["Слова на закате"], [N, "soon_text", "soon_eyes_text", "soon_ready_text", "dusk_text"]],
}
const MORE := "Ещё"
const ALL := "Всё"
const CAPS := {"exposure": "Общая яркость кадра: вся картинка темнее или светлее", "title": "Как называется выбранный вид в списке сверху"}

static func has(path: String, nm: String) -> bool:
	return path in [D, R, T] and nm != "enabled" or path == N or path.begins_with(LOOKS)

## этим страницам отдельное место в списке не нужно: они все здесь
static func mine(path: String) -> bool:
	return path in [D, LOOKS, N, R, T]

static func look_file(w: Control) -> String:
	var all: Array = Game._list_res(LOOKS.trim_suffix("/"))
	return all[clampi(int(w.val(D, "look")), 0, all.size() - 1)] if not all.is_empty() else ""

# поля, которых нет ни в одном разделе
static func rest(w: Control) -> Array:
	var had := {D + "|look": true}
	for part: String in PARTS:
		for s: Array in PARTS[part]:
			for i in range(1, s.size()):
				had[s[0] + "|" + s[i]] = true
	var out := []
	for f: String in [D, V, N, R, T]:
		var nms: Array = w.props(look_file(w) if f == V else f).map(func(p: Dictionary) -> String: return p["name"]).filter(func(nm: String) -> bool: return not had.has(f + "|" + nm) and (not f in [D, R, T] or nm != "enabled"))
		if not nms.is_empty():
			out.append([f] + nms)
	return out

static func fill(w: Control, rows: Control) -> void:
	var ui: Control = w.ui
	var g: Node = w.g
	w._head.text = "Крути и смотри на мир за пультом: видно сразу. Понравилось — «Сохранить»."
	if not w.val(D, "enabled"):
		w._off_boxes([[D, "enabled"]], "ночь обычная, и всё, что ниже, не действует")
	var h := HBoxContainer.new()
	rows.add_child(h)
	for b: Button in [ui._button("Показать: полночь", func() -> void: w._msg.text = g._dread_show()), ui._button("Вернуть полдень", func() -> void: w._msg.text = g._dread_day())]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	var looks: Array = Game._list_res(LOOKS.trim_suffix("/"))
	var at: String = look_file(w)
	var lr: Control = w._row(D, w._prop(D, "look"), "Вид ночи: у каждого свои цвета, свет, земля и лианы")
	var o := lr.find_children("*", "OptionButton", true, false)[0] as OptionButton
	for i in mini(o.item_count, looks.size()):
		o.set_item_text(i, w._title(looks[i]))
	o.item_selected.connect(func(_i: int) -> void: w.fill.call_deferred())
	rows.add_child(lr)
	var parts: Dictionary = PARTS.duplicate()
	var more := rest(w)
	if not more.is_empty():
		parts[MORE] = more
	var names: Array = parts.keys() + [ALL]
	var cur: String = ui.sub_open.get(KEY, names[0])
	if not names.has(cur):
		cur = names[0]
	w._sub = ui._strip(names, func(n: String) -> void:
		ui.sub_open[KEY] = n
		w.fill()
		(rows.get_parent() as ScrollContainer).scroll_vertical = 0, func(n: String) -> bool:
			return (parts.get(n, []) as Array).any(func(s: Array) -> bool:
				return s.size() > 1 and s.slice(1).any(func(nm: String) -> bool: return (w.pend.get(at if s[0] == V else s[0], {}) as Dictionary).has(nm))))
	ui._strip_mark(w._sub, cur)
	rows.add_child(w._sub)
	for n: String in parts:
		if n != cur and cur != ALL:
			continue
		if n == "Главное":
			rows.add_child(ui._button("Включить или выключить совсем → Что есть в игре", w.show_stuff.bind(D, "enabled")))
		elif n == "Переход":
			var hw := HBoxContainer.new()
			rows.add_child(hw)
			for b: Button in [ui._button("Показать переход", func() -> void: w._msg.text = g._dread_wave_show()), ui._button("Показать рассвет", func() -> void: w._msg.text = g._dread_wave_back())]:
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				hw.add_child(b)
		elif n == "Твари":
			rows.add_child(ui._note("Чтобы их стало больше, крути «Ещё твари вокруг тебя». Дневных врагов в биомах настраивает вкладка «Враги»." if w.val(N, "beasts") else "Страшные тела выключены: мобы и не пойманные друзья на ночь прячутся, остаются летающие глаза. Поставь галочку — вернутся твари и злые друзья."))
		elif n == "Летающие глаза":
			rows.add_child(ui._note("Плывут закрытыми и слушают: крадёшься или стоишь — не слышат. Белок и радужка у них как у большого глаза в небе."))
		elif n == "Корень кошмара":
			if not w.val(R, "enabled"):
				w._off_boxes([[R, "enabled"]], "корней в мире нет")
			rows.add_child(ui._button("Показать: ночь с корнем", func() -> void: w._msg.text = g._nr_trial()))
			rows.add_child(ui._button("Показать: утро, земля расцвела", func() -> void: w._msg.text = g._nr_bloom_now()))
			rows.add_child(ui._button("Начать сначала: корень снова ждёт ночи", func() -> void: w._msg.text = g._nr_again()))
		elif n == "Заброшенная вышка":
			if not w.val(T, "enabled"):
				w._off_boxes([[T, "enabled"]], "вышек в мире нет")
			rows.add_child(ui._note("Она стоит над корнем кошмара: вышек столько же, сколько корней. Сколько их, как далеко, сколько держаться в круге и что будет утром — раздел «Корень кошмара»."))
			rows.add_child(ui._button("Показать: ночь с вышкой", func() -> void: w._msg.text = g._nr_trial()))
			rows.add_child(ui._button("Дать детали для этой вышки", func() -> void: w._msg.text = g._dt_parts_trial()))
			rows.add_child(ui._button("Показать: утро, вышка погасла", func() -> void: w._msg.text = g._nr_bloom_now()))
			rows.add_child(ui._button("Начать сначала: вышка снова ждёт ночи", func() -> void: w._msg.text = g._nr_again()))
		elif n == "Злые друзья":
			if not w.val(N, "beasts"):
				w._off_boxes([[N, "beasts"]], "страшные тела выключены, дикие друзья на ночь прячутся")
			rows.add_child(ui._note("Здоровье, урон и скорость отсюда ещё умножаются на «Насколько опасны» из раздела «Твари»."))
		for s: Array in parts[n]:
			if s.size() == 1:
				rows.add_child(ui._label(s[0], 17))
				continue
			var path: String = at if s[0] == V else s[0]
			for i in range(1, s.size()):
				var p: Dictionary = w._prop(path, s[i])
				if not p.is_empty():
					if s[0] == V:   # исходные числа скрипта — от другого вида: ↺ возвращает сохранённое
						p = p.duplicate()
						p["def"] = w._file_val(path, s[i])
					rows.add_child(w._row(path, p, CAPS.get(s[i], "")))
