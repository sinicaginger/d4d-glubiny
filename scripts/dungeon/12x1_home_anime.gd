extends "res://scripts/dungeon/12x_home.gd"
# СВОЙ ДОМ В АНИМЕ-ВИДЕ (config/home.tres → look). Где дом стоит, во что упираются и как его строят — в 12x_home.gd,
# здесь только другой рисунок тех же кусков: HomeLook (scripts/common/home_look.gd). look = «Кубики» — всё по-старому.

var _hk_faint: StandardMaterial3D = null
var _hk_tops := {}                 # готовые крыши: поставили стену или кровать — крышу заново не складывать

func _hk_on() -> bool:
	return _domd().look == 1

func _fx_list() -> Array:
	var out := super()
	if _dom_on() and _hk_on():
		HomeLook.mat()
		out.append([HomeLook._mat, HomeLook.warm_mesh(false)])
		out.append([HomeLook._glass, HomeLook.warm_mesh(true)])
	return out

func _dom_shell(root: Node3D, b: Dictionary, ghost: bool) -> void:
	if not _hk_on():
		super(root, b, ghost)
		return
	var d := _domd()
	var h: Dictionary = b["h"]
	var rooms := _dom_rooms(h)
	var R := _dom_unit(h)
	var walls: Array = b["walls"]
	var doors := _dom_doors(walls, rooms).filter(func(dr: Array) -> bool: return bool(dr[3]))
	b["lines"] = []
	b["hs"] = []
	# крыша первой: она решает, где щипцы, а от них зависят козырьки над дверями
	var top_look := HomeLook.new(d)
	var roofed := _dom_cells(h["roof"]) if h.has("roof") else rooms
	if not roofed.is_empty():
		var top := Node3D.new()
		root.add_child(top)
		b["top"] = top
		var face := 0 if doors.is_empty() else int(doors[0][2]) % 2
		var key := str([roofed, R, face, d.wall_height, d.roof_step, d.wall_color, d.beam_color, d.roof_color, d.floor_color, d.stone_color, d.lamp_color, d.chimney])
		var old: Array = _hk_tops.get(key, [])
		if old.is_empty():
			top_look.roof(roofed, R, face)
			top_look.ceiling(roofed, R)
		else:
			top_look.hulls = old[1]
			top_look.gables = old[2]
		for at: Vector2 in _dom_lamp_spots(roofed, R):
			var p := Vector3(at.x, d.wall_height - 0.62, at.y)
			if old.is_empty():
				top_look.lantern(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.25), p))
			if ghost:
				continue
			var l := _find_lamp(root, p.y - 0.35, d.lamp_color, d.lamp_day, 7.5)
			l.position.x = p.x
			l.position.z = p.z
			(b["lamps"] as Array).append(l)
		if old.is_empty():
			if _hk_tops.size() > 5:
				_hk_tops.clear()
			_hk_tops[key] = [top_look.flush(top).mesh, top_look.hulls, top_look.gables]
		else:
			var mi := MeshInstance3D.new()
			mi.mesh = old[0]
			top.add_child(mi)
		if not ghost:
			_hk_roof_solid(root, top_look)
	var k := HomeLook.new(d)
	k.floor_(rooms, R, b["deep"])
	for v: Vector2i in _dom_post_spots(walls, rooms, R):
		k.post(Vector2(v) * R)
	for dr: Array in doors:
		_hk_steps(k, root, b, dr, R, ghost)
	for w: Array in walls:
		k.sill(w[3], w[1], w[4], w[5], R)
	k.flush(root)
	if not ghost:
		_dom_sh_floor_solid(root, rooms, R, b["deep"])
	# стены по линиям, как и у кубиков: ближние к камере можно убрать
	var lines := _dom_wall_lines(walls)
	for key: Vector2i in lines:
		var nd := Node3D.new()
		root.add_child(nd)
		(b["lines"] as Array).append({"n": nd, "ax": key.x, "at": float(key.y) * R})
		for w: Array in lines[key]:
			_hk_wall(k, w, rooms, R, top_look.gables)
			if not ghost:
				_dom_wall_solid(root, w, R)
		k.flush(nd)
		for w: Array in lines[key]:
			if int(w[2]) == 1 and float(w[4]) == 0.0:
				_hk_door(k, nd, b, [w[3].x, w[3].y, w[1]], R)

func _hk_roof_solid(root: Node3D, look: HomeLook) -> void:
	for pts: PackedVector3Array in look.hulls:
		var cs := CollisionShape3D.new()
		var sh := ConvexPolygonShape3D.new()
		sh.points = pts
		cs.shape = sh
		root.add_child(cs)

