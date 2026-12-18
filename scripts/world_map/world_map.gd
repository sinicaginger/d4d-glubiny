extends Control
# КАРТА МИРА (как в «Героях»): пиксельная карта, локации, герой ходит по дорогам.
# Клик по локации — герой идёт туда; справа панель: описание, выбор класса и «В путь!».
# Локации — узлы со скриптом map_location.gd внутри узла Locations (двигай их в редакторе).
# Фон рисуется кодом; свой фон — положи res://sprites/world_map.png (288×162, растягивается ×4).
# Значки локаций — sprites/map_<icon>.png (12×12), герой — sprites/map_hero.png.

const GameData = preload("res://scripts/data/game_data.gd")
const PixelArt = preload("res://scripts/common/pixel_art.gd")
const UiDraw = preload("res://scripts/common/ui_draw.gd")
const MAP_W := 288
const MAP_H := 162
const SCALE := 4.0
const ACC := Color(1.0, 0.8, 0.4)

const MapIcons = preload("res://scripts/data/map_icons.gd")
const ICONS := MapIcons.ICONS
const ICON_PAL := MapIcons.ICON_PAL
const HERO := MapIcons.HERO
const HERO_PAL := MapIcons.HERO_PAL

var bg: Texture2D
var icon_tex: Dictionary = {}
var hero_tex: Texture2D
var locs: Array[Node] = []
var hero_at := ""
var hero_pos := Vector2.ZERO
var walk_to: Node = null
var sel: Node = null
var hover: Node = null
var cls := 0
var rects: Array[Rect2] = []
var rect_ids: Array = []
var _t := 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for c in $Locations.get_children():
		if c.has_method("to_loc"):
			locs.append(c)
			(c as CanvasItem).visible = false
	cls = Game.run_cls
	hero_at = Game.map_at if Game.map_at != "" else "tavern"
	var h := _loc_by_id(hero_at)
	if h == null and not locs.is_empty():
		h = locs[0]
	if h:
		hero_at = h.loc_id
		hero_pos = h.position
		sel = h
	_build_textures()

func _loc_by_id(id: String) -> Node:
	for l in locs:
		if l.loc_id == id:
			return l
	return null

func _pix(rows: Array, pal: Dictionary) -> Texture2D:
	var w := String(rows[0]).length()
	var img := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		var r: String = rows[y]
		for x in mini(w, r.length()):
			var ch := r[x]
			if ch == ".":
				continue
			img.set_pixel(x, y, Color(0.08, 0.05, 0.06) if ch == "k" else pal.get(ch, Color.MAGENTA))
	return ImageTexture.create_from_image(img)

func _build_textures() -> void:
	for k: String in ICONS.keys():
		var p := "res://sprites/map_" + k + ".png"
		icon_tex[k] = load(p) if ResourceLoader.exists(p) else _pix(ICONS[k], ICON_PAL)
	hero_tex = load("res://sprites/map_hero.png") if ResourceLoader.exists("res://sprites/map_hero.png") else _pix(HERO, HERO_PAL)
	if ResourceLoader.exists("res://sprites/world_map.png"):
		bg = load("res://sprites/world_map.png")
	else:
		bg = ImageTexture.create_from_image(_gen_terrain())

