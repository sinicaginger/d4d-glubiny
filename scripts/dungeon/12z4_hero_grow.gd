extends "res://scripts/dungeon/12z3_death.gd"
# НАХОДКИ ВМЕСТО УРОВНЕЙ. Настройки — config/hero_grow.tres (HeroGrowDef). Галочка снята — всё считается по уровню, как раньше.
# level, xp и характеристики без уровней ничего не дают, но ждут в сохранении. Сила — от вещей и друзей (12z6_build.gd), находка — приятная мелочь.
# В герое: grown — {откуда: true}. Ключ начинается с мира, поэтому в другом мире то же место даст находку снова.
# ДЛЯ ДРУГИХ ФАЙЛОВ: _grow_find("root|x,y", где) — подарить находку; второй раз за тот же ключ не даёт. Больше ничего делать не нужно:
# она сразу записана в сохранение, вылетает из этого места и сама летит к герою.
# _lv_on() — есть ли уровни, _might() — сила героя, если мерить уровнем врагов, _body_lvl() — то же без оружия, _dmg_up(оружие) — прибавка к урону.

const HG_FILE := "res://config/hero_grow.tres"

var grown := {}
var _hg_d: HeroGrowDef = null
var _hg_fly: Array[Dictionary] = []    # летит к герою: {node, t, from}; пока не долетела, полоски прежние
var _hg_md := ""
var _hg_hot_t := 0.0
var _hg_mt := -9.0
var _hg_mv := 1

func _hgd() -> HeroGrowDef:
	if _hg_d == null:
		_hg_d = load(HG_FILE) as HeroGrowDef if ResourceLoader.exists(HG_FILE) else null
		if _hg_d == null:
			_hg_d = HeroGrowDef.new()
			_hg_d.enabled = false
	return _hg_d

func _lv_on() -> bool:
	return not _hgd().enabled

# ───── СКОЛЬКО ПРИБАВЛЕНО ─────

# n находок — столько раз полная прибавка
func _hg_k(n: int) -> float:
	var d := _hgd()
	return float(mini(n, d.full)) + float(maxi(0, n - d.full)) * d.later

# (HP, выносливость) от находок
func _grow_sum() -> Vector2:
	if _lv_on():
		return Vector2.ZERO
	return (Vector2(_hgd().hp, _hgd().stamina) * _hg_k(maxi(0, grown.size() - _hg_fly.size()))).round()

func _prog_bonus() -> Dictionary:
	var b := super()
	b["hp"] = float(b["hp"]) + _grow_sum().x
	return b

func _recalc() -> void:
	super()
	MAX_STAMINA += _grow_sum().y
	_hg_mt = -9.0

# ───── СИЛА БЕЗ УРОВНЯ ─────

func _body_lvl() -> int:
	if _lv_on():
		return level
	return 1 + int(maxf(0.0, max_hp - BASE_HP) / maxf(1.0, _hgd().hp_per_level))

# оружие тянет вверх, но без здоровья далеко не уйдёшь, и наоборот: берём середину
func _might() -> int:
	if _lv_on():
		return level
	if _t - _hg_mt > 0.5 or _t < _hg_mt:
		_hg_mt = _t
		_hg_mv = maxi(1, roundi((_thing_lvl(_rm_worn("weapon")) + float(_body_lvl())) * 0.5))
	return _hg_mv

# из какой силы родом вещь. На старых не написано: считаем обратно по цене (05_items.gd: value = 18 × (_power + 0.22 × редкость) × …)
func _thing_lvl(it: Dictionary) -> float:
	if it.has("il"):
		return float(it["il"])
	if not it.has("value") or not it.has("rarity"):
		return 1.0
	var r := float(it["rarity"])
	return clampf(1.0 + (float(it["value"]) / (18.0 * (1.0 + r * 1.6)) - 0.22 * r - 1.0) / 0.16, 1.0, 100.0)

func _dmg_up(w: Dictionary) -> float:
	if _lv_on():
		return super(w)
	var lv := _thing_lvl(w) if w.has("n") or w.has("il") else float(_body_lvl())   # кулаки растут вместе с героем
	return (lv - 1.0) * _hgd().weapon_damage

func _near_lvl() -> int:
	if _lv_on():
		return level
	return _land_level(_cell_of(player.global_position)) if surface and player != null else floor_level

# ───── ОПЫТА НЕТ ─────

# герою не идёт, но за что было — в журнале, если об этом ещё не сказано
func _gain_xp(amount: int, kind := "", name_ := "", told := false) -> void:
	if _lv_on():
		super(amount, kind, name_, told)
	elif not told and (amount > 0 or kind == "foe"):
		_xp_log(0, kind, name_)

