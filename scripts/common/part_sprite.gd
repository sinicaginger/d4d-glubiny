@tool
class_name PartSprite
extends Sprite3D
## Часть героя как плоская картинка (game_config hero_sprites): с какой стороны смотришь на часть —
## та сторона и нарисована (спереди, сзади, слева, справа). Картинка стоит лицом к камере, но наклоняется
## вместе с костью (рука машет, нога шагает).
## Картинки: свои — sprites/hero_parts/<часть>_<сторона>.png (front/back/left/right, 1 пиксель = 1 кубик
## героя, середина картинки = середина части), нет своей — снимок с кубиков этой части.

var sides := {}   # "front"/"back"/"left"/"right"/"top"/"bottom" → Texture2D
var vertical := 55.0   # камера выше/ниже этого угла (в осях кости) — вид сверху/снизу
var _side := ""

func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var par := get_parent() as Node3D
	if cam == null or par == null:
		return
	# камера в осях кости: куда смотреть и какую сторону показать
	var d := par.global_transform.affine_inverse() * cam.global_position - position
	var a := atan2(d.x, d.z)
	var el := rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))
	var sd := ""
	if el > vertical and sides.has("top"):
		sd = "top"      # лежит плашмя лицом вверх, верх картинки — к спине
		transform.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	elif el < -vertical and sides.has("bottom"):
		sd = "bottom"   # лицом вниз, верх картинки — к груди
		transform.basis = Basis(Vector3.RIGHT, PI * 0.5)
	else:
		transform.basis = Basis(Vector3.UP, a)
		var aa := absf(a)
		sd = "front" if aa < PI * 0.25 else ("back" if aa > PI * 0.75 else ("left" if a > 0.0 else "right"))
	if sd != _side:
		_side = sd
		texture = sides.get(sd)

## снять 4 стороны с сетки кубиков. Возвращает {sides, center (м, в осях кости)} или {} — пусто
static func shoot(g: VoxGrid, cols: Array, shade: float) -> Dictionary:
	if g.fill.is_empty():
		return {}
	var b := Vector3i(g.w, g.h, g.w)
	var lo := b
	var hi := Vector3i(-1, -1, -1)
	var sy := g.w * g.w
	for q in g.fill:
		var p := Vector3i(q % g.w, q / sy, (q / g.w) % g.w)
		lo = Vector3i(mini(lo.x, p.x), mini(lo.y, p.y), mini(lo.z, p.z))
		hi = Vector3i(maxi(hi.x, p.x), maxi(hi.y, p.y), maxi(hi.z, p.z))
	var nx := hi.x - lo.x + 1
	var ny := hi.y - lo.y + 1
	var nz := hi.z - lo.z + 1
	var out := {}
	# сторона: смотрим вдоль оси, первый кубик на пути — цвет пикселя
	for sd: String in ["top", "bottom"]:
		var img := Image.create(nx, nz, false, Image.FORMAT_RGBA8)
		for v in nz:
			for u in nx:
				var ix := lo.x + u
				var iz := lo.z + v if sd == "top" else hi.z - v
				for k in ny:
					var iy := hi.y - k if sd == "top" else lo.y + k
					var c := g.vget(ix, iy, iz)
					if c > 0:
						var col: Color = VoxGrid._shade(cols[mini(c, cols.size() - 1)], ix * 7 + iy, iz * 5 - iy, c, shade)
						img.set_pixel(u, v, col.darkened(float(k) * 0.04))
						break
		out[sd] = ImageTexture.create_from_image(img)
	for sd: String in ["front", "back", "left", "right"]:
		var wu := nx if sd in ["front", "back"] else nz
		var img := Image.create(wu, ny, false, Image.FORMAT_RGBA8)
		for v in ny:
			var iy := hi.y - v
			for u in wu:
				var depth := nz if sd in ["front", "back"] else nx
				for k in depth:
					var ix: int
					var iz: int
					match sd:
						"front": ix = lo.x + u; iz = hi.z - k          # смотрим с +Z
						"back": ix = hi.x - u; iz = lo.z + k           # с −Z
						"left": iz = hi.z - u; ix = hi.x - k           # с +X (левый бок героя, лицом к +Z)
						_: iz = lo.z + u; ix = lo.x + k                # с −X (правый бок)
					var c := g.vget(ix, iy, iz)
					if c > 0:
						var col: Color = VoxGrid._shade(cols[mini(c, cols.size() - 1)], ix * 7 + iy, iz * 5 - iy, c, shade)
						img.set_pixel(u, v, col.darkened(float(k) * 0.04))   # что глубже — чуть темнее
						break
		out[sd] = ImageTexture.create_from_image(img)
	var c0 := g.pos(lo.x, lo.y, lo.z)
	var c1 := g.pos(hi.x, hi.y, hi.z)
	return {"sides": out, "center": (c0 + c1) * 0.5}
