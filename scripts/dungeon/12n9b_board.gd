extends "res://scripts/dungeon/12n9_sand_city.gd"
# ПЕСЧАНАЯ ДОСКА: предмет {"slot": "board"}. Встаёшь — и склон сам несёт; по песку и снегу далеко, по траве почти нет.
# Настройки — config/board.tres (BoardDef). Движение зовёт _surf_move (dungeon.gd) — там же, где катание на щите, позу — _tp_update.
# Дают её на дне города под песком (_on_boss_dead); потерять нельзя: нет в рюкзаке, а город пройден — хозяйка отдаст снова.

const BOARD_FILE := "res://config/board.tres"

var board_on := false
var board_v := Vector3.ZERO
var _board_d: BoardDef = null
var _board_md := ""
var _board_tilt := Vector3.UP
var _board_turn := 0.0

func _board_def() -> BoardDef:
	if _board_d == null:
		_board_d = load(BOARD_FILE) as BoardDef if ResourceLoader.exists(BOARD_FILE) else null
		if _board_d == null:
			_board_d = BoardDef.new()
			_board_d.enabled = false
	return _board_d

func _make_board() -> Dictionary:
	return {"slot": "board", "name": _board_def().title, "rarity": 3, "icon": "sand_board", "ov": {}, "value": 0}

func _board_has() -> bool:
	return inv.any(func(it: Dictionary) -> bool: return not it.is_empty() and String(it["slot"]) == "board")

func _item_desc(it: Dictionary) -> String:
	if String(it.get("slot", "")) == "board":
		return "%s — лёгкая, с бирюзовым краем. По песку и снегу несёт сама, стоит найти склон. В колесе (C) или левой кнопкой, если в руке: встать или слезть. A и D — поворот, W — оттолкнуться, S — тормоз." % _board_def().title
	return super(it)

func _hero_load() -> void:
	super()
	if _board_def().enabled and _board_def().at_start and not _board_has():
		_add_to_inv(_make_board())

# хозяйка города под песком отдаёт доску: лежит рядом с порталом
func _on_boss_dead(pos: Vector3) -> void:
	super(pos)
	if String(loc.get("id", "")) == "sand_city" and _board_def().enabled and not _board_has():
		_drop_item(pos + Vector3(-1.2, 0, 0.4), _make_board())

func _attack() -> void:
	var held: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	if not held.is_empty() and String(held["slot"]) == "board":
		if attack_cd <= 0.0:
			attack_cd = 0.35
			_board_toggle()
		return
	super()

# ───── ВСТАТЬ И СЛЕЗТЬ ─────

func _board_can() -> bool:
	return _board_def().enabled and not driving and not riding and not climbing and not rope_on and not bool(get("wall_on")) and not bool(get("swimming")) and not sitting and player_hp > 0.0 and _board_has()

func _board_toggle() -> void:
	if board_on:
		_board_off()
		return
	if not _board_can():
		return
	board_on = true
	set("surfing", true)
	var v := Vector3(player.velocity.x, 0.0, player.velocity.z)
	board_v = v if v.length() > 1.0 else _look_flat() * 1.5
	Audio.play("shield_surf", player.global_position)

func _board_off() -> void:
	board_on = false
	set("surfing", false)

# сколько скорости теряет здесь за секунду и какого цвета пыль
func _board_ground() -> Array:
	var d := _board_def()
	if not surface:
		return [d.on_road, Color(0.7, 0.62, 0.5)]
	var p := player.global_position
	if _on_road(p, 0.0):
		return [d.on_road, Color(0.7, 0.62, 0.5)]
	var b := _surf_biome_at(_cell_of(p))
	if b.climate > 0.0 or b == _coast_biome():
		return [d.on_sand, Color(b.grass_color)]
	if b.climate < 0.0:
		return [d.on_snow, Color(0.93, 0.96, 1.0)]
	return [d.on_grass, Color(0.45, 0.6, 0.3)]

# вместо шага: возвращает скорость по земле
func _board_move(keys: Vector2, on_floor: bool, water: bool, delta: float) -> Vector3:
	var d := _board_def()
	if not _board_can() or water:
		_board_off()
		return board_v
	var turn := keys.x
	_board_turn = lerpf(_board_turn, turn, minf(1.0, delta * 6.0))
	if on_floor:
		var n := player.get_floor_normal()
		_board_tilt = _board_tilt.slerp(n, minf(1.0, delta * 10.0)).normalized()
		var g := Vector3.DOWN * CFG.gravity
		var acc := g - n * g.dot(n)
		board_v += Vector3(acc.x, 0.0, acc.z) * d.slope * delta
		var gr := _board_ground()
		var sp := board_v.length()
		var lose := float(gr[0]) + sp * sp * 0.004   # воздух: на большой скорости держит сильнее
		if keys.y > 0.1 and sp < d.push:
			var f := board_v.normalized() if sp > 0.4 else _look_flat()
			board_v += f * (float(gr[0]) + 7.0) * delta
		elif keys.y < -0.1:
			lose += d.brake
		board_v = board_v.move_toward(Vector3.ZERO, lose * delta)
		if sp > 2.5 and randf() < delta * sp * 1.6 * d.dust:
			var back := -board_v.normalized() * 0.6
			_burst(player.global_position + Vector3(0, -0.85, 0) + back, gr[1], 2 + int(absf(_board_turn) * 3.0), 1.2 + sp * 0.08)
	else:
		_board_tilt = _board_tilt.slerp(Vector3.UP, minf(1.0, delta * 2.0)).normalized()
	if absf(turn) > 0.1:
		board_v = board_v.rotated(Vector3.UP, -turn * d.steer * delta * (1.0 if on_floor else 0.5))
	if board_v.length() > d.top_speed:
		board_v = board_v.normalized() * d.top_speed
	if board_v.length() > 0.3:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-board_v.x, -board_v.z), minf(1.0, delta * 8.0))
	return board_v

