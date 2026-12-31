extends "res://scripts/dungeon/12n9c_snow_crown.gd"
# ТЁПЛЫЙ ФОНАРЬ: предмет {"slot": "lantern", "lit": горит ли}. Плывёт у плеча, с ним мороз не страшен, а лёд рядом тает.
# ЛЬДИНЫ: стоят в снегах, в каждой вмёрз зверёк, враг или чья-то вещь. Тают от фонаря, медленнее — от костра и факела рядом.
# Настройки — config/warm_lantern.tres (WarmLanternDef). Дают фонарь на дне короны (_on_boss_dead).
# Места льдин выбираются на готовом мире и пишутся в sv["ice_blocks"], растаявшие — в sv["ice_gone"]: остальной мир от них не меняется.

const LAMP_FILE := "res://config/warm_lantern.tres"
const ICE_SEE := 120.0           # льдина появляется, когда герой ближе, м (дальше узла нет — ничего не стоит)

var _lamp_d: WarmLanternDef = null
var _lamp_md := ""
var _lamp_nd: Node3D
var _lamp_l: OmniLight3D
var _lamp_hang: Node3D           # качается вокруг ручки
var _lamp_sw := Vector2.ZERO     # куда отклонён, рад: вперёд-назад и вбок
var _lamp_sv := Vector2.ZERO
var _lamp_v := Vector3.ZERO
const LAMP_TOP := 0.26           # где ручка, м над серединой
var _lamp_t := 0.0
var _ice_t := 0.0
var _ice_all: Array[Dictionary] = []   # i, p, what, id, node, inner, melt, rad

func _lamp_def() -> WarmLanternDef:
	if _lamp_d == null:
		_lamp_d = load(LAMP_FILE) as WarmLanternDef if ResourceLoader.exists(LAMP_FILE) else null
		if _lamp_d == null:
			_lamp_d = WarmLanternDef.new()
			_lamp_d.enabled = false
			_lamp_d.ice = false
	return _lamp_d

# ───── ВЕЩЬ ─────

func _make_lamp() -> Dictionary:
	return {"slot": "lantern", "name": _lamp_def().title, "rarity": 3, "icon": "warm_lantern", "ov": {}, "value": 0, "lit": true}

func _lamp_item() -> Dictionary:
	for it: Dictionary in inv:
		if not it.is_empty() and String(it["slot"]) == "lantern":
			return it
	return {}

func _lamp_lit() -> bool:
	return _lamp_def().enabled and bool(_lamp_item().get("lit", false))

func _lamp_toggle() -> void:
	var it := _lamp_item()
	if it.is_empty() or not _lamp_def().enabled:
		return
	it["lit"] = not bool(it.get("lit", false))
	Audio.play("spark" if it["lit"] else "box_off", player.global_position, -8.0)

func _item_desc(it: Dictionary) -> String:
	if String(it.get("slot", "")) == "lantern":
		return "%s — внутри живёт огонёк, которому не нужно масло. С ним не мёрзнешь, а лёд рядом тает. В колесе (C) или левой кнопкой, если в руке: зажечь или погасить." % _lamp_def().title
	return super(it)

func _hero_load() -> void:
	super()
	if _lamp_def().enabled and _lamp_def().at_start and _lamp_item().is_empty():
		_add_to_inv(_make_lamp())

# хозяин короны хранил его при себе; потерянный отдаст снова
func _on_boss_dead(pos: Vector3) -> void:
	super(pos)
	if String(loc.get("id", "")) == "snow_crown" and _lamp_def().enabled and _lamp_item().is_empty():
		_drop_item(pos + Vector3(-1.2, 0, 0.4), _make_lamp())

func _attack() -> void:
	var hand: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	if not hand.is_empty() and String(hand["slot"]) == "lantern":
		if attack_cd <= 0.0:
			attack_cd = 0.35
			_lamp_toggle()
		return
	super()

func _climate_cold(night_rate: float, cloth: int, dt: float) -> float:
	var r := super(night_rate, cloth, dt)
	if not _lamp_lit() or r <= 0.0:
		return r
	r *= 1.0 - _lamp_def().warm
	return r if r > 0.001 else -_lamp_def().heat

