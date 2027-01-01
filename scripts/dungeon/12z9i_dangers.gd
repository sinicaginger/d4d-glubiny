extends "res://scripts/dungeon/12z9h_high_birds.gd"
# ОПАСНЫЙ ВОЗДУХ ЗЕМЕЛЬ (config/dangers, LandDangerDef): ядовитый туман в топях, сонная пыльца, темнота. Спасает маска, свет или друг.
# Вид — тот же туман, купол и клочья, что у бури (12z9h_survive.gd).

const DG_DIR := "res://config/dangers/"

var _dg: Array = []
var _dg_md := -1.0
var _dg_now: LandDangerDef = null   # чем опасно здесь; остаётся, пока не растает
var _dg_k := 0.0                    # сколько его вокруг, 0..1
var _dg_safe := 0.0                 # насколько защищён, плавно

func _dg_all() -> Array:
	if _dg_md < 0.0:
		_dg_md = 5.0
		_dg = _dir_res(DG_DIR).filter(func(r: Resource) -> bool: return r is LandDangerDef and (r as LandDangerDef).enabled)
	return _dg

func _dg_of(id: String) -> LandDangerDef:
	for d: LandDangerDef in _dg_all():
		if d.land == id:
			return d
	return null

func _sv_wild(id: String) -> bool:
	return super(id) or _svd().dangers and _dg_of(id) != null

# насколько герой защищён: 0..1
func _dg_guard(d: LandDangerDef) -> float:
	if d.saves == 0:
		return clampf(_lt_fx("air") + _fr_guard("air"), 0.0, 1.0)
	if _lamp_lit() or _dg_light(player.global_position):
		return 1.0
	return clampf(minf(1.0, _lt_fx("light")) + _fr_guard("dark"), 0.0, 1.0)

# факел, костёр или светящаяся палочка рядом
func _dg_light(p: Vector3) -> bool:
	for l: Array in placed_lights:
		if Vector2(float(l[1]) - p.x, float(l[3]) - p.z).length() < 9.0:
			return true
	for g: Dictionary in glows:
		if is_instance_valid(g["body"]) and (g["body"] as Node3D).global_position.distance_to(p) < 7.0:
			return true
	return false

func _climate_damage(dt: float) -> void:
	super(dt)
	if _dg_now == null or _dg_k < 0.15 or driving or _indoors(player.global_position) or not surface:
		return
	var bad := _dg_k * (1.0 - _dg_guard(_dg_now))
	if bad < 0.02:
		return
	if _dg_now.tire > 0.0 and need_rest > 0.0:
		need_rest = maxf(0.0, need_rest - _dg_now.tire * bad * dt)
		return
	_sv_harm(_dg_now.hurt * bad * dt, _dg_now.title)

# погиб в тумане или в буре: там, где очнулся, они не догоняют. Если и тут так же — соберутся заново
func _death_calm() -> void:
	super()
	_dg_k = 0.0
	_dg_now = null
	_sv_k = 0.0

func _sv_storm_tick(delta: float) -> void:
	_dg_md -= delta if _dg_md > 0.0 else 0.0
	var d: LandDangerDef = null
	if _sv_on() and _svd().dangers and surface:
		d = _dg_of(_surf_biome_at(_cell_of(player.global_position)).id)
	if d != null and _dg_now != d and _dg_k <= 0.0:
		_dg_now = d
	var want := lerpf(_dg_now.edge, 1.0, _sv_deep) if d != null and _dg_now == d else 0.0
	_dg_k = move_toward(_dg_k, want, delta * 0.35)
	if _dg_now != null:
		_dg_safe = move_toward(_dg_safe, _dg_guard(_dg_now), delta * 1.5)
		if _dg_k <= 0.0 and d == null:
			_dg_now = null
	super(delta)

func _sv_mist() -> Array:
	if _sv_k > 0.0 or _dg_now == null or _dg_k <= 0.0:
		return super()
	return [_dg_k * _dg_now.look, _dg_safe, _dg_now.see, _dg_now.see_on, _dg_now.wisps]

func _sv_color() -> Color:
	return super() if _sv_k > 0.0 or _dg_now == null or _dg_k <= 0.0 else _dg_now.color