# после шага: упёрлась в стену — скорость гасится
func _board_after() -> void:
	board_v = Vector3(player.velocity.x, 0.0, player.velocity.z)

# ───── ПОЗА И САМА ДОСКА ─────

func _board_pose(root: Node3D, model: Node3D, _delta: float) -> void:
	var bd := root.get_node_or_null("Board") as Node3D
	if not board_on:
		if bd != null and bd.visible:
			bd.visible = false
			model.rotation.y = 0.0
			model.set("ride_board", Vector3.ZERO)
		return
	var d := _board_def()
	if bd == null:
		bd = MeshInstance3D.new()
		bd.name = "Board"
		root.add_child(bd)
		bd.material_override = _vs_material(true)
	bd.visible = true
	var want := d.length * (1.0 if AnimeBuild.on() else -1.0)
	if (bd as MeshInstance3D).mesh == null or not is_equal_approx(float(bd.get_meta("len", 0.0)), want):
		bd.set_meta("len", want)
		var mi := bd as MeshInstance3D
		if want > 0.0:       # та же модель, что у вещи в сумке: стоит вдоль Y лицом к +Z — кладём носом к +Z
			mi.mesh = (AnimeGear._file("sand_board")["nodes"] as Dictionary).values()[0]
			mi.material_override = AnimeGear.material("sand_board")
			mi.transform = Transform3D(Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP).scaled(Vector3.ONE * d.length / 0.28), Vector3(0, 0.05, 0))
		else:
			mi.mesh = _board_mesh(d.length)
			mi.material_override = _vs_material(true)
			mi.transform = Transform3D.IDENTITY
	model.rotation.y = deg_to_rad(d.side_on)
	model.set("ride_board", Vector3(0, 0, d.length * 0.25).rotated(Vector3.UP, -model.rotation.y))
	model.set("ride_sway", _board_turn)
	# по склону и в поворот
	var yaw := Basis(Vector3.UP, root.rotation.y)
	var fw := yaw.z - _board_tilt * yaw.z.dot(_board_tilt)
	fw = fw.normalized()
	root.basis = Basis(_board_tilt.cross(fw).normalized(), _board_tilt, fw) * Basis(Vector3.BACK, _board_turn * d.lean * 0.6)

# тонкая доска под ногами: нос к +Z и загнут вверх, рисунок тот же, что у вещи в сумке
func _board_mesh(length: float) -> ArrayMesh:
	const WOOD := Color(0.74, 0.5, 0.27)
	const EDGE := Color(0.42, 0.26, 0.15)
	const LINE := Color(0.2, 0.68, 0.66)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := length * 0.5
	var rows := 14
	var cols: Array[float] = [-1.0, -0.62, -0.42, 0.42, 0.62, 1.0]
	var at := func(r: int, k: float, up: float) -> Vector3:
		var t := float(r) / float(rows) * 2.0 - 1.0
		# концы скруглены, посередине талия
		var w := 0.2 * sqrt(maxf(0.0, 1.0 - pow(absf(t), 5.0))) * (0.88 + 0.12 * t * t) + 0.012
		var lift := 0.16 * pow(maxf(0.0, (t - 0.55) / 0.45), 2.0) + 0.05 * pow(maxf(0.0, (-t - 0.7) / 0.3), 2.0)
		return Vector3(k * w, lift + up, t * half)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, e: Vector3, col: Color) -> void:
		var n := (b - a).cross(c - a).normalized()
		for p: Vector3 in [a, c, b, a, e, c]:
			st.set_normal(n)
			st.set_color(col)
			st.add_vertex(p)
	for r in rows:
		for i in cols.size() - 1:
			var col := LINE if i == 1 or i == 3 or r == 2 or r == rows - 3 else WOOD
			quad.call(at.call(r, cols[i], 0.07), at.call(r + 1, cols[i], 0.07), at.call(r + 1, cols[i + 1], 0.07), at.call(r, cols[i + 1], 0.07), col)
		quad.call(at.call(r, -1.0, 0.03), at.call(r, 1.0, 0.03), at.call(r + 1, 1.0, 0.03), at.call(r + 1, -1.0, 0.03), EDGE)
		quad.call(at.call(r, -1.0, 0.03), at.call(r + 1, -1.0, 0.03), at.call(r + 1, -1.0, 0.07), at.call(r, -1.0, 0.07), EDGE)
		quad.call(at.call(r, 1.0, 0.03), at.call(r, 1.0, 0.07), at.call(r + 1, 1.0, 0.07), at.call(r + 1, 1.0, 0.03), EDGE)
	return st.commit()

func _board_hot() -> void:
	if not OS.has_feature("editor") or not FileAccess.file_exists(BOARD_FILE):
		return
	var md := FileWatch.md5(BOARD_FILE)
	if _board_md != "" and md != _board_md:
		_board_d = Game.reread(BOARD_FILE) as BoardDef
		if _board_d.enabled and _board_d.at_start and not _board_has() and not inv.is_empty():
			_add_to_inv(_make_board())
	_board_md = md