# ───── КАЖДЫЙ КАДР ─────

func _world_tick(delta: float) -> void:
	super(delta)
	if _live() and player != null:
		_lamp_tick(delta)
		if surface and world_on:
			_ice_tick(delta)

func _lamp_tick(delta: float) -> void:
	_lamp_t -= delta
	if _lamp_t <= 0.0:
		_lamp_t = 0.5
		if _lamp_lit() and not is_instance_valid(_lamp_nd):
			_lamp_make()
		elif not _lamp_lit() and is_instance_valid(_lamp_nd):
			_lamp_nd.queue_free()
			_lamp_nd = null
	if not is_instance_valid(_lamp_nd) or _lamp_nd.is_queued_for_deletion():
		return
	var d := _lamp_def()
	# у левого плеча, чуть отстаёт и покачивается
	var b := Basis(Vector3.UP, player.rotation.y)
	var to := player.global_position + b * Vector3(-0.62, 0.42, 0.12 if tp_on else -0.75) + Vector3.UP * sin(_t * 1.7) * 0.05
	var far := _lamp_nd.global_position.distance_to(to)
	_lamp_nd.global_position = to if far > 6.0 else _lamp_nd.global_position.lerp(to, minf(1.0, delta * (5.0 + far * 6.0)))
	_lamp_nd.rotation.y = lerp_angle(_lamp_nd.rotation.y, player.rotation.y, minf(1.0, delta * 6.0))
	_lamp_swing(d, delta)
	_lamp_nd.visible = not driving
	_lamp_l.light_energy = d.light * (0.93 + 0.07 * sin(_t * 9.0) * sin(_t * 5.3))
	_lamp_l.omni_range = d.light_range
	_lamp_l.light_color = d.color

# маятник: сам качается на swing градусов, а разгон, остановка, прыжок и поворот добавляют
func _lamp_swing(d: WarmLanternDef, delta: float) -> void:
	if delta <= 0.0:
		return
	var a := deg_to_rad(d.swing)
	var t := _t * d.swing_speed
	var to := Vector2(sin(t * 1.9) * (0.75 + 0.25 * sin(t * 0.43)), sin(t * 1.37 + 0.8) * 0.6) * a
	var acc := (player.velocity - _lamp_v) / maxf(delta, 0.008)
	_lamp_v = player.velocity
	acc = (_lamp_nd.basis.inverse() * acc).limit_length(40.0)
	var k := 26.0 * d.swing_speed * d.swing_speed
	var push := Vector2(acc.z, -acc.x) * 0.42 * d.swing_push + Vector2(0.0, acc.y * 0.12 * d.swing_push * signf(_lamp_sw.y + 0.001))
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 0.016)
		left -= dt
		_lamp_sv += ((to - _lamp_sw) * k - _lamp_sv * 2.4 + push) * dt
		_lamp_sw += _lamp_sv * dt
	if _lamp_sw.length() > 1.25:
		_lamp_sw = _lamp_sw.limit_length(1.25)
		_lamp_sv *= 0.5
	_lamp_hang.rotation = Vector3(_lamp_sw.x, 0, _lamp_sw.y)

