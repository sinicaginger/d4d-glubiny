extends "res://scripts/dungeon/12z9f_mob_camps.gd"
# ЧЕТЫРЕ СТИХИИ: удар героя, одежда, друзья под ударом, значки, стихия оружию. Правило и числа — config/elements.tres (ElementsDef).
# Удар друга — _el_k в 12n4c_friend_grow.gd: друг и его способности умножают сами, здесь их второй раз не трогаем (_el_pal).
# ДЛЯ ДРУГИХ ФАЙЛОВ: _elm() — настройки, _el_foe(враг), _el_item(вещь), _el_land(клетка) → 0 — никакая, 1 огонь, 2 вода, 3 земля, 4 гроза.

const EL_BY := {"fire": 1, "ice": 2, "poison": 3, "bolt": 4, "storm": 4, "spark": 4}
const EL_HIT: Array[String] = ["", "fire", "ice", "poison", "bolt"]
const EL_GIVE := 20                 # RecipeDef.gives: стихия оружию в руке

var _el_pal := false                # сейчас бьют друзья
var _el_pal_k := 1.0
var _el_src := {}                   # чей сейчас ход: кто ударил друга
var _el_lands := {}                 # биом → стихия

# ───── ЧТО КАКОЙ СТИХИИ ─────

func _el_item(it: Dictionary) -> int:
	if it.is_empty() or not _elm().enabled:
		return 0
	if it.has("ench") or it.has("elem"):
		return int(EL_BY.get(String(it.get("ench", it.get("elem", ""))), 0))
	if bool(it.get("poison", false)):
		return 3
	var d := _lt_def(String(it["thing"])) if it.has("thing") else null
	return d.element if d != null else 0

# стихия земли: какой больше среди тех, кто там живёт
func _el_land(cell: Vector2i) -> int:
	if not _elm().enabled:
		return 0
	var b: SurfaceBiomeDef = _surf_biome_at(cell) if surface else null
	return _el_most(b.field_mobs if b != null else biome.get("mobs", []), b.id if b != null else String(biome.get("name", "")))

func _el_most(mobs: Array, key: String) -> int:
	if not _el_lands.has(key):
		var n := [0, 0, 0, 0, 0]
		for id: String in mobs:
			var d: EnemyDef = Game.enemy_defs.get(id)
			if d != null and d.nature > 0:
				n[d.nature] += 1
		_el_lands[key] = n.find(n.max()) if int(n.max()) > 0 else 0
	return _el_lands[key]

func _el_foe(e: Dictionary) -> int:
	var i := super(e)
	if i == 0 and _elm().enabled and String(e["kind"]) == "boss":      # хозяин пещеры — той же стихии, что и пещера
		return _el_land(_cell_of((e["node"] as Node3D).global_position))
	return i

# ───── УДАР ГЕРОЯ ─────

func _fr_tick(delta: float) -> void:
	_el_pal = true
	super(delta)
	_el_pal = false

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, push: float, stun := 0.0, elem := "") -> void:
	if not _elm().enabled:
		super(e, base, dir, push, stun, elem)
		return
	if _el_pal:      # доля, которую друзья могут снять (12z5_gear.gd), тоже зависит от стихии: _gear_left ниже
		_el_pal_k = _el_k(int(EL_BY.get(elem, 0)), e)
		super(e, base, dir, push, stun, elem)
		_el_pal_k = 1.0
		return
	var a := int(EL_BY.get(elem, 0))
	if elem == "arrow":
		a = _el_item(_weapon())
		if a > 0:
			elem = EL_HIT[a]
	var k := _el_k(a, e)
	_el_say(k, e)
	super(e, base * k, dir, push, stun, elem)

func _gear_left(e: Dictionary) -> float:
	return super(e) + float(e["max_hp"]) * _gear().friend_part * (_el_pal_k - 1.0)

