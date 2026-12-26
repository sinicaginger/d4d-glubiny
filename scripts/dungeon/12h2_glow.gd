extends "res://scripts/dungeon/12h_rope.gd"
# СВЕТЯЩИЕСЯ ПАЛОЧКИ: бросить в темноту или с высоты — летит, отскакивает, ложится и светит; можно поднять.
# Настройки — config/glow.tres (GlowDef). В рюкзаке — предмет {"slot": "glow"}.
# Брошенные не сохраняются: ушёл в пещеру, из пещеры или из игры — их больше нет.

const GLOW_FILE := "res://config/glow.tres"
const GLOW_FADE := 12.0        # столько секунд гаснет в конце

var glows: Array[Dictionary] = []   # брошенные, от старой к новой: {body, light, halo, mat, col, left}
var _glow_given := false
var _glow_d: GlowDef
var _glow_n := 0
var _glow_cd := 0.0
var _glow_hot_t := 0.0
var _glow_md := ""
var _glow_halo: Texture2D

func _glow_def() -> GlowDef:
	if _glow_d == null:
		_glow_d = load(GLOW_FILE) as GlowDef if ResourceLoader.exists(GLOW_FILE) else GlowDef.new()
	return _glow_d

func _make_glow(n: int) -> Dictionary:
	return {"slot": "glow", "name": "Светящаяся палочка", "rarity": 0, "count": n, "icon": "glowstick", "ov": {}, "value": 2}

func _glow_count() -> int:
	var n := 0
	for it: Dictionary in inv:
		if not it.is_empty() and String(it["slot"]) == "glow":
			n += int(it["count"])
	return n

func _stackable(a: Dictionary, b: Dictionary) -> bool:
	if not a.is_empty() and not b.is_empty() and String(a["slot"]) == "glow" and String(b["slot"]) == "glow":
		return true
	return super(a, b)

func _item_desc(it: Dictionary) -> String:
	if String(it.get("slot", "")) == "glow":
		var gd := _glow_def()
		return "Светящаяся палочка ×%d — возьми в руку и нажми левую кнопку (или клавиша «%s»): полетит туда, куда смотришь, и осветит, что там. %s%s" % [int(it["count"]), gd.key,
			"Светит %s мин. " % str(gd.minutes).trim_suffix(".0") if gd.minutes > 0.0 else "", "Поднять — E." if gd.take_back else ""]
	return super(it)

# ───── У ГЕРОЯ: в начале и один раз уже созданному ─────

func _glow_give() -> void:
	var n := _glow_def().start_count
	if _glow_given or not _glow_def().enabled:
		return
	_glow_given = true
	if n <= 0 or _glow_count() > 0:
		return
	# в нижний ряд, если там есть место: так её видно, и она не теряется после смерти
	var i := inv.slice(0, HOTBAR).find({})
	if i >= 0:
		inv[i] = _make_glow(n)
	elif not _add_to_inv(_make_glow(n)):
		_glow_given = false
		return
	_log("Светящиеся палочки ×%d: возьми в руку и брось в темноту (или клавиша «%s»)" % [n, _glow_def().key], Color(0.6, 1.0, 0.65))

func _prog_save(h: Dictionary) -> void:
	super(h)
	h["glow_given"] = _glow_given
	_cue_save(h)

func _hero_load() -> void:
	super()
	_glow_given = bool(Game.hero_get(_hero_id()).get("glow_given", false))
	_cue_load(Game.hero_get(_hero_id()))

func _climate_shop() -> void:
	super()
	var gd := _glow_def()
	if gd.enabled and gd.shop_count > 0:
		var it := _make_glow(gd.shop_count)
		it["value"] = gd.shop_price
		shop_offers.insert(mini(5, shop_offers.size()), it)   # сразу за верёвкой
		if shop_offers.size() > shop_slots.size() and shop_offers.size() > 6:
			shop_offers.remove_at(6)   # прилавок полон — уступает случайная вещь

# ───── БРОСОК ─────

func _attack() -> void:
	var held: Dictionary = inv[hot_sel] if inv.size() > hot_sel else {}
	if held.is_empty() or String(held["slot"]) != "glow":
		super()
		return
	if attack_cd > 0.0 or blocking or guard_break > 0.0 or driving or rope_on:
		return
	if _aim_free() and _aim_what() == "glow":
		return   # бросит _aim_tick, когда отпустят кнопку
	_glow_throw()