func _lamp_make() -> void:
	_lamp_nd = Node3D.new()
	_lamp_nd.name = "WarmLantern"
	world_root.add_child(_lamp_nd)
	_lamp_nd.global_position = player.global_position
	_lamp_hang = Node3D.new()
	_lamp_hang.position.y = LAMP_TOP
	_lamp_nd.add_child(_lamp_hang)
	_lamp_sw = Vector2.ZERO
	_lamp_sv = Vector2.ZERO
	_lamp_v = player.velocity
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.42, 0.3, 0.2)
	brass.roughness = 0.6
	var fire := StandardMaterial3D.new()
	fire.albedo_color = _lamp_def().color
	fire.emission_enabled = true
	fire.emission = _lamp_def().color
	fire.emission_energy_multiplier = 2.4
	var box := func(at: Vector3, size: Vector3, mt: Material) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.position = at - Vector3(0, LAMP_TOP, 0)
		mi.material_override = mt
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lamp_hang.add_child(mi)
	box.call(Vector3(0, 0, 0), Vector3(0.12, 0.17, 0.12), fire)
	box.call(Vector3(0, -0.11, 0), Vector3(0.18, 0.04, 0.18), brass)
	box.call(Vector3(0, 0.11, 0), Vector3(0.18, 0.04, 0.18), brass)
	box.call(Vector3(0, 0.15, 0), Vector3(0.1, 0.04, 0.1), brass)
	for x: float in [-0.075, 0.075]:
		for z: float in [-0.075, 0.075]:
			box.call(Vector3(x, 0, z), Vector3(0.022, 0.2, 0.022), brass)
	for x: float in [-0.05, 0.05]:
		box.call(Vector3(x, 0.2, 0), Vector3(0.02, 0.08, 0.02), brass)
	box.call(Vector3(0, 0.25, 0), Vector3(0.12, 0.02, 0.02), brass)
	_lamp_l = OmniLight3D.new()
	_lamp_l.shadow_enabled = false
	_lamp_l.position.y = -LAMP_TOP
	_lamp_hang.add_child(_lamp_l)

# ───── ЛЬДИНЫ: ГДЕ СТОЯТ ─────

func _snow_build() -> void:
	super()
	_ice_place()

func _ice_place() -> void:
	for b in _ice_all:
		if is_instance_valid(b["node"]):
			(b["node"] as Node).queue_free()
	_ice_all.clear()
	_lamp_md = FileAccess.get_md5(LAMP_FILE) if FileAccess.file_exists(LAMP_FILE) else ""
	var d := _lamp_def()
	if not d.ice or d.count <= 0 or Game.nature_only() or try_biome != null:
		return
	var was: Array = sv.get("ice_blocks", [])
	if was.is_empty() or int(was[0]) != MAP_W:
		was = [MAP_W]
		sv["ice_gone"] = []
	if was.size() - 1 < d.count:
		_ice_find(was, d.count)
	sv["ice_blocks"] = was
	var gone: Array = sv.get("ice_gone", [])
	for i in mini(d.count, was.size() - 1):
		if not gone.has(i):
			var q: Array = was[i + 1]
			var p := _cc(Vector2i(int(q[0]), int(q[1])))
			_ice_all.append({"i": i, "p": Vector3(p.x, _surf_raw(p.x, p.z), p.z), "node": null, "melt": 0.0})

# ровные места в снегах, не у дорог и домов и не кучей
func _ice_find(was: Array, count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(surf_loc.get("seed", 1)), "ice blocks", was.size()])
	var busy := _busy_cells().map(func(c: Vector2i) -> Vector2: return Vector2(c))
	for m: Dictionary in shelters + captured_places:
		if m.get("cell") is Vector2i:
			busy.append(Vector2(m["cell"] as Vector2i))
	var crown := Vector2(snow_crown.get("cell", Vector2i(-999, -999)) as Vector2i)
	for turn in count * 400:
		if was.size() > count:
			return
		var c := Vector2i(rng.randi_range(8, MAP_W - 9), rng.randi_range(8, MAP_H - 9))
		var at := Vector2(c)
		var i := _idx(c.x, c.y)
		if _surf_biome_at(c).id != "snow" or grid[i] != FLOOR or surf_reach[i] == 0 or surf_props.has(c) or nomob_cells.has(c) or _in_water(c):
			continue
		if was.slice(1).any(func(q: Array) -> bool: return at.distance_to(Vector2(q[0], q[1])) < 16.0) or busy.any(func(q: Vector2) -> bool: return at.distance_to(q) < 14.0) or at.distance_to(crown) < 14.0:
			continue
		var p := _cc(c)
		if _on_road(p, 3.0):
			continue
		var y := _surf_raw(p.x, p.z)
		var flat := true
		for k in 8:
			var w := Vector2.from_angle(TAU * k / 8.0) * 1.6
			flat = flat and absf(_surf_raw(p.x + w.x, p.z + w.y) - y) < 0.6 and not surf_props.has(_cell_of(p + Vector3(w.x, 0, w.y)))
		if flat:
			was.append([c.x, c.y])

