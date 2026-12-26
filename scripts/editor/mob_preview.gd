@tool
extends Node3D
## ПРЕВЬЮ ВРАГА: картинка (2D) и модель из кубиков (3D) в одном месте.
## Перетащи в enemy файл из res://config/enemies (или включи all_enemies — все враги в ряд) и крути поля
## врага в инспекторе: группа «3D-модель (кубики)» (форма, рост, толщина, лапы, рога, хвост, цвета) — модель
## перестраивается сразу. Галочки show_sprite / show_model — что видно. В игре выбор такой же:
## EnemyDef → model3d («Нет (картинка)» — только 2D), а для всех сразу — game_config → mob_models.
## Модель собирает scripts/common/mob_model.gd (MobModel.build) — сцены у неё нет, только эти поля.
##
## СВОЙ МОНСТР (редактор): выбери врага в enemy, в template — заготовку (человечек, зверь, паук, летун):
## у врага появятся части в «3D-модель» → model_parts, а model3d станет «Своя (из частей)». Дальше правь части:
## коробка/шар/палка, место pos и размер size в долях роста, роль (нога шагает, крыло машет, хвост виляет…),
## цвет, зеркальная копия. Добавляй части кнопкой «Add Element» в model_parts → New MobPartDef.
## Красные кубики (show_joints) — точки, вокруг которых части шевелятся. Не забудь сохранить врага (его .tres).

@export var enemy: EnemyDef:
	set(v):
		enemy = v
		_dirty = true
@export var all_enemies := false:                 ## все враги из config/enemies в ряд
	set(v):
		all_enemies = v
		_dirty = true
@export var show_sprite := true:                  ## картинка (2D, как в игре без модели)
	set(v):
		show_sprite = v
		_vis()
@export var show_model := true:                   ## модель из кубиков (3D)
	set(v):
		show_model = v
		_vis()
@export var side_by_side := true:                 ## картинка слева от модели (выкл — на одном месте, переключай галочками)
	set(v):
		side_by_side = v
		_dirty = true
@export_range(1, 12) var per_row := 6            ## при all_enemies: сколько в ряд
@export var animate := true
## заготовка своего монстра: ЗАМЕНЯЕТ части выбранного врага (enemy) на заготовку и включает «Своя (из частей)»
@export_enum("—", "Человечек", "Зверь", "Паук", "Летун") var template := 0:
	set(v):
		template = 0
		if v > 0 and enemy != null:
			enemy.model_parts = MobModel.template(["", "человечек", "зверь", "паук", "летун"][v])
			enemy.model3d = 9
			enemy.emit_changed()
			_dirty = true
## НОВЫЙ МОНСТР ОДНОЙ ГАЛОЧКОЙ: создаёт файл config/enemies/monster_N.tres (копия выбранного врага или крысы)
## с заготовкой «Человечек» и model3d «Своя (из частей)», и сразу открывает его здесь. Дальше — template и model_parts.
@export var new_monster := false:
	set(v):
		if v and Engine.is_editor_hint():
			_new_monster()
@export var show_joints := true:                 ## красные кубики — точки поворота ног, рук, крыльев, хвоста, головы
	set(v):
		show_joints = v
		_dirty = true
## вид моделей: «Как в game_config» — по галочке mob_minimal; «Простые» — коробки без глаз; «Подробные» — с формой и глазами
@export_enum("Как в game_config", "Простые", "Подробные") var model_look := 0:
	set(v):
		model_look = v
		_dirty = true                       ## модель шагает на месте
@export var rebuild := false:
	set(v):
		_dirty = true

var _dirty := true
var _sig := 0
var _t := 0.0
var _at := 0.0
var _models: Array = []   # [модель, летает]
var _sprites: Array = []

func _process(delta: float) -> void:
	_at += delta
	if animate:
		for mm: Array in _models:
			if is_instance_valid(mm[0]):
				MobModel.animate(mm[0], _at * 6.0, 2.0, 0.0, _at, bool(mm[1]))
	_t += delta
	if _t < 0.3 and not _dirty:
		return
	_t = 0.0
	var arr := []
	for d: EnemyDef in _list():
		for p in d.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE:
				arr.append(d.get(p.name))
		for mp: MobPartDef in d.model_parts:   # части своего монстра — тоже, чтобы правка части сразу перестраивала
			if mp != null:
				for p in mp.get_property_list():
					if p.usage & PROPERTY_USAGE_STORAGE:
						arr.append(mp.get(p.name))
	arr.append(_minimal())   # галочку mob_minimal в game_config тоже видно сразу
	var sg := hash(arr)
	if sg != _sig or _dirty:
		_sig = sg
		_dirty = false
		_build()

func _list() -> Array:
	if not all_enemies:
		return [enemy] if enemy != null else []
	var out: Array = []
	var da := DirAccess.open("res://config/enemies")
	if da == null:
		return out
	var names: Array = []
	for f in da.get_files():
		if f.ends_with(".tres"):
			names.append(f)
	names.sort()
	for f: String in names:
		var d := load("res://config/enemies/" + f) as EnemyDef
		if d != null:
			out.append(d)
	return out

