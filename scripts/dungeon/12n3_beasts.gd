extends "res://scripts/dungeon/12n2e_friends_hp.gd"
# БЕСТИАРИЙ, ВРАГИ: кого герой встретил и победил. Счёт побед и прибавка к урону — 12c_progress.gd (beast_kills),
# здесь — первая встреча, хозяева земель под своими именами и модели для картинок. Окно — scripts/ui/creature_album.gd.
# Настройки — config/progress.tres → «Бестиарий».

var beast_met := {}        # id врага или "b:файл хозяина" ("b:zones/02_trakt") → {where, when, kind, n (только у хозяев: сколько раз побеждён)}
var _bm_t := 0.0

func _prog_save(h: Dictionary) -> void:
	super(h)
	h["met"] = beast_met.duplicate(true)

func _prog_load(h: Dictionary) -> void:
	super(h)
	beast_met = {}
	if h.get("met") is Dictionary:
		var was: Dictionary = (h["met"] as Dictionary).duplicate(true)
		for k: String in was:
			beast_met[_lord_key(k)] = was[k]

func _car_frame(delta: float) -> void:
	super(delta)
	_bm_t -= delta
	if _bm_t > 0.0 or Game.menu_bg or player == null or not _live() or not _pd().bestiary:
		return
	_bm_t = 0.4
	for e: Dictionary in enemies:
		if e.has("lab") or beast_met.has(_beast_key(e)) or not is_instance_valid(e["node"]) or _beast_key(e) == "":
			continue
		var p := (e["node"] as Node3D).global_position + Vector3(0, float(e["h"]) * 0.5, 0)
		if p.distance_to(player.global_position) < _pd().meet_dist and cam.is_position_in_frustum(p) and (e["node"] as Node3D).visible and _beast_open(p):
			_beast_meet(e)

# не за стеной ли
func _beast_open(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, 1)
	q.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# прежние имена хозяев: в старых сохранениях страница записана по имени, а не по файлу
const LORDS_WERE := {"Биг мома": "zones/01_home",
	"Вожак Серая Грива": "zones/02_trakt",
	"Каменный страж кургана": "zones/03_wastes",
	"Ведьма Чёрной воды": "zones/04_mire",
	"Матушка Слизь": "glades/01_slime",
	"Старый Пыхтун": "glades/02_mushroom",
	"Вожак": "glades/03_hounds",
	"Огр-загонщик": "glades/04_goblins",
	"Старый Рогач": "glades/05_beetles",
	"Каменный Дед": "glades/06_stones",
	"Пастух теней": "glades/07_ghosts",
	"Большой Огр": "glades/08_brawl",
	"Знойный дух": "glades/09_desert",
	"Белый Жнец": "glades/10_snow"}

# файл хозяина: имя можно менять, страница в бестиарии останется той же
func _lord_id(e: Dictionary) -> String:
	var r: Resource = _lands()[int(e["fboss"])] if e.has("fboss") else (e["gboss"] as Dictionary)["def"]
	return r.resource_path.trim_prefix("res://config/").get_basename() if r.resource_path.ends_with(".tres") else ""

# как хозяина зовут сейчас
func _lord_name(k: String) -> String:
	var path := "res://config/%s.tres" % k.substr(2)
	var r: Resource = load(path) if ResourceLoader.exists(path) else null
	var nm := String(r.get("boss_title")) if r != null else ""
	return "★ " + nm if nm != "" else String(beast_met[k].get("name", k.substr(2)))

# ключ страницы: старый, по имени → нынешний, по файлу
func _lord_key(k: String) -> String:
	return "b:" + String(LORDS_WERE.get(k.trim_prefix("b:★ "), k.substr(2))) if k.begins_with("b:★ ") else k

func _beast_key(e: Dictionary) -> String:
	var kind := String(e["kind"])
	if e.has("fboss") or e.has("gboss"):
		var id := _lord_id(e)
		return "b:" + (id if id != "" else String(e["name"]))
	return kind if Game.enemy_defs.has(kind) else ""

# имя врага без приставок ночи и элиты: страница у них общая
func _foe_name(e: Dictionary) -> String:
	var d: EnemyDef = Game.enemy_defs.get(String(e["kind"]))
	return String(e["name"]) if d == null or _beast_key(e).begins_with("b:") else d.title

func _beast_meet(e: Dictionary) -> void:
	var c := _cell_of((e["node"] as Node3D).global_position)
	var where := String(_land_biome(c).title) if surface and world_on else String(biome.get("name", ""))
	beast_met[_beast_key(e)] = {"where": where, "when": ("ночью" if _is_night() else "днём") if surface and world_on else "", "kind": String(e["kind"]), "name": String(e["name"]), "n": 0}
	if not _news("foe_new", "album", _foe_name(e), _beast_key(e), 1):
		_log("В бестиарии новая запись: %s. Открыть — %s" % [String(e["name"]), _crd().key_album], Color(0.7, 0.9, 1.0))