# ───── ЛЬДИНЫ: КАК ВЫГЛЯДЯТ ─────

# кто внутри — решает номер льдины, поэтому после загрузки там тот же
func _ice_what(b: Dictionary) -> void:
	var d := _lamp_def()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(surf_loc.get("seed", 1)), "in ice", b["i"]])
	var friends := d.friends.filter(func(id: String) -> bool: return _cr_def(id) != null) if _crd().enabled else []
	var foes := d.enemies.filter(func(id: String) -> bool: return Game.enemy_defs.has(id))
	var a := float(d.with_friend) if not friends.is_empty() else 0.0
	var e := float(d.with_enemy) if not foes.is_empty() else 0.0
	var x := rng.randf() * (a + e + float(d.with_loot))
	b["turn"] = rng.randf() * TAU
	b["shape"] = rng.randi()
	if x < a:
		b["what"] = "friend"
		b["id"] = friends[rng.randi() % friends.size()]
	elif x < a + e:
		b["what"] = "enemy"
		b["id"] = foes[rng.randi() % foes.size()]
	else:
		b["what"] = "loot"

func _ice_show(b: Dictionary) -> void:
	if not b.has("what"):
		_ice_what(b)
	var nd := StaticBody3D.new()
	nd.name = "IceBlock"
	world_root.add_child(nd)
	nd.position = b["p"]
	nd.rotation.y = b["turn"]
	b["node"] = nd
	var inner: Node3D = null
	match String(b["what"]):
		"friend":
			var lk := CreatureLook.new()
			nd.add_child(lk)
			lk.build(_cr_def(b["id"]))
			lk.scale = Vector3.ONE * 1.1
			inner = lk
		"enemy":
			var ed: EnemyDef = Game.enemy_defs[b["id"]]
			if ed.model3d > 0:
				var m := StandardMaterial3D.new()
				m.vertex_color_use_as_albedo = true
				m.vertex_color_is_srgb = true
				m.roughness = 0.9
				inner = MobModel.build(MobModel.SHAPES[ed.model3d], ed.model_height, ed, [Color.BLACK] + ed.model_colors(), m, false)
				nd.add_child(inner)
		_:
			b["item"] = b.get("item", _make_item("weapon", 1))
			var sp := Sprite3D.new()
			sp.texture = _item_icon(b["item"])
			sp.pixel_size = 1.4 / maxf(1.0, sp.texture.get_width())
			sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sp.shaded = false
			sp.modulate = Color(0.8, 0.9, 1.0)
			nd.add_child(sp)
			sp.position.y = 0.95
			inner = sp
	if inner != null:
		inner.process_mode = Node.PROCESS_MODE_DISABLED
		if inner is not Sprite3D:
			inner.position.y = 0.22
	# лёд — по росту того, кто внутри; слишком большой чуть уменьшен
	var tall := 1.9
	var wide := 0.85
	if inner != null and inner is not Sprite3D:
		var bb := _ice_box(inner)
		var fit := minf(1.0, minf(3.4 / maxf(0.1, bb.end.y), 1.7 / maxf(0.1, Vector2(maxf(-bb.position.x, bb.end.x), maxf(-bb.position.z, bb.end.z)).length())))
		inner.scale *= fit
		tall = maxf(1.6, bb.end.y * fit * 1.12 + 0.3)
		wide = maxf(0.7, maxf(maxf(-bb.position.x, bb.end.x), maxf(-bb.position.z, bb.end.z)) * fit * 1.08 + 0.12)
	b["tall"] = tall
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = wide
	cy.height = tall
	cs.shape = cy
	cs.position.y = tall * 0.5
	nd.add_child(cs)
	var ice := MeshInstance3D.new()
	ice.name = "Ice"
	ice.mesh = _ice_block_mesh(int(b["shape"]), tall, wide)
	var mt := ShaderMaterial.new()
	mt.shader = load("res://shaders/ice_block.gdshader")
	mt.set_shader_parameter("ice", _lamp_def().ice_color)
	ice.material_override = mt
	b["mat"] = mt
	b["ice"] = ice
	nd.add_child(ice)
	var heap := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = wide * 1.45
	ball.height = wide * 0.5
	ball.radial_segments = 16
	ball.rings = 6
	heap.mesh = ball
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color(_surf_biome_at(_cell_of(b["p"])).grass_color, 1.0)
	snow.roughness = 1.0
	heap.material_override = snow
	heap.position.y = -0.1
	nd.add_child(heap)
	# обломки вокруг
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b["shape"]) + 5
	var m := IceMesh.new()
	m.rng.seed = rng.seed
	for i in rng.randi_range(3, 5):
		var at := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * wide * rng.randf_range(1.0, 1.35)
		var h := tall * rng.randf_range(0.25, 0.62)
		m.crystal(at - Vector3(0, 0.4, 0), at * 1.25 + Vector3.UP * h, h * 0.2 + 0.05, 0.4, false)
	var bits := MeshInstance3D.new()
	bits.mesh = m.mesh(_ice_mat(0.12, 0.0, 0.5))
	nd.add_child(bits)
	nd.set_meta("inner", inner)

