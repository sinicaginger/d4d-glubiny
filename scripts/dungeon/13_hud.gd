extends "res://scripts/dungeon/12b_world.gd"
# ГЛУБИНЫ · подземелье · интерфейс: полоски, карта, компас, меню паузы и конца
# Цепочка файлов: 01_data → 02_api → … → 13_hud → dungeon.gd (каждый расширяет предыдущий).


# ───────────────────────── ИНТЕРФЕЙС ─────────────────────────

func _ensure_hand_sprites() -> void:
	# руки живут в сцене игрока (scenes/player.tscn → Head/Camera/HandWeapon, HandShield)
	if cam == null:
		return
	if _hand_weapon == null or not is_instance_valid(_hand_weapon):
		_hand_weapon = Sprite3D.new()
		_hand_weapon.flip_h = true
		_hand_weapon.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_hand_weapon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_hand_weapon.pixel_size = 0.025
		_hand_weapon.render_priority = 10
		cam.add_child(_hand_weapon)
	if _hand_shield == null or not is_instance_valid(_hand_shield):
		_hand_shield = Sprite3D.new()
		_hand_shield.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_hand_shield.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_hand_shield.pixel_size = 0.025
		_hand_shield.render_priority = 11
		cam.add_child(_hand_shield)

func _rig(key: String, def: Variant) -> Variant:
	var v: Variant = player.get(key) if player != null else null
	return def if v == null else v

func _draw_overlay() -> void:
	var s := overlay.size
	rects.clear()
	var in_run := scr == "play" or scr == "pause" or scr == "inv" or scr == "shop"
	for hs: Dictionary in hot_slots:
		(hs["p"] as Control).visible = CFG.show_hotbar and scr == "play"
	if in_run:
		_draw_hud(s)

# обновляет узлы сцены scenes/ui/hud.tscn (полоски, надписи, босс)
func _update_hud_ui() -> void:
	var play := scr == "play"
	hud_ui.set_play_visible(play)
	if not play:
		return
	hud_ui.set_bars(player_hp, max_hp, stamina, MAX_STAMINA, mana, max_mana, float(xp) / float(_xp_need()), guard_break > 0.0)
	if surface:
		hud_ui.set_info("Ур. %d   Золото %d" % [level, int(sv["gold"])])   # открытый мир — этажей нет
	else:
		hud_ui.set_info("Ур. %d   Золото %d   Этаж %d/%d" % [level, int(sv["gold"]), run_floor, last_floor])
	var eff: Array = []
	for key: String in timed.keys():
		var tn: Array = TIMED_NAMES.get(key, [key, Color.WHITE])
		eff.append("%s  %d с" % [tn[0], int(ceil(float(timed[key])))])
	hud_ui.set_effects(eff)
	var w := _weapon()
	# название оружия — только с хотбаром; без него внизу лишь счётчик стрел у лука
	var wt := _iname(w) if CFG.show_hotbar else ""
	if String(w.get("type", "")) == "bow" and not w.has("noammo"):
		wt = ("%s · " % wt if wt != "" else "") + "стрел: %d  ·  бомб: %d" % [_arrow_count(), _bomb_count()]
	hud_ui.set_weapon(wt, RARITY_COLORS[int(w.get("rarity", 0))] if CFG.show_hotbar else Color(0.85, 0.8, 0.7), blocking)
	hud_ui.set_interact(_interact_text(cur_interact) if not cur_interact.is_empty() else "")
	hud_ui.set_banner(banner_text, banner_t if scr == "play" else 0.0)   # под меню и инвентарём надпись не просвечивает
	var fb := focus_t > 0.0 and not focus_enemy.is_empty() and float(focus_enemy["hp"]) > 0.0
	if fb:
		var boss := String(focus_enemy["kind"]) == "boss"
		hud_ui.set_boss(String(focus_enemy["name"]), float(focus_enemy["hp"]) / float(focus_enemy["max_hp"]), biome["glow"] if boss else Color(0.8, 0.2, 0.2), true)
	else:
		hud_ui.set_boss("", 0.0, Color.WHITE, false)

