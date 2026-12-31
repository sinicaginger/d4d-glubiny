class_name ScrapMesh
extends RefCounted
## Формы старого хлама (config/scrap): бочка, ящики, холодильник, телевизор, стиральная машина, автомат, машина — и мох на них.
## Ставит scripts/dungeon/12z9b_scrap.gd, красит shaders/old_yard.gdshader. Лицо у вещи смотрит в -Z, низ на нуле.

## сколько места занимает: ширина, высота, длина
const SIZE := [Vector3(0.84, 1.1, 0.84), Vector3(1.15, 1.75, 1.15), Vector3(0.86, 1.9, 0.8), Vector3(1.1, 0.95, 0.8), Vector3(0.86, 1.05, 0.8), Vector3(1.25, 2.1, 0.95), Vector3(1.95, 1.55, 4.3)]
const GLASS := Color(0.1, 0.13, 0.14)

static func build(shape: int, v: int, col: Color, rusty: float) -> ArrayMesh:
	var m := DeadTowerMesh.new()
	match shape:
		0: _barrel(m, v, col, rusty)
		1: _crates(m, v, col, rusty)
		2: _fridge(m, v, col, rusty)
		3: _tv(m, col, rusty)
		4: _washer(m, v, col, rusty)
		5: _vending(m, v, col, rusty)
		_: _car(m, v, col, rusty)
	return m.done()

static func _b(m: DeadTowerMesh, at: Vector3, size: Vector3, col: Color, rusty: float) -> void:
	m.box(Transform3D(Basis(), at), size, col, rusty)

## восьмигранная труба вдоль оси Y базиса b
static func _oct(m: DeadTowerMesh, at: Vector3, b: Basis, r: float, high: float, col: Color, rusty: float) -> void:
	for i in 4:
		m.box(Transform3D(b * Basis(Vector3.UP, PI * 0.25 * i), at), Vector3(2.0 * r * tan(PI / 8.0), high, 2.0 * r), col, rusty)

static func _barrel(m: DeadTowerMesh, v: int, col: Color, rusty: float) -> void:
	var lies := v == 2
	var b := Basis(Vector3.BACK, PI * 0.5) if lies else Basis()
	var o := Vector3(-0.52, 0.38, 0) if lies else Vector3.ZERO   # лежит на боку
	var up := b * Vector3.UP * (-1.0 if lies else 1.0)
	_oct(m, o + up * 0.53, b, 0.37, 1.04, col, rusty)
	for y: float in [0.05, 0.36, 0.7, 1.03]:
		_oct(m, o + up * y, b, 0.405, 0.07, col.darkened(0.18), rusty + 0.1)
	_oct(m, o + up * 1.05, b, 0.32, 0.03, col.darkened(0.45), rusty)
	m.box(Transform3D(b, o + up * 1.08 + b * Vector3(0.14, 0, 0.1)), Vector3(0.12, 0.05, 0.12), col.darkened(0.3), rusty)

static func _crate(m: DeadTowerMesh, xf: Transform3D, a: float, col: Color, rusty: float) -> void:
	var dark := col.darkened(0.3)
	var h := a * 0.5
	m.box(xf * Transform3D(Basis(), Vector3(0, h, 0)), Vector3.ONE * (a - 0.08), col.darkened(0.45), rusty)
	for i in 4:
		var b := Basis(Vector3.UP, PI * 0.5 * i)
		for k in 4:   # доски
			if k == 2 and i == 1:
				continue   # одной не хватает
			m.box(xf * Transform3D(b, b * Vector3(0, a * (0.14 + 0.24 * k), h - 0.03)), Vector3(a - 0.1, a * 0.21, 0.04), col.lightened([0.0, 0.08, 0.03, 0.12][(k + i) % 4]), rusty)
		m.box(xf * Transform3D(b, b * Vector3(h - 0.04, h, h - 0.04)), Vector3(0.12, a, 0.12), dark, rusty)
		for y: float in [0.05, a - 0.05]:
			m.box(xf * Transform3D(b, b * Vector3(0, y, h - 0.01)), Vector3(a, 0.1, 0.05), dark, rusty)
	for k in 4:
		m.box(xf * Transform3D(Basis(), Vector3(a * (-0.36 + 0.24 * k), a - 0.02, 0)), Vector3(a * 0.21, 0.04, a - 0.06), col.lightened(0.05 + 0.04 * (k % 2)), rusty)

