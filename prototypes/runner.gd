extends Node3D
# ПРОБЕЖКА v3 — скоростной шутер-рогалик под драм-н-бейс. Один скрипт на пустой Node3D.
# WASD бег | мышь обзор | ЛКМ огонь (держать) | 1-3/колесо оружие | Shift/ПКМ рывок | H зелье | R заново | ESC курсор
# Свои спрайты: res://sprites/{grunt,bat,shooter,caster,charger,boss}.png

const BPM := 174.0
const MOVE_SPEED := 13.0
const DASH_SPEED := 32.0
const DASH_TIME := 0.16
const DASH_CD := 0.45
const DASH_COST := 22.0
const SENS := 0.0022
const MAX_HP := 10
const MAX_STAM := 100.0
const LEVELS := 5
const LEN := 300.0
const HW := 11.0
const ZB := 45.0
const SAVE := "user://best_run.save"
const SPRITE_DIR := "res://sprites/"
const ITEMS := {
	"horn": ["Бычий рог", "+25% урона"], "coffee": ["Крепкий кофе", "+15% скорости"],
	"metronome": ["Метроном", "+25% скорострельности"], "mushroom": ["Красный гриб", "+2 макс. HP и лечение"],
	"needle": ["Игла", "снаряды пробивают +1 врага"], "rubber": ["Резиновые пули", "рикошет от стен x2"],
	"lens": ["Магнит-линза", "самонаведение снарядов"], "fire": ["Огненное сердце", "поджигает врагов"],
	"ice": ["Ледяной шип", "замедляет врагов"], "bomb": ["Пороховая бочка", "снаряды взрываются"],
	"triple": ["Тройной тубус", "+2 снаряда за выстрел"], "fang": ["Вампирский зуб", "убийства роняют сердца"],
	"orbs": ["Орбиты", "шар-спутник бьёт врагов"], "thunder": ["Громовой рывок", "рывок бьёт волной"],
	"eye": ["Золотой глаз", "15% шанс крита x3"], "giant": ["Гигантская пуля", "снаряды крупнее и сильнее"],
	"chalice": ["Чаша маны", "+50 маны и реген"], "shield": ["Щит", "блок удара, перезарядка 12с"],
	"rage": ["Берсерк", "чем меньше HP — тем больше урон"], "clover": ["Клевер", "больше дропа"]
}
enum St { PLAY, PICK, OVER, WIN }

var st := St.PLAY
var level := 1
var score := 0
var kills := 0
var combo := 0
var combo_t := 0.0
var best_score := 0
var best_time := 0.0
var run_t := 0.0
var lvl_t := 0.0
var hp := MAX_HP
var mana := 100.0
var stam := MAX_STAM
var potions := 1
var shield := 0
var shield_t := 0.0
var S: Dictionary = {}
var items: Array[String] = []
var choices: Array[String] = []
var pick_t := 0.0
var boss_up := false
var boss_dead := false
var wi := 0
var W: Array = [
	{"n": "Клинок", "t": 0, "mana": 0.0, "cd": 0.22, "rng": 4.2, "dmg": 4.0, "push": 12.0, "c": Color(0.92, 0.96, 1.0)},
	{"n": "Посох", "t": 1, "mana": 5.0, "cd": 0.13, "spd": 46.0, "dmg": 2.0, "pel": 1, "spr": 0.0, "c": Color(0.35, 0.88, 1.0)},
	{"n": "Веер", "t": 1, "mana": 14.0, "cd": 0.4, "spd": 36.0, "dmg": 1.0, "pel": 7, "spr": 34.0, "c": Color(1.0, 0.72, 0.25)}]

var player: CharacterBody3D
var head: Node3D
var cam: Camera3D
var plight: OmniLight3D
var vm: MeshInstance3D
var vm_id := -1
var vm_kick := 0.0
var env: Environment
var root: Node3D
var fx_mesh: BoxMesh
var proj_mesh: SphereMesh
var umat: Dictionary = {}
var pmat: Dictionary = {}
var tex_cache: Dictionary = {}
var hp_bar: ProgressBar
var mana_bar: ProgressBar
var stam_bar: ProgressBar
var hud_l: Label
var info_l: Label
var banner: Label
var center_l: Label
var items_l: Label
var timer_l: Label
var combo_l: Label
var overlay: Control
var enemies: Array[Dictionary] = []
var projs: Array[Dictionary] = []
var picks: Array[Dictionary] = []
var pads: Array[Dictionary] = []
var fx: Array[Dictionary] = []
var obst: Array[Rect2] = []
var orb_nodes: Array[MeshInstance3D] = []
var barrier: Node3D
var void_mesh: MeshInstance3D
var void_z := 16.0
var void_hit := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var atk_cd := 0.0
var iframes := 0.0
var push := Vector3.ZERO
var shake := 0.0
var hurt := 0.0
var flash := 0.0
var ban_t := 0.0
var ban_s := ""
var orb_a := 0.0
var spawn_t := 1.0
var amb_z := -40.0
var pops := 0
var pulse := 0.0
var last_beat := -1
var _t := 0.0

func _ready() -> void:
	randomize()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if FileAccess.file_exists(SAVE):
		var f := FileAccess.open(SAVE, FileAccess.READ)
		if f:
			var d = f.get_var()
			if d is Dictionary:
				best_score = int(d.get("score", 0))
				best_time = float(d.get("time", 0.0))
	_setup()
	_hud()
	_new_run()

func _save(won: bool) -> void:
	best_score = maxi(best_score, score)
	if won and (best_time <= 0.0 or run_t < best_time):
		best_time = run_t
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_var({"score": best_score, "time": best_time})

