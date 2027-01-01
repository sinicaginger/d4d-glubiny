extends "res://scripts/dungeon/12z9l_chapel.gd"
# НОЧЬ С ПУСТЫМИ РУКАМИ. Настройки — config/camp.tres: «Костёр из веток», «Сон у костра».
# Ветки лежат в траве днём и ночью, их поднимают голыми руками; из пары выходит костёр (рецепт 29_koster). Что взяли, к утру нападает снова.
# У своего костра ночью первая строка окна крафта — уснуть до утра. Бодрость возвращается хуже, чем в палатке и дома, а место, где герой приходит в себя после гибели, не меняется.
# Цель под картой в страшную ночь — 13e4_night_goal.gd.

const TW_MAT := "twig"
const TW_SEE := 42.0                    # ветки появляются в этом круге, м
const TW_BARE := 20.0                   # ближе этого трава вокруг ветки примята, м
const TW_FIRE := "29_koster"            # рецепт костра
const TW_OLD := {"wood": 2, "coal": 1}  # из чего костёр, когда веток в мире нет

const FN_ID := "*sleep"                # строка сна в окне крафта
const FN_BUSY := "Рядом кто-то есть, не до сна"

var _tw_spots := {}      # участок → [вещи на нём]
var _tw_got := {}        # участок → сколько веток с него уже взяли сегодня
var _tw_near: Array[Vector3] = []   # ближние ветки: над ними трава ниже
var _tw_t := 0.0
var _tw_dark := false
var _fn_sleeping := false   # спит у костра

# ───── ВЕТКИ В ТРАВЕ ─────

func _tw_on() -> bool:
	return _camp().twigs and world_on and try_biome == null and not Game.nature_only() and _materials().has(TW_MAT)

func _surf_stations_build() -> void:
	super()
	_tw_spots.clear()   # мир построен заново, прежние узлы пропали вместе с ним

func _night_tick(delta: float) -> void:
	super(delta)
	_tw_t -= delta
	if _tw_t > 0.0 or not surface or player == null:
		return
	_tw_t = 0.5
	var dark := _is_night()
	if _tw_dark and not dark:
		_tw_got.clear()
		for land: Vector2i in _tw_spots.keys():
			if (_tw_spots[land] as Array).is_empty():
				_tw_spots.erase(land)
	_tw_dark = dark
	_tw_near_find()
	var on := _tw_on()
	var step := maxf(10.0, _camp().twigs_gap)
	var pp := Vector2(player.global_position.x, player.global_position.z)
	for land: Vector2i in _tw_spots.keys():
		if not on or ((Vector2(land) + Vector2.ONE * 0.5) * step).distance_to(pp) > TW_SEE + step:
			for it: Dictionary in _tw_spots[land]:
				_cn_drop(it)
				if is_instance_valid(it["node"]):
					(it["node"] as Node).queue_free()
			_tw_spots.erase(land)
	if not on:
		return
	var o := Vector2i((pp / step).floor())
	var n := ceili(TW_SEE / step)
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var land := o + Vector2i(x, y)
			if not _tw_spots.has(land) and ((Vector2(land) + Vector2.ONE * 0.5) * step).distance_to(pp) < TW_SEE:
				_tw_spots[land] = _tw_lay(land, step)

func _tw_near_find() -> void:
	_tw_near.clear()
	var pp := player.global_position
	for l: Array in _tw_spots.values():
		for it: Dictionary in l:
			if (it["pos"] as Vector3).distance_to(pp) < TW_BARE + 4.0:
				_tw_near.append((it["pos"] as Vector3) - Vector3(0, 0.5, 0))
	_tw_near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(pp) < b.distance_squared_to(pp))

# трава вокруг ближних веток примята, иначе их не видно
func _cr_tramplers() -> PackedVector4Array:
	var out := super()
	for p: Vector3 in _tw_near:
		if out.size() >= 8:
			break
		var r := _camp().twigs_bare * clampf((TW_BARE - p.distance_to(player.global_position)) * 0.25, 0.0, 1.0)
		if r > 0.0:
			out.append(Vector4(p.x, p.y, p.z, r))
	return out

# ветки одного участка: лежат рядом, всегда на том же месте
func _tw_lay(land: Vector2i, step: float) -> Array:
	var out: Array = []
	var d := _camp()
	var r := RandomNumberGenerator.new()
	r.seed = hash([land, "twig", int(surf_loc.get("seed", 1))])
	var at := Vector3.INF
	for i in 12:
		var p := Vector3((float(land.x) + r.randf_range(0.1, 0.9)) * step, 0, (float(land.y) + r.randf_range(0.1, 0.9)) * step)
		if _tw_free(p) and _gather_free(_cell_of(p)):
			at = p
			break
	if not at.is_finite():
		return out
	var many := r.randi_range(mini(d.twigs_group.x, d.twigs_group.y), maxi(d.twigs_group.x, d.twigs_group.y)) - int(_tw_got.get(land, 0))
	for i in many:
		var p := at
		for k in (8 if i > 0 else 0):
			p = at + Vector3(r.randf_range(1.0, 2.2), 0, 0).rotated(Vector3.UP, r.randf() * TAU)
			if _tw_free(p):
				break
			p = at
		if i > 0 and p == at:
			continue
		p.y = _surf_h(p)
		var body := IconVox.body(_item_icon(_mat_item(TW_MAT)))
		if body == null:
			return out
		var nd := VoxThing.make(body, Vector3.ONE * d.twigs_size, true, _vs_material(true))
		nd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hold := Node3D.new()
		hold.add_child(nd)
		hold.position = p
		hold.rotation.y = r.randf() * TAU
		world_root.add_child(hold)
		var it := {"kind": "plant", "pos": p + Vector3(0, 0.5, 0), "node": hold, "mat": TW_MAT, "used": false, "twig": land}
		interacts.append(it)
		out.append(it)
	return out

