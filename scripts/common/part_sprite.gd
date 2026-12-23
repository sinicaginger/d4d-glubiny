@tool
class_name PartSprite
extends Sprite3D
## Часть героя как плоская картинка (game_config hero_sprites): с какой стороны смотришь на часть —
## та сторона и нарисована (спереди, сзади, слева, справа). Картинка стоит лицом к камере, но наклоняется
## вместе с костью (рука машет, нога шагает).
## Картинки: свои — sprites/hero_parts/<часть>_<сторона>.png (front/back/left/right, 1 пиксель = 1 кубик
## героя, середина картинки = середина части), нет своей — снимок с кубиков этой части.

var sides := {}   # "front"/"back"/"left"/"right"/"top"/"bottom" и 3/4 "front_left"/"front_right"/"back_left"/"back_right" → Texture2D
var vertical := 55.0   # камера выше/ниже этого угла (в осях кости) — вид сверху/снизу
var anims := {}        # из .aseprite: "idle"/"walk"/… → сторона → [[Texture2D, смещение px, длительность с]]
var rig: Node = null   # модель героя: meta "anim" — что сейчас делает (idle, walk, run, air)
var fixed_side := ""   # превью: всегда эта сторона, картинка смотрит на +Z (камера превью)
var order := 0         # кто ближе среди частей на одной глубине (порядок слоя в hero.aseprite, выше = ближе)
var order_mirror := 0  # то же для правых (зеркальных) видов: порядок парной части
var depth_step := 0.002  # м за слой
var side_hold := 5.0     # градусов запаса на границе сторон
var by_body := true      # сторона — по всему герою (rig), не по кости
var use_high := true
var use_low := true
var tilt := 20.0         # камера выше/ниже этого угла — наклонный вид high_<сторона>/low_<сторона>, если нарисован
var _side := ""
var _p0 := Vector3.ZERO
var _p0_set := false
var _view := ""

func _has_side(s: String) -> bool:
	return sides.has(s) or (not anims.is_empty() and (anims.get("idle", {}) as Dictionary).has(s))

# какая сторона при угле a (рад, камера в осях тела/кости; 0 — спереди, + — слева)
func _side_at(a: float) -> String:
	a = wrapf(a, -PI, PI)
	var aa := absf(a)
	var lr := "left" if a > 0.0 else "right"
	var sd := ""
	if aa < PI * 0.125:
		sd = "front"
	elif aa < PI * 0.375:
		sd = "front_" + lr
	elif aa < PI * 0.625:
		sd = lr
	elif aa < PI * 0.875:
		sd = "back_" + lr
	else:
		sd = "back"
	if not sides.has(sd) and (anims.is_empty() or not (anims.get("idle", {}) as Dictionary).has(sd)):
		sd = "front" if aa < PI * 0.25 else ("back" if aa > PI * 0.75 else lr)
	return sd