func _umat(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not umat.has(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		umat[k] = m
	return umat[k]

func _pmat(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not pmat.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 2.5
		pmat[k] = m
	return pmat[k]

func _setup() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.33, 0.42)
	env.fog_enabled = true
	env.fog_density = 0.02
	env.glow_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	root = Node3D.new()
	add_child(root)
	player = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.5
	cs.shape = cap
	player.add_child(cs)
	head = Node3D.new()
	head.position = Vector3(0, 0.65, 0)
	player.add_child(head)
	cam = Camera3D.new()
	cam.fov = 90.0
	cam.far = 220.0
	head.add_child(cam)
	plight = OmniLight3D.new()
	plight.position = Vector3(0, 0.8, 0)
	plight.omni_range = 20.0
	player.add_child(plight)
	vm = MeshInstance3D.new()
	cam.add_child(vm)
	add_child(player)
	fx_mesh = BoxMesh.new()
	fx_mesh.size = Vector3(0.14, 0.14, 0.14)
	proj_mesh = SphereMesh.new()
	proj_mesh.radius = 0.2
	proj_mesh.height = 0.4

func _lbl(fs: int, parent: Node, center := false) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(900, 60)
	parent.add_child(l)
	return l

func _bar(y: float, h: float, parent: Node, pct := false) -> ProgressBar:
	var b := ProgressBar.new()
	b.position = Vector2(20, y)
	b.size = Vector2(240, h)
	b.show_percentage = pct
	parent.add_child(b)
	return b

func _hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	layer.add_child(overlay)
	hp_bar = _bar(16, 22, layer, true)
	mana_bar = _bar(44, 14, layer)
	stam_bar = _bar(64, 14, layer)
	stam_bar.max_value = MAX_STAM
	hud_l = _lbl(16, layer)
	hud_l.position = Vector2(20, 86)
	info_l = _lbl(14, layer)
	info_l.position = Vector2(20, 150)
	items_l = _lbl(15, layer)
	items_l.modulate = Color(1, 1, 1, 0.85)
	timer_l = _lbl(38, layer, true)
	banner = _lbl(28, layer, true)
	combo_l = _lbl(30, layer, true)
	center_l = _lbl(30, layer, true)

func _say(t: String, d := 2.5) -> void:
	ban_s = t
	ban_t = d

# ───────────────────────── ЗАБЕГ И УРОВЕНЬ ─────────────────────────

func _new_run() -> void:
	level = 1; score = 0; kills = 0; combo = 0; run_t = 0.0; potions = 1; wi = 0; iframes = 0.0
	S = {"dmg": 1.0, "rate": 1.0, "spd": 1.0, "big": 1.0, "pierce": 0, "bounce": 0, "homing": 0.0, "burn": false,
		"chill": false, "bomb": false, "pel": 0, "crit": 0.0, "steal": 0.0, "orbs": 0, "nova": false, "rage": false,
		"luck": 0.0, "regen": 1.0, "bonus": 0, "maxhp": MAX_HP, "maxmana": 100.0, "shmax": 0}
	hp = MAX_HP; mana = 100.0; stam = MAX_STAM
	items.clear()
	_build_level()
	_say("БЕГИ!", 2.0)

func _box(c: Vector3, sz: Vector3, col: Color, collide := true, glow := 0.0) -> Node3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = glow
	m.material_override = mat
	if not collide:
		m.position = c
		root.add_child(m)
		return m
	var b := StaticBody3D.new()
	b.position = c
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	b.add_child(cs)
	b.add_child(m)
	root.add_child(b)
	return b

func _pillar(x: float, z: float, sx: float, sz: float, col: Color) -> void:
	_box(Vector3(x, 1.6, z), Vector3(sx, 3.2, sz), col)
	obst.append(Rect2(x - sx * 0.5, z - sz * 0.5, sx, sz))

func _zmin() -> float:
	return (-LEN + 4.0) if level == LEVELS else (-LEN - 8.0)

func _build_level() -> void:
	for c in root.get_children():
		c.queue_free()
	enemies.clear(); projs.clear(); picks.clear(); pads.clear(); fx.clear(); obst.clear()
	barrier = null; void_mesh = null; pops = 0
	st = St.PLAY
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	lvl_t = 0.0; boss_up = false; boss_dead = false; spawn_t = 1.0; amb_z = -40.0
	void_z = 16.0; void_hit = 0.0; dash_t = 0.0; dash_cd = 0.0; atk_cd = 0.0; push = Vector3.ZERO
	shield = int(S.shmax)
	var h := fmod(float(level) * 0.17 + 0.02, 1.0)
	var wc := Color.from_hsv(h, 0.35, 0.5)
	var fc := Color.from_hsv(h, 0.4, 0.25)
	var lc := Color.from_hsv(h, 0.55, 1.0)
	env.background_color = Color.from_hsv(h, 0.6, 0.08)
	env.fog_light_color = env.background_color
	var zf := -LEN - 15.0
	var ln := ZB - zf
	var cz := (ZB + zf) * 0.5
	_box(Vector3(0, -0.25, cz), Vector3(HW * 2.0 + 2.0, 0.5, ln), fc)
	_box(Vector3(0, 4.3, cz), Vector3(HW * 2.0 + 2.0, 0.5, ln), fc.darkened(0.6), false)
	_box(Vector3(-HW - 0.5, 2.0, cz), Vector3(1, 4, ln), wc)
	_box(Vector3(HW + 0.5, 2.0, cz), Vector3(1, 4, ln), wc)
	_box(Vector3(0, 2.0, ZB), Vector3(HW * 2.0 + 2.0, 4, 1), wc)
	_box(Vector3(0, 2.0, zf), Vector3(HW * 2.0 + 2.0, 4, 1), wc)
	var i := 0
	while i < int(LEN) + 30:
		_box(Vector3(0, 0.02, -float(i)), Vector3(HW * 2.0, 0.03, 0.22), lc, false, 1.2)
		for sx in [-1.0, 1.0]:
			_box(Vector3(sx * (HW - 0.05), 2.4, -float(i) - 4.5), Vector3(0.12, 0.35, 3.0), lc, false, 1.6)
		i += 9
	var lz := 0.0
	while lz > zf:
		var l := OmniLight3D.new()
		l.position = Vector3(0, 3.2, lz)
		l.light_color = lc
		l.light_energy = 1.6
		l.omni_range = 34.0
		root.add_child(l)
		lz -= 60.0
	var gc := Color(0.2, 1.0, 0.6)
	_box(Vector3(-HW + 0.6, 2, -LEN), Vector3(1.2, 4, 1.2), gc, false, 1.6)
	_box(Vector3(HW - 0.6, 2, -LEN), Vector3(1.2, 4, 1.2), gc, false, 1.6)
	_box(Vector3(0, 3.6, -LEN), Vector3(HW * 2.0, 0.6, 1), gc, false, 1.6)
	_box(Vector3(0, 0.03, -LEN), Vector3(HW * 2.0, 0.04, 2), gc, false, 1.8)
	if level == LEVELS:
		barrier = _box(Vector3(0, 2, -LEN + 3.0), Vector3(HW * 2.0, 4, 1), Color(0.8, 0.1, 0.15), true, 1.2)
	var z := -16.0
	while z > -LEN + 58.0:
		match randi() % 4:
			0: _pillar(randf_range(-8.0, 8.0), z, 1.8, 1.8, wc)
			1:
				_pillar(-6.5, z, 1.6, 1.6, wc)
				_pillar(6.5, z, 1.6, 1.6, wc)
			2: _pillar(randf_range(-6.0, 6.0), z, 5.0, 1.2, wc)
		z -= randf_range(10.0, 16.0)
	for k in range(1, 6):
		var pz := -float(k) * 46.0 + randf_range(-8.0, 8.0)
		var px := randf_range(-7.0, 7.0)
		_box(Vector3(px, 0.06, pz), Vector3(2.4, 0.12, 3.0), Color(0.2, 0.55, 1.0), false, 1.4)
		pads.append({"pos": Vector3(px, 0, pz)})
	void_mesh = MeshInstance3D.new()
	var vb := BoxMesh.new()
	vb.size = Vector3(HW * 2.0 + 2.0, 5, 5)
	void_mesh.mesh = vb
	var am := StandardMaterial3D.new()
	am.albedo_color = Color(1.0, 0.1, 0.2, 0.6)
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.emission_enabled = true
	am.emission = Color(1.0, 0.1, 0.2)
	am.emission_energy_multiplier = 2.0
	void_mesh.material_override = am
	void_mesh.position = Vector3(0, 2.2, void_z)
	root.add_child(void_mesh)
	var al := OmniLight3D.new()
	al.light_color = Color(1.0, 0.15, 0.2)
	al.light_energy = 3.5
	al.omni_range = 24.0
	al.position = Vector3(0, 0, -4)
	void_mesh.add_child(al)
	player.position = Vector3(0, 1, 0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	_say("ЭТАП %d/%d — БЕГИ!" % [level, LEVELS], 2.5)

func _confine(p: Vector3, r: float) -> Vector3:
	var lim := HW - r - 0.3
	p.x = clampf(p.x, -lim, lim)
	p.z = maxf(p.z, _zmin() + r)
	for rc: Rect2 in obst:
		var g := rc.grow(r)
		if g.has_point(Vector2(p.x, p.z)):
			var dl := p.x - g.position.x
			var dr := g.end.x - p.x
			var du := p.z - g.position.y
			var dd := g.end.y - p.z
			var m := minf(minf(dl, dr), minf(du, dd))
			if m == dl: p.x = g.position.x
			elif m == dr: p.x = g.end.x
			elif m == du: p.z = g.position.y
			else: p.z = g.end.y
	return p

# ───────────────────────── СПРАЙТЫ И ВРАГИ ─────────────────────────

func _tex(kind: String, col: Color) -> Texture2D:
	var path := SPRITE_DIR + kind + ".png"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	if tex_cache.has(kind):
		return tex_cache[kind]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 16:
		for x in 16:
			var dx := (float(x) - 7.5) / 7.5
			var dy := (float(y) - 8.0) / 7.5
			var inside := false
			match kind:
				"bat": inside = dx * dx * 6.0 + dy * dy < 0.9 or (absf(dy + 0.2) < 0.45 * absf(dx) and absf(dx) < 1.0)
				"charger": inside = (absf(dx) < 0.9 and absf(dy) < 0.85) or (y < 3 and (x < 4 or x > 11))
				"shooter": inside = dx * dx * 1.4 + dy * dy < 1.0
				"caster": inside = absf(dx) + absf(dy) < 1.0
				"boss": inside = absf(dx) < 0.95 and absf(dy) < 0.95
				_: inside = dx * dx + dy * dy < 1.0
			if not inside:
				continue
			var c := col if (dx * dx + dy * dy) < 0.7 else col.darkened(0.4)
			if (x == 4 or x == 5 or x == 10 or x == 11) and (y == 5 or y == 6):
				c = Color.WHITE
			if (x == 5 or x == 10) and y == 6:
				c = Color.BLACK
			if kind == "grunt" and y == 11 and x > 5 and x < 10:
				c = Color(0.15, 0.0, 0.0)
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	tex_cache[kind] = t
	return t

func _pick_kind() -> String:
	var pool: Array[String] = ["grunt", "grunt", "bat", "bat", "shooter"]
	if level >= 2: pool.append_array(["charger", "caster"])
	if level >= 3: pool.append_array(["charger", "shooter", "caster"])
	return pool[randi() % pool.size()]

func _base_hp(kind: String) -> int:
	var h := 4
	match kind:
		"bat": h = 2
		"shooter": h = 5
		"caster": h = 6
		"charger": h = 8
	return h + (level - 1) * 2

func _spawn_pos() -> Vector3:
	var pp := player.global_position
	for t in range(12):
		var r := randf()
		var p := Vector3.ZERO
		if r < 0.6: p = Vector3(randf_range(-HW + 2.0, HW - 2.0), 1.0, pp.z - randf_range(20.0, 34.0))
		elif r < 0.85: p = Vector3((1.0 if randf() < 0.5 else -1.0) * (HW - 2.0), 1.0, pp.z + randf_range(-12.0, 6.0))
		else: p = Vector3(randf_range(-HW + 2.0, HW - 2.0), 1.0, pp.z + randf_range(8.0, 18.0))
		if p.z > void_z - 4.0 or p.z < _zmin() or Vector2(p.x - pp.x, p.z - pp.z).length() < 8.0:
			continue
		var ok := true
		for rc: Rect2 in obst:
			if rc.grow(1.2).has_point(Vector2(p.x, p.z)):
				ok = false
				break
		if ok:
			return p
	return Vector3(randf_range(-6.0, 6.0), 1.0, maxf(pp.z - 26.0, _zmin() + 1.0))

func _director(delta: float) -> void:
	var pz := player.global_position.z
	var prog := clampf(-pz / LEN, 0.0, 1.0)
	var bphase := boss_up and not boss_dead
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = maxf(0.28, 0.85 - 0.1 * float(level - 1) - 0.3 * prog) * (2.5 if bphase else 1.0)
		if enemies.size() < 22 + level * 3:
			var k := _pick_kind()
			_spawn_enemy(_spawn_pos(), k, _base_hp(k) + int(prog * 3.0), false)
	if pz < amb_z and not bphase and pz > -LEN + 60.0:
		amb_z -= 70.0
		_say("ЗАСАДА!", 1.5)
		shake = maxf(shake, 0.5)
		var n := 6 + level * 2
		for k in range(n):
			var a := TAU * float(k) / float(n)
			var p := Vector3(player.global_position.x + cos(a) * 13.0, 1.0, pz + sin(a) * 13.0)
			if p.z < void_z - 3.0:
				var kind := _pick_kind()
				_spawn_enemy(p, kind, _base_hp(kind), false)
	if level == LEVELS and not boss_up and pz < -LEN + 58.0:
		boss_up = true
		_spawn_enemy(Vector3(0, 1, -LEN + 14.0), "boss", 130, true)
		_say("БОСС! УБЕЙ ЕГО — БАРЬЕР ПАДЁТ", 3.5)
		shake = 0.8

func _spawn_enemy(pos: Vector3, kind: String, hpv: int, boss: bool) -> void:
	var col := Color(0.95, 0.3, 0.25)
	var sz := 1.8
	var by := 0.9
	match kind:
		"boss":
			col = Color(1.0, 0.2, 0.42)
			sz = 3.6
			by = 1.8
		"bat":
			col = Color(0.5, 0.5, 0.9)
			sz = 1.2
			by = 1.6
		"charger": col = Color(1.0, 0.55, 0.15)
		"shooter": col = Color(0.85, 0.35, 0.98)
		"caster": col = Color(0.3, 0.9, 0.7)
	var sp := Sprite3D.new()
	sp.texture = _tex(kind, col)
	sp.pixel_size = sz / float(sp.texture.get_width())
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	pos = _confine(pos, 0.5)
	sp.position = Vector3(pos.x, by, pos.z)
	sp.scale = Vector3.ONE * 0.05
	root.add_child(sp)
	enemies.append({"n": sp, "col": col, "hp": hpv, "mhp": hpv, "kind": kind, "boss": boss, "vel": Vector3.ZERO,
		"cd": 0.8, "sp": 0.5, "burn": 0.0, "btick": 0.0, "slow": 0.0, "state": "idle", "tt": 0.0, "dirv": Vector3.ZERO,
		"hit": false, "atk": 0, "ph": randf() * 6.0, "ocd": 0.0, "y": by, "fl": 0.0})

func _hit(e: Dictionary, base: float, dir: Vector3, knock: float) -> void:
	if float(e["sp"]) > 0.0:
		return
	var dmg := base
	var crit := randf() < float(S.crit)
	if crit: dmg *= 3.0
	if S.rage: dmg *= 1.0 + (1.0 - float(hp) / float(S.maxhp)) * 0.8
	var fin := maxi(1, int(round(dmg)))
	e["hp"] = int(e["hp"]) - fin
	e["vel"] = Vector3(dir.x, 0, dir.z).normalized() * (knock * (0.15 if e["boss"] else 1.0))
	e["fl"] = 0.08
	if S.burn: e["burn"] = 3.0
	if S.chill: e["slow"] = 2.5
	var n: Node3D = e["n"]
	if crit or fin >= 4:
		_popup(n.global_position + Vector3(0, 1.6, 0), str(fin) + ("!" if crit else ""), Color(1, 0.8, 0.2) if crit else Color.WHITE)
	_burst(n.global_position, e["col"], 3)

func _kill(i: int) -> void:
	var e: Dictionary = enemies[i]
	var n: Sprite3D = e["n"]
	var pos := n.global_position
	var boss: bool = e["boss"]
	combo += 1
	combo_t = 3.0
	score += int(float((500 if boss else 30) + level * 5) * (1.0 + minf(float(combo), 30.0) * 0.1))
	kills += 1
	void_z = minf(void_z + 0.5 + minf(float(combo), 20.0) * 0.05 + (6.0 if boss else 0.0), player.global_position.z + 45.0)
	_burst(pos, e["col"], 20 if boss else 10, 6.0)
	shake = maxf(shake, 0.5 if boss else 0.1)
	if randf() < float(S.steal) + 0.07 + float(S.luck) * 0.5: _drop("heart", pos)
	elif randf() < 0.12 + float(S.luck): _drop("mana", pos)
	elif randf() < 0.02 + float(S.luck) * 0.3: _drop("potion", pos)
	n.queue_free()
	enemies.remove_at(i)
	if boss:
		boss_dead = true
		if is_instance_valid(barrier): barrier.queue_free()
		barrier = null
		for o: Dictionary in enemies: o["hp"] = 0
		for p: Dictionary in projs:
			if not p["fp"]: p["life"] = 0.0
		shake = 1.0
		_say("БАРЬЕР ПАЛ — БЕГИ К ФИНИШУ!", 4.0)

func _lose_hp(a: int) -> void:
	hp = maxi(0, hp - a)
	hurt = 0.6
	shake = maxf(shake, 0.4)
	if hp <= 0 and st == St.PLAY:
		st = St.OVER
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_save(false)

func _damage(a: int, kb := Vector3.ZERO) -> void:
	if st != St.PLAY or iframes > 0.0 or dash_t > 0.0:
		return
	combo = 0
	combo_t = 0.0
	iframes = 0.6
	if shield > 0:
		shield -= 1
		shield_t = 12.0
		_burst(player.global_position, Color(0.4, 0.9, 1.0), 14, 5.0)
		return
	push += kb
	_lose_hp(a)

func _ai(e: Dictionary, n: Sprite3D, dir: Vector3, dist: float, delta: float, sl: float) -> void:
	e["cd"] = maxf(0.0, float(e["cd"]) - delta)
	var pp := player.global_position
	match str(e["kind"]):
		"grunt":
			if dist > 1.3: n.global_position += dir * 7.5 * sl * delta
			elif float(e["cd"]) <= 0.0:
				e["cd"] = 0.7
				_damage(1, dir * 5.0)
		"bat":
			n.global_position += dir.rotated(Vector3.UP, sin(_t * 5.0 + float(e["ph"])) * 0.9) * 10.0 * sl * delta
			if dist < 1.3 and float(e["cd"]) <= 0.0:
				e["cd"] = 0.6
				_damage(1, dir * 4.0)
		"shooter":
			if dist > 13.0: n.global_position += dir * 6.0 * sl * delta
			elif dist < 7.0: n.global_position -= dir * 5.0 * sl * delta
			if float(e["cd"]) <= 0.0:
				e["cd"] = 1.1
				var aim := (pp + player.velocity * 0.18 - n.global_position).rotated(Vector3.UP, randf_range(-0.06, 0.06))
				_proj(n.global_position + dir * 0.7, aim, 17.0, false, 1.0, Color(1.0, 0.25, 0.75))
		"caster":
			var sg := 1.0 if int(float(e["ph"])) % 2 == 0 else -1.0
			n.global_position += dir.rotated(Vector3.UP, 1.5708) * 4.0 * sg * sl * delta
			if dist < 7.0: n.global_position -= dir * 4.0 * sl * delta
			elif dist > 14.0: n.global_position += dir * 5.0 * sl * delta
			if float(e["cd"]) <= 0.0:
				e["cd"] = 1.7
				for a in [-0.32, 0.0, 0.32]:
					_proj(n.global_position + dir * 0.7, dir.rotated(Vector3.UP, a), 12.0, false, 1.0, Color(0.3, 1.0, 0.8))
		"charger": _charge(e, n, dir, dist, delta, sl, 5.5, 2)
		"boss": _boss(e, n, dir, dist, delta, sl)

func _charge(e: Dictionary, n: Sprite3D, dir: Vector3, dist: float, delta: float, sl: float, walk: float, dmg: int) -> void:
	var s: String = e["state"]
	if s == "idle":
		if dist > 2.0: n.global_position += dir * walk * sl * delta
		if float(e["cd"]) <= 0.0 and dist < 14.0:
			e["state"] = "windup"
			e["tt"] = 0.45
	elif s == "windup":
		e["tt"] = float(e["tt"]) - delta
		if float(e["tt"]) <= 0.0:
			e["state"] = "charge"
			e["tt"] = 0.45
			e["dirv"] = dir
			e["hit"] = false
	else:
		e["tt"] = float(e["tt"]) - delta
		n.global_position += (e["dirv"] as Vector3) * 24.0 * delta
		if not e["hit"] and dist < 1.8:
			e["hit"] = true
			_damage(dmg, (e["dirv"] as Vector3) * 8.0)
		if float(e["tt"]) <= 0.0:
			e["state"] = "idle"
			e["cd"] = 1.0

func _boss(e: Dictionary, n: Sprite3D, dir: Vector3, dist: float, delta: float, sl: float) -> void:
	var r := float(e["hp"]) / float(e["mhp"])
	var ph := 0 if r > 0.66 else (1 if r > 0.33 else 2)
	if str(e["state"]) != "idle":
		_charge(e, n, dir, dist, delta, sl, 0.0, 3)
		return
	n.global_position.x += cos(_t * 0.8) * 3.5 * delta
	if dist > 14.0: n.global_position += dir * 4.0 * sl * delta
	elif dist < 7.0: n.global_position -= dir * 3.0 * sl * delta
	if float(e["cd"]) > 0.0:
		return
	e["cd"] = [1.3, 1.05, 0.8][ph]
	var atk: int = int(e["atk"])
	e["atk"] = atk + 1
	var o := n.global_position
	var aim := player.global_position - o
	var pat := atk % 4
	if pat == 2 and enemies.size() >= 24: pat = 0
	match pat:
		0:
			var c := 5 + ph * 2
			for k in range(c):
				_proj(o + dir, aim.rotated(Vector3.UP, (float(k) - float(c - 1) * 0.5) * 0.2), 15.0, false, 1.0, Color(1.0, 0.25, 0.4))
		1:
			var c2 := 14 + ph * 4
			for k in range(c2):
				var a := TAU * float(k) / float(c2) + _t
				_proj(o, Vector3(cos(a), 0, sin(a)), 10.0, false, 1.0, Color(1.0, 0.5, 0.2))
		2:
			_spawn_enemy(o + Vector3(3, 0, 0), "grunt", 4 + level * 2, false)
			_spawn_enemy(o + Vector3(-3, 0, 0), "bat", 3 + level, false)
			_spawn_enemy(o + Vector3(0, 0, 3), "bat", 3 + level, false)
		3:
			e["state"] = "windup"
			e["tt"] = 0.55

func _update_enemies(delta: float) -> void:
	var pz := player.global_position.z
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var n: Sprite3D = e["n"]
		if not is_instance_valid(n):
			enemies.remove_at(i)
			continue
		if not e["boss"] and (n.global_position.z > void_z - 1.0 or n.global_position.z > pz + 70.0):
			_burst(n.global_position, Color(1.0, 0.2, 0.3), 4, 3.0)
			n.queue_free()
			enemies.remove_at(i)
			continue
		if float(e["burn"]) > 0.0:
			e["burn"] = float(e["burn"]) - delta
			e["btick"] = float(e["btick"]) - delta
			if float(e["btick"]) <= 0.0:
				e["btick"] = 0.5
				e["hp"] = int(e["hp"]) - 1
				_burst(n.global_position, Color(1.0, 0.5, 0.1), 2, 2.0)
		e["slow"] = maxf(0.0, float(e["slow"]) - delta)
		e["ocd"] = maxf(0.0, float(e["ocd"]) - delta)
		e["fl"] = maxf(0.0, float(e["fl"]) - delta)
		if int(e["hp"]) <= 0:
			_kill(i)
			continue
		if float(e["sp"]) > 0.0:
			e["sp"] = float(e["sp"]) - delta
			n.scale = Vector3.ONE * maxf(0.05, 1.0 - clampf(float(e["sp"]) / 0.5, 0.0, 1.0))
			continue
		n.scale = Vector3.ONE
		n.global_position += (e["vel"] as Vector3) * delta
		e["vel"] = (e["vel"] as Vector3).move_toward(Vector3.ZERO, 22.0 * delta)
		var to_p := player.global_position - n.global_position
		to_p.y = 0.0
		var dist := to_p.length()
		var dir := to_p.normalized() if dist > 0.01 else Vector3.FORWARD
		var sl := 0.5 if float(e["slow"]) > 0.0 else 1.0
		_ai(e, n, dir, dist, delta, sl)
		var cp := _confine(n.global_position, 0.5)
		var by: float = float(e["y"])
		if str(e["kind"]) == "bat": by += sin(_t * 5.0 + float(e["ph"])) * 0.25
		n.global_position = Vector3(cp.x, by, cp.z)
		if float(e["fl"]) > 0.0: n.modulate = Color(3, 3, 3)
		elif str(e["state"]) == "windup": n.modulate = Color(2, 2, 0.5) if int(_t * 18.0) % 2 == 0 else Color.WHITE
		elif float(e["slow"]) > 0.0: n.modulate = Color(0.6, 0.8, 1.6)
		elif float(e["burn"]) > 0.0: n.modulate = Color(1.6, 0.9, 0.6)
		else: n.modulate = Color.WHITE

# ───────────────────────── ДРОП И ПРЕДМЕТЫ ─────────────────────────

func _drop(kind: String, pos: Vector3) -> void:
	var p := _confine(Vector3(pos.x, 0.7, pos.z), 0.6)
	var col := Color(0.25, 0.75, 1.0)
	if kind == "heart": col = Color(1.0, 0.2, 0.3)
	elif kind == "potion": col = Color(0.25, 0.95, 0.45)
	var m := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.32
	sp.height = 0.64
	m.mesh = sp
	m.material_override = _pmat(col)
	m.position = Vector3(p.x, 0.7, p.z)
	root.add_child(m)
	picks.append({"n": m, "kind": kind})

func _update_picks(delta: float) -> void:
	var pp := player.global_position
	for i in range(picks.size() - 1, -1, -1):
		var pk: Dictionary = picks[i]
		var n: MeshInstance3D = pk["n"]
		if not is_instance_valid(n) or n.global_position.z > void_z:
			if is_instance_valid(n): n.queue_free()
			picks.remove_at(i)
			continue
		n.rotate_y(0.05)
		var kind: String = pk["kind"]
		if kind == "heart" and hp >= int(S.maxhp):
			continue
		var d := pp.distance_to(n.global_position)
		if d < 8.0:
			n.global_position = n.global_position.move_toward(pp, 22.0 * delta)
			d = pp.distance_to(n.global_position)
		if d > 1.7:
			continue
		match kind:
			"heart": hp = mini(int(S.maxhp), hp + 2)
			"potion": potions += 1
			_:
				mana = minf(float(S.maxmana), mana + 35.0)
				stam = minf(MAX_STAM, stam + 35.0)
		n.queue_free()
		picks.remove_at(i)

func _apply_item(id: String) -> void:
	items.append(id)
	match id:
		"horn": S.dmg += 0.25
		"coffee": S.spd += 0.15
		"metronome": S.rate += 0.25
		"mushroom":
			S.maxhp += 2
			hp = mini(int(S.maxhp), hp + 2)
		"needle": S.pierce += 1
		"rubber": S.bounce += 2
		"lens": S.homing += 4.0
		"fire": S.burn = true
		"ice": S.chill = true
		"bomb": S.bomb = true
		"triple": S.pel += 2
		"fang": S.steal += 0.12
		"orbs": S.orbs += 1
		"thunder": S.nova = true
		"eye": S.crit += 0.15
		"giant":
			S.big += 0.6
			S.dmg += 0.1
		"chalice":
			S.maxmana += 50.0
			mana += 50.0
			S.regen += 0.25
		"shield":
			S.shmax += 1
			shield = int(S.shmax)
		"rage": S.rage = true
		"clover": S.luck += 0.1

func _finish_level() -> void:
	score += 500 + maxi(0, 90 - int(lvl_t)) * 20
	hp = mini(int(S.maxhp), hp + 3)
	var pool: Array[String] = []
	for id: String in ITEMS.keys():
		if not items.has(id):
			pool.append(id)
	pool.shuffle()
	choices.clear()
	for k in range(mini(3, pool.size())):
		choices.append(pool[k])
	if choices.is_empty():
		level += 1
		_build_level()
		return
	st = St.PICK
	pick_t = 8.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _choose(idx: int) -> void:
	if idx < 0 or idx >= choices.size():
		return
	var id := choices[idx]
	_apply_item(id)
	level += 1
	_build_level()
	_say("%s — %s" % [ITEMS[id][0], ITEMS[id][1]], 3.5)
	flash = 0.6

# ───────────────────────── ЭФФЕКТЫ ─────────────────────────

func _burst(pos: Vector3, col: Color, n: int, spd := 4.0) -> void:
	if fx.size() > 220:
		return
	var mat := _umat(col)
	for i in range(n):
		var m := MeshInstance3D.new()
		m.mesh = fx_mesh
		m.material_override = mat
		m.position = pos
		root.add_child(m)
		fx.append({"n": m, "life": 0.5, "vel": Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * spd})

func _update_fx(delta: float) -> void:
	for i in range(fx.size() - 1, -1, -1):
		var f: Dictionary = fx[i]
		var n: MeshInstance3D = f["n"]
		if not is_instance_valid(n):
			fx.remove_at(i)
			continue
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0:
			n.queue_free()
			fx.remove_at(i)
			continue
		var v: Vector3 = f["vel"]
		v.y -= 9.0 * delta
		f["vel"] = v
		n.position += v * delta
		n.scale = Vector3.ONE * (float(f["life"]) / 0.5)

func _popup(pos: Vector3, text: String, col: Color) -> void:
	if pops > 10:
		return
	pops += 1
	var l := Label3D.new()
	l.text = text
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.pixel_size = 0.01
	l.no_depth_test = true
	l.outline_size = 10
	l.position = pos
	root.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y + 1.2, 0.5)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(_pop_done.bind(l))

func _pop_done(l: Label3D) -> void:
	pops = maxi(0, pops - 1)
	if is_instance_valid(l):
		l.queue_free()

func _nova(pos: Vector3, rad: float, dmg: float) -> void:
	_burst(pos, Color(1.0, 0.6, 0.2), 16, 7.0)
	shake = maxf(shake, 0.25)
	for e: Dictionary in enemies:
		var n: Node3D = e["n"]
		if is_instance_valid(n) and (n.global_position - pos).length() < rad:
			_hit(e, dmg, n.global_position - pos, 9.0)

# ───────────────────────── СНАРЯДЫ ─────────────────────────

func _proj(pos: Vector3, dir: Vector3, spd: float, fp: bool, dmg: float, col: Color, big := 1.0) -> void:
	var m := MeshInstance3D.new()
	m.mesh = proj_mesh
	m.scale = Vector3.ONE * big
	m.material_override = _pmat(col)
	m.position = pos
	root.add_child(m)
	projs.append({"n": m, "vel": dir.normalized() * spd, "fp": fp, "dmg": dmg, "life": 3.0, "big": big, "hits": [],
		"pierce": int(S.pierce) if fp else 0, "bounce": int(S.bounce) if fp else 0,
		"homing": float(S.homing) if fp else 0.0, "bomb": bool(S.bomb) and fp})

func _update_projs(delta: float) -> void:
	var xl := HW - 0.3
	for i in range(projs.size() - 1, -1, -1):
		var p: Dictionary = projs[i]
		var n: MeshInstance3D = p["n"]
		if not is_instance_valid(n):
			projs.remove_at(i)
			continue
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			n.queue_free()
			projs.remove_at(i)
			continue
		var fp: bool = p["fp"]
		var vel: Vector3 = p["vel"]
		if fp and float(p["homing"]) > 0.0:
			var best: Node3D = null
			var bd := 16.0
			for e: Dictionary in enemies:
				var en: Node3D = e["n"]
				if is_instance_valid(en) and float(e["sp"]) <= 0.0:
					var dd := n.global_position.distance_to(en.global_position)
					if dd < bd:
						bd = dd
						best = en
			if best:
				vel = vel.lerp((best.global_position - n.global_position).normalized() * vel.length(), clampf(float(p["homing"]) * delta, 0.0, 1.0))
				p["vel"] = vel
		n.global_position += vel * delta
		var pos := n.global_position
		var dead := false
		if absf(pos.x) > xl:
			if int(p["bounce"]) > 0:
				p["bounce"] = int(p["bounce"]) - 1
				vel.x = -vel.x
				p["vel"] = vel
				n.position.x = clampf(pos.x, -xl, xl)
			else:
				dead = true
		if pos.z < _zmin() - 1.0 or pos.z > void_z or pos.y < 0.1 or pos.y > 4.0:
			dead = true
		if not dead:
			for rc: Rect2 in obst:
				if rc.has_point(Vector2(pos.x, pos.z)):
					dead = true
					break
		if dead:
			_burst(pos, Color.WHITE, 2, 2.0)
			if p["bomb"]: _nova(pos, 3.2, float(p["dmg"]) * 0.7)
			n.queue_free()
			projs.remove_at(i)
			continue
		if fp:
			var consumed := false
			for e: Dictionary in enemies:
				var en2: Node3D = e["n"]
				if not is_instance_valid(en2) or float(e["sp"]) > 0.0:
					continue
				var eid := en2.get_instance_id()
				if (p["hits"] as Array).has(eid):
					continue
				if pos.distance_to(en2.global_position) < 1.0 + 0.2 * float(p["big"]) + (0.8 if e["boss"] else 0.0):
					_hit(e, float(p["dmg"]), vel, 6.5)
					if p["bomb"]: _nova(pos, 3.2, float(p["dmg"]) * 0.7)
					(p["hits"] as Array).append(eid)
					if int(p["pierce"]) > 0: p["pierce"] = int(p["pierce"]) - 1
					else: consumed = true
					break
			if consumed:
				n.queue_free()
				projs.remove_at(i)
		elif pos.distance_to(player.global_position) < 1.05:
			_damage(int(p["dmg"]))
			n.queue_free()
			projs.remove_at(i)

# ───────────────────────── ИГРОК ─────────────────────────

func _tempo() -> float:
	return minf(float(combo) * 0.012, 0.3)

func _on_beat() -> bool:
	var bl := 60.0 / BPM
	var tb := fmod(_t, bl)
	return tb < 0.07 or tb > bl - 0.07

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel"):
		if st == St.PLAY:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k: int = ev.keycode
		if k == KEY_R:
			_new_run()
			return
		var num := -1
		if k >= KEY_1 and k <= KEY_3: num = k - KEY_1
		elif k >= KEY_KP_1 and k <= KEY_KP_3: num = k - KEY_KP_1
		if st == St.PICK:
			_choose(num)
			return
		if st == St.PLAY:
			if num >= 0: wi = num
			elif k == KEY_H or k == KEY_Q: _potion()
			elif k == KEY_E: _attack()
			elif k == KEY_SHIFT: _dash()
	if st != St.PLAY:
		return
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-ev.relative.x * SENS)
		head.rotate_x(-ev.relative.y * SENS)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-75), deg_to_rad(75))
	if ev is InputEventMouseButton and ev.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		match ev.button_index:
			MOUSE_BUTTON_LEFT: _attack()
			MOUSE_BUTTON_RIGHT: _dash()
			MOUSE_BUTTON_WHEEL_UP: wi = (wi + 2) % 3
			MOUSE_BUTTON_WHEEL_DOWN: wi = (wi + 1) % 3

