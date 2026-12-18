extends "res://scripts/dungeon/12_run.gd"
# ГЛУБИНЫ · подземелье · интерфейс: полоски, карта, компас, меню паузы и конца
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).

# ───────────────────────── ИНТЕРФЕЙС ─────────────────────────

func _draw_overlay() -> void:
	var s := overlay.size
	rects.clear()
	var in_run := scr == "play" or scr == "pause" or scr == "inv" or scr == "shop"
	for hs: Dictionary in hot_slots:
		(hs["p"] as Control).visible = in_run and scr != "inv" and scr != "shop"
	if in_run:
		_draw_hud(s)
		if scr == "pause":
			overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.01, 0.04, 0.72))
			var acc: Color = biome["glow"]
			_txt(Vector2(0, s.y * 0.14), "ПАУЗА", 44, acc, s.x, HORIZONTAL_ALIGNMENT_CENTER)
			_txt(Vector2(0, s.y * 0.14 + 56), "%s · %s · этаж %d/%d" % [CLASSES[cls]["name"], loc["name"], run_floor, last_floor], 18, Color(0.85, 0.8, 0.9), s.x, HORIZONTAL_ALIGNMENT_CENTER)
			_draw_menu(s.x * 0.5 - 200.0, s.y * 0.36, 400.0, 52.0, acc)
		return
	match scr:
		"help": _draw_help(s)
		"settings": _draw_settings(s)
		"end": _draw_end(s)
		_: _draw_plain(s)
	_txt(Vector2(s.x - 300, 14), "Золото: %d" % int(sv["gold"]), 18, Color(1.0, 0.85, 0.3), 280.0, HORIZONTAL_ALIGNMENT_RIGHT)