func _draw_held(s: Vector2) -> void:
	_ensure_hand_sprites()
	if _hand_weapon == null or _hand_shield == null:
		return
	var show_held := scr == "play" and not tp_on
	if not show_held:
		_hand_weapon.visible = false
		_hand_shield.visible = false
		return

	var w := _weapon()
	# в руке зелье, бомба, верёвка, стрелы — рисуем сам предмет
	var held: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	if not held.is_empty() and String(held["slot"]) != "weapon" and held.has("icon"):
		w = held
	var typ: String = w.get("type", "melee")
	var tex: Texture2D = _item_tex(w) if w.has("icon") else null
	# при другом FOV сдвигаем и масштабируем руки, чтобы на экране они стояли там же (иначе «висят в воздухе»)
	var tuned: float = _rig("tuned_fov", 78.0)
	var k := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(tuned) * 0.5)
	var fk := Vector3(k, k, 1.0)
	var sc := float(_rig("hand_scale", 1.0)) * k
	var sw := float(_rig("sway", 1.0))
	var bob_x := cos(_bobs * 0.5) * 0.015 * sw
	var bob_y := -absf(sin(_bobs * 0.5)) * 0.02 * sw

	# щит слева (ближе к камере)
	var sh := _shield()
	if not sh.is_empty():
		var stex := _item_tex(sh)
		var up := 1.0 if blocking else 0.0
		var sp := ((_rig("shield_pos", Vector3(-0.34, -0.28, -0.38)) as Vector3).lerp(_rig("shield_block_pos", Vector3(-0.18, -0.14, -0.32)), up) + Vector3(bob_x * 0.6, bob_y * 0.6, 0.0)) * fk
		_hand_shield.visible = stex != null
		_hand_shield.texture = stex
		_hand_shield.position = sp
		_hand_shield.rotation = Vector3(0.0, 0.0, lerpf(0.25, 0.0, up))
		_hand_shield.scale = Vector3.ONE * sc * (1.0 + up * 0.35)
		_hand_shield.modulate = Color.WHITE.lerp(Color(1.2, 1.2, 1.2, 1.0), clampf(block_vis, 0.0, 1.0))
	else:
		_hand_shield.visible = false

	# оружие справа (флип через flip_h, без отрицательного scale.x)
	var t := _sws
	if tex == null:
		_hand_weapon.visible = false
		var base2 := Vector2(s.x * 0.8, s.y - 10.0) + Vector2(cos(_bobs * 0.5) * 8.0, absf(sin(_bobs * 0.5)) * 10.0)
		var fp := base2 + Vector2(-60.0 * sin(t * PI), -120.0 - 100.0 * sin(t * PI))
		overlay.draw_rect(Rect2(fp - Vector2(40, 40), Vector2(80, 90)), Color(0.85, 0.65, 0.55))
		overlay.draw_rect(Rect2(fp - Vector2(40, 40), Vector2(80, 90)), Color(0.3, 0.18, 0.15), false, 4.0)
		return

	var base_pos: Vector3 = _rig("weapon_pos", Vector3(0.36, -0.26, -0.52)) + Vector3(bob_x, bob_y, 0.0)
	var ang := 0.1
	var off := Vector3.ZERO
	if typ == "melee" and t > 0.0:
		var p := 1.0 - t
		if p < 0.22:
			ang = 0.1 - 0.6 * (p / 0.22)
			off = Vector3(0.05, 0.06, -0.04) * (p / 0.22)
		elif p < 0.55:
			var q := (p - 0.22) / 0.33
			ang = -0.5 + 1.9 * q
			off = Vector3(0.05 - 0.32 * q, 0.06 - 0.08 * q, -0.04 - 0.08 * q)
		else:
			var r := (p - 0.55) / 0.45
			ang = 1.4 - 1.3 * r
			off = Vector3(-0.27, -0.02, -0.12).lerp(Vector3.ZERO, r)
	elif typ != "melee":
		ang = -0.25 if typ == "bow" else 0.05
		off = Vector3(0.0, -0.08 * t, 0.0)

	_hand_weapon.visible = true
	_hand_weapon.flip_h = true
	_hand_weapon.texture = tex
	_hand_weapon.position = (base_pos + off) * fk
	_hand_weapon.rotation = Vector3(0.0, 0.0, ang)
	_hand_weapon.scale = Vector3.ONE * sc
	# эффекты видно по рукам: сила — красное оружие, огонь/лёд реликвий — отсвет, камень — серые руки, невидимость — прозрачные
	var pulse := 0.5 + 0.5 * sin(_ts * 6.0)
	var wm := Color.WHITE
	if timed.has("strength") or timed.has("berserk"):
		wm = Color(1.0 + 0.6 * pulse, 0.55, 0.5)
	elif bool(S.get("burn", false)):
		wm = Color(1.0 + 0.3 * pulse, 0.85, 0.6)
	elif bool(S.get("chill", false)):
		wm = Color(0.7, 0.9, 1.0 + 0.3 * pulse)
	if timed.has("stone"):
		wm = wm * Color(0.65, 0.65, 0.7)
		_hand_shield.modulate = _hand_shield.modulate * Color(0.65, 0.65, 0.7)
	if timed.has("invis"):
		wm.a = 0.35
		_hand_shield.modulate.a = 0.35
	_hand_weapon.modulate = wm

