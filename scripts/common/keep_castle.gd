@tool
class_name KeepCastle
extends CastleMesh
## Тот самый замок с подземельем: форма обычного большого, но в высокой башне есть комната под крышей (в неё не ведёт
## ни одна лестница), в зале — дверь вниз, колодец открыт внутрь. Что здесь происходит — scripts/dungeon/12r_keep.gd.

const TOWER := Vector2(3.9, -16.0)
const STAIRS := Vector2(14.0, -23.0)          # башня с лестницей: на её площадке ключ
const WELL := Vector3(-11.5, 0, 6.0)
const DOOR := Vector3(-11.26, 0.04, -13.0)    # дверь вниз на левой стене зала
var room := Vector3.ZERO                       # пол комнаты в башне
var doors_up: Array[float] = []                # куда смотрят её проёмы

static func build(def: CastleDef, extra := 0) -> CastleMesh:
	var m := KeepCastle.new()
	m.d = def
	m.rng.seed = hash([def.shape_seed, def.plan, extra])
	m._big()
	return m

func _tower(c: Vector2, r: float, h: float, o := {}) -> void:
	if not c.is_equal_approx(TOWER):
		super(c, r, h, o)
		return
	var y := snappedf(h, ROW) - 5.7
	var q := o.duplicate()
	doors_up = [0.12, atan2(STAIRS.x - TOWER.x, STAIRS.y - TOWER.y), -1.9]
	q["hollow"] = y
	q["doors"] = doors_up.map(func(a: float) -> Array: return [a, 0.85, y, y + 2.85])
	q["bands"] = (o["bands"] as Array).filter(func(b: float) -> bool: return b < y - 1.0 or b > y + 3.2)
	super(c, r, h, q)
	room = Vector3(c.x, y, c.y)
	tops.append(room)
	# балкончики на кронштейнах: на них и забираются
	for a: float in doors_up:
		_arc(c, r - 0.1, r + 1.35, a - 0.46, a + 0.46, y - 0.34, y, "stone", 4, _tone(0.03))
		var keep := solid
		solid = false
		for s: float in [-0.3, 0.0, 0.3]:
			var w := _dir(a + s)
			var u := Vector3.UP.cross(w)
			var p := Vector3(c.x, y, c.y) + w * r
			_brick(p + w * 0.45 - Vector3(0, 0.52, 0), u * 0.14, Vector3(0, 0.18, 0), w * 0.5, _tone(), 0.03)
			_brick(p + w * 0.22 - Vector3(0, 0.86, 0), u * 0.13, Vector3(0, 0.17, 0), w * 0.27, _tone(), 0.03)
		solid = keep

func _keep(r: Rect2, h: float, hall := true, near_tower := Vector2.INF) -> void:
	super(r, h, hall, near_tower)
	# портал в левой стене зала; сами створки ставит игра
	var n := Vector3.RIGHT
	var u := Vector3.UP.cross(n)
	var c := DOOR
	var keep := solid
	solid = false
	var pts := [c - u * 0.85, c + u * 0.85]
	var og := _ogive(0.85, 0.95, 5)
	for i in range(og.size() - 1, -1, -1):
		pts.append(c + u * og[i].x + Vector3(0, 1.75 + og[i].y, 0))
	_flat("dark", pts, n)
	_frame(c, u, n, 0.85, 0.04, 1.79, 0.95, 0.34, 0.26)
	solid = keep
