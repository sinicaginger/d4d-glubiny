@tool
class_name AnimeMob
extends RefCounted
## ГЛАДКИЕ МОБЫ И ДРУЗЬЯ (config/anime.tres: mobs, friends). Та же фигурка из кубиков, но заранее сглаженная:
## tools/anime/mobs.py лепит по кубикам мягкую форму, рисует глаза и кладёт в models/anime/mobs.res. Ключ — сами кубики,
## поэтому цвета и рост крутятся как раньше, а у фигурки с другой формой (передвинули части) готовой лепки нет — она останется из кубиков.

const KIT := "res://models/anime/mobs.res"
const DARK := 250        # номера красок, которых нет в палитре модели: зрачок и блик
const WHITE := 251
static var record = null        # словарь: сюда складываются кубики всех фигурок (tools/anime/dump.gd)
static var _kit: AnimeKit
static var _lock := Mutex.new()
static var _mat: ShaderMaterial

static func kit() -> AnimeKit:
	_lock.lock()
	if _kit == null:
		_kit = load(KIT) if ResourceLoader.exists(KIT) else AnimeKit.new()
	_lock.unlock()
	return _kit

## гладкая сетка вместо кубиков или null. g — краска каждого кубика (0 — пусто), w × h × w, s — кубик, o — угол сетки, м
static func mesh(g: PackedByteArray, w: int, h: int, s: float, o: Vector3, cols: Array, mat: Material) -> ArrayMesh:
	var k := hash([w, h, g])
	if record != null:
		record[k] = {"w": w, "h": h, "g": Marshalls.raw_to_base64(g), "s": s, "c": cols.map(func(c: Color) -> String: return c.to_html(false))}
	var q: Array = kit().pieces.get(k, [])
	if q.is_empty():
		return null
	var v: PackedVector3Array = Transform3D(Basis.from_scale(Vector3.ONE * s), o) * (q[0] as PackedVector3Array)
	var lb: PackedByteArray = q[2]
	var tn: PackedByteArray = q[3]
	var c := PackedColorArray()
	c.resize(v.size())
	for i in v.size():
		var l := lb[i]
		var a: Color = Color(0.13, 0.1, 0.18) if l == DARK else (Color(1, 1, 1) if l == WHITE else cols[mini(l, cols.size() - 1)])
		c[i] = (a * Color(0.62, 0.52, 0.64)).lerp(a, float(tn[i]) / 255.0)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = q[1]
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = q[4]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	CharInk.keep(m, arr)
	return m

## мультяшный материал фигурок, краски — в вершинах
static func material(alpha := false) -> ShaderMaterial:
	var c := AnimeBody.conf()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/anime_mob_fade.gdshader" if alpha else "res://shaders/anime_mob.gdshader")
	m.set_shader_parameter("rim", c.rim)
	m.set_shader_parameter("soft", c.soft)
	return m