func _draw_settings(s: Vector2) -> void:
	_draw_bg(s, Color(0.6, 0.7, 1.0))
	_txt(Vector2(0, s.y * 0.12), "НАСТРОЙКИ", 40, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_menu(s.x * 0.5 - 260.0, s.y * 0.28, 520.0, 52.0, Color(0.6, 0.7, 1.0))

func _draw_end(s: Vector2) -> void:
	var acc := Color(1.0, 0.85, 0.35) if end_won else Color(0.9, 0.25, 0.25)
	_draw_bg(s, acc)
	_txt(Vector2(0, s.y * 0.14), "ПОБЕДА! ТЫ ВЫБРАЛСЯ ИЗ ГЛУБИН" if end_won else "ТЫ ПОГИБ", 46, acc, s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(0, s.y * 0.14 + 70), end_stats, 20, Color(0.92, 0.9, 0.88), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(0, s.y * 0.14 + 130), "Золото сохранено — потрать его в таверне у торговцев улучшений.", 16, Color(1.0, 0.85, 0.35), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_menu(s.x * 0.5 - 200.0, s.y * 0.48, 400.0, 52.0, acc)

func _draw_help(s: Vector2) -> void:
	_draw_bg(s, Color(0.6, 0.7, 1.0))
	var t := "КАК ИГРАТЬ\n\nЦЕЛЬ. На карте мира выбери локацию: в каждой несколько этажей, на последнем — босс. Победил — локация пройдена, открываются новые. Заблудился — через минуту появится компас к выходу.\n\nОПАСНОСТИ. Сталактиты срываются с потолка (смотри на дрожь и тень), в пещерах бывают обвалы, плиты спускают валуны и дротики, треснувший пол проваливается. За дверями бывает засада или руна. Пропасть ведёт на этаж ниже — можно прыгнуть, но больно. Кто долго бродит, к тому приходят стаи охотников.\n\nФИЗИКА. V — пинок: отбрасывает врагов в стены, пропасти и лаву, выбивает двери, ломает бочки.\n\nТАВЕРНА. Золото сохраняется — трать его у торговцев в таверне на постоянные улучшения. Вещи и реликвии живут только один забег.\n\nУПРАВЛЕНИЕ. WASD · Shift бег · мышь обзор · ЛКМ удар/выстрел · ПКМ или F щит (вовремя — парирование) · V пинок · 1-6 / колесо хотбар · Q лечение · E действие · Tab/I инвентарь · M карта · Esc пауза."
	_txt(Vector2(s.x * 0.08, s.y * 0.03), t, 16, Color.WHITE, s.x * 0.84)
	_draw_menu(s.x * 0.5 - 160.0, s.y - 80.0, 320.0, 52.0, Color(0.6, 0.7, 1.0))

func _bar(pos: Vector2, size: Vector2, ratio: float, col: Color, text: String) -> void:
	overlay.draw_rect(Rect2(pos - Vector2(2, 2), size + Vector2(4, 4)), Color(0, 0, 0, 0.6))
	overlay.draw_rect(Rect2(pos, Vector2(size.x * clampf(ratio, 0.0, 1.0), size.y)), col)
	if text != "":
		overlay.draw_string(ThemeDB.fallback_font, pos + Vector2(6, size.y - 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.95))

func _draw_held(s: Vector2) -> void:
	var w := _weapon()
	var typ: String = w.get("type", "melee")
	var tex: Texture2D = _item_tex(w) if w.has("icon") else null
	var sc := clampf(s.y / 720.0, 0.7, 1.6) * 15.0
	var bobv := Vector2(cos(bob * 0.5) * 8.0, absf(sin(bob * 0.5)) * 10.0)
	# щит слева
	var sh := _shield()
	if not sh.is_empty():
		var stex := _item_tex(sh)
		var up := 1.0 if blocking else 0.0
		var sp := Vector2(s.x * 0.16, s.y + 10.0).lerp(Vector2(s.x * 0.34, s.y * 0.62), up) + bobv * 0.6
		var ss := sc * (1.0 + up * 0.35)
		overlay.draw_set_transform(sp, -0.25 * (1.0 - up), Vector2(ss, ss))
		overlay.draw_texture(stex, Vector2(-8, -16))
		if block_vis > 0.0:
			overlay.draw_rect(Rect2(-8, -16, 16, 16), Color(1, 1, 1, block_vis * 0.5))
		overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# оружие справа
	var base := Vector2(s.x * 0.8, s.y - 10.0) + bobv
	var t := swing_t
	if tex == null:
		# кулак
		var fp := base + Vector2(-60.0 * sin(t * PI), -120.0 - 100.0 * sin(t * PI))
		overlay.draw_rect(Rect2(fp - Vector2(40, 40), Vector2(80, 90)), Color(0.85, 0.65, 0.55))
		overlay.draw_rect(Rect2(fp - Vector2(40, 40), Vector2(80, 90)), Color(0.3, 0.18, 0.15), false, 4.0)
		return
	var ang := -0.1
	var off := Vector2.ZERO
	if typ == "melee" and t > 0.0:
		# замах вверх-вправо, затем рубящий удар влево-вниз
		var p := 1.0 - t
		if p < 0.22:
			ang = -0.1 + 0.6 * (p / 0.22)
			off = Vector2(20.0, -30.0) * (p / 0.22)
		elif p < 0.55:
			var q := (p - 0.22) / 0.33
			ang = 0.5 - 1.9 * q
			off = Vector2(20.0 - s.x * 0.16 * q, -30.0 + s.y * 0.02 * q)
		else:
			var r := (p - 0.55) / 0.45
			ang = -1.4 + 1.3 * r
			off = Vector2(-s.x * 0.16 + 20.0, -10.0).lerp(Vector2.ZERO, r)
	elif typ != "melee":
		ang = 0.25 if typ == "bow" else -0.05
		off = Vector2(0, 40.0 * t)
	overlay.draw_set_transform(base + off, ang, Vector2(-sc, sc))
	overlay.draw_texture(tex, Vector2(-3, -15))
	overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_hud(s: Vector2) -> void:
	var c := s * 0.5
	if scr == "play":
		_draw_held(s)
	if timed.has("blind"):
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.35))
	if timed.has("invis"):
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.6, 0.7, 1.0, 0.08))
	if timed.has("poison"):
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.3, 0.8, 0.1, 0.07))
	if hurt_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 0, 0, hurt_flash * 0.3))
	if gold_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 0.85, 0.3, gold_flash * 0.12))
	if relic_flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 1.0, 1.0, relic_flash * 0.25))
	if scr != "play":
		return
	overlay.draw_circle(c, 2.5, Color(1, 1, 1, 0.85))
	# полосы
	_bar(Vector2(20, 20), Vector2(260, 20), player_hp / max_hp, Color(0.75, 0.12, 0.15), "Здоровье %d / %d" % [int(ceil(player_hp)), int(max_hp)])
	_bar(Vector2(20, 48), Vector2(260, 10), stamina / MAX_STAMINA, Color(0.9, 0.75, 0.2) if guard_break <= 0.0 else Color(0.5, 0.4, 0.2), "")
	_bar(Vector2(20, 64), Vector2(260, 10), mana / max_mana, Color(0.25, 0.45, 1.0), "")
	_bar(Vector2(20, 80), Vector2(260, 5), float(xp) / float(_xp_need()), Color(0.5, 1.0, 0.4), "")
	_txt(Vector2(20, 90), "Ур. %d   Золото %d   Этаж %d/%d" % [level, int(sv["gold"]), run_floor, last_floor], 15, Color(1.0, 0.9, 0.6))
	# реликвии
	var rx := 20.0
	var ry := 116.0
	for id: String in relics:
		overlay.draw_texture_rect(_relic_tex(id), Rect2(rx, ry, 24, 24), false)
		rx += 26.0
		if rx > 270.0:
			rx = 20.0
			ry += 26.0
	# эффекты
	var ty := ry + 32.0
	for key: String in timed.keys():
		var tn: Array = TIMED_NAMES.get(key, [key, Color.WHITE])
		_txt(Vector2(20, ty), "%s  %d с" % [tn[0], int(ceil(float(timed[key])))], 14, tn[1])
		ty += 20.0
	# хотбар
	var w := _weapon()
	_txt(Vector2(0, s.y - 104), _iname(w), 16, RARITY_COLORS[int(w.get("rarity", 0))], s.x, HORIZONTAL_ALIGNMENT_CENTER)
	if blocking:
		_txt(Vector2(0, s.y - 126), "БЛОК", 15, Color(0.8, 0.9, 1.0), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	# враг в фокусе
	if focus_t > 0.0 and not focus_enemy.is_empty() and float(focus_enemy["hp"]) > 0.0:
		var boss := String(focus_enemy["kind"]) == "boss"
		var bw := 520.0 if boss else 360.0
		var bp := Vector2(c.x - bw * 0.5, 40.0)
		_bar(bp, Vector2(bw, 14 if boss else 10), float(focus_enemy["hp"]) / float(focus_enemy["max_hp"]), biome["glow"] if boss else Color(0.8, 0.2, 0.2), "")
		_txt(Vector2(bp.x, bp.y - 24), String(focus_enemy["name"]), 16, Color(1, 0.9, 0.85), bw, HORIZONTAL_ALIGNMENT_CENTER)
	# подсказка взаимодействия
	if not cur_interact.is_empty():
		_txt(Vector2(0, s.y * 0.6), _interact_text(cur_interact), 18, Color(1.0, 0.95, 0.75), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	# пинок
	if kick_t > 0.0:
		var kp := sin(kick_t / 0.25 * PI)
		var bsz := minf(s.y * 0.42, 300.0)
		overlay.draw_texture_rect(_tex("boots"), Rect2(Vector2(c.x - bsz * 0.3, s.y - bsz * 0.35 * kp - 10.0), Vector2(bsz, bsz)), false)
	# компас к выходу (появляется, если долго бродишь)
	if compass_on:
		var tgt := Vector3.INF
		for it: Dictionary in interacts:
			if String(it["kind"]) == "stairs" or String(it["kind"]) == "exit":
				tgt = it["pos"]
		if tgt == Vector3.INF and boss_alive:
			for e: Dictionary in enemies:
				if String(e["kind"]) == "boss" and is_instance_valid(e["node"]):
					tgt = (e["node"] as Node3D).global_position
		if tgt != Vector3.INF:
			var d3 := tgt - player.global_position
			d3.y = 0.0
			var fw := _look_flat()
			var rt := player.global_transform.basis.x
			var v2 := Vector2(d3.dot(rt), -d3.dot(fw)).normalized()
			var cc := Vector2(c.x, 92.0)
			overlay.draw_circle(cc, 22.0, Color(0.05, 0.04, 0.03, 0.7))
			overlay.draw_arc(cc, 22.0, 0.0, TAU, 32, Color(0.3, 1.0, 0.5, 0.7), 2.0)
			var sd2 := Vector2(-v2.y, v2.x)
			overlay.draw_colored_polygon(PackedVector2Array([cc + v2 * 17.0, cc - v2 * 8.0 + sd2 * 8.0, cc - v2 * 4.0, cc - v2 * 8.0 - sd2 * 8.0]), Color(0.3, 1.0, 0.5))
			_txt(Vector2(cc.x - 100.0, cc.y + 24.0), "%s · %d м" % ["босс" if boss_alive and not interacts.any(func(x: Dictionary) -> bool: return String(x["kind"]) == "stairs" or String(x["kind"]) == "exit") else "выход", int(d3.length())], 13, Color(0.6, 1.0, 0.7), 200.0, HORIZONTAL_ALIGNMENT_CENTER)
	if falling > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, clampf(falling * 1.6, 0.0, 0.95)))
	if banner_t > 0.0:
		var a := clampf(banner_t, 0.0, 1.0)
		_txt(Vector2(230, 110), banner_text, 22, Color(1, 1, 1, a), s.x - 460.0, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_map(s)

func _layout_hud() -> void:
	var s := overlay.size
	var sz := 50.0
	var x0 := s.x * 0.5 - (sz + 4.0) * HOTBAR * 0.5
	for i in hot_slots.size():
		var hs: Dictionary = hot_slots[i]
		(hs["p"] as Control).position = Vector2(x0 + float(i) * (sz + 4.0), s.y - sz - 18.0)
		_fill_slot(hs, inv[i] if i < inv.size() else {}, i == hot_sel)
		(hs["hint"] as Label).text = str(i + 1)

func _draw_map(s: Vector2) -> void:
	if explored.is_empty():
		return
	var pc := _cell_of(player.global_position)
	var cell_px := 4.0
	var origin: Vector2
	var x0 := 0
	var y0 := 0
	var x1 := MAP_W
	var y1 := MAP_H
	if big_map:
		cell_px = floorf(minf(s.x, s.y) * 0.85 / float(MAP_W))
		origin = s * 0.5 - Vector2(MAP_W, MAP_H) * cell_px * 0.5
		overlay.draw_rect(Rect2(origin - Vector2(8, 8), Vector2(MAP_W, MAP_H) * cell_px + Vector2(16, 16)), Color(0.05, 0.04, 0.03, 0.85))
	else:
		var rad := 22
		x0 = maxi(0, pc.x - rad)
		y0 = maxi(0, pc.y - rad)
		x1 = mini(MAP_W, pc.x + rad + 1)
		y1 = mini(MAP_H, pc.y + rad + 1)
		var center := Vector2(s.x - 110.0, 110.0)
		origin = center - (Vector2(pc) + Vector2(0.5, 0.5)) * cell_px
		overlay.draw_rect(Rect2(center - Vector2(92, 92), Vector2(184, 184)), Color(0.05, 0.04, 0.03, 0.7))
	var clip := Rect2(Vector2(s.x - 202.0, 18.0), Vector2(184, 184))
	var pitc: Color = theme.get("pit", Color(0.3, 0.5, 1.0))
	for y in range(y0, y1):
		for x in range(x0, x1):
			var i := _idx(x, y)
			if explored[i] == 0:
				continue
			var p := origin + Vector2(x, y) * cell_px
			if not big_map and not clip.has_point(p):
				continue
			var col := Color(0.55, 0.5, 0.45) if cave_map[i] == 0 else Color(0.45, 0.4, 0.33)
			if grid[i] == CRACK:
				col = Color(0.75, 0.55, 0.3)
			elif grid[i] == CHASM:
				col = Color(0.06, 0.05, 0.05)
			elif grid[i] == DOOR:
				col = Color(0.6, 0.38, 0.18)
			elif hole_map.size() > i and hole_map[i] == 1 and grid[i] == FLOOR and not weak_floors.has(Vector2i(x, y)):
				col = Color(0.5, 0.36, 0.2)
			elif pool_map.size() > i and pool_map[i] == 1:
				col = pitc.darkened(0.2)
			overlay.draw_rect(Rect2(p, Vector2(cell_px, cell_px)), col)
	for it: Dictionary in interacts:
		var ic := _cell_of(it["pos"])
		if explored[_idx(ic.x, ic.y)] == 0:
			continue
		var p2 := origin + (Vector2(ic) + Vector2(0.5, 0.5)) * cell_px
		if not big_map and not clip.has_point(p2):
			continue
		var kc := Color(1.0, 0.85, 0.2)
		match String(it["kind"]):
			"stairs", "exit": kc = Color(0.3, 1.0, 0.5)
			"merchant": kc = Color(0.5, 0.7, 1.0)
			"item": kc = Color(0.9, 0.9, 0.9)
			"door": continue
			"altar": kc = Color(1.0, 0.4, 1.0) if not bool(it["taken"]) else Color(0.4, 0.3, 0.4)
			"chest":
				if bool(it["open"]):
					kc = Color(0.45, 0.4, 0.3)
		overlay.draw_circle(p2, maxf(2.0, cell_px * 0.6), kc)
	var pp := origin + Vector2(player.global_position.x, player.global_position.z) / CELL * cell_px
	var f := _look_flat()
	var fd := Vector2(f.x, f.z)
	var sd := Vector2(-fd.y, fd.x)
	var sz := maxf(5.0, cell_px * 1.2)
	overlay.draw_colored_polygon(PackedVector2Array([pp + fd * sz, pp - fd * sz * 0.6 + sd * sz * 0.6, pp - fd * sz * 0.6 - sd * sz * 0.6]), Color(1.0, 0.3, 0.2))
	if big_map:
		overlay.draw_string(ThemeDB.fallback_font, origin + Vector2(0, -14), "Карта (M — закрыть). Жёлтое — сундуки, розовое — алтари, зелёное — спуск, синее — торговец, чёрное — пропасть, коричневое — двери и мосты", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.8))