# процедурная пиксельная местность: вода, песок, трава, лес, горы, дороги между локациями
func _gen_terrain() -> Image:
	var img := Image.create(MAP_W, MAP_H, false, Image.FORMAT_RGBA8)
	var hn := FastNoiseLite.new()
	hn.seed = 7
	hn.frequency = 0.018
	hn.fractal_octaves = 4
	var mn := FastNoiseLite.new()
	mn.seed = 21
	mn.frequency = 0.03
	var dn := FastNoiseLite.new()
	dn.seed = 5
	dn.frequency = 0.25
	var hmap := PackedFloat32Array()
	hmap.resize(MAP_W * MAP_H)
	for y in MAP_H:
		for x in MAP_W:
			var edge := minf(minf(float(x), float(MAP_W - 1 - x)) / 40.0, minf(float(y), float(MAP_H - 1 - y)) / 30.0)
			var h := hn.get_noise_2d(x, y) + 0.14 - (1.0 - clampf(edge, 0.0, 1.0)) * 0.9
			hmap[y * MAP_W + x] = h
			var m := mn.get_noise_2d(x, y)
			var d := dn.get_noise_2d(x, y) * 0.06
			var c: Color
			if h < -0.28:
				c = Color(0.12, 0.25, 0.5).lightened(d)
			elif h < -0.18:
				c = Color(0.2, 0.4, 0.68).lightened(d + (0.08 if (x + y * 2) % 7 == 0 else 0.0))
			elif h < -0.12:
				c = Color(0.78, 0.72, 0.48).lightened(d)
			elif h > 0.6:
				c = Color(0.92, 0.94, 0.96).darkened(absf(d))
			elif h > 0.44:
				c = Color(0.5, 0.48, 0.46).lightened(d)
			elif m > 0.18:
				c = Color(0.16, 0.36, 0.16).lightened(d)
			else:
				c = Color(0.38, 0.6, 0.27).lightened(d + (0.04 if (x * 3 + y) % 5 == 0 else 0.0))
			img.set_pixel(x, y, c)
	# деревья и горы-треугольники
	for y in range(2, MAP_H - 4, 4):
		for x in range(2, MAP_W - 4, 4):
			var ox := x + (y * 7) % 3 - 1
			var h2 := hmap[y * MAP_W + ox]
			var m2 := mn.get_noise_2d(ox, y)
			if h2 > -0.12 and h2 < 0.44 and m2 > 0.18:
				_tree(img, ox, y)
			elif h2 > 0.44 and (x + y) % 8 == 0:
				_mount(img, ox, y + 2)
	# дороги
	for l in locs:
		for r in l.requires:
			var o := _loc_by_id(r)
			if o:
				_road(img, o.position / SCALE, l.position / SCALE)
		if l.requires.is_empty() and l.loc_id != "tavern":
			var tv := _loc_by_id("tavern")
			if tv:
				_road(img, tv.position / SCALE, l.position / SCALE)
	# рамка
	for x in MAP_W:
		for t in 2:
			img.set_pixel(x, t, Color(0.3, 0.2, 0.1))
			img.set_pixel(x, MAP_H - 1 - t, Color(0.3, 0.2, 0.1))
	for y in MAP_H:
		for t in 2:
			img.set_pixel(t, y, Color(0.3, 0.2, 0.1))
			img.set_pixel(MAP_W - 1 - t, y, Color(0.3, 0.2, 0.1))
	return img

func _tree(img: Image, x: int, y: int) -> void:
	var dk := Color(0.08, 0.22, 0.1)
	var lt := Color(0.2, 0.45, 0.2)
	for p in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]:
		_px(img, x + p.x, y + p.y, lt if p == Vector2i(1, 0) else dk)
	_px(img, x + 1, y + 3, Color(0.3, 0.2, 0.1))

func _mount(img: Image, x: int, y: int) -> void:
	for r in 5:
		for k in range(-r, r + 1):
			_px(img, x + k, y - 4 + r, Color(0.92, 0.94, 0.96) if r < 2 else (Color(0.42, 0.4, 0.38) if k < 0 else Color(0.56, 0.54, 0.5)))

func _road(img: Image, a: Vector2, b: Vector2) -> void:
	var n := int(a.distance_to(b))
	var wob := FastNoiseLite.new()
	wob.seed = int(a.x * 13 + b.y)
	wob.frequency = 0.08
	for i in n + 1:
		var t := float(i) / float(maxi(n, 1))
		var p := a.lerp(b, t)
		var nrm := (b - a).orthogonal().normalized()
		p += nrm * wob.get_noise_1d(float(i)) * 6.0 * sin(t * PI)
		var c := Color(0.62, 0.48, 0.3) if i % 5 != 0 else Color(0.55, 0.42, 0.26)
		_px(img, int(p.x), int(p.y), c)
		_px(img, int(p.x) + 1, int(p.y), c.darkened(0.1))

func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < MAP_W and y < MAP_H:
		img.set_pixel(x, y, c)