func _glow_throw() -> void:
	var gd := _glow_def()
	if not gd.enabled or driving or _glow_cd > 0.0 or player_hp <= 0.0:
		return
	if not surface and not gd.in_caves:
		return
	if not _take_one("glow"):
		_say("Светящихся палочек нет: сделай у костра или купи у торговца", 1.8)
		return
	_recalc()
	_glow_cd = 0.35
	attack_cd = maxf(attack_cd, 0.35)
	if not rope_on:
		if _orbit_on():
			player.rotation.y = _face_yaw()
			face_t = 0.6
		swing_t = maxf(swing_t, 0.35)
	var dir := _aim_dir()
	var from := _eye()
	var hit := _rope_ray(from, from + dir * 0.9)   # вплотную к стене — не сквозь неё
	var at := from + dir * 0.6 if hit.is_empty() else from + dir * maxf(0.0, from.distance_to(hit["position"]) - 0.3)
	var g := _glow_spawn(at)
	var b: RigidBody3D = g["body"]
	b.linear_velocity = dir * gd.speed + Vector3(0, gd.up, 0) + player.velocity * 0.5
	b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))
	Audio.play("rope_throw", at)
	# лишние гаснут, начиная с самой старой
	for i in glows.size() - gd.max_lit:
		glows[i]["left"] = minf(float(glows[i]["left"]), 1.5)

func _glow_spawn(at: Vector3) -> Dictionary:
	var gd := _glow_def()
	var col: Color = gd.colors[_glow_n % gd.colors.size()] if not gd.colors.is_empty() else Color(0.55, 1.0, 0.6)
	_glow_n += 1
	var b := RigidBody3D.new()
	b.mass = 0.2
	b.collision_layer = 0
	b.collision_mask = 1
	b.continuous_cd = true
	b.angular_damp = 1.5
	var pm := PhysicsMaterial.new()
	b.physics_material_override = pm
	var cs := CollisionShape3D.new()
	cs.shape = CapsuleShape3D.new()
	b.add_child(cs)
	b.position = at
	b.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	var l := OmniLight3D.new()
	l.top_level = true
	b.add_child(l)
	var h := Sprite3D.new()
	h.top_level = true
	h.texture = _glow_halo_tex()
	h.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	h.shaded = false
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(h)
	var g := {"body": b, "light": l, "halo": h, "mat": null, "col": col, "left": gd.minutes * 60.0 if gd.minutes > 0.0 else INF}
	world_root.add_child(b)
	_glow_dress(g)
	glows.append(g)
	return g

# вид и свет по glow.tres. Зовётся и после правки файла
func _glow_dress(g: Dictionary) -> void:
	var gd := _glow_def()
	var b: RigidBody3D = g["body"]
	b.physics_material_override.bounce = gd.bounce
	b.physics_material_override.friction = gd.friction
	var sh := (b.get_child(0) as CollisionShape3D).shape as CapsuleShape3D
	sh.radius = maxf(gd.thickness, 0.05)
	sh.height = maxf(gd.length, sh.radius * 2.0 + 0.02)
	var old := b.get_node_or_null("Look")
	if old != null:
		b.remove_child(old)
		old.queue_free()
	var look: Node3D
	g["mat"] = null
	g["vox"] = null
	var col: Color = g["col"]
	var body := IconVox.body(IconVox.icon(["glowstick"], {"O": col, "L": col.lerp(Color.WHITE, 0.7)}, _tex("glowstick"), IconVox.redrawn(_tex("glowstick"))))
	if gd.model != null:
		look = gd.model.instantiate() as Node3D
	elif body != null:   # та же палочка, что на иконке, но цвета брошенной
		var t := VoxThing.make(body, Vector3(9.0, gd.length, 9.0), false, _vs_material(true))
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g["vox"] = t
		look = Node3D.new()
		look.scale = Vector3(gd.thickness / 0.03, 1.0, gd.thickness / 0.03)
		look.add_child(t)
	else:
		look = Node3D.new()
		var m := StandardMaterial3D.new()
		m.albedo_color = g["col"]
		m.emission_enabled = true
		m.emission = g["col"]
		g["mat"] = m
		_glow_part(look, gd.thickness, gd.length * 0.8, 0.0, m)
		var cap := StandardMaterial3D.new()
		cap.albedo_color = Color(0.16, 0.18, 0.2)
		for s: float in [-1.0, 1.0]:
			_glow_part(look, gd.thickness * 1.25, gd.length * 0.12, s * gd.length * 0.44, cap)
	look.name = "Look"
	b.add_child(look)
	var l: OmniLight3D = g["light"]
	l.light_color = g["col"]
	l.omni_range = gd.radius
	l.omni_attenuation = gd.falloff
	l.shadow_enabled = gd.shadows
	l.distance_fade_enabled = true
	l.distance_fade_begin = gd.visible_dist * 0.8
	l.distance_fade_length = gd.visible_dist * 0.2
	l.distance_fade_shadow = 40.0
	var h: Sprite3D = g["halo"]
	h.visible = gd.halo > 0.0
	h.pixel_size = maxf(gd.halo, 0.01) / 64.0
	_glow_place(g)