static func _crates(m: DeadTowerMesh, v: int, col: Color, rusty: float) -> void:
	_crate(m, Transform3D(), 1.0, col, rusty)
	if v != 1:
		_crate(m, Transform3D(Basis(Vector3.UP, 0.5 if v == 0 else -0.35), Vector3(0.08, 1.0, -0.05)), 0.7, col.lerp(Color(0.6, 0.56, 0.48), 0.35), rusty)
	else:
		_b(m, Vector3(-0.1, 1.06, 0.1), Vector3(0.9, 0.06, 0.24), col.lightened(0.1), rusty)

static func _fridge(m: DeadTowerMesh, v: int, col: Color, rusty: float) -> void:
	var dark := col.darkened(0.4)
	_b(m, Vector3(0, 0.95, 0.06), Vector3(0.8, 1.76, 0.62), col, rusty)
	_b(m, Vector3(0, 0.04, 0.06), Vector3(0.7, 0.1, 0.55), dark, rusty)
	_b(m, Vector3(0, 1.62, -0.3), Vector3(0.78, 0.4, 0.09), col.lightened(0.06), rusty)
	_b(m, Vector3(-0.3, 1.55, -0.37), Vector3(0.05, 0.22, 0.06), dark, 0.2)
	if v == 0:
		_b(m, Vector3(0, 0.74, -0.3), Vector3(0.78, 1.28, 0.09), col.lightened(0.06), rusty)
		_b(m, Vector3(-0.3, 1.05, -0.37), Vector3(0.05, 0.4, 0.06), dark, 0.2)
	else:   # дверца распахнута, внутри темно и полки
		_b(m, Vector3(0, 0.74, -0.25), Vector3(0.68, 1.2, 0.03), Color(0.07, 0.08, 0.08), 0.0)
		for y: float in [0.45, 0.8, 1.1]:
			_b(m, Vector3(0, y, -0.27), Vector3(0.66, 0.03, 0.05), col.darkened(0.15), 0.1)
		var b := Basis(Vector3.UP, 1.9)
		m.box(Transform3D(b, Vector3(0.39, 0.72, -0.27) + b * Vector3(-0.39, 0, 0)), Vector3(0.78, 1.26, 0.08), col.lightened(0.06), rusty)

static func _tv(m: DeadTowerMesh, col: Color, rusty: float) -> void:
	_b(m, Vector3(0, 0.45, 0), Vector3(1.05, 0.82, 0.5), col, rusty)
	_b(m, Vector3(0, 0.45, 0.34), Vector3(0.7, 0.55, 0.3), col.darkened(0.35), rusty)
	_b(m, Vector3(-0.12, 0.46, -0.25), Vector3(0.74, 0.62, 0.06), col.darkened(0.5), 0.0)
	_b(m, Vector3(-0.12, 0.46, -0.28), Vector3(0.62, 0.5, 0.05), Color(0.2, 0.27, 0.27), 0.0)
	m.box(Transform3D(Basis(Vector3.BACK, 0.7), Vector3(-0.2, 0.5, -0.306)), Vector3(0.4, 0.03, 0.01), Color(0.55, 0.62, 0.6), 0.0)   # трещина
	m.box(Transform3D(Basis(Vector3.BACK, -0.5), Vector3(-0.08, 0.42, -0.306)), Vector3(0.3, 0.025, 0.01), Color(0.55, 0.62, 0.6), 0.0)
	for y: float in [0.68, 0.52]:
		_b(m, Vector3(0.4, y, -0.28), Vector3(0.12, 0.1, 0.07), Color(0.62, 0.58, 0.46), 0.1)
	for y: float in [0.34, 0.27, 0.2]:
		_b(m, Vector3(0.4, y, -0.26), Vector3(0.16, 0.03, 0.03), col.darkened(0.55), 0.0)
	for x: float in [-0.36, 0.36]:
		_b(m, Vector3(x, 0.02, 0), Vector3(0.08, 0.1, 0.4), col.darkened(0.5), rusty)
	m.bar(Vector3(0.02, 0.86, 0.1), Vector3(-0.38, 1.42, 0.16), 0.035, Color(0.5, 0.5, 0.5), 0.3)
	m.bar(Vector3(0.06, 0.86, 0.1), Vector3(0.3, 1.2, 0.1), 0.035, Color(0.5, 0.5, 0.5), 0.3)
	m.bar(Vector3(0.3, 1.2, 0.1), Vector3(0.52, 1.16, 0.0), 0.035, Color(0.5, 0.5, 0.5), 0.3)