func _process(d: float) -> void:
	_t += d
	if walk_to != null:
		var tgt: Vector2 = walk_to.position
		hero_pos = hero_pos.move_toward(tgt, 260.0 * d)
		if hero_pos.distance_to(tgt) < 1.0:
			hero_at = walk_to.loc_id
			Game.map_at = hero_at
			walk_to = null
	hover = null
	var mp := get_local_mouse_position()
	for l in locs:
		if mp.distance_to(l.position) < 30.0:
			hover = l
	queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mp := get_local_mouse_position()
		for i in rects.size():
			if rects[i].has_point(mp):
				_press(rect_ids[i])
				accept_event()
				return
		if hover != null:
			sel = hover
			if sel.is_open() and sel.loc_id != hero_at:
				walk_to = sel

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k := int((ev as InputEventKey).physical_keycode)
		if k == KEY_ESCAPE:
			Game.go(Game.SCENE_TAVERN)
		elif k >= KEY_1 and k <= KEY_4:
			cls = k - KEY_1
		elif k == KEY_ENTER or k == KEY_SPACE:
			_press("go")

func _press(id: String) -> void:
	if id.begins_with("cls"):
		cls = int(id.substr(3))
		Game.run_cls = cls
		return
	match id:
		"go":
			if sel == null or walk_to != null or sel.loc_id != hero_at or not sel.is_open():
				return
			if sel.loc_id == "tavern":
				Game.go(Game.SCENE_TAVERN)
			else:
				Game.map_at = hero_at
				Game.start_run(sel.to_loc(), cls)
		"tavern":
			Game.map_at = hero_at
			Game.go(Game.SCENE_TAVERN)