func _glow_part(to: Node3D, r: float, ln: float, y: float, m: Material) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = ln
	c.radial_segments = 8
	c.rings = 1
	c.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.position.y = y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)

func _glow_halo_tex() -> Texture2D:
	if _glow_halo == null:
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.15, 0.45, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.09), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = gr
		t.width = 64
		t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_glow_halo = t
	return _glow_halo

# свет чуть выше палочки (иначе освещает землю вскользь) и гаснет к концу
func _glow_place(g: Dictionary) -> void:
	var gd := _glow_def()
	var p := (g["body"] as Node3D).global_position
	var k := clampf(float(g["left"]) / GLOW_FADE, 0.0, 1.0)
	(g["light"] as OmniLight3D).global_position = p + Vector3(0, 0.9, 0)
	(g["light"] as OmniLight3D).light_energy = gd.energy * k
	(g["halo"] as Sprite3D).global_position = p + Vector3(0, 0.05, 0)
	(g["halo"] as Sprite3D).modulate = Color(g["col"], k)
	if g["vox"] != null:
		(g["vox"] as VoxThing).set_instance_shader_parameter("glow", 1.7 * k)
	if g["mat"] != null:
		(g["mat"] as StandardMaterial3D).emission_energy_multiplier = 2.5 * k

func _rope_clear() -> void:
	super()
	glows.clear()

func _rope_tick(delta: float) -> void:
	super(delta)
	_glow_cd = maxf(0.0, _glow_cd - delta)
	_glow_hot(delta)
	for i in range(glows.size() - 1, -1, -1):
		var g := glows[i]
		if not is_instance_valid(g["body"]):
			glows.remove_at(i)
			continue
		g["left"] = float(g["left"]) - delta
		var b: RigidBody3D = g["body"]
		if float(g["left"]) <= 0.0 or b.global_position.y < -200.0 or not _glow_def().enabled:
			b.queue_free()
			glows.remove_at(i)
			continue
		if not b.sleeping or float(g["left"]) < GLOW_FADE:
			_glow_place(g)

# ───── ПОДНЯТЬ ─────

# зовётся, когда рядом больше нечего нажать; своя верёвка важнее
func _rope_prompt() -> Dictionary:
	var r := super()
	if not r.is_empty() and String(r["kind"]) != "rope_plan" or not _glow_def().take_back or riding:
		return r
	var feet := player.global_position - Vector3(0, 0.8, 0)
	var bd := 1.8
	for g: Dictionary in glows:
		if not is_instance_valid(g["body"]):
			continue
		var p := (g["body"] as RigidBody3D).global_position
		var d := p.distance_to(feet)
		if d < bd and (g["body"] as RigidBody3D).linear_velocity.length() < 1.5:
			bd = d
			r = {"kind": "glow", "pos": p, "glow": g}
	return r

func _interact_text(it: Dictionary) -> String:
	return "[E] Поднять палочку" if String(it.get("kind", "")) == "glow" else super(it)

func _interact() -> void:
	if String(cur_interact.get("kind", "")) != "glow":
		super()
		return
	var g: Dictionary = cur_interact["glow"]
	cur_interact = {}
	if not is_instance_valid(g["body"]):
		return
	if not _add_to_inv(_make_glow(1)):
		_say("Рюкзак полон", 1.2)
		return
	(g["body"] as Node).queue_free()
	for i in range(glows.size() - 1, -1, -1):
		if is_same(glows[i], g):
			glows.remove_at(i)
	_recalc()
	Audio.play("pickup", player.global_position)

# glow.tres поменяли при запущенной игре
func _glow_hot(delta: float) -> void:
	_glow_hot_t += delta
	if _glow_hot_t < 1.0:
		return
	_glow_hot_t = 0.0
	if not OS.has_feature("editor") or not FileAccess.file_exists(GLOW_FILE):
		return
	var md := FileAccess.get_md5(GLOW_FILE)
	if _glow_md != "" and md != _glow_md:
		var nd := Game.reread(GLOW_FILE) as GlowDef
		if nd != null:
			_glow_d = nd
			for g: Dictionary in glows:
				if is_instance_valid(g["body"]):
					_glow_dress(g)
			_log("Палочки обновлены", Color(0.6, 1.0, 0.65))
	_glow_md = md