func _hk_wall(k: HomeLook, w: Array, rooms: Array[Vector2i], R: float, gables: Array[Dictionary]) -> void:
	var r: Vector2i = w[3]
	var s: int = w[1]
	var out := not rooms.has(r + HM_SIDES[s])
	var xf := HomeLook.wall_xf(r, s, R)
	var hood := out and gables.any(func(g: Dictionary) -> bool:
		var off := (g["at"] as Vector3) - xf.origin
		return (g["dir"] as Vector3).dot(xf.basis.z) > 0.9 and absf(off.dot(xf.basis.z)) < 0.2 and absf(off.dot(xf.basis.x)) < float(g["hw"]))
	k.wall(r, s, w[2], w[4], w[5], w[6], R, out, hood)
	if not _domd().vines or not out or int(w[2]) != 0 or float(w[4]) > 0.0:
		return
	var corner := not rooms.has(r + (Vector2i(1, 0) if s % 2 == 0 else Vector2i(0, 1)))
	if corner and (s == 1 or posmod(hash([r, s]), 4) == 0):
		k.ivy(r, s, R, HomeLook.SG[s])

func _hk_steps(k: HomeLook, root: Node3D, b: Dictionary, dr: Array, R: float, ghost: bool) -> void:
	var d: Vector2i = HM_SIDES[int(dr[2])]
	var dv := Vector3(float(d.x), 0.0, float(d.y))
	var n := _dom_step_count(b["o"], dr, R)
	k.steps(_dom_porch(Vector3.ZERO, dr, 0.15, R), dv, Vector3(-dv.z, 0.0, dv.x), n, b["deep"])
	if not ghost and n > 0:
		_dom_steps_solid(root, dr, b["deep"], n, R)

func _hk_door(k: HomeLook, root: Node3D, b: Dictionary, dr: Array, R: float) -> void:
	var hinge := _dom_hinge(root, b, dr, R)
	k.door_leaf(1.0 if float((b["hs"] as Array)[-1]["turn"]) > 0.0 else -1.0, HM_DOOR * 2.0 - 0.02)
	k.flush(hinge)

func _dom_furn(kind: int, root: Node3D, ghost: bool) -> void:
	if not _hk_on():
		super(kind, root, ghost)
		return
	var k := HomeLook.new(_domd())
	k.furn(kind)
	k.flush(root)

# ───── ПРОЗРАЧНЫЙ ДОМИК, ПОКА СТАВЯТ ─────

func _dom_ghost_piece(g: Node3D) -> void:
	if not _hk_on():
		super(g)
		return
	var k := HomeLook.new(_domd())
	if _dom_plan.has("tile"):
		k.floor_([_dom_plan["tile"]] as Array[Vector2i], CELL, _dom_plan["deep"])
	elif _dom_plan.has("roof"):
		k.roof([_dom_plan["roof"]] as Array[Vector2i], CELL, 0)
	else:
		var e: Vector3i = _dom_plan["edge"]
		var tiles: Array = _dom_plan["b"]["h"]["tiles"]
		for w: Array in _dom_part_walls({"tiles": tiles, "walls": [[e.x, e.y, e.z, _dom_part.kind]]}):
			k.wall(w[3], w[1], w[2], w[4], w[5], w[6], CELL, not _dom_cells(tiles).has((w[3] as Vector2i) + HM_SIDES[int(w[1])]), false)
		g.scale = Vector3.ONE * 1.002
	k.flush(g)

func _dom_ghost_make() -> void:
	super()
	if not _hk_on() or not _dom_plan.has("room") or _dom_plan.has("it") or not is_instance_valid(_dom_ghost):
		return
	for n: Node in _dom_ghost.get_children():
		n.free()
	var one: Array[Vector2i] = [_dom_plan["room"]]
	var k := HomeLook.new(_domd())
	k.floor_(one, HM_R, _dom_plan["deep"])
	for s in 4:
		k.wall(one[0], s, 0, 0.0, HM_R, [Vector2(1.7, 0.5), Vector2(4.3, 0.5)], HM_R, true, false)
	k.roof(one, HM_R, 0)
	k.flush(_dom_ghost)

# ───── КАЖДЫЙ КАДР ─────

# полупрозрачная крыша: рисованный шейдер сплошной, поэтому на это время крыше дают другую краску
func _dom_veil(n: Node3D, how: int) -> void:
	var was := int(n.get_meta("veil", 0))
	super(n, how)
	if not _hk_on() or was == how or (was != 2 and how != 2):
		return
	if _hk_faint == null:
		_hk_faint = StandardMaterial3D.new()
		_hk_faint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hk_faint.albedo_color = Color(_domd().roof_color.lightened(0.2), 0.5)
	for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).material_override = _hk_faint if how == 2 else null

func _crown_tick(delta: float) -> void:
	super(delta)
	if _dom_all.is_empty() or not _hk_on():
		if AnimeBuild.on():            # тем же покрытием рисуются забор, лавка, находки (AnimeBuild)
			HomeLook.night(float(_is_night()), AnimeBody.conf().look, _domd().lamp_color)
		return
	# окна разгораются вместе с фонарями внутри
	var d := _domd()
	for b: Dictionary in _dom_all:
		for l: OmniLight3D in b["lamps"]:
			if not is_instance_valid(l):
				continue
			var k := inverse_lerp(d.lamp_day, d.lamp_night, l.light_energy) if absf(d.lamp_night - d.lamp_day) > 0.05 else float(_is_night())
			HomeLook.night(clampf(k, 0.0, 1.0), AnimeBody.conf().look, d.lamp_color)
			return
	HomeLook.night(float(_is_night()), AnimeBody.conf().look, d.lamp_color)