func _process(_d: float) -> void:
	if fixed_side != "":
		transform.basis = Basis()
		var pb := get_parent() as Node3D
		if pb != null:   # в превью кости не повёрнуты к камере — выравниваем картинку по миру
			transform.basis = pb.global_transform.basis.orthonormalized().inverse()
		if not anims.is_empty():
			_anim_frame(fixed_side)
		elif _side != fixed_side:
			_side = fixed_side
			texture = sides.get(fixed_side, sides.get("front"))
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var par := get_parent() as Node3D
	if cam == null or par == null:
		return
	if not _p0_set:
		_p0 = position
		_p0_set = true
	# камера в осях кости: куда смотреть; сторона — по всему герою (все части разом) или по кости
	var d := par.global_transform.affine_inverse() * cam.global_position - _p0
	var a := atan2(d.x, d.z)
	var el := rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))
	var sa := a
	var sel := el
	var body := rig as Node3D if by_body and rig != null and is_instance_valid(rig) else null
	if body != null:
		var db := body.global_transform.affine_inverse() * cam.global_position
		db.y -= 0.9   # примерно середина роста
		sa = atan2(db.x, db.z)
		if body.get("front_z") == false:
			sa = wrapf(sa + PI, -PI, PI)
		sel = rad_to_deg(atan2(db.y, Vector2(db.x, db.z).length()))
	# ближе к камере на свой слой — части на одной глубине не мерцают
	var k := order_mirror if "right" in _view else order
	position = _p0 + d.normalized() * depth_step * float(k)
	var sd := ""
	el = sel
	if el > vertical and sides.has("top"):
		sd = "top"      # лежит плашмя лицом вверх, верх картинки — к спине
		transform.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	elif el < -vertical and sides.has("bottom"):
		sd = "bottom"   # лицом вниз, верх картинки — к груди
		transform.basis = Basis(Vector3.RIGHT, PI * 0.5)
	else:
		transform.basis = Basis(Vector3.UP, a)
		# 8 сторон: 3/4 (front_left…) — если такая картинка есть, иначе ближайшая из четырёх.
		# Смена — только когда угол ушёл за границу на side_hold градусов (на границе не дёргается)
		sd = _side_at(sa)
		var cur := _view.trim_prefix("high_").trim_prefix("low_")
		if cur != "" and sd != cur and cur != "top" and cur != "bottom":
			var h := deg_to_rad(side_hold)
			if _side_at(sa + h) != sd or _side_at(sa - h) != sd:
				sd = cur
		# наклонный вид (камера под углом сверху/снизу): картинка наклоняется к камере
		var pre := ""
		var hold := side_hold if _view.begins_with("high_") or _view.begins_with("low_") else 0.0
		if el > tilt - hold and use_high:
			pre = "high_"
		elif el < -tilt + hold and use_low:
			pre = "low_"
		if pre != "" and _has_side(pre + sd):
			sd = pre + sd
			transform.basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -deg_to_rad(clampf(el, -89.0, 89.0)))
	_view = sd
	if not anims.is_empty():
		_anim_frame(sd)
		return
	if sd != _side:
		_side = sd
		texture = sides.get(sd)

# кадр анимации из .aseprite: тег «walk/front» и т. п.; нет такого — run→walk→стоит; нет стороны 3/4 — ближайшая
func _anim_frame(sd: String) -> void:
	var an := String(rig.get_meta("anim", "idle")) if rig != null and is_instance_valid(rig) else "idle"
	var chain: Array[String] = [an]
	if an == "run":
		chain.append("walk")
	chain.append("idle")
	var fr: Array = []
	for a in chain:
		var by: Dictionary = anims.get(a, {})
		fr = by.get(sd, [])
		if fr.is_empty() and "_" in sd:
			fr = by.get(sd.get_slice("_", 0), [])
		if not fr.is_empty():
			break
	if fr.is_empty():
		texture = sides.get(sd, sides.get("front"))
		offset = Vector2.ZERO
		return
	var total := 0.0
	for e: Array in fr:
		total += float(e[2])
	var t := fmod(float(Time.get_ticks_msec()) / 1000.0, maxf(0.01, total))
	for e: Array in fr:
		t -= float(e[2])
		if t <= 0.0:
			texture = e[0]
			offset = e[1]
			return