func _build() -> void:
	var holder := get_node_or_null("Mobs")
	if holder != null:
		holder.free()
	holder = Node3D.new()
	holder.name = "Mobs"
	add_child(holder)
	_models.clear()
	_sprites.clear()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.9
	var list := _list()
	var info: Array[String] = []
	for d: EnemyDef in list:
		var tex: Texture2D = d.texture if d.texture != null else MobSprites.tex(d.id)
		var SH := d.height_m if d.texture != null else MobSprites.height(d.id)
		var H := d.model_height if d.model_height > 0.0 else SH
		var cell := 3.2 if side_by_side else 2.0
		var k := info.size()
		var cx := (float(k % per_row) - float(mini(list.size(), per_row) - 1) * 0.5) * cell
		var cz := -float(k / per_row) * cell * 1.2
		var y0 := d.hover_m if d.texture != null else float(MobSprites.row(d.id)[4])
		if tex != null:
			var spr := Sprite3D.new()
			spr.texture = tex
			spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			spr.pixel_size = SH / float(tex.get_height())
			spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			spr.shaded = true
			spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			spr.position = Vector3(cx - (0.7 if side_by_side else 0.0), y0 + SH * 0.5, cz)
			holder.add_child(spr)
			_sprites.append(spr)
		var shape: String = MobModel.auto_shape(d.id) if d.model3d == 1 else (MobModel.SHAPES[d.model3d] if d.model3d > 1 else "")
		if shape != "":
			var MH := H * (0.85 if shape in ["blob", "shroom", "bug", "beast"] else 1.0)
			var c4: Array = MobModel.colors_from(tex) if d.model_auto_colors and tex != null else [d.model_body, d.model_belly, d.model_accent, d.model_eyes]
			var m := MobModel.build(shape, MH, d, [Color.BLACK, c4[0], c4[1], c4[2], c4[3]], mat, _minimal())
			m.position = Vector3(cx + (0.7 if side_by_side else 0.0), y0 if shape == "flyer" or shape == "ghost" else 0.0, cz)
			holder.add_child(m)
			if show_joints and shape == "custom":
				for ch in m.get_children():
					if String(ch.name) != "Body":
						var jm := MeshInstance3D.new()
						var bx := BoxMesh.new()
						bx.size = Vector3.ONE * maxf(MH * 0.035, 0.02)
						var jmat := StandardMaterial3D.new()
						jmat.albedo_color = Color(1, 0.1, 0.1)
						jmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
						jmat.no_depth_test = true
						bx.material = jmat
						jm.mesh = bx
						ch.add_child(jm)
			_models.append([m, shape == "flyer" or shape == "ghost"])
		var lb := Label3D.new()
		lb.text = "%s\n%s" % [d.id, shape if shape != "" else "только картинка"]
		lb.pixel_size = 0.006
		lb.font_size = 48
		lb.outline_size = 12
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.position = Vector3(cx, 0.05, cz + 0.9)
		holder.add_child(lb)
		info.append(d.id)
	var cam := get_node_or_null("Camera3D") as Camera3D
	if cam != null and not Engine.is_editor_hint():
		var cols := mini(list.size(), per_row)
		var rows := (list.size() + per_row - 1) / per_row
		var span := maxf(float(cols) * (3.2 if side_by_side else 2.0), 3.0)
		var mid := -float(rows - 1) * 0.5 * (3.2 if side_by_side else 2.0) * 1.2
		cam.position = Vector3(0, span * 0.3 + float(rows), mid + span * 0.55 + float(rows) * 1.5 + 2.0)
		cam.look_at(Vector3(0, 0.6, mid))
	_vis()

func _vis() -> void:
	for s in _sprites:
		if is_instance_valid(s):
			(s as Node3D).visible = show_sprite
	for mm: Array in _models:
		if is_instance_valid(mm[0]):
			(mm[0] as Node3D).visible = show_model

func _minimal() -> bool:
	if model_look > 0:
		return model_look == 1
	var gc := load("res://config/game_config.tres")
	return gc != null and bool(gc.get("mob_minimal"))


func _new_monster() -> void:
	var src: EnemyDef = enemy if enemy != null else (load("res://config/enemies/rat.tres") as EnemyDef if ResourceLoader.exists("res://config/enemies/rat.tres") else null)
	var e: EnemyDef = (src.duplicate(true) as EnemyDef) if src != null else EnemyDef.new()
	var n := 1
	while ResourceLoader.exists("res://config/enemies/monster_%d.tres" % n):
		n += 1
	e.id = "monster_%d" % n
	e.title = "Монстр %d" % n
	e.model_parts = MobModel.template("человечек")
	e.model3d = 9
	var path := "res://config/enemies/monster_%d.tres" % n
	ResourceSaver.save(e, path)
	enemy = load(path) as EnemyDef
	all_enemies = false
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
		EditorInterface.edit_resource(enemy)   # инспектор сразу показывает нового монстра
	print("Новый монстр: ", path)