func _draw_hud(s: Vector2) -> void:
	var c := s * 0.5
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
	# реликвии (последняя подобранная сначала показывается крупно и улетает в свой слот)
	var rx := s.x - 202.0
	var ry := 210.0
	var slot_pos := Vector2(rx, ry)
	for id: String in relics:
		var flying_in := not relic_card.is_empty() and String(relic_card["id"]) == id
		slot_pos = Vector2(rx, ry)
		if not flying_in:
			overlay.draw_texture_rect(_relic_tex(id), Rect2(rx, ry, 24, 24), false)
		rx += 26.0
		if rx > s.x - 40.0:
			rx = s.x - 202.0
			ry += 26.0
	if not relic_card.is_empty():
		var rid: String = relic_card["id"]
		var ct: float = relic_card["t"]
		var fly := clampf((0.6 - ct) / 0.6, 0.0, 1.0)     # последние 0.6 с — полёт в слот
		var big := Vector2(c.x - 40.0, 150.0)
		var pos := big.lerp(slot_pos, fly)
		var sz := lerpf(80.0, 24.0, fly)
		overlay.draw_texture_rect(_relic_tex(rid), Rect2(pos, Vector2(sz, sz)), false)
		if fly <= 0.0 and RELICS.has(rid):
			_txt(Vector2(c.x - 260.0, 236.0), RELICS[rid][0], 22, Color(1.0, 0.85, 0.4), 520.0, HORIZONTAL_ALIGNMENT_CENTER)
			_txt(Vector2(c.x - 260.0, 264.0), RELICS[rid][1], 16, Color(0.9, 0.88, 0.8), 520.0, HORIZONTAL_ALIGNMENT_CENTER)
	# что изменилось в характеристиках
	var ny := 170.0
	for n: Dictionary in stat_notes:
		var col: Color = n["col"]
		col.a = clampf(float(n["t"]), 0.0, 1.0)
		_txt(Vector2(18.0, ny), String(n["text"]), 16, col)
		ny += 20.0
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
		var to_key := false
		if not floor_key and not key_holder.is_empty() and is_instance_valid(key_holder.get("node")):
			tgt = (key_holder["node"] as Node3D).global_position   # люк заперт — сначала к хранителю ключа
			to_key = true
		if tgt == Vector3.INF and boss_alive:
			for e: Dictionary in enemies:
				if String(e["kind"]) == "boss" and is_instance_valid(e["node"]):
					tgt = (e["node"] as Node3D).global_position
		if tgt != Vector3.INF:
			var dist := tgt - player.global_position
			dist.y = 0.0
			var d3 := _compass_step(tgt) - player.global_position   # стрелка — по проходу, а не напрямик сквозь стены
			d3.y = 0.0
			var fw := _look_flat()
			var rt := player.global_transform.basis.x
			var v2 := Vector2(d3.dot(rt), -d3.dot(fw)).normalized()
			var cc := Vector2(c.x, 92.0)
			overlay.draw_circle(cc, 22.0, Color(0, 0, 0, 0.6))
			overlay.draw_arc(cc, 22.0, 0.0, TAU, 48, Color(1, 1, 1), 1.0)
			var sd2 := Vector2(-v2.y, v2.x)
			overlay.draw_colored_polygon(PackedVector2Array([cc + v2 * 17.0, cc - v2 * 8.0 + sd2 * 8.0, cc - v2 * 4.0, cc - v2 * 8.0 - sd2 * 8.0]), Color(0.3, 1.0, 0.5))
			_txt(Vector2(cc.x - 100.0, cc.y + 24.0), "%s · %d м" % ["ключ" if to_key else "босс" if boss_alive and not interacts.any(func(x: Dictionary) -> bool: return String(x["kind"]) == "stairs" or String(x["kind"]) == "exit") else "выход", int(dist.length())], 13, Color(0.6, 1.0, 0.7), 200.0, HORIZONTAL_ALIGNMENT_CENTER)
	if falling > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, clampf(falling * 1.6, 0.0, 0.95)))
	_draw_map(s)