func _set_menu(labels: Array, ids: Array) -> void:
	menu.clear()
	menu_ids.clear()
	for l in labels:
		menu.append(str(l))
	for i in ids:
		menu_ids.append(str(i))

func _txt(p: Vector2, s: String, sz: int = 18, col: Color = Color.WHITE, w: float = -1.0, al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := ThemeDB.fallback_font
	overlay.draw_multiline_string(f, p + Vector2(1.5, float(sz) + 1.5), s, al, w, sz, -1, Color(0, 0, 0, 0.85))
	overlay.draw_multiline_string(f, p + Vector2(0, float(sz)), s, al, w, sz, -1, col)

func _heart(p: Vector2, sz: float, col: Color) -> void:
	overlay.draw_circle(p + Vector2(-sz * 0.25, 0), sz * 0.28, col)
	overlay.draw_circle(p + Vector2(sz * 0.25, 0), sz * 0.28, col)
	overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(-sz * 0.5, sz * 0.08), p + Vector2(sz * 0.5, sz * 0.08), p + Vector2(0, sz * 0.62)]), col)

func _draw_bg(s: Vector2, acc: Color) -> void:
	overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.04, 0.025, 0.06))
	for i in 7:
		var a := _t * 0.15 + float(i) * 0.9
		overlay.draw_circle(Vector2(s.x * (0.5 + 0.45 * sin(a * 1.3 + float(i))), s.y * (0.5 + 0.4 * cos(a))), s.y * (0.2 + 0.05 * float(i % 3)), Color(acc.r, acc.g, acc.b, 0.045))
	overlay.draw_rect(Rect2(0, s.y - 6, s.x, 6), Color(acc.r, acc.g, acc.b, 0.5))

func _draw_menu(x: float, y: float, w: float, h: float, acc: Color, from: int = 0) -> void:
	var mp := overlay.get_local_mouse_position()
	for i in range(from, menu.size()):
		var r := Rect2(x, y + float(i - from) * h, w, h - 6.0)
		rects.append(r)
		var hov := r.has_point(mp)
		overlay.draw_rect(r, Color(acc.r * 0.3, acc.g * 0.3, acc.b * 0.3, 0.95) if hov else Color(0.07, 0.04, 0.09, 0.92))
		overlay.draw_rect(r, acc if hov else acc.darkened(0.55), false, 2.0)
		_txt(r.position + Vector2(14, (h - 6.0 - 20.0) * 0.5 - 2.0), "[%d] %s" % [i + 1, menu[i]], 18, Color.WHITE if hov else Color(0.88, 0.84, 0.92), w - 24.0)

func _draw_plain(s: Vector2) -> void:
	_draw_bg(s, Color(1.0, 0.3, 0.3))
	_txt(Vector2(0, s.y * 0.28), dlg, 28, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_menu(s.x * 0.5 - 200.0, s.y * 0.42, 400.0, 52.0, Color(1.0, 0.3, 0.3))
