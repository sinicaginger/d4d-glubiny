extends "res://scripts/dungeon/12z9f_mob_camps.gd"
# СЕРДЦА ЛОГОВ (config/hearts.tres, HeartsDef): победил хозяина — в рюкзаке сердце, из него мастерят одно чудо на выбор (рецепты gives = 12).
# Отданные сердца помнит герой: poi_done "hr:<x,y зоны>". Нет места в рюкзаке — сердце ждёт. За логова, зачищенные раньше, отдаётся тоже.

const HRT_FILE := "res://config/hearts.tres"
const HRT_MAT := "heart"
const HRT_GIVES := 12

var _hrt_d: HeartsDef = null
var _hrt_md := ""
var _hrt_t := 1.0
var _hrt_full := false     # про полный рюкзак уже сказано

func _hrt() -> HeartsDef:
	if _hrt_d == null:
		_hrt_d = load(HRT_FILE) as HeartsDef if ResourceLoader.exists(HRT_FILE) else null
		if _hrt_d == null:
			_hrt_d = HeartsDef.new()
			_hrt_d.enabled = false
	return _hrt_d

func _hrt_on() -> bool:
	return _hrt().enabled and _wdc().enabled and _rm_on() and _materials().has(HRT_MAT)

# ───── ОТДАТЬ ─────

func _hrt_give() -> void:
	for r: Dictionary in realms:
		var key := "hr:" + String(r["key"]).trim_prefix("rm:")
		if not _rm_clear_done(r) or poi_done.has(key):
			continue
		if not _add_to_inv(_mat_item(HRT_MAT, _hrt().per_lair)):
			if not _hrt_full:
				_hrt_full = true
				_say(_hrt().no_room, 3.0)
			return
		poi_done.append(key)
		_hrt_full = false
		var at := player.global_position + Vector3(0, 0.6, 0)
		_burst(at, Color(1.0, 0.45, 0.5), 26, 3.6)
		_bell(at, RIDDLE_NOTES[4])
		_news("heart", "craft", _mat_title(HRT_MAT), HRT_MAT, 1, "{name}")
		_hero_save()
		return   # по одному, чтобы каждое было слышно

func _rm_win(r: Dictionary, pos: Vector3, xp_too: bool) -> void:
	super(r, pos, xp_too)
	_hrt_t = 1.6   # сначала падает добыча

func _car_frame(delta: float) -> void:
	super(delta)
	_hrt_t -= delta
	if _hrt_t > 0.0 or scr != "play" or player == null or player_hp <= 0.0:
		return
	_hrt_t = 1.0
	if OS.has_feature("editor"):
		var md := FileWatch.md5(HRT_FILE)
		if _hrt_md != "" and md != _hrt_md:
			Game.reread(HRT_FILE)
			_hrt_d = null
		_hrt_md = md
	if _hrt_on():
		_hrt_give()

# ───── СДЕЛАТЬ ─────

# уже своё чудо второй раз не делают
func _recipe_on(r: RecipeDef) -> bool:
	if r.gives != HRT_GIVES:
		return super(r)
	var d := _wd_def(r.item)
	return _hrt_on() and d != null and d.enabled and not _wd_has(r.item) and super(r)

func _recipe_make(r: RecipeDef) -> Dictionary:
	return _make_wonder(r.item) if r.gives == HRT_GIVES else super(r)

func _craft_row(r: RecipeDef) -> Dictionary:
	var row := super(r)
	if r.gives == HRT_GIVES and _recipe_open(r):
		row["effect"] = _wd_does(_wd_def(r.item))
	return row

func _hrt_recipes() -> Array:
	return _recipes(1).filter(func(r: RecipeDef) -> bool: return r.gives == HRT_GIVES and _recipe_on(r) and _recipe_open(r))

# есть сердце, и хватает хотя бы на одно чудо
func _hrt_can() -> bool:
	return _hrt_on() and _mat_count(HRT_MAT) > 0 and _hrt_recipes().any(_recipe_can)

# ───── ЗЕРКАЛЬЦЕ ВЕДЁТ К СВОЕЙ КРОВАТИ ─────

func _mirror_door() -> Vector3:
	var p := _dom_bed_at()
	return p if p != Vector3.INF else super()

func _hrt_trial() -> String:
	return "Сердце в рюкзаке" if _add_to_inv(_mat_item(HRT_MAT, 1)) else "В рюкзаке нет места"