# ───── компас по проходу: поле расстояний до цели (BFS по клеткам, двери считаются проходом),
# стрелка смотрит на клетку в нескольких шагах впереди по кратчайшему пути
var _cmp_flow := PackedInt32Array()
var _cmp_cell := Vector2i(-999, -999)
var _cmp_t := 0.0

func _compass_step(tgt: Vector3) -> Vector3:
	if grid.size() != MAP_W * MAP_H or surface:
		return tgt
	var tc := _cell_of(tgt)
	_cmp_t -= get_process_delta_time()
	if _cmp_flow.size() != MAP_W * MAP_H or tc.distance_to(_cmp_cell) > 2.0 or _cmp_t <= 0.0:
		_cmp_cell = tc
		_cmp_t = 3.0
		var keep := {}
		for dc: Vector2i in doors.keys():
			var di := _idx(dc.x, dc.y)
			keep[di] = grid[di]
			grid[di] = FLOOR
		_cmp_flow = _bfs(tc, 99999, true)
		for di: int in keep:
			grid[di] = keep[di]
	var c := _cell_of(player.global_position)
	if not _inb(c.x, c.y) or _cmp_flow[_idx(c.x, c.y)] < 0:
		return tgt   # отсюда пути нет (или герой вне карты) — как раньше, напрямик
	for step in 5:
		var best := c
		var bd := _cmp_flow[_idx(c.x, c.y)]
		if bd <= 0:
			break
		for d: Vector2i in N4:
			var n := c + d
			if _inb(n.x, n.y):
				var nd := _cmp_flow[_idx(n.x, n.y)]
				if nd >= 0 and nd < bd:
					bd = nd
					best = n
		if best == c:
			break
		c = best
	return tgt if c == tc else _cc(c)

func _layout_hud() -> void:
	var s := overlay.size
	var sz := 50.0
	var x0 := s.x * 0.5 - (sz + 4.0) * HOTBAR * 0.5
	for i in hot_slots.size():
		var hs: Dictionary = hot_slots[i]
		(hs["p"] as Control).position = Vector2(x0 + float(i) * (sz + 4.0), s.y - sz - 18.0)
		_fill_slot(hs, inv[i] if i < inv.size() else {}, i == hot_sel)
		(hs["hint"] as Label).text = str((i + 1) % 10)

