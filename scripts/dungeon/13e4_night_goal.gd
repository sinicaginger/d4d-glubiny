extends "res://scripts/dungeon/13e3_goal.gd"
# ГЛУБИНЫ · подземелье · ЦЕЛЬ В СТРАШНУЮ НОЧЬ
# Цепочка файлов: 01_data → … → 13e3_goal → 13e4_night_goal → 13f_strike_fx → dungeon.gd (каждый расширяет предыдущий).
#
# Укрыться негде — цель под картой на эту ночь одна: костёр. Значок ведёт к ближним веткам, E складывает и ставит, у огня E — уснуть до утра.
# Ветки и сон — 12z9m_fire_night.gd, галочка — config/camp.tres → twigs_goal.

const NG_FAR := 30.0     # свой огонь, палатка или дом ближе — есть куда идти, м

var _ng_on := false

func _ng_look() -> bool:
	if not _camp().twigs_goal or not _tw_on() or not surface or not _dread_tonight() or not _is_night() or _night_dread() < 0.2 or not _recipe_ready(TW_FIRE):
		return false
	var pp := player.global_position
	return not _indoors(pp) and _nt_green(pp) == Vector2.ZERO and not _light_near_any(NG_FAR) and _dom_near(NG_FAR).is_empty() \
		and (tent_at.is_empty() or _tent_pos().distance_to(pp) > NG_FAR)

func _gd_look(d: GuideDef) -> void:
	super(d)
	_ng_on = _ng_look()
	if not _ng_on:
		return
	for s: GuideStepDef in _gd_steps:
		if s.kind == 0 and s.recipe == TW_FIRE:
			_gd_goal = s
			return
	_ng_on = false

# сделанное, но не поставленное: этой ночью — даже если раньше уже ставил
func _bgl_kit() -> String:
	if not _ng_on:
		return super()
	return FIRE_KIT if _mat_count(FIRE_KIT) > 0 else "tent" if _mat_count("tent") > 0 else ""

func _bgl_look() -> Dictionary:
	var g := super()
	if _ng_on and not g.is_empty():
		g["why"] = _camp().twigs_why
	return g

func _nx_find(d: GuideDef) -> void:
	super(d)   # в страшную ночь он никуда не зовёт
	if not _ng_on or not d.next_map or _bgl_can() or _bgl_kit() != "":
		return
	var pp := player.global_position
	var bd := INF
	for p: Vector3 in _nx_spots(TW_MAT):
		var far := Vector2(p.x - pp.x, p.z - pp.z).length()
		if far < bd:
			bd = far
			_nx_at = p
	_nx_for = TW_MAT
	_nx_pic = _item_icon(_mat_item(TW_MAT))

# сон у огня важнее цели: «Поставить» и «Сделать» подождут, даже если костёр за спиной
func _find_interact() -> Dictionary:
	var it := super()
	if it.is_empty() and scr == "play" and _dom_mode == "" and _fn_can():
		return {"kind": "campfire", "pos": (_light_near("fire")["pos"] as Vector3) + Vector3(0, 0.6, 0), "back": true}
	return it