func _tw_free(p: Vector3) -> bool:
	var c := _cell_of(p)
	return _find_free(c) and not _in_water(c) and not _on_road(p, 0.4) and not _edge_near(p, 0.3)

func _plant_take(it: Dictionary) -> void:
	super(it)
	if not it.has("twig") or not bool(it.get("used", false)):
		return
	var land: Vector2i = it["twig"]
	_tw_got[land] = int(_tw_got.get(land, 0)) + 1
	var l: Array = _tw_spots.get(land, [])
	for i in range(l.size() - 1, -1, -1):
		if is_same(l[i], it):
			l.remove_at(i)

# ───── КОСТЁР ИЗ ВЕТОК ─────

func _recipe_needs(r: RecipeDef) -> Dictionary:
	return TW_OLD.duplicate() if r.item == FIRE_KIT and r.gives == 10 and not _camp().twigs else super(r)

# веток хватает на костёр
func _tw_ready() -> bool:
	var r := _recipe(TW_FIRE)
	return _camp().twigs and r != null and r.enabled and _recipe_can(r)

func _place_light(kind: String) -> void:
	if kind == "fire" and world_on and _mat_count(FIRE_KIT) == 0 and _tw_ready():
		_recipe_do(_recipe(TW_FIRE))   # ветки складываются сами, в «Крафт» заходить незачем
	super(kind)

func _light_none(kind: String, cost: int) -> String:
	var r := _recipe(TW_FIRE)
	if kind != "fire" or not _camp().twigs or r == null or not r.enabled:
		return super(kind, cost)
	return "Веток пока мало: %d из %d. Они лежат в траве" % [_mat_count(TW_MAT), int(_recipe_needs(r).get(TW_MAT, 2))]

# ───── СОН У КОСТРА ─────

# ночь, и рядом свой костёр
func _fn_can() -> bool:
	return _camp().fire_sleep and surface and world_on and _is_night() and not _time_held() and not _light_near("fire").is_empty()

func _campfire_text() -> String:
	var t := super()
	if not _fn_can():
		return t
	if not sitting:
		return "[E] Присесть к огню, там и сон"
	return "[E] Уснуть до утра  ·  [%s] Встать" % CFG.key_sit if _fire_tabs().is_empty() else "[E] Крафт и сон  ·  [%s] Встать" % CFG.key_sit

func _campfire_rest() -> void:
	if sitting and _fn_can() and _fire_tabs().is_empty():   # окна крафта у костра нет вовсе
		_fn_use()
	else:
		super()

# первая строка окна крафта у костра
func _craft_first(rows: Array) -> void:
	super(rows)
	if _craft_forge or _craft_look() or not _fn_can():
		return
	var quiet := _fn_quiet()
	_craft_rows.append(FN_ID)
	rows.append({"title": "Уснуть до утра", "icon": _wheel_icon("home_2"), "desc": "Ночь пройдёт у огня. В палатке спится крепче, дома крепче всего.", "can": quiet, "now": false,
		"effect": "Бодрость вернётся до %d%%" % int(_camp().fire_rest) if quiet else FN_BUSY, "needs": [], "do": "Уснуть"})

func _craft_make(i: int, now: bool) -> void:
	if i < 0 or i >= _craft_rows.size() or String(_craft_rows[i]) != FN_ID:
		super(i, now)
		return
	if _craft_view:
		call("_menu_close")   # 13c_menu.gd
	else:
		_craft_close()
	if _fn_can():
		_fn_use()

# за краем света бродят всю ночь, и спать это не мешает. Мешает тот, кто уже зашёл в круг
func _fn_quiet() -> bool:
	var at: Vector3 = _light_near("fire")["pos"]
	var r := maxf(1.5, _camp().fire_safe - 1.5)   # глаза толпятся у самого края и чуть заходят за него
	for e: Dictionary in enemies:
		if not is_instance_valid(e["node"]) or float(e["hp"]) <= 0.0 or e.has("hid") or not (e["node"] as Node3D).visible:
			continue
		var p: Vector3 = (e["node"] as Node3D).global_position
		if Vector2(p.x - at.x, p.z - at.z).length() < r:
			return false
	return true

func _fn_use() -> void:
	if not _fn_quiet():
		_say(FN_BUSY, 2.0)
		return
	_fn_sleeping = true
	var dist := _camp().tent_enemy_dist
	_camp().tent_enemy_dist = 0.0
	_tent_use()
	_camp().tent_enemy_dist = dist
	_fn_sleeping = scr == "sleep"
	sitting = _fn_sleeping   # засыпает и просыпается сидя у огня

func _hw_cold() -> bool:   # палатка может стоять на морозе далеко отсюда
	return super() and not _fn_sleeping

func _sleep_pass() -> void:
	if not _fn_sleeping:
		super()
		return
	# ночь у костра не меняет ни палатку, ни кровать: очнуться после гибели можно только там
	var was := need_rest
	var amb := _ambushed
	var tent := tent_at.duplicate()
	var slept := hw_slept
	var bed := _dom_slept
	var shelter: Variant = get("_shelter_last")
	_ambushed = true
	super()
	_ambushed = amb
	tent_at = tent
	hw_slept = slept
	_dom_slept = bed
	set("_shelter_last", shelter)
	need_rest = minf(need_rest, maxf(was, _camp().fire_rest))
	_fn_sleeping = false