# эликсир опыта: с уровнями — уровень герою, без них — по уровню каждому другу рядом
func _xp_potion() -> void:
	if _lv_on():
		_gain_xp(_xp_need() - xp, "potion")
		return
	for f: Dictionary in _fr:
		var a := _gr_at(f["id"])
		_gr_add(f["id"], float(a[2]) - float(a[1]))

func _prog_level_up() -> void:
	if _lv_on():
		super()

# ───── НАХОДКА ─────

func _hg_key(key: String) -> String:
	return "%s|%s" % [Game.world_slot, key]

func _grow_find(key: String, at: Vector3, wait := 0.0) -> bool:
	var d := _hgd()
	var k := _hg_key(key)
	if _lv_on() or try_biome != null or grown.has(k) or key.begins_with("root|") and not d.from_root:
		return false
	grown[k] = true
	var root := Node3D.new()
	root.name = "DreamSeed"
	world_root.add_child(root)
	root.global_position = at
	root.visible = false
	var body := IconVox.body(IconVox.icon([d.icon], {}, null))
	if body != null:
		var th := VoxThing.make(body, Vector3.ONE * d.size, false, _vs_material(true))
		th.name = "Thing"
		th.set_instance_shader_parameter("glow", 1.1)
		th.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(th)
	var h := Sprite3D.new()
	h.texture = _glow_halo_tex()
	h.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	h.shaded = false
	h.modulate = Color(d.color.lerp(Color.WHITE, 0.45), 0.9)
	h.pixel_size = d.size * 4.5 / 64.0
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(h)
	var l := OmniLight3D.new()
	l.light_color = d.color
	l.light_energy = 2.2
	l.omni_range = 6.0
	root.add_child(l)
	_hg_fly.append({"node": root, "t": -wait, "from": at})
	_hero_save()
	return true

const HG_RISE := 1.1       # поднимается и раскрывается
const HG_HANG := 2.0       # висит, чтобы её рассмотреть
const HG_FLY := 2.7        # долетела

func _hg_tick(delta: float) -> void:
	for i in range(_hg_fly.size() - 1, -1, -1):
		var f := _hg_fly[i]
		if not is_instance_valid(f["node"]):    # мир сменился, пока летела
			_hg_fly.remove_at(i)
			_recalc()
			continue
		var n := f["node"] as Node3D
		var was := float(f["t"])
		f["t"] = was + delta
		var t := float(f["t"])
		if t < 0.0:
			continue
		if was <= 0.0:
			n.visible = true
			_burst(n.global_position, _hgd().color, 14, 3.0)
			Audio.play("spark", n.global_position)
		var up := (f["from"] as Vector3) + Vector3(0, 1.5, 0)
		n.rotation.y = t * 2.2
		if t < HG_RISE:
			var k := ease(t / HG_RISE, 0.35)
			n.global_position = (f["from"] as Vector3).lerp(up, k)
			n.scale = Vector3.ONE * lerpf(0.25, 1.0, k)
		elif t < HG_HANG:
			n.global_position = up + Vector3(0, sin((t - HG_RISE) * 4.0) * 0.06, 0)
		elif t < HG_FLY:
			var k := pow((t - HG_HANG) / (HG_FLY - HG_HANG), 2.0)
			n.global_position = up.lerp(player.global_position + Vector3(0, 0.2, 0), k)
			if Vanish.on():
				Vanish.dim(n, smoothstep(0.5, 1.0, k))
			else:
				n.scale = Vector3.ONE * lerpf(1.0, 0.35, k)
		else:
			_hg_fly.remove_at(i)
			n.queue_free()
			_hg_got()

func _hg_got() -> void:
	var d := _hgd()
	# в _grow_sum эта находка уже есть: вычитаем, чтобы назвать, сколько прибавила именно она
	var one := (Vector2(d.hp, d.stamina) * (_hg_k(grown.size() - _hg_fly.size()) - _hg_k(maxi(0, grown.size() - _hg_fly.size() - 1)))).round()
	_recalc()
	stat_notes = stat_notes.filter(func(n: Dictionary) -> bool: return not String(n["text"]).ends_with(" HP"))   # то же скажет надпись
	player_hp = minf(max_hp, player_hp + maxf(one.x, max_hp * CFG.level_up_heal))
	stamina = MAX_STAMINA
	_burst(player.global_position + Vector3(0, 0.3, 0), d.color, 34, 5.0)
	Audio.play("level_up")
	var words := d.line.replace("{hp}", str(int(one.x))).replace("{st}", str(int(one.y)))
	_rm_say = []      # «Логово пусто» уже показано
	_title(d.title + "\n" + words, 3.5)