# сравнение вещей в окошке: «Пенёк: 2 удара вместо 4»
func _gear_dmg(w: Dictionary, lv: int) -> float:
	var d: EnemyDef = Game.enemy_defs.get(_gear_foe)
	return super(w, lv) * (_elm().k(_el_item(w), d.nature) if d != null else 1.0)

# ───── УДАР ПО ГЕРОЮ И ДРУЗЬЯМ ─────

# какую долю урона стихии foe снимает надетое
func _el_guard(foe: int) -> float:
	if foe <= 0:
		return 0.0
	var n := 0
	for it: Dictionary in equip.values():
		if ElementsDef.beats(_el_item(it)) == foe:
			n += 1
	return minf(_elm().guard_max, _elm().guard * float(n))

func _hurt_player(amount: float, from_pos: Vector3, src: Dictionary = {}, blockable := true) -> void:
	if _elm().enabled:
		var foe := _el_foe(src) if src.has("kind") else 0
		if src.is_empty() and last_hit_by != "":      # снаряд помнит только имя стрелявшего
			for e: Dictionary in enemies:
				if String(e["name"]) == last_hit_by:
					foe = _el_foe(e)
					break
		amount *= 1.0 - _el_guard(foe)
	super(amount, from_pos, src, blockable)

func _enemy_ai(e: Dictionary, en: Node3D, pos: Vector3, dir: Vector3, dist: float, delta: float) -> void:
	_el_src = e
	super(e, en, pos, dir, dist, delta)
	_el_src = {}

func _fr_hurt(f: Dictionary, amount: float, from: Vector3, lvl: int) -> void:
	if not _el_src.is_empty():
		amount *= _elm().k(_el_foe(_el_src), (f["def"] as CreatureDef).element)
	super(f, amount, from, lvl)

# ───── ЗНАЧКИ ─────

func _plate_update(e: Dictionary, pp: Vector3, delta: float) -> void:
	super(e, pp, delta)
	var s: Sprite3D = e.get("el_pic")
	var el := _el_foe(e) if _elm().icons_foes else 0
	if el == 0 or not e.has("plate") or not is_instance_valid(e["plate"]):
		if s != null:
			s.hide()
		return
	var lab: Label3D = e["plate"]
	var near := (e["node"] as Node3D).global_position.distance_squared_to(pp) < _elm().icon_far * _elm().icon_far
	var aim := not lock_e.is_empty() and is_same(lock_e, e)
	if bool(e.get("dormant", false)) or bool(e.get("under", false)) or not (near or aim or lab.visible):
		if s != null:
			s.hide()
		return
	if s == null:
		s = Sprite3D.new()
		s.name = "Element"
		s.set_meta("no_vs", true)      # иначе игра соберёт из значка кубики (13b_voxel_sprites.gd)
		s.layers = LAYER_MARKS
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.fixed_size = true
		s.no_depth_test = true
		s.shaded = false
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		s.render_priority = WorldText.TEXT
		s.position = lab.position
		(e["node"] as Node3D).add_child(s)
		e["el_pic"] = s
	var key := [el, aim, lab.visible, lab.text, plate_k, _elm().icon_size]
	if e.get("el_key") != key:
		e["el_key"] = key
		s.texture = _elm().foe_icon(el) if aim else _elm().icon(el)
		var px := _elm().icon_size / float(s.texture.get_height())      # точек подписи в точке значка
		s.pixel_size = PLATE_PX * plate_k * px
		var up := BAR_H + 4.0 + _elm().icon_size * 0.5
		if lab.visible:
			up += (e.get("plate_sz", Vector2.ZERO) as Vector2).y
		s.offset = Vector2(0, up / px)
	s.show()

# треугольник над целью встаёт над значками, а не поверх них
func _lock_tick(delta: float) -> void:
	super(delta)
	var s: Variant = lock_e.get("el_pic")
	if is_instance_valid(s) and (s as Sprite3D).visible and lock_mark != null and is_instance_valid(lock_mark):
		lock_mark.offset.y += (_elm().icon_size + 6.0) * PLATE_PX / 0.004