func _potion() -> void:
	if potions <= 0 or hp >= int(S.maxhp):
		return
	potions -= 1
	hp = mini(int(S.maxhp), hp + 4)
	_burst(player.global_position, Color(0.3, 1.0, 0.5), 10, 3.0)

func _dash() -> void:
	if dash_cd > 0.0 or dash_t > 0.0 or stam < DASH_COST:
		return
	stam -= DASH_COST
	dash_t = DASH_TIME
	dash_cd = DASH_CD
	if S.nova:
		_nova(player.global_position, 4.5, 4.0 * float(S.dmg))

func _attack() -> void:
	if atk_cd > 0.0:
		return
	var w: Dictionary = W[wi]
	var look: Vector3 = -cam.global_transform.basis.z
	var rate: float = float(S.rate) * (1.0 + _tempo())
	var base: float = (float(w["dmg"]) + float(S.bonus)) * float(S.dmg) * (1.25 if _on_beat() else 1.0)
	if int(w["t"]) == 0:
		atk_cd = float(w["cd"]) / rate
		vm_kick = 1.0
		var reach: float = float(w["rng"])
		var flat := Vector3(look.x, 0, look.z).normalized()
		_burst(player.global_position + flat * 2.2 + Vector3(0, 0.6, 0), w["c"], 5, 3.0)
		for e: Dictionary in enemies:
			var n: Node3D = e["n"]
			if not is_instance_valid(n):
				continue
			var to_e := n.global_position - player.global_position
			to_e.y = 0.0
			if to_e.length() <= reach and to_e.normalized().dot(flat) >= 0.2:
				_hit(e, base, flat, float(w["push"]))
		for p: Dictionary in projs:
			if p["fp"]:
				continue
			var pn: MeshInstance3D = p["n"]
			if not is_instance_valid(pn):
				continue
			var tp := pn.global_position - player.global_position
			tp.y = 0.0
			if tp.length() <= reach + 0.8 and tp.normalized().dot(flat) > 0.0:
				p["fp"] = true
				p["vel"] = flat * 30.0
				p["dmg"] = 3.0 * float(S.dmg)
				p["life"] = 2.0
				pn.material_override = _pmat(Color(0.9, 1.0, 1.0))
				_popup(pn.global_position, "ПАРИРОВАНО", Color(0.6, 1.0, 1.0))
		return
	var cost: float = float(w["mana"])
	if mana < cost:
		return
	mana -= cost
	atk_cd = float(w["cd"]) / rate
	vm_kick = 0.6
	var dir := look.normalized()
	var pel: int = int(w["pel"]) + int(S.pel)
	var spr: float = float(w["spr"])
	if spr == 0.0 and pel > 1:
		spr = 6.0 * float(pel - 1)
	for i in range(pel):
		var d := dir
		if pel > 1 and spr > 0.0:
			d = d.rotated(Vector3.UP, deg_to_rad(((float(i) / float(pel - 1)) * 2.0 - 1.0) * spr * 0.5))
		_proj(cam.global_position + dir * 0.7, d, float(w["spd"]), true, base, w["c"], float(S.big))