# ───── ОТКУДА ─────

func _rm_win(r: Dictionary, pos: Vector3, xp_too: bool) -> void:
	var fresh := not _rm_clear_done(r)
	super(r, pos, xp_too)
	if fresh and _hgd().from_lair:
		_grow_find("lair|" + String(r["key"]), pos + Vector3(0, 0.4, 0), 6.0 if not _rm_say.is_empty() else 1.0)

func _on_boss_dead(pos: Vector3) -> void:
	super(pos)
	if world_on and not surface and not _rm_on() and _hgd().from_lair and run_floor >= last_floor:   # мир без зон: за хозяина пещеры
		_grow_find("cave|%d,%d" % [cave_from.x, cave_from.y], pos + Vector3(0, 0.4, 0), 1.0)

# какие из стоящих в мире сундуков хранят находку: по одному на зону. Новых сундуков не ставим, ничего не сдвигается
func _glade_build() -> void:
	super()
	_hg_chests()

func _hg_chests() -> void:
	for it: Dictionary in interacts:
		if it.has("grow"):
			it.erase("grow")
			it["quality"] = int(it["grow_q"])
	var d := _hgd()
	if _lv_on() or not d.from_chest or not world_on or not surface or try_biome != null or Game.nature_only():
		_lt_redress(false)
		return
	var start := wild_cell if wild_cell.x >= 0 else village_cell
	var best := {}
	for it: Dictionary in interacts:
		if String(it.get("kind", "")) != "chest" or bool(it.get("open", false)) or it.get("mimic") != null or not it.has("poi") or String(it["poi"]).begins_with("sky"):
			continue
		var c := _cell_of(it["pos"])
		if Vector2(c - start).length() * CELL < d.chest_from:
			continue
		var k := _hg_part(c)
		if k == "" or grown.has(_hg_key(k)) or float(posmod(hash([k, int(surf_loc.get("seed", 1)), "seed"]), 1000)) >= _hg_share(c) * 1000.0:
			continue
		var s := posmod(hash([String(it["poi"]), k]), 1000003)
		if not best.has(k) or s > int(best[k][0]):
			best[k] = [s, it]
	for k: String in best:
		var it: Dictionary = best[k][1]
		it["grow"] = k
		it["grow_q"] = it["quality"]
		it["quality"] = 2     # золочёный сундук: такой и так лежит в дальних местах
	_lt_redress(false)

func _hg_share(c: Vector2i) -> float:
	return _hgd().chest_share if _rm_on() and _land_level(c) > _rmd().first + _rmd().step else 1.0

# чья это часть мира
func _hg_part(c: Vector2i) -> String:
	if _rm_on():
		var r := realms[_rm_id(c)]
		return "" if bool(r["tiny"]) else "chest|" + String(r["key"])
	var v := Vector2(c - village_cell)
	return "chest|side%d" % posmod(int(floor(v.angle() / (TAU / 8.0))), 8)

func _interact() -> void:
	var it := cur_interact
	var k := String(it.get("grow", ""))
	super()
	if k != "" and bool(it.get("open", false)):
		it.erase("grow")
		_grow_find(k, (it["pos"] as Vector3) + Vector3(0, 0.3, 0), 0.7)

# ───── СОХРАНЕНИЕ И КАДР ─────

func _prog_save(h: Dictionary) -> void:
	super(h)
	h["grown"] = grown.keys()

func _prog_load(h: Dictionary) -> void:
	super(h)
	grown = {}
	_hg_fly.clear()
	for k: Variant in (h["grown"] if h.get("grown") is Array else []):
		grown[String(k)] = true

func _inv_rows() -> Array:
	var rows := super()
	if not _lv_on():
		rows.insert(1, ["ST", "%d / %d" % [int(stamina), int(MAX_STAMINA)]])
		if not grown.is_empty():
			rows.append([_hgd().title, str(grown.size())])
	return rows

func _car_frame(delta: float) -> void:
	super(delta)
	if player != null and not _hg_fly.is_empty() and scr == "play":
		_hg_tick(delta)
	if not OS.has_feature("editor"):
		return
	_hg_hot_t += delta
	if _hg_hot_t < 1.0:
		return
	_hg_hot_t = 0.0
	var md := FileWatch.md5(HG_FILE)
	if _hg_md != "" and md != _hg_md:
		Game.reread(HG_FILE)
		_hg_d = null
		if surface:
			_hg_chests()
		_recalc()
		stamina = minf(stamina, MAX_STAMINA)
	_hg_md = md
