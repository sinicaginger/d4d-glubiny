extends "res://scripts/dungeon/07d_voxel_look.gd"
# ГЛУБИНЫ · подземелье · КАМЕРА В ПЕЩЕРЕ (config/cave_look.tres → CaveLookDef)
# Столкновения в пещере — ровные столбы по клеткам, потолка в них нет, а нарисованные стены бугристые. Поэтому камера меряет
# саму нарисованную пустоту (_lk_col) и останавливается перед камнем.

const CAVE_LOOK := "res://config/cave_look.tres"
const CAM_ROUND: Array[Vector2] = [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
	Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]

var _cv_def: CaveLookDef
var _cv_cols: Array = []       # столбики всего этажа: [низ, верх, …]; null — ещё не считались

func _cv() -> CaveLookDef:
	if _cv_def == null:
		_cv_def = load(CAVE_LOOK) as CaveLookDef
	return _cv_def

func _build_geometry(th: Dictionary) -> void:
	_cv_cols = []
	super(th)

func _make_chunk_vox(key: Vector2i) -> void:
	super(key)
	_cv_forget(key)

# кусок перестроен (пробита стена, выбоина): камера посчитает его столбики заново
func _cv_forget(key: Vector2i) -> void:
	if _cv_cols.size() != _lk_w * _lk_h:
		return
	for gz in range(maxi(0, (key.y - 1) * _lk_n), mini((key.y + 9) * _lk_n, _lk_h)):
		for gx in range(maxi(0, (key.x - 1) * _lk_n), mini((key.x + 9) * _lk_n, _lk_w)):
			_cv_cols[gz * _lk_w + gx] = null

# ───── КАМЕРА ─────

# есть ли вокруг точки пустота шириной r: стены, неровный потолок, сосульки и пол — как нарисованы
func _cv_free(p: Vector3, r: float) -> bool:
	if not _vox_walls() or CFG.grid_cubes or _lk_w <= 0:
		# ровные стены: хватает клеток, которые задевает точка (почти всегда она одна)
		var was := Vector2i(-1, -1)
		for o: Vector2 in [Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r)]:
			var c := Vector2i(floori((p.x + o.x) / CELL), floori((p.z + o.y) / CELL))
			if c == was:
				continue
			was = c
			if _lk_t(c) == ROCK or _bottom(c) > p.y - r or ceil_h[_idx(c.x, c.y)] < p.y + r:
				return false
		return true
	for u: Vector2 in CAM_ROUND:
		if not _cv_void(p.x + u.x * r, p.z + u.y * r, p.y - r, p.y + r):
			return false
	return true

func _cv_void(x: float, z: float, y0: float, y1: float) -> bool:
	var gx := floori(x / _lk_vs)
	var gz := floori(z / _lk_vs)
	if gx < 0 or gz < 0 or gx >= _lk_w or gz >= _lk_h:
		return false
	if _cv_cols.size() != _lk_w * _lk_h:
		_cv_cols.resize(_lk_w * _lk_h)
	var g := gz * _lk_w + gx
	if _cv_cols[g] == null:
		_cv_cols[g] = _lk_col(gx, gz)
	var q: PackedFloat32Array = _cv_cols[g]
	for j in range(0, q.size(), 2):
		if q[j] <= y0 and q[j + 1] >= y1:
			return true
	return false

# докуда по отрезку from → from + off камера ещё внутри пещеры, м (не дальше far)
func _cam_inside(from: Vector3, off: Vector3, far: float) -> float:
	if surface or not _cv().cam_inside or grid.is_empty():
		return far
	var ln := off.length()
	if ln < 0.01:
		return far
	var dir := off / ln
	var gap := _cv().cam_gap
	var best := 0.3
	var t := 0.3
	while t < far:
		# у самого героя место бывает тесным: там хватает и малого зазора
		if not _cv_free(from + dir * t, minf(gap, 0.08 + t * 0.15)):
			return best
		best = t
		t += 0.12 if t < 1.0 else maxf(0.12, gap * 0.8)
	return far if _cv_free(from + dir * far, gap) else best