func _draw_map(s: Vector2) -> void:
	if explored.size() != MAP_W * MAP_H or grid.size() != MAP_W * MAP_H:
		return   # карта ещё строится (размер мира поменялся)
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
		var mr := Rect2(origin - Vector2(8, 8), Vector2(MAP_W, MAP_H) * cell_px + Vector2(16, 16))
		overlay.draw_rect(mr, Color(0, 0, 0, 0.6))
		overlay.draw_rect(mr.grow(-0.5), Color(1, 1, 1), false, 1.0)
	else:
		var rad := 22
		x0 = maxi(0, pc.x - rad)
		y0 = maxi(0, pc.y - rad)
		x1 = mini(MAP_W, pc.x + rad + 1)
		y1 = mini(MAP_H, pc.y + rad + 1)
		var center := Vector2(s.x - 110.0, 110.0)
		origin = center - (Vector2(pc) + Vector2(0.5, 0.5)) * cell_px
		overlay.draw_rect(Rect2(center - Vector2(92, 92), Vector2(184, 184)), Color(0, 0, 0, 0.6))
		overlay.draw_rect(Rect2(center - Vector2(92, 92), Vector2(184, 184)).grow(-0.5), Color(1, 1, 1), false, 1.0)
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
			if surface and surf_bmap.size() == grid.size() and not surf_themes.is_empty():
				# надмир: цвет биома, выше — светлее, вода — синяя
				if pool_map[i] == 1:
					col = Color(0.2, 0.45, 0.8)
				else:
					var tc: Color = surf_themes[mini(surf_bmap[i], surf_themes.size() - 1)]["floor"]
					col = tc.darkened(0.25).lightened(clampf(floor_h[i] * 0.03, 0.0, 0.45))
					if surf_road.size() == grid.size() and surf_road[i] == 1:
						col = _wdef().road_color.lightened(0.1)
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
	if surface:
		# надмир: входы в пещеры, вышки, святилища, руины (открытые на карте)
		for mk: Dictionary in surf_marks:
			var mc: Vector2i = mk["cell"]
			if explored[_idx(mc.x, mc.y)] == 0:
				continue
			var p3 := origin + (Vector2(mc) + Vector2(0.5, 0.5)) * cell_px
			if not big_map and not clip.has_point(p3):
				continue
			var done := poi_done.has(String(mk.get("poi", "-")))
			var r3 := maxf(3.0, cell_px * 1.1)
			match String(mk["kind"]):
				"cave":
					overlay.draw_rect(Rect2(p3 - Vector2(r3, r3), Vector2(r3, r3) * 2.0), Color(0.1, 0.05, 0.12))
					overlay.draw_rect(Rect2(p3 - Vector2(r3, r3), Vector2(r3, r3) * 2.0), Color(0.85, 0.6, 1.0), false, 1.0)
				"tower":
					overlay.draw_colored_polygon(PackedVector2Array([p3 + Vector2(0, -r3 * 1.3), p3 + Vector2(r3, r3), p3 + Vector2(-r3, r3)]),
						Color(1, 1, 1) if not bool(mk.get("done", false)) else Color(0.6, 0.6, 0.6))
				"shrine":
					overlay.draw_circle(p3, r3 * 0.8, Color(0.4, 0.95, 1.0) if not done else Color(0.4, 0.45, 0.5))
				"village":
					overlay.draw_rect(Rect2(p3 - Vector2(r3, r3), Vector2(r3, r3) * 2.0), Color(1.0, 0.85, 0.4) if _village_saved(int(mk["village"])) else Color(0.6, 0.5, 0.3))
				"boss":
					if not done:
						overlay.draw_circle(p3, r3 * 1.2, Color(0.9, 0.1, 0.1))
						overlay.draw_circle(p3, r3 * 0.5, Color(1, 1, 1))
				"wtower":
					overlay.draw_circle(p3, r3 * 1.6, Color(0.6, 0.3, 1.0))
					overlay.draw_circle(p3, r3 * 0.7, Color(0.1, 0.0, 0.15))
				"ruin":
					overlay.draw_rect(Rect2(p3 - Vector2(r3, r3) * 0.8, Vector2(r3, r3) * 1.6), Color(0.85, 0.55, 0.3) if not done else Color(0.45, 0.38, 0.3), false, 2.0)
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