func _viewmodel(delta: float, walk: float) -> void:
	if wi != vm_id:
		vm_id = wi
		var bm := BoxMesh.new()
		bm.size = [Vector3(0.06, 0.06, 0.95), Vector3(0.09, 0.09, 0.7), Vector3(0.22, 0.14, 0.5)][wi]
		vm.mesh = bm
		vm.material_override = _pmat(W[wi]["c"])
	vm_kick = maxf(0.0, vm_kick - delta * 3.0)
	vm.position = Vector3(0.42, -0.38 + sin(_t * 14.0) * 0.02 * walk, -0.8 + vm_kick * 0.4)
	vm.rotation = Vector3(vm_kick * 0.8, 0, -0.1 + (vm_kick * 1.2 if wi == 0 else 0.0))

func _update_orbs(delta: float) -> void:
	while orb_nodes.size() < int(S.orbs):
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.56
		m.mesh = sm
		m.material_override = _pmat(Color(0.4, 0.9, 1.0))
		add_child(m)
		orb_nodes.append(m)
	while orb_nodes.size() > int(S.orbs):
		orb_nodes.pop_back().queue_free()
	orb_a += delta * 4.0
	for i in range(orb_nodes.size()):
		var a := orb_a + TAU * float(i) / float(orb_nodes.size())
		var o := orb_nodes[i]
		o.global_position = player.global_position + Vector3(cos(a) * 2.2, 0.1, sin(a) * 2.2)
		for e: Dictionary in enemies:
			var n: Node3D = e["n"]
			if is_instance_valid(n) and float(e["ocd"]) <= 0.0 and o.global_position.distance_to(n.global_position) < 1.4:
				e["ocd"] = 0.35
				_hit(e, 2.0 * float(S.dmg), n.global_position - player.global_position, 5.0)