static func _washer(m: DeadTowerMesh, v: int, col: Color, rusty: float) -> void:
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	_b(m, Vector3(0, 0.5, 0.03), Vector3(0.82, 0.98, 0.68), col, rusty)
	_b(m, Vector3(0, 1.0, 0.02), Vector3(0.86, 0.06, 0.74), col.darkened(0.12), rusty)
	_b(m, Vector3(0, 0.87, -0.32), Vector3(0.78, 0.16, 0.05), col.darkened(0.25), rusty)
	for x: float in [0.12, 0.28]:
		_b(m, Vector3(x, 0.87, -0.36), Vector3(0.09, 0.09, 0.05), Color(0.2, 0.2, 0.2), 0.0)
	_oct(m, Vector3(0, 0.44, -0.32), face, 0.29, 0.06, col.darkened(0.4), rusty)
	_oct(m, Vector3(0, 0.44, -0.34), face, 0.215, 0.05, GLASS, 0.0)
	if v == 1:   # дверца висит
		var b := Basis(Vector3.UP, -1.8)
		_oct(m, Vector3(-0.3, 0.4, -0.36) + b * Vector3(-0.28, 0, 0), b * face, 0.28, 0.05, col.darkened(0.3), rusty)

static func _vending(m: DeadTowerMesh, v: int, col: Color, rusty: float) -> void:
	var dark := col.darkened(0.4)
	_b(m, Vector3(0, 1.02, 0.06), Vector3(1.2, 2.0, 0.78), col, rusty)
	_b(m, Vector3(0, 0.05, 0.04), Vector3(1.1, 0.12, 0.8), dark, rusty)
	_b(m, Vector3(-0.14, 1.2, -0.33), Vector3(0.78, 1.3, 0.05), Color(0.06, 0.07, 0.08), 0.0)
	for k in 4:   # полки, на них кое-что осталось
		var y := 0.68 + 0.31 * k
		_b(m, Vector3(-0.14, y, -0.36), Vector3(0.76, 0.03, 0.05), Color(0.5, 0.5, 0.48), 0.2)
		for q in 5:
			if posmod(hash([k, q, v]), 5) < 2:
				_b(m, Vector3(-0.44 + 0.15 * q, y + 0.09, -0.36), Vector3(0.09, 0.15, 0.05), [Color(0.75, 0.14, 0.1), Color(0.9, 0.7, 0.25), Color(0.25, 0.5, 0.55)][(k + q) % 3], 0.0)
	for e: Array in [[Vector3(-0.14, 1.88, -0.36), Vector3(0.9, 0.1, 0.1)], [Vector3(-0.14, 0.52, -0.36), Vector3(0.9, 0.1, 0.1)], [Vector3(-0.56, 1.2, -0.36), Vector3(0.09, 1.4, 0.1)], [Vector3(0.29, 1.2, -0.36), Vector3(0.09, 1.4, 0.1)]]:
		_b(m, e[0], e[1], col.lightened(0.06), rusty)
	_b(m, Vector3(-0.14, 0.3, -0.34), Vector3(0.7, 0.22, 0.05), Color(0.08, 0.08, 0.08), 0.0)
	_b(m, Vector3(0.46, 1.3, -0.35), Vector3(0.2, 0.42, 0.05), Color(0.6, 0.6, 0.56), 0.3)
	_b(m, Vector3(0.46, 1.38, -0.38), Vector3(0.12, 0.12, 0.03), Color(0.1, 0.1, 0.1), 0.0)
	_b(m, Vector3(0, 2.02, -0.02), Vector3(1.24, 0.12, 0.92), col.darkened(0.15), rusty)