# сколько места занимает модель, в её родителе
func _ice_box(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var up: Node = mi
		while up is Node3D:
			t = (up as Node3D).transform * t
			if up == n:
				break
			up = up.get_parent()
		if (mi as MeshInstance3D).mesh == null or not (mi as MeshInstance3D).visible:
			continue
		var bb := t * (mi as MeshInstance3D).get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out

# глыба в семь граней: внизу шире, верх сколот; верх припорошён снегом
func _ice_block_mesh(shape: int, tall: float, wide: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 7
	var rings: Array[PackedVector3Array] = []
	var tilt := Vector2(rng.randf_range(-0.16, 0.16), rng.randf_range(-0.16, 0.16))
	for lv: Array in [[-0.35, 1.2], [tall * 0.5, 1.14], [tall * 0.95, 0.84], [tall * 1.22, 0.3]]:
		var ring := PackedVector3Array()
		for i in N:
			var a := TAU * (i + rng.randf_range(-0.22, 0.22)) / N
			var r := wide * float(lv[1]) * rng.randf_range(0.92, 1.16)
			var y := float(lv[0]) + tall * (rng.randf_range(-0.16, 0.16) if float(lv[0]) > 0.0 else 0.0)
			ring.append(Vector3(cos(a) * r, y + (cos(a) * tilt.x + sin(a) * tilt.y) * y, sin(a) * r))
		rings.append(ring)
	# hide — какие рёбра не рисовать (диагональ грани): 0 — против a, 1 — против b, 2 — против c
	var tri := func(a: Vector3, b: Vector3, c: Vector3, col: Color, hide: Array) -> void:
		var n := (c - a).cross(b - a)
		var area := n.length()
		n = n.normalized()
		var far := Vector3(area / maxf(0.01, b.distance_to(c)), area / maxf(0.01, a.distance_to(c)), area / maxf(0.01, a.distance_to(b)))
		var out := n.dot(a + b + c - Vector3(0, tall * 1.5, 0)) > 0.0
		var pts := [[a, Vector3(far.x, 0, 0)], [b, Vector3(0, far.y, 0)], [c, Vector3(0, 0, far.z)]]
		for q: Array in pts if out else [pts[0], pts[2], pts[1]]:
			var e: Vector3 = q[1]
			for h: int in hide:
				e[h] = 9.0
			st.set_normal(n if out else -n)
			st.set_color(col)
			st.set_uv(Vector2(e.x, e.y))
			st.set_uv2(Vector2(e.z, 0))
			st.add_vertex(q[0])
	for k in 3:
		for i in N:
			var j := (i + 1) % N
			var col := Color(rng.randf_range(0.65, 1.1), 0, 0, [0.0, 0.0, rng.randf_range(0.15, 0.7)][k])
			tri.call(rings[k][i], rings[k + 1][i], rings[k + 1][j], col, [1])
			tri.call(rings[k][i], rings[k + 1][j], rings[k][j], col, [2])
	var mid := Vector3.ZERO
	for p in rings[3]:
		mid += p / N
	for i in N:
		tri.call(rings[3][i], mid + Vector3.UP * 0.08, rings[3][(i + 1) % N], Color(1, 0, 0, 1), [0, 2])
	return st.commit()

# ───── ЛЬДИНЫ: ТАЮТ ─────

func _ice_tick(delta: float) -> void:
	_ice_t += delta
	if _ice_t < 0.15:
		return
	var dt := _ice_t
	_ice_t = 0.0
	var d := _lamp_def()
	var pp := player.global_position
	var lit := _lamp_lit()
	for b: Dictionary in _ice_all.duplicate():
		var p: Vector3 = b["p"]
		var far := Vector2(p.x - pp.x, p.z - pp.z).length()
		if not is_instance_valid(b["node"]):
			if far < ICE_SEE:
				_ice_show(b)
				return      # по одной за раз: без рывка
			continue
		if far > ICE_SEE + 25.0:
			(b["node"] as Node).queue_free()
			b["node"] = null
			continue
		var k := 0.0
		if lit and far < d.melt_near and absf(p.y - pp.y) < 5.0:
			k = 1.0 / d.melt_time
		if d.fire_time > 0.0 and far < 60.0:
			for pl: Array in placed_lights:
				if Vector3(float(pl[1]), float(pl[2]), float(pl[3])).distance_to(p) < 4.0:
					k = maxf(k, 1.0 / d.fire_time)
		if k > 0.0:
			b["melt"] = float(b["melt"]) + k * dt
			_ice_melting(b)
			if float(b["melt"]) >= 1.0:
				_ice_free(b)
		elif far < 14.0 and d.first_note != "" and String(b["what"]) != "loot" and not poi_done.has("ice_note") and (p - pp).normalized().dot(-cam.global_basis.z) > 0.8:
			poi_done.append("ice_note")
			_say(d.first_note, 6.0)

func _ice_melting(b: Dictionary) -> void:
	var m := clampf(float(b["melt"]), 0.0, 1.0)
	(b["mat"] as ShaderMaterial).set_shader_parameter("melt", m)
	(b["ice"] as Node3D).scale = Vector3(1.0 - 0.12 * m, 1.0 - 0.1 * m, 1.0 - 0.12 * m)
	if randf() < 0.5:
		var a := randf() * TAU
		_burst((b["p"] as Vector3) + Vector3(cos(a) * 0.7, float(b["tall"]) * randf_range(0.3, 0.9), sin(a) * 0.7), Color(0.75, 0.92, 1.0), 2, 0.7)

func _ice_free(b: Dictionary) -> void:
	_ice_all.erase(b)
	var gone: Array = sv.get("ice_gone", [])
	gone.append(b["i"])
	sv["ice_gone"] = gone
	var p: Vector3 = b["p"]
	(b["node"] as Node).queue_free()
	_burst(p + Vector3(0, 0.5, 0), Color(0.7, 0.9, 1.0), 26, 4.0)
	_burst(p + Vector3(0, float(b["tall"]) * 0.8, 0), Color(0.9, 0.97, 1.0), 18, 3.0)
	Audio.play("crate", p, -2.0)
	match String(b["what"]):
		"friend":
			var c := _cr_spawn_near(b["id"], p)
			if not c.is_empty():
				_cr_befriend(c)
		"enemy":
			var e := _spawn_enemy(p, b["id"], _land_level(_cell_of(p)))
			if not e.is_empty():
				e["stun"] = maxf(float(e["stun"]), _lamp_def().sleepy)
		_:
			_drop_item(p, b["item"])
	_hero_save()

func _sand_hot() -> void:
	super()
	if not surface or try_biome != null or Game.nature_only() or not OS.has_feature("editor") or not FileAccess.file_exists(LAMP_FILE):
		return
	if _lamp_md != FileWatch.md5(LAMP_FILE):
		_lamp_d = Game.reread(LAMP_FILE) as WarmLanternDef
		if _lamp_d.enabled and _lamp_d.at_start and _lamp_item().is_empty() and not inv.is_empty():
			_add_to_inv(_make_lamp())
		if is_instance_valid(_lamp_nd):
			_lamp_nd.queue_free()
			_lamp_nd = null
		_ice_place()