func _update_void(delta: float) -> void:
	var pz := player.global_position.z
	var gap := void_z - pz
	var sp := 5.5 + float(level) * 0.8 + minf(lvl_t * 0.03, 3.0)
	if gap > 24.0: sp += (gap - 24.0) * 0.45
	if boss_up and not boss_dead: sp *= 0.5
	void_z = minf(void_z - sp * delta, pz + 45.0)
	if is_instance_valid(void_mesh):
		void_mesh.position = Vector3(0, 2.2, void_z)
		void_mesh.scale = Vector3(1.0, 1.0 + pulse * 0.15, 1.0 + pulse * 0.4)
	void_hit = maxf(0.0, void_hit - delta)
	if void_z - pz < 0.8 and void_hit <= 0.0:
		void_hit = 0.35
		push = Vector3(0, 0, -14.0)
		_lose_hp(1)

func _physics_process(delta: float) -> void:
	_t += delta
	ban_t = maxf(0.0, ban_t - delta)
	hurt = maxf(0.0, hurt - delta * 1.5)
	flash = maxf(0.0, flash - delta * 1.5)
	shake = maxf(0.0, shake - delta * 1.8)
	pulse = maxf(0.0, pulse - delta * 5.0)
	var b := int(_t / (60.0 / BPM))
	if b != last_beat:
		last_beat = b
		pulse = 1.0 if b % 4 == 0 else 0.6
	plight.light_energy = 1.6 + pulse * 1.6
	cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.25
	cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.25
	_update_fx(delta)
	if st == St.PICK:
		pick_t -= delta
		if pick_t <= 0.0:
			_choose(randi() % choices.size())
	if st != St.PLAY:
		_update_hud()
		return
	run_t += delta
	lvl_t += delta
	combo_t -= delta
	if combo_t <= 0.0: combo = 0
	if shield < int(S.shmax):
		shield_t -= delta
		if shield_t <= 0.0:
			shield += 1
			shield_t = 12.0
	mana = minf(float(S.maxmana), mana + 30.0 * float(S.regen) * delta)
	stam = minf(MAX_STAM, stam + 38.0 * float(S.regen) * delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	atk_cd = maxf(0.0, atk_cd - delta)
	iframes = maxf(0.0, iframes - delta)
	var mi := Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	var fwd: Vector3 = -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right: Vector3 = player.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var wish: Vector3 = fwd * (-mi.y) + right * mi.x
	if wish.length() > 1.0: wish = wish.normalized()
	var spd: float = MOVE_SPEED * float(S.spd) * (1.0 + _tempo() * 0.5)
	if dash_t > 0.0:
		dash_t = maxf(0.0, dash_t - delta)
		spd = DASH_SPEED
		if wish.length_squared() < 0.01: wish = fwd
	cam.fov = lerpf(cam.fov, 90.0 + (14.0 if dash_t > 0.0 else 0.0) + player.velocity.length() * 0.2 + pulse * 2.5, delta * 12.0)
	push = push.move_toward(Vector3.ZERO, 26.0 * delta)
	player.velocity = wish * spd + push
	player.move_and_slide()
	player.position.y = 1.0
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_attack()
	_viewmodel(delta, wish.length())
	var pp := player.global_position
	for bp: Dictionary in pads:
		var bpos: Vector3 = bp["pos"]
		if absf(pp.x - bpos.x) < 1.3 and absf(pp.z - bpos.z) < 1.6:
			push = Vector3(0, 0, -20.0)
	_director(delta)
	_update_picks(delta)
	_update_projs(delta)
	_update_enemies(delta)
	_update_orbs(delta)
	_update_void(delta)
	if st == St.PLAY and player.global_position.z < -LEN:
		if level < LEVELS:
			_finish_level()
		elif boss_dead:
			score += 3000 + maxi(0, 300 - int(run_t)) * 20
			st = St.WIN
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_save(true)
	_update_hud()

# ───────────────────────── HUD ─────────────────────────

func _fmt(t: float) -> String:
	return "%02d:%02d.%02d" % [int(t / 60.0), int(t) % 60, int((t - floorf(t)) * 100.0)]

func _update_hud() -> void:
	var vp := get_viewport().get_visible_rect().size
	var cx := vp.x * 0.5 - 450.0
	hp_bar.max_value = int(S.maxhp)
	hp_bar.value = hp
	mana_bar.max_value = float(S.maxmana)
	mana_bar.value = mana
	stam_bar.value = stam
	timer_l.position = Vector2(cx, 6)
	timer_l.text = "%s   ЭТАП %d/%d" % [_fmt(run_t), level, LEVELS]
	banner.position = Vector2(cx, 110)
	banner.text = ban_s
	banner.visible = ban_t > 0.0
	combo_l.position = Vector2(cx, vp.y - 120.0)
	combo_l.text = "x%d КОМБО   ТЕМП +%d%%" % [combo, int(_tempo() * 100.0)] if (combo >= 3 and st == St.PLAY) else ""
	center_l.position = Vector2(cx, vp.y * 0.28)
	var names: Array[String] = []
	for id: String in items:
		names.append(String(ITEMS[id][0]))
	items_l.text = "\n".join(names)
	items_l.position = Vector2(20, vp.y - 40.0 - 22.0 * float(names.size()))
	match st:
		St.OVER:
			center_l.text = "ПОЙМАЛА ПУСТОТА\nЭтап %d | %s | Счёт %d | Убито %d\nРекорд %d\nR — заново" % [level, _fmt(run_t), score, kills, best_score]
		St.WIN:
			center_l.text = "ПРОБЕЖКА ЗАВЕРШЕНА!\n%s | Счёт %d | Убито %d | Предметов %d\nЛучшее время %s | Рекорд %d\nR — ещё раз" % [_fmt(run_t), score, kills, items.size(), _fmt(best_time), best_score]
		St.PICK:
			var t := "ЭТАП %d ПРОЙДЕН — ВЫБЕРИ (%d с)" % [level, int(pick_t) + 1]
			for k in range(choices.size()):
				t += "\n[%d] %s — %s" % [k + 1, ITEMS[choices[k]][0], ITEMS[choices[k]][1]]
			center_l.text = t
		_:
			center_l.text = ""
	if st == St.PLAY:
		hud_l.text = "Счёт %d | HP %d/%d | Мана %d | Стамина %d\nЗелья [H] %d | Щит %d | Оружие: %s\nПустота: %d м | Убито: %d" % [
			score, hp, int(S.maxhp), int(mana), int(stam), potions, shield, W[wi]["n"], int(void_z - player.global_position.z), kills]
		info_l.text = "ЛКМ — огонь (клинок отбивает снаряды) | 1-3 / колесо — оружие | Shift / ПКМ — рывок | H — зелье | R — рестарт"
	else:
		hud_l.text = ""
		info_l.text = ""
	overlay.queue_redraw()

func _draw_overlay() -> void:
	var s := overlay.size
	var c := s * 0.5
	var wc := Color(1, 1, 1, 0.85)
	overlay.draw_line(c + Vector2(-9, 0), c + Vector2(-3, 0), wc, 2.0)
	overlay.draw_line(c + Vector2(9, 0), c + Vector2(3, 0), wc, 2.0)
	overlay.draw_line(c + Vector2(0, -9), c + Vector2(0, -3), wc, 2.0)
	overlay.draw_line(c + Vector2(0, 9), c + Vector2(0, 3), wc, 2.0)
	overlay.draw_arc(c, 16.0 + pulse * 12.0, 0.0, TAU, 32, Color(1, 1, 1, 0.2 + 0.4 * pulse), 2.0)
	if hurt > 0.0: overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0, 0, hurt * 0.35))
	if flash > 0.0: overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 0.6, 1.0, flash * 0.3))
	var gap := void_z - player.global_position.z
	if gap < 16.0 and st == St.PLAY:
		var rc := Color(1, 0, 0.1, (16.0 - maxf(gap, 0.0)) / 16.0 * 0.45)
		overlay.draw_rect(Rect2(0, 0, 70, s.y), rc)
		overlay.draw_rect(Rect2(s.x - 70, 0, 70, s.y), rc)
		overlay.draw_rect(Rect2(0, 0, s.x, 70), rc)
		overlay.draw_rect(Rect2(0, s.y - 70, s.x, 70), rc)
	var bw := 560.0
	var bx := c.x - bw * 0.5
	var pp := clampf(-player.global_position.z / LEN, 0.0, 1.0)
	overlay.draw_rect(Rect2(bx, 62, bw, 6), Color(0, 0, 0, 0.55))
	overlay.draw_rect(Rect2(bx, 62, bw * pp, 6), Color(0.3, 1.0, 0.7))
	overlay.draw_rect(Rect2(bx + bw * clampf(-void_z / LEN, 0.0, 1.0) - 2.0, 56, 4, 18), Color(1.0, 0.15, 0.25))
	overlay.draw_rect(Rect2(bx + bw * pp - 3.0, 56, 6, 18), Color.WHITE)
	for e: Dictionary in enemies:
		if e["boss"]:
			var r := clampf(float(e["hp"]) / float(e["mhp"]), 0.0, 1.0)
			var bp := Vector2(c.x - 240.0, s.y - 50.0)
			overlay.draw_rect(Rect2(bp, Vector2(480, 14)), Color(0, 0, 0, 0.6))
			overlay.draw_rect(Rect2(bp, Vector2(480.0 * r, 14)), Color(0.9, 0.15, 0.3))