static func _car(m: DeadTowerMesh, v: int, col: Color, rusty: float) -> void:
	var dark := col.darkened(0.35)
	var trim := Color(0.5, 0.5, 0.47)
	_b(m, Vector3(0, 0.62, 0), Vector3(1.78, 0.5, 4.1), col, rusty)
	_b(m, Vector3(0, 0.36, 0), Vector3(1.6, 0.16, 3.7), Color(0.14, 0.13, 0.12), 0.2)
	_b(m, Vector3(0, 0.89, 1.7), Vector3(1.66, 0.1, 0.72), col.lightened(0.04), rusty)
	# салон: стойки, крыша, тёмные стёкла
	_b(m, Vector3(0, 1.1, 0.35), Vector3(1.42, 0.44, 1.84), GLASS, 0.0)
	_b(m, Vector3(0, 1.36, 0.38), Vector3(1.5, 0.09, 1.76), col, rusty)
	for x: float in [-0.72, 0.72]:
		m.bar(Vector3(x, 0.86, -0.72), Vector3(x, 1.36, -0.46), 0.1, col, rusty)
		m.bar(Vector3(x, 0.86, 1.4), Vector3(x, 1.36, 1.2), 0.12, col, rusty)
		_b(m, Vector3(x, 1.1, 0.36), Vector3(0.1, 0.5, 0.1), col, rusty)
		for z: float in [-0.62, 0.36, 1.3]:   # щели дверей
			_b(m, Vector3(x * 1.237, 0.64, z), Vector3(0.02, 0.42, 0.03), dark.darkened(0.4), 0.0)
		for z: float in [-0.35, 0.6]:
			_b(m, Vector3(x * 1.25, 0.76, z + 0.35), Vector3(0.04, 0.05, 0.16), trim, 0.4)
	# капот приоткрыт, под ним темно
	_b(m, Vector3(0, 0.875, -1.38), Vector3(1.5, 0.03, 1.1), Color(0.08, 0.08, 0.08), 0.0)
	var up := Basis(Vector3.RIGHT, 0.5 if v == 0 else 0.0)
	m.box(Transform3D(up, Vector3(0, 0.92, -0.78) + up * Vector3(0, 0, -0.6)), Vector3(1.62, 0.07, 1.2), col.lightened(0.04), rusty + 0.1)
	for z: float in [-2.08, 2.08]:
		_b(m, Vector3(0, 0.5, z), Vector3(1.84, 0.17, 0.14), trim, rusty)
	_b(m, Vector3(0, 0.7, -2.06), Vector3(0.9, 0.18, 0.04), Color(0.1, 0.1, 0.1), 0.0)
	for x: float in [-0.66, 0.66]:
		_b(m, Vector3(x, 0.72, -2.06), Vector3(0.28, 0.2, 0.06), Color(0.82, 0.8, 0.66) if x < 0.0 else Color(0.1, 0.1, 0.1), 0.0)
		_b(m, Vector3(x, 0.72, 2.06), Vector3(0.3, 0.14, 0.05), Color(0.42, 0.1, 0.08), 0.0)
	var side := Basis(Vector3.BACK, PI * 0.5)
	for q: Array in [[-0.8, -1.3], [0.8, -1.3], [-0.8, 1.3], [0.8, 1.3]]:
		var at := Vector3(q[0], 0.32, q[1])
		_oct(m, at + Vector3(signf(q[0]) * 0.055, 0.1, 0), side, 0.42, 0.1, Color(0.06, 0.06, 0.06), 0.0)   # арка
		if q[0] > 0.0 and q[1] < 0.0:
			_oct(m, at, side, 0.13, 0.22, trim.darkened(0.3), 0.6)   # колеса нет
			continue
		_oct(m, at + Vector3(signf(q[0]) * 0.03, 0, 0), side, 0.33, 0.24, Color(0.13, 0.13, 0.13), 0.0)
		_oct(m, at + Vector3(signf(q[0]) * 0.05, 0, 0), side, 0.17, 0.24, trim, rusty)

## мох: шапка сверху, плети по бокам, кочки у земли
static func moss(shape: int, v: int) -> VoxGrid:
	var rng := RandomNumberGenerator.new()
	rng.seed = 200 + shape * 7 + v
	var s: Vector3 = SIZE[shape]
	var w := s.x * 0.5
	var l := s.z * 0.5
	var high := s.y
	if shape == 0:
		high = 0.78 if v == 2 else 1.08
	elif shape == 1:
		high = 1.02
	elif shape == 3:
		high = 0.88
	elif shape == 6:
		high = 0.92
	if shape == 0 and v == 2:
		w = 0.52
		l = 0.38
	var g := DeadTowerMesh.grid(maxf(w, l) + 0.5, s.y + 0.5)
	var big := shape == 6
	for k in 5 if big else 2:
		DeadTowerMesh._tuft(g, Vector3(w * rng.randf_range(-0.7, 0.9), high, l * rng.randf_range(-0.6, 0.95)), rng.randf_range(0.2, 0.42 if big else 0.27), rng)
	if big:   # на крыше
		for k in 4:
			DeadTowerMesh._tuft(g, Vector3(rng.randf_range(-0.6, 0.6), 1.4, rng.randf_range(-0.3, 1.2)), rng.randf_range(0.22, 0.45), rng)
	for k in 5 if big else 2:
		var side := 1.0 if rng.randf() < 0.65 else -1.0
		DeadTowerMesh._vine(g, Vector3(side * (w + 0.03), high, l * rng.randf_range(-0.8, 0.9)), rng.randf_range(0.25, high * 0.8), rng)
	for k in 9 if big else 3:   # у земли
		var a := rng.randf() * TAU
		DeadTowerMesh._tuft(g, Vector3(clampf(cos(a) * 1.5, -1.0, 1.0) * w, 0.04, clampf(sin(a) * 1.5, -1.0, 1.0) * l), rng.randf_range(0.17, 0.34), rng)
	return g