func _prog_kill(e: Dictionary) -> void:
	super(e)
	var k := _beast_key(e)
	if k == "" or not _pd().bestiary:
		return
	if not beast_met.has(k):
		_beast_meet(e)
	elif int(beast_kills.get(k, 0)) == 1 or k.begins_with("b:") and int(beast_met[k].get("n", 0)) == 0:   # первая победа: на странице теперь повадки
		_news("foe_won", "album", _foe_name(e), k, 1)
	if e.has("fboss") or e.has("gboss"):
		beast_met[k]["n"] = int(beast_met[k].get("n", 0)) + 1

func _cr_key(k: int) -> bool:
	if super(k):
		return true
	if (world_on or _pd().bestiary) and k == _key_code(_crd().key_album):    # в пещере и без существ книга тоже открывается
		_open_album()
		return true
	return false

# страницы врагов: кого знаем, хозяева земель, потом силуэты тех, кто где-то живёт
func _beast_pages() -> Array:
	var known := []
	var other := []
	for d: EnemyDef in Game.enemy_defs.values():
		var met: bool = beast_met.has(d.id) or int(beast_kills.get(d.id, 0)) > 0
		var home := _beast_home(d)
		if met:
			known.append({"def": d, "title": d.title, "met": beast_met.get(d.id, {}), "kills": int(beast_kills.get(d.id, 0)), "home": home, "known": true})
		elif home != "":
			other.append({"def": d, "title": d.title, "met": {}, "kills": 0, "home": home, "known": false})
	var lords := []
	for k: String in beast_met:
		if k.begins_with("b:") and Game.enemy_defs.has(String(beast_met[k].get("kind", ""))):
			lords.append({"def": Game.enemy_defs[String(beast_met[k]["kind"])], "title": _lord_name(k), "key": k, "met": beast_met[k], "kills": int(beast_met[k].get("n", 0)), "home": "", "known": true, "lord": true})
	return known + lords + other

# где живёт — из настроек мира: биомы, пещеры, ночь. Пусто — нигде не водится
func _beast_home(d: EnemyDef) -> String:
	var out: Array[String] = []
	for b: SurfaceBiomeDef in _surf_biomes():
		if b != null and _bio_on(b) and b.field_mobs.has(d.id) and not out.has(b.title):
			out.append(b.title)
	for bk: String in Game.biomes:
		var bm: Dictionary = Game.biomes[bk]
		if (bm.get("mobs", []) as Array).has(d.id) or d.appears_in.has(bk):
			out.append("пещеры")
			break
	for f in ResourceLoader.list_directory("res://config/night_mobs"):
		if f.get_extension() == "tres":
			var n: NightMobDef = load("res://config/night_mobs/" + f)
			if n != null and n.enabled and n.enemy == d.id:
				out.append("ночь")
	return ", ".join(out)

const BEAST_AI := {"melee": "подходит и бьёт", "swarm": "окружает и кусает с боков", "ranged": "держится поодаль и стреляет", "leaper": "прыгает издалека",
	"exploder": "подкрадывается и взрывается", "guard": "закрыт щитом спереди, бей сбоку или пинком", "charger": "бьёт с разбега", "caster": "колдует и зовёт подмогу", "ambusher": "прячется и ждёт"}

func _beast_habit(d: EnemyDef) -> String:
	return BEAST_AI.get(d.ai if d.ai != "auto" else _auto_ai(d.id), "")

func _beast_drops(d: EnemyDef) -> String:
	var out: Array[String] = []
	for m: MaterialDef in _materials().values():
		if m.drop_from.has(d.id):
			out.append(m.title.to_lower())
	return ", ".join(out)

# модель врага, как в игре, для картинки в книге. Рост — в meta "h"
func _beast_figure(d: EnemyDef) -> Node3D:
	var row: Array = MobSprites.row(d.id)
	var tex: Texture2D = d.texture if d.texture != null else (tex_bat if d.id == "bat" and tex_bat != null else (tex_slime if d.id == "slime" and tex_slime != null else _tex(row[0], row[1])))
	var h: float = d.height_m if d.texture != null else float(row[2]) * float(row[3])
	var root := Node3D.new()
	var spr := _sprite3d(tex, h / float(tex.get_height()), h * 0.5)
	spr.shaded = false
	root.add_child(spr)
	var e := {}
	_mob3d_attach(e, root, spr, d, d.id, h, 0.0)
	if e.has("m3d"):
		root.set_meta("m3d", e["m3d"])
		if e["m3d"] is GoblinRig:
			h = float((e["m3d"] as Node).get_meta("tall"))
		elif d.eyes_glow > 0.0:
			_beast_eyes(e, d)
	root.set_meta("model", e.has("m3d"))
	root.set_meta("h", d.model_height if e.has("m3d") and d.model_height > 0.0 else h)
	return root