# значок в углу. box — ячейка или картинка вещи
func _el_corner(box: Control, el: int, part: float, seen := 1.0) -> void:
	var t := box.get_node_or_null("El") as TextureRect
	if el == 0:
		if t != null:
			t.hide()
		return
	if t == null:
		t = TextureRect.new()
		t.name = "El"
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(t)
	var px := roundf(minf(box.size.x, box.size.y) * part)
	t.size = Vector2(px, px)
	t.position = Vector2(box.size.x - px - 3.0, 3.0)
	t.texture = _elm().icon(el)
	t.modulate.a = seen
	t.show()

func _fill_slot(w: Dictionary, it: Dictionary, sel := false) -> void:
	super(w, it, sel)
	var el := _el_item(it) if _elm().icons_items else 0
	var k := 1.0
	if _elm().hot_hint and scr == "play" and not lock_e.is_empty() and String(it.get("slot", "")) == "weapon":   # цель выбрана: видно, чем её бить
		k = _el_k(el, lock_e)
	_el_corner(w["p"], el, 0.6 if k > 1.0 else 0.38, 0.45 if k < 1.0 else 1.0)

func _card_tick() -> void:
	super()
	if _card != null and _card.visible:
		var it := _card_item(_card_cell())
		_el_corner(_card.get_node("%Pic"), _el_item(it) if _elm().icons_items else 0, 0.22)

func _card_text(it: Dictionary, shop := false) -> Array[String]:
	var t := super(it, shop)
	var el := _el_item(it)
	if el > 0:
		t[2] = _el_word(it, el) + "\n" + t[2]
	return t

# «Огонь: сильнее против Земли», у одежды «Огонь: держит удары Земли»
func _el_word(it: Dictionary, el: int) -> String:
	return "%s: %s %s" % [_elm().title(el), "сильнее против" if it.has("dmg") else "держит удары", _elm().against[ElementsDef.beats(el) - 1]]

func _fr_bars() -> Array:
	var out := super()
	if _elm().enabled and _elm().icons_friends:
		for r: Dictionary in out:
			var d := _cr_def(r["id"])
			r["el"] = _elm().icon(d.element) if d != null else null
	return out

# ───── СТИХИЯ ОРУЖИЮ ─────

func _recipe_on(r: RecipeDef) -> bool:
	return super(r) and (r.gives != EL_GIVE or _elm().enabled and _elm().imbue)

func _el_takes(it: Dictionary) -> bool:
	return String(it.get("slot", "")) == "weapon" and String(it.get("type", "melee")) in ["melee", "bow"] and not it.has("keep")

# оружие в руке, которому можно дать стихию
func _el_blade() -> Dictionary:
	var it: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	return it if _el_takes(it) else {}

# карточка цели: стихию получает оружие без стихии, в руке или первое в хотбаре
func _el_to_plain() -> void:
	if not _el_blade().is_empty() and _el_item(_el_blade()) == 0:
		return
	for plain: bool in [true, false]:
		for i in mini(HOTBAR, inv.size()):
			if _el_takes(inv[i]) and (_el_item(inv[i]) == 0 or not plain):
				hot_sel = i
				_recalc()
				return

func _recipe_can(r: RecipeDef) -> bool:
	if r.gives == EL_GIVE:
		var w := _el_blade()
		if w.is_empty() or _el_item(w) == int(r.item):
			return false
	return super(r)

func _recipe_do(r: RecipeDef) -> bool:
	if r.gives != EL_GIVE:
		return super(r)
	if not _recipe_can(r):
		return false
	var needs := _recipe_needs(r)
	for id: String in needs:
		_mat_take(id, int(needs[id]))
	sv["gold"] = int(sv.get("gold", 0)) - r.gold
	var what := _el_give(_el_blade(), int(r.item))
	_log(what, _elm().color(int(r.item)))
	Audio.play("gather", player.global_position)
	_craft_note(what)
	_recalc()
	_hero_save()
	return true