func _draw() -> void:
	rects.clear()
	rect_ids.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.03))
	draw_texture_rect(bg, Rect2(Vector2.ZERO, Vector2(MAP_W, MAP_H) * SCALE), false)
	# локации
	for l in locs:
		var tx: Texture2D = icon_tex.get(l.icon, icon_tex["crypt"])
		var sz := Vector2(tx.get_size()) * SCALE
		var open: bool = l.is_open()
		var r := Rect2(l.position - sz * 0.5 - Vector2(0, 8), sz)
		var hl := (l == hover or l == sel)
		if hl:
			draw_circle(l.position + Vector2(0, 14), 30.0, Color(1, 0.9, 0.5, 0.25))
		draw_texture_rect(tx, r, false, Color(1, 1, 1) if open else Color(0.35, 0.35, 0.4))
		var label: String = l.title
		var col := Color(1, 0.95, 0.8) if open else Color(0.6, 0.6, 0.65)
		if not open:
			label = label + "\n(закрыто)"
		if Game.is_cleared(l.loc_id):
			draw_rect(Rect2(r.end.x - 10, r.position.y - 6, 3, 22), Color(0.3, 0.2, 0.1))
			draw_rect(Rect2(r.end.x - 7, r.position.y - 6, 12, 8), Color(0.3, 0.9, 0.4))
		UiDraw.txt(self, Vector2(l.position.x - 90, r.end.y + 2), label, 14, col, 180.0, HORIZONTAL_ALIGNMENT_CENTER)
	# герой
	var hs := Vector2(hero_tex.get_size()) * SCALE * 0.8
	var bob := absf(sin(_t * 10.0)) * 4.0 if walk_to != null else sin(_t * 2.0) * 1.5
	draw_texture_rect(hero_tex, Rect2(hero_pos - Vector2(hs.x * 0.5, hs.y + 18.0 + bob), hs), false)
	# верхняя полоса
	draw_rect(Rect2(0, 0, size.x, 34), Color(0.05, 0.03, 0.02, 0.8))
	UiDraw.txt(self, Vector2(14, 6), "КАРТА МИРА — кликни по месту, герой пойдёт туда. Esc — в таверну.", 16, Color(1, 0.9, 0.7))
	UiDraw.txt(self, Vector2(size.x - 260, 6), "Золото: %d" % int(Game.sv["gold"]), 18, Color(1.0, 0.85, 0.3), 240.0, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_panel()

func _draw_panel() -> void:
	if sel == null:
		return
	var pw := 330.0
	var r := Rect2(size.x - pw - 14, 46, pw, size.y - 60)
	UiDraw.panel(self, r, ACC)
	var x := r.position.x + 16
	var w := pw - 32
	var y := r.position.y + 12
	UiDraw.txt(self, Vector2(x, y), sel.title, 24, ACC, w)
	y += 40
	var open: bool = sel.is_open()
	if sel.loc_id == "tavern":
		UiDraw.txt(self, Vector2(x, y), "Тёплый очаг, торговцы улучшениями и бармен со слухами.", 15, Color(0.9, 0.85, 0.8), w)
		y += 70
	else:
		var bname: String = GameData.BIOMES.get(sel.biome, {}).get("name", sel.biome)
		var info := "Биом: %s\nЭтажей: %d (на последнем — босс)\nСложность: %s" % [bname, sel.levels.size() if not sel.levels.is_empty() else sel.floors, "★".repeat(sel.tier + 1)]
		if not sel.levels.is_empty():
			info = "Свои уровни: %d\nБиом: %s" % [sel.levels.size(), bname]
		UiDraw.txt(self, Vector2(x, y), info, 15, Color(0.9, 0.85, 0.8), w)
		y += 70
		if sel.description != "":
			UiDraw.txt(self, Vector2(x, y), sel.description, 14, Color(0.8, 0.78, 0.72), w)
			y += 80
		if Game.is_cleared(sel.loc_id):
			UiDraw.txt(self, Vector2(x, y), "✓ Пройдено", 16, Color(0.4, 1.0, 0.5), w)
			y += 26
	if not open:
		var need: Array = []
		for q in sel.requires:
			var o := _loc_by_id(q)
			need.append(o.title if o else q)
		UiDraw.txt(self, Vector2(x, y), "Закрыто. Сначала пройди: " + ", ".join(need), 16, Color(1.0, 0.5, 0.4), w)
		return
	if sel.loc_id != "tavern":
		UiDraw.txt(self, Vector2(x, y), "Герой (1–4):", 16, Color(1, 0.9, 0.7), w)
		y += 26
		var bw := (w - 12.0) / 4.0
		for i in GameData.CLASSES.size():
			var c: Dictionary = GameData.CLASSES[i]
			var br := Rect2(x + float(i) * (bw + 4.0), y, bw, bw + 22.0)
			rects.append(br)
			rect_ids.append("cls" + str(i))
			draw_rect(br, Color(0.25, 0.15, 0.08) if i == cls else Color(0.08, 0.05, 0.04))
			draw_rect(br, ACC if i == cls else ACC.darkened(0.6), false, 2.0)
			draw_texture_rect(PixelArt.tex(String(c["icon"])), Rect2(br.position + Vector2(8, 4), Vector2(bw - 16, bw - 16)), false)
			UiDraw.txt(self, Vector2(br.position.x, br.end.y - 22), String(c["name"]), 12, Color.WHITE, bw, HORIZONTAL_ALIGNMENT_CENTER)
		y += bw + 30
		UiDraw.txt(self, Vector2(x, y), String(GameData.CLASSES[cls]["desc"]), 13, Color(0.85, 0.82, 0.78), w)
		y += 56
	var here: bool = sel.loc_id == hero_at and walk_to == null
	var label := "Войти в таверну" if sel.loc_id == "tavern" else "В путь! (Enter)"
	if walk_to != null:
		label = "Герой в пути..."
	elif not here:
		label = "Кликни по значку — герой дойдёт"
	var gr := Rect2(x, r.end.y - 64, w, 48)
	rects.append(gr)
	rect_ids.append("go")
	var hov := gr.has_point(get_local_mouse_position())
	draw_rect(gr, Color(0.35, 0.22, 0.08) if hov and here else Color(0.15, 0.09, 0.05))
	draw_rect(gr, ACC if here else ACC.darkened(0.6), false, 2.0)
	UiDraw.txt(self, gr.position + Vector2(0, 12), label, 18, Color.WHITE if here else Color(0.6, 0.6, 0.6), w, HORIZONTAL_ALIGNMENT_CENTER)