## .aseprite героя → часть → действие → сторона → кадры. Слой = часть, тег = сторона («front») или действие/сторона («walk/front»);
## слои, чьё имя начинается с «_», и скрытые — пропускаются. Где середина части — в <файл>.json рядом (anchors)
static func ase_parts(path: String) -> Dictionary:
	var a := AsepriteReader.read(path)
	if a.is_empty():
		return {}
	var anchors: Dictionary = {}
	var jp := path.get_basename() + ".json"
	if FileAccess.file_exists(jp):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(jp))
		if j is Dictionary:
			anchors = (j as Dictionary).get("anchors", {})
	var out := {}
	var layers: Array = a["layers"]
	for tg: Dictionary in a["tags"]:
		var tn := String(tg["name"])
		var an := "idle"
		var sd := tn
		if "/" in tn:
			an = tn.get_slice("/", 0)
			sd = tn.get_slice("/", 1)
		for fi in range(int(tg["from"]), int(tg["to"]) + 1):
			if fi >= (a["frames"] as Array).size():
				break
			var fr: Dictionary = a["frames"][fi]
			for li: int in (fr["cels"] as Dictionary):
				if li >= layers.size():
					continue
				var L: Dictionary = layers[li]
				var part := String(L["name"])
				if not L["visible"] or L["group"] or part.begins_with("_"):
					continue
				var cel: Dictionary = fr["cels"][li]
				var img: Image = cel["img"]
				var used := img.get_used_rect()
				if used.size.x <= 0:
					continue
				var crop := img.get_region(used)
				var c := Vector2(int(cel["x"]) + used.position.x, int(cel["y"]) + used.position.y) + Vector2(used.size) * 0.5
				var anc: Variant = (anchors.get(sd, {}) as Dictionary).get(part)
				var ofs := Vector2.ZERO
				if anc is Array:
					ofs = Vector2(c.x - float(anc[0]), -(c.y - float(anc[1])))   # y — вверх
				var p: Dictionary = out.get_or_add(part, {})
				var s: Dictionary = p.get_or_add(an, {})
				var lst: Array = s.get_or_add(sd, [])
				lst.append([ImageTexture.create_from_image(crop), ofs, float(fr["dur"])])
	# правые стороны рисовать не нужно: right = зеркало left, front_right = front_left, back_right = back_left.
	# Берётся парная часть (правая рука в правом виде = левая рука в левом виде, отражённая)
	var mirror := {"right": "left", "front_right": "front_left", "back_right": "back_left",
		"high_right": "high_left", "high_front_right": "high_front_left", "high_back_right": "high_back_left",
		"low_right": "low_left", "low_front_right": "low_front_left", "low_back_right": "low_back_left"}
	for part: String in out.keys():
		var twin := part
		if part.ends_with("_l"):
			twin = part.trim_suffix("_l") + "_r"
		elif part.ends_with("_r"):
			twin = part.trim_suffix("_r") + "_l"
		if not out.has(twin):
			twin = part
		for an: String in (out[part] as Dictionary).keys():
			var by: Dictionary = out[part][an]
			var tby: Dictionary = (out[twin] as Dictionary).get(an, {})
			for sd: String in mirror:
				if by.has(sd) or not tby.has(mirror[sd]):
					continue
				var lst: Array = []
				for e: Array in tby[mirror[sd]]:
					var im := (e[0] as Texture2D).get_image()
					im.flip_x()
					lst.append([ImageTexture.create_from_image(im), Vector2(-(e[1] as Vector2).x, (e[1] as Vector2).y), e[2]])
				by[sd] = lst
	# порядок слоёв: выше в Aseprite — ближе к камере (для частей на одной глубине)
	var ord := {}
	var n := 0
	for li in layers.size():
		var L: Dictionary = layers[li]
		if L["visible"] and not L["group"] and not String(L["name"]).begins_with("_"):
			ord[String(L["name"])] = n
			n += 1
	out["_order"] = ord
	return out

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
	# 3/4: смотрим по диагонали (лучом сквозь сетку, шаг полкубика)
	var cen := (Vector3(lo) + Vector3(hi)) * 0.5 + Vector3(0.5, 0.5, 0.5)
	var wd := int(ceil(float(nx + nz) / sqrt(2.0))) + 1
	var reach := float(nx + nz)
	for sd: String in ["front_left", "front_right", "back_left", "back_right"]:
		var vx := 1.0 if sd.ends_with("left") else -1.0       # камера с +X — левый бок
		var vz := 1.0 if sd.begins_with("front") else -1.0
		var to_cam := Vector3(vx, 0, vz).normalized()
		var right := Vector3(to_cam.z, 0, -to_cam.x)           # вправо на картинке
		var img := Image.create(wd, ny, false, Image.FORMAT_RGBA8)
		for v in ny:
			var iy := hi.y - v
			for u in wd:
				var p0 := cen + right * (float(u) + 0.5 - float(wd) * 0.5) + to_cam * reach
				p0.y = float(iy) + 0.5
				var t := 0.0
				while t < reach * 2.0:
					var p := p0 - to_cam * t
					var ix := int(floor(p.x))
					var iz := int(floor(p.z))
					var c := g.vget(ix, iy, iz)
					if c > 0:
						var col: Color = VoxGrid._shade(cols[mini(c, cols.size() - 1)], ix * 7 + iy, iz * 5 - iy, c, shade)
						img.set_pixel(u, v, col)
						break
					t += 0.5
		out[sd] = ImageTexture.create_from_image(img)
	return {"sides": out, "center": (c0 + c1) * 0.5}