func _el_give(it: Dictionary, el: int) -> String:
	it["ench"] = EL_HIT[el]
	it.erase("poison")
	var was := String(it["name"]).get_slice(": ", 0) if it.has("el_own") else String(it["name"])
	it["el_own"] = true
	it["name"] = "%s: %s" % [was, _elm().title(el).to_lower()]
	if it.get("ov") is Dictionary:
		it["ov"]["W"] = _elm().color(el).lightened(0.35)
	return String(it["name"])

func _craft_row(r: RecipeDef) -> Dictionary:
	var row := super(r)
	if r.gives == EL_GIVE and _recipe_open(r):
		var el := int(r.item)
		var w := _el_blade()
		row["icon"] = _elm().icon(el)
		row["effect"] = "%s. Сильнее против %s" % [_iname(w) if not w.is_empty() else "Возьми оружие в руку", _elm().against[ElementsDef.beats(el) - 1]]
		if not w.is_empty() and _el_item(w) == el:
			row["effect"] = "%s: эта стихия уже есть" % _iname(w)
		row["can"] = _recipe_can(r)
	return row

func _recipe_icon(r: RecipeDef) -> Texture2D:
	return _elm().icon(int(r.item)) if r.gives == EL_GIVE else super(r)

# ───── ПЕРВЫЕ НАХОДКИ ─────
# Чтобы стихию можно было выбирать с первых минут: первые сундуки и большие вещи в хламе дают простое оружие разных стихий (first_finds).

var _el_had := {}      # стихия → у героя уже было такое оружие
var _el_gifts := 0     # сколько первых находок уже отдано
var _el_gift: LootThingDef = null

func _prog_save(h: Dictionary) -> void:
	super(h)
	h["el_had"] = _el_had.keys()
	h["el_gifts"] = _el_gifts

func _prog_load(h: Dictionary) -> void:
	super(h)
	_el_had = {}
	for i: Variant in h.get("el_had", []):
		_el_had[int(i)] = true
	_el_gifts = int(h.get("el_gifts", 0))
	_el_gift = null

func _el_was(el: int) -> bool:
	for it: Dictionary in inv:
		if String(it.get("slot", "")) == "weapon" and _el_item(it) > 0:
			_el_had[_el_item(it)] = true
	return _el_had.has(el)

func _el_next() -> LootThingDef:
	var l := _elm().first_finds
	while _elm().enabled and _lt_on() and _el_gifts < l.size():
		var d := _lt_def(l[_el_gifts])
		_el_gifts += 1
		if d != null and d.kind == 0 and not _el_was(d.element):
			return d
	return null

func _lt_pick(here: Array[String], q: int, supply: bool, skip: Array) -> LootThingDef:
	if _el_gift != null and not supply:
		var d := _el_gift
		_el_gift = null
		return d
	return super(here, q, supply, skip)

func _lt_chest(it: Dictionary, at: Vector3, q: int) -> bool:
	_el_gift = _el_next()
	var done := super(it, at, q)
	if _el_gift != null:      # вещи выпали случайные, а находка ещё ждёт
		_drop_item(at, _lt_make(_el_gift))
		_el_gift = null
	return done

func _scr_crash(s: Dictionary, away: Vector3) -> void:
	super(s, away)
	if (s["kind"] as ScrapKindDef).main:
		_el_gift = _el_next()
		if _el_gift != null:
			_scr_throw(s, ["thing", 1], away)
			_el_gift = null

# пока грозы у героя не было, провод есть в любом хламе: первую стихию собирают без кирки
func _el_wire() -> bool:
	return _elm().enabled and _elm().imbue and _elm().first_wire and not _el_was(4)

func _scr_fill(k: ScrapKindDef) -> Array:
	var out := super(k)
	if _el_wire() and not out.any(func(e: Array) -> bool: return e[0] == "copper"):
		out.push_front(["copper", 1])
	return out
