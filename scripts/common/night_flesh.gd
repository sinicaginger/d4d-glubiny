class_name NightFlesh
extends RefCounted
## МЯСНЫЕ МОНСТРЫ: во что ночью превращаются мобы. Какой кому — kind_of(), лепка — FleshMesh, движение — NightLook.step().
## Всё в росте 1 и лицом к +Z; под рост моба увеличивает NightLook. Кусок: [сетка, где крепится, как движется, числа…].

const LUMP := "lump"      # туша с рёбрами вместо зубов
const HOUND := "hound"    # зверь без кожи, голова раскрывается лепестками
const HULK := "hulk"      # громила: одна рука огромная, пасть на груди
const HAND := "hand"      # паук-кисть на пальцах
const WING := "wing"      # летун на рваных перепонках
const DRIFT := "drift"    # парящий хребет с кишками
const TRUNK := "trunk"    # мясной пень: кольцо зубов сверху, корни из костей
const EYE := "eye"        # один большой глаз на жилах
const CAP := "cap"        # мозг на ножке
const OWN := {"stump": TRUNK, "ember": EYE, "slime": LUMP}   # кому точно известно, остальные — по телу

static func kind_of(id: String, shape: String, legs: int) -> String:
	if OWN.has(id):
		return OWN[id]
	match shape:
		"blob": return LUMP
		"beast": return HOUND
		"biped": return HULK
		"bug": return HAND
		"flyer": return WING
		"ghost": return DRIFT
		"shroom": return CAP
	if legs >= 6:
		return HAND
	if legs >= 3:
		return HOUND
	if legs == 2:
		return HULK
	return [LUMP, EYE, TRUNK, DRIFT][absi(hash(id)) % 4]

static func build(kind: String, seed_: int, flesh: Color, mat: Material) -> Dictionary:
	var b := Kit.new()
	b.rng.seed = seed_
	b.mat = mat
	b.sd = seed_
	b.M = flesh.lerp(Color(0.80, 0.25, 0.27), 0.65)
	b.D = b.M.lerp(Color(0.33, 0.07, 0.17), 0.6)
	b.P = b.M.lerp(Color(0.95, 0.62, 0.58), 0.65)
	b.K = Color(0.16, 0.02, 0.07)
	b.call(kind)
	return {"parts": b.parts, "top": b.top, "wide": b.wide}

class Kit:
	extends RefCounted
	var rng := RandomNumberGenerator.new()
	var mat: Material
	var sd := 0
	var parts: Array = []
	var top := 1.0
	var wide := 1.0
	var M: Color
	var D: Color
	var P: Color
	var K: Color
	const B := Color(0.88, 0.80, 0.62)
	const W := Color(0.90, 0.84, 0.72)
	const I := Color(0.9, 0.0, 0.0)

	func add(f: FleshMesh, at: Vector3, how: String, a: Variant = 0.0, c: Variant = 0.0) -> void:
		parts.append([f.mesh(mat, sd + parts.size()), at, how, a, c])

	# ряд зубов по дуге вокруг середины at: от угла a0 до a1, растут к середине
	func teeth(f: FleshMesh, at: Vector3, rx: float, ry: float, a0: float, a1: float, n: int, long: float, z := 0.0) -> void:
		for i in n:
			var a := lerpf(a0, a1, float(i) / float(maxi(1, n - 1)))
			var d := Vector3(cos(a) * rx, sin(a) * ry, 0.0)
			var l := long * rng.randf_range(0.7, 1.15)
			f.spike(at + d * 1.06, at + d * (1.0 - l / maxf(d.length(), 0.01)) + Vector3(0, 0, z), 0.020 + long * 0.10, B)

	func tail(at: Vector3, to: Vector3, r: float, col: Color, amp: float, ph: float, hook := false) -> void:
		var e := Vector3.ONE * (to.length() * 0.3 + r + 0.1)
		var f := FleshMesh.new(Vector3.ZERO.min(to) - e, Vector3.ZERO.max(to) + e, 0.03)
		f.lump = 0.01
		var side := to.cross(Vector3(0.3, 0.2, 0.9)).normalized() * to.length() * 0.16
		f.chain([Vector3.ZERO, to * 0.35 + side, to * 0.7 - side, to], r, r * 0.35, col)
		if hook:
			f.spike(to * 0.96, to * 1.3 + side, r * 0.8, B)
		add(f, at, "sway", amp, ph)

	func leg(at: Vector3, knee: Vector3, foot: Vector3, r: float, sx: float, ph: float, claws := 2) -> void:
		var e := Vector3.ONE * (r + 0.12)
		var f := FleshMesh.new(Vector3.ZERO.min(knee).min(foot) - e, Vector3.ZERO.max(knee).max(foot) + e, 0.032)
		f.ball(knee * 0.35, Vector3.ONE * r * 1.35, M)
		f.limb(Vector3.ZERO, knee, r * 1.1, r * 0.65, M)
		f.limb(knee, foot, r * 0.7, r * 0.42, D)
		f.ball(knee, Vector3.ONE * r * 0.75, P, 0.03)
		f.spike(knee, knee + (knee - foot).normalized() * r * 1.6 + Vector3(sx, 0, 0) * r * 0.6, r * 0.35, B)
		for i in claws:
			var u := (float(i) - float(claws - 1) * 0.5) * 0.7
			f.spike(foot + Vector3(0, r * 0.2, 0), foot + Vector3(u * r * 2.2, -r * 0.3, r * 2.0), r * 0.36, B)
		add(f, at, "leg", sx, ph)

	func lump() -> void:
		wide = 1.25
		var f := FleshMesh.new(Vector3(-0.75, -0.05, -0.65), Vector3(0.75, 1.1, 0.75), 0.04)
		f.lump = 0.05
		f.ball(Vector3(0, 0.44, 0), Vector3(0.52, 0.44, 0.46), M)
		f.ball(Vector3(0.12, 0.80, -0.06), Vector3(0.28, 0.24, 0.27), M, 0.15)
		f.ball(Vector3(-0.27, 0.72, 0.02), Vector3(0.18, 0.17, 0.18), P, 0.12)
		for i in 9:   # складки растеклись по земле
			var a := TAU * i / 9.0 + rng.randf() * 0.4
			f.ball(Vector3(cos(a) * 0.48, 0.09, sin(a) * 0.42), Vector3(0.18, 0.12, 0.18) * rng.randf_range(0.8, 1.25), [M, D, P][i % 3], 0.1)
		f.hole(Vector3(0, 0.44, 0.44), Vector3(0.22, 0.34, 0.30), K)
		# рёбра держат рану раскрытой
		for i in 5:
			var y := 0.20 + i * 0.12
			var w := 0.27 * sqrt(1.0 - pow((y - 0.44) / 0.42, 2.0)) + 0.03
			for sx: float in [-1.0, 1.0]:
				f.spike(Vector3(sx * (w + 0.05), y + 0.03, 0.36), Vector3(sx * 0.035, y - 0.02 + 0.03 * sx, 0.55), 0.034, B, Vector3(sx * 0.04, 0, 0.10))
		f.eye(Vector3(0.19, 0.87, 0.17), 0.095, Vector3(0.1, 0.1, 1), W, I)
		f.eye(Vector3(-0.29, 0.78, 0.17), 0.055, Vector3(-0.2, 0.1, 1), W, I)
		f.eye(Vector3(0.02, 0.92, 0.13), 0.042, Vector3(0, 0.3, 1), W, I)
		add(f, Vector3.ZERO, "breath", 0.05)
		var t := FleshMesh.new(Vector3(-0.15, -0.35, -0.1), Vector3(0.15, 0.15, 0.55), 0.03)
		t.lump = 0.01
		t.chain([Vector3.ZERO, Vector3(0, 0.0, 0.18), Vector3(0.03, -0.10, 0.32), Vector3(0.0, -0.26, 0.36)], 0.08, 0.035, P)
		add(t, Vector3(0, 0.34, 0.22), "sway", 0.18, 0.0)
		tail(Vector3(-0.4, 0.5, 0.0), Vector3(-0.42, 0.18, 0.18), 0.06, D, 0.35, 1.0, true)
		tail(Vector3(0.42, 0.55, -0.05), Vector3(0.40, 0.28, 0.12), 0.055, M, 0.35, 2.4, true)

	func hound() -> void:
		wide = 0.8
		top = 1.05
		var f := FleshMesh.new(Vector3(-0.42, 0.25, -0.85), Vector3(0.42, 1.12, 0.6), 0.04)
		f.lump = 0.035
		f.ball(Vector3(0, 0.70, 0.18), Vector3(0.24, 0.27, 0.33), M)
		f.ball(Vector3(0, 0.62, -0.32), Vector3(0.17, 0.19, 0.33), D, 0.12)
		f.ball(Vector3(0, 0.66, -0.58), Vector3(0.18, 0.20, 0.18), M, 0.1)
		f.limb(Vector3(0, 0.78, 0.35), Vector3(0, 0.86, 0.56), 0.15, 0.11, M, 0.1)
		for i in 5:   # рёбра наружу
			for sx: float in [-1.0, 1.0]:
				var z := 0.20 - i * 0.11
				f.spike(Vector3(sx * 0.13, 0.84 - i * 0.02, z), Vector3(sx * 0.13, 0.44 + i * 0.03, z + 0.03), 0.026, B, Vector3(sx * 0.17, 0, 0))
		for i in 8:   # хребет
			var z := 0.35 - i * 0.13
			f.spike(Vector3(0, 0.90 - i * 0.022, z), Vector3(0, 1.09 - i * 0.035, z - 0.09), 0.034, B)
		add(f, Vector3.ZERO, "breath", 0.03)
		# голова: глотка и пять лепестков
		var g := FleshMesh.new(Vector3(-0.2, -0.2, -0.15), Vector3(0.2, 0.2, 0.25), 0.03)
		g.ball(Vector3.ZERO, Vector3(0.14, 0.14, 0.12), M)
		g.hole(Vector3(0, 0, 0.10), Vector3(0.10, 0.10, 0.12), K)
		teeth(g, Vector3(0, 0, 0.09), 0.10, 0.10, 0.0, TAU * 0.92, 12, 0.05, 0.02)
		add(g, Vector3(0, 0.87, 0.60), "still")
		for i in 5:
			var a := TAU * i / 5.0 + PI * 0.5
			var d := Vector3(cos(a), sin(a), 0)
			var p := FleshMesh.new(Vector3(-0.32, -0.32, -0.08), Vector3(0.32, 0.32, 0.46), 0.03)
			p.lump = 0.012
			p.limb(Vector3.ZERO, d * 0.05 + Vector3(0, 0, 0.17), 0.055, 0.075, M)
			p.limb(d * 0.05 + Vector3(0, 0, 0.17), Vector3(0, 0, 0.36) - d * 0.02, 0.075, 0.02, D)
			for j in 5:
				var z := 0.08 + j * 0.055
				p.spike(d * (0.02 - j * 0.004) + Vector3(0, 0, z), d * -0.09 + Vector3(0, 0, z + 0.02), 0.017, B)
			add(p, Vector3(0, 0.87, 0.64) + d * 0.10, "petal", Vector3(-d.y, d.x, 0), 1.25)
		for i in 4:
			var sx := -1.0 if i % 2 == 0 else 1.0
			var fr := i < 2
			leg(Vector3(sx * 0.17, 0.62, 0.26 if fr else -0.56), Vector3(sx * 0.07, -0.22, -0.10 if fr else 0.13), Vector3(sx * 0.05, -0.58, 0.05 if fr else -0.06), 0.085, sx, 0.0 if i == 0 or i == 3 else PI, 3)
		tail(Vector3(0, 0.70, -0.72), Vector3(0, 0.18, -0.55), 0.05, D, 0.4, 0.0, true)

	func hulk() -> void:
		wide = 1.0
		top = 1.05
		var f := FleshMesh.new(Vector3(-0.5, 0.25, -0.35), Vector3(0.5, 1.12, 0.42), 0.036)
		f.lump = 0.035
		f.ball(Vector3(0, 0.62, 0), Vector3(0.25, 0.26, 0.19), M)
		f.ball(Vector3(0, 0.42, 0), Vector3(0.17, 0.13, 0.14), D, 0.08)
		f.ball(Vector3(0.24, 0.80, -0.02), Vector3(0.19, 0.17, 0.17), M, 0.1)
		f.ball(Vector3(-0.21, 0.74, 0), Vector3(0.12, 0.11, 0.12), P, 0.08)
		f.ball(Vector3(0.05, 0.88, -0.09), Vector3(0.22, 0.12, 0.13), D, 0.1)
		f.limb(Vector3(-0.05, 0.83, 0.05), Vector3(-0.09, 0.92, 0.13), 0.08, 0.07, M, 0.05)
		f.ball(Vector3(-0.10, 0.95, 0.15), Vector3(0.105, 0.11, 0.11), P, 0.04)
		f.hole(Vector3(-0.01, 0.60, 0.19), Vector3(0.15, 0.21, 0.14), K)
		for i in 4:
			var y := 0.46 + i * 0.09
			for sx: float in [-1.0, 1.0]:
				f.spike(Vector3(sx * 0.17 - 0.01, y + 0.02, 0.14), Vector3(sx * 0.025 - 0.01, y - 0.015, 0.23), 0.024, B, Vector3(sx * 0.02, 0, 0.07))
		# лица нет: один глаз и челюсть висит на жилах
		f.eye(Vector3(-0.07, 0.98, 0.235), 0.045, Vector3(0.1, 0, 1), W, I)
		f.eye(Vector3(-0.16, 0.955, 0.215), 0.028, Vector3(-0.3, 0, 1), W, I)
		for i in 5:
			f.spike(Vector3(-0.155 + i * 0.028, 0.90, 0.245), Vector3(-0.155 + i * 0.028, 0.84, 0.26), 0.012, B)
		for i in 5:
			f.spike(Vector3(0.10 + i * 0.05, 0.94 - i * 0.01, -0.12), Vector3(0.12 + i * 0.075, 1.09 - i * 0.035, -0.22), 0.026, B)
		add(f, Vector3.ZERO, "breath", 0.03)
		var j := FleshMesh.new(Vector3(-0.12, -0.12, -0.06), Vector3(0.12, 0.06, 0.16), 0.028)
		j.lump = 0.01
		j.limb(Vector3(-0.055, 0, 0), Vector3(-0.03, -0.045, 0.085), 0.03, 0.03, M)
		j.limb(Vector3(0.055, 0, 0), Vector3(0.03, -0.045, 0.085), 0.03, 0.03, M)
		for i in 4:
			j.spike(Vector3(-0.04 + i * 0.027, -0.04, 0.09), Vector3(-0.04 + i * 0.027, 0.02, 0.105), 0.012, B)
		add(j, Vector3(-0.10, 0.885, 0.15), "jaw", 0.6)
		# руки: левая тонкая и длинная, правая — молот из мяса с костями
		var a := FleshMesh.new(Vector3(-0.2, -0.75, -0.2), Vector3(0.35, 0.18, 0.3), 0.036)
		a.lump = 0.03
		a.limb(Vector3.ZERO, Vector3(0.12, -0.28, 0.0), 0.12, 0.10, M)
		a.limb(Vector3(0.12, -0.28, 0.0), Vector3(0.10, -0.52, 0.08), 0.11, 0.15, D)
		a.ball(Vector3(0.10, -0.57, 0.09), Vector3(0.17, 0.14, 0.16), M)
		for i in 4:
			a.spike(Vector3(0.0 + i * 0.065, -0.63, 0.16), Vector3(-0.02 + i * 0.085, -0.75, 0.25), 0.034, B)
		a.spike(Vector3(0.2, -0.40, 0.02), Vector3(0.33, -0.28, -0.05), 0.03, B)
		add(a, Vector3(0.32, 0.78, 0.0), "arm", 1.0, 0.0)
		var l := FleshMesh.new(Vector3(-0.25, -0.75, -0.15), Vector3(0.12, 0.1, 0.35), 0.032)
		l.lump = 0.015
		l.chain([Vector3.ZERO, Vector3(-0.12, -0.27, -0.03), Vector3(-0.07, -0.56, 0.12)], 0.065, 0.035, P)
		for i in 3:
			l.spike(Vector3(-0.09 + i * 0.025, -0.55, 0.13), Vector3(-0.13 + i * 0.05, -0.74, 0.20), 0.018, B, Vector3(0, 0, 0.03))
		add(l, Vector3(-0.27, 0.76, 0.0), "arm", -1.0, PI)
		for sx: float in [-1.0, 1.0]:
			leg(Vector3(sx * 0.12, 0.40, 0), Vector3(sx * 0.05, -0.17, 0.06), Vector3(sx * 0.04, -0.37, -0.02), 0.085, sx, 0.0 if sx < 0 else PI, 3)

	func hand() -> void:
		wide = 1.7
		top = 0.95
		var f := FleshMesh.new(Vector3(-0.45, 0.22, -0.6), Vector3(0.45, 1.0, 0.5), 0.038)
		f.lump = 0.035
		f.ball(Vector3(0, 0.52, 0.02), Vector3(0.32, 0.20, 0.34), M)
		f.limb(Vector3(0, 0.56, -0.24), Vector3(0, 0.80, -0.46), 0.17, 0.14, D, 0.1)   # обрубок запястья
		f.hole(Vector3(0, 0.89, -0.54), Vector3(0.09, 0.09, 0.09), K)
		f.spike(Vector3(0.02, 0.78, -0.44), Vector3(0.05, 0.99, -0.60), 0.055, B)
		f.spike(Vector3(-0.05, 0.76, -0.42), Vector3(-0.08, 0.93, -0.56), 0.04, B)
		f.hole(Vector3(0, 0.46, 0.34), Vector3(0.21, 0.10, 0.17), K)
		teeth(f, Vector3(0, 0.46, 0.33), 0.21, 0.10, 0.2, PI - 0.2, 8, 0.10, 0.03)
		teeth(f, Vector3(0, 0.46, 0.33), 0.21, 0.10, PI + 0.2, TAU - 0.2, 8, 0.10, 0.03)
		for q: Array in [[-0.15, 0.66, 0.23, 0.065], [0.10, 0.70, 0.18, 0.085], [-0.03, 0.62, 0.31, 0.04], [0.22, 0.60, 0.24, 0.045], [-0.05, 0.74, 0.10, 0.05]]:
			f.eye(Vector3(q[0], q[1], q[2]), q[3], Vector3(q[0] * 1.5, 0.35, 1), W, I)
		add(f, Vector3.ZERO, "breath", 0.03)
		for i in 6:
			var sx := -1.0 if i % 2 == 0 else 1.0
			var fz := 1.0 - float(i / 2)
			leg(Vector3(sx * 0.24, 0.52, fz * 0.20), Vector3(sx * 0.30, 0.26, fz * 0.18), Vector3(sx * 0.52, -0.50, fz * 0.38 + 0.04), 0.075, sx, PI * float((i / 2 + i) % 2), 1)

	func wing() -> void:
		wide = 1.8
		var f := FleshMesh.new(Vector3(-0.4, 0.0, -0.4), Vector3(0.4, 1.0, 0.5), 0.036)
		f.lump = 0.03
		f.ball(Vector3(0, 0.55, 0), Vector3(0.24, 0.28, 0.24), M)
		f.ball(Vector3(0, 0.30, -0.05), Vector3(0.15, 0.22, 0.15), D, 0.1)
		f.hole(Vector3(0, 0.52, 0.24), Vector3(0.17, 0.17, 0.16), K)
		teeth(f, Vector3(0, 0.52, 0.22), 0.165, 0.165, 0.0, TAU * 0.94, 15, 0.11, 0.05)
		f.eye(Vector3(-0.14, 0.76, 0.13), 0.065, Vector3(-0.4, 0.3, 1), W, I)
		f.eye(Vector3(0.12, 0.79, 0.10), 0.085, Vector3(0.3, 0.3, 1), W, I)
		add(f, Vector3.ZERO, "breath", 0.04)
		for sx: float in [-1.0, 1.0]:
			var w := FleshMesh.new(Vector3(-1.0, -0.55, -0.15), Vector3(1.0, 0.5, 0.15), 0.036)
			w.lump = 0.008
			var tips: Array = [Vector3(sx * 0.85, 0.05, 0), Vector3(sx * 0.72, -0.28, 0), Vector3(sx * 0.45, -0.45, 0), Vector3(sx * 0.15, -0.42, 0)]
			var el := Vector3(sx * 0.38, 0.30, 0)
			w.limb(Vector3.ZERO, el, 0.06, 0.045, M)
			for i in tips.size():
				w.limb(el, tips[i], 0.034, 0.02, B.lerp(M, 0.6), 0.02)
				w.spike(tips[i] * 0.97, tips[i] * 1.12, 0.018, B)
			for i in 3:   # перепонка между пальцами, с дырами
				for k in 7:
					var t := 0.22 + k * 0.11
					w.limb(el.lerp(tips[i], t), el.lerp(tips[i + 1], t), 0.022, 0.022, D, 0.03)
				w.hole(el.lerp((tips[i] + tips[i + 1]) * 0.5, rng.randf_range(0.5, 0.8)), Vector3(0.05, 0.075, 0.1), K)
			add(w, Vector3(sx * 0.18, 0.62, -0.08), "wing", sx)
		for i in 3:
			tail(Vector3(-0.08 + i * 0.08, 0.18, -0.03), Vector3(-0.10 + i * 0.1, -0.36, -0.08), 0.032, [P, D, M][i], 0.3, i * 1.7, i == 1)

	func drift() -> void:
		wide = 0.9
		top = 1.05
		var f := FleshMesh.new(Vector3(-0.45, 0.2, -0.4), Vector3(0.45, 1.1, 0.45), 0.036)
		f.lump = 0.03
		f.chain([Vector3(0, 0.86, -0.02), Vector3(0, 0.62, -0.10), Vector3(0, 0.38, -0.06), Vector3(0, 0.22, 0)], 0.10, 0.05, D)
		f.ball(Vector3(0, 0.88, 0.03), Vector3(0.18, 0.19, 0.19), P, 0.06)
		f.ball(Vector3(0, 0.66, -0.03), Vector3(0.21, 0.13, 0.15), M, 0.08)
		f.hole(Vector3(0, 0.80, 0.20), Vector3(0.10, 0.17, 0.13), K)
		teeth(f, Vector3(0, 0.80, 0.17), 0.10, 0.165, 0.0, TAU * 0.93, 13, 0.06, 0.03)
		f.eye(Vector3(-0.10, 0.98, 0.15), 0.055, Vector3(-0.3, 0.2, 1), W, I)
		f.eye(Vector3(0.10, 0.99, 0.14), 0.055, Vector3(0.3, 0.2, 1), W, I)
		for i in 4:
			for sx: float in [-1.0, 1.0]:
				f.spike(Vector3(sx * 0.05, 0.62 - i * 0.09, -0.09), Vector3(sx * 0.07, 0.54 - i * 0.09, 0.17), 0.024, B, Vector3(sx * (0.20 - i * 0.025), 0, 0))
		f.ball(Vector3(0.02, 0.48, 0.02), Vector3(0.09, 0.08, 0.08), M, 0.02)   # сердце за рёбрами
		add(f, Vector3.ZERO, "breath", 0.03)
		for i in 5:
			var a := TAU * i / 5.0
			tail(Vector3(cos(a) * 0.07, 0.28, sin(a) * 0.06), Vector3(cos(a) * 0.17, -0.42 - 0.08 * (i % 2), sin(a) * 0.15), 0.045, [P, M, D][i % 3], 0.3, i * 1.3)
		for sx: float in [-1.0, 1.0]:
			var l := FleshMesh.new(Vector3(-0.4, -0.45, -0.15), Vector3(0.4, 0.2, 0.55), 0.032)
			l.lump = 0.012
			l.chain([Vector3.ZERO, Vector3(sx * 0.18, -0.14, 0.05), Vector3(sx * 0.13, -0.20, 0.32)], 0.055, 0.032, M)
			for i in 4:
				l.spike(Vector3(sx * 0.13 + (i - 1.5) * 0.024, -0.20, 0.32), Vector3(sx * 0.13 + (i - 1.5) * 0.06, -0.30, 0.50), 0.017, B, Vector3(0, 0.05, 0))
			add(l, Vector3(sx * 0.17, 0.70, 0), "arm", sx, 0.0 if sx < 0 else PI)

	func trunk() -> void:
		wide = 1.2
		top = 1.1
		var f := FleshMesh.new(Vector3(-0.55, 0.0, -0.55), Vector3(0.55, 1.1, 0.6), 0.038)
		f.lump = 0.045
		f.limb(Vector3(0, 0.20, 0), Vector3(0, 0.78, 0), 0.36, 0.33, M)
		f.ball(Vector3(0, 0.84, 0), Vector3(0.40, 0.12, 0.40), P, 0.06)   # губа вокруг пасти
		f.hole(Vector3(0, 1.04, 0.0), Vector3(0.24, 0.34, 0.24), K)
		for r in 2:
			for i in 14 - r * 4:
				var a := TAU * i / float(14 - r * 4) + r * 0.2
				var d := Vector3(cos(a), 0, sin(a))
				f.spike(d * (0.29 - r * 0.09) + Vector3(0, 0.90 - r * 0.10, 0.0), d * (0.17 - r * 0.06) + Vector3(0, 1.06 - r * 0.13 + rng.randf() * 0.04, 0.02), 0.032, B)
		# кора слезла: рана спереди, из неё смотрит глаз
		f.hole(Vector3(-0.03, 0.50, 0.38), Vector3(0.20, 0.17, 0.12), K)
		f.eye(Vector3(-0.03, 0.50, 0.29), 0.135, Vector3(0, 0.05, 1), W, I)
		f.eye(Vector3(0.24, 0.66, 0.26), 0.05, Vector3(0.6, 0.1, 1), W, I)
		f.eye(Vector3(-0.27, 0.29, 0.25), 0.045, Vector3(-0.6, 0, 1), W, I)
		for i in 5:
			f.spike(Vector3(-0.18 + i * 0.075, 0.33 - 0.03 * sin(i * 0.78), 0.34), Vector3(-0.17 + i * 0.07, 0.42, 0.44), 0.022, B)
		for i in 5:
			f.spike(Vector3(-0.18 + i * 0.075, 0.67 + 0.02 * sin(i * 0.78), 0.33), Vector3(-0.17 + i * 0.07, 0.58, 0.43), 0.022, B)
		add(f, Vector3.ZERO, "breath", 0.03)
		for i in 3:   # языки из пасти
			var a := TAU * i / 3.0 + 0.5
			tail(Vector3(cos(a) * 0.08, 0.82, sin(a) * 0.08), Vector3(cos(a) * 0.36, 0.42 - 0.06 * i, sin(a) * 0.30 + 0.06), 0.05, [P, M, M][i], 0.38, i * 2.1, i > 0)
		for i in 6:   # корни-лапы
			var sx := -1.0 if i % 2 == 0 else 1.0
			var a := [0.75, 0.05, -0.8][i / 2] as float
			var d := Vector3(sx * cos(a), 0, sin(a))
			leg(d * 0.27 + Vector3(0, 0.24, 0), d * 0.24 + Vector3(0, 0.10, 0), d * 0.38 + Vector3(0, -0.22, 0), 0.085, sx, PI * float((i / 2 + i) % 2), 1)

	func eye() -> void:
		wide = 1.3
		top = 1.05
		var f := FleshMesh.new(Vector3(-0.5, 0.15, -0.5), Vector3(0.5, 1.15, 0.5), 0.036)
		f.lump = 0.03
		f.ball(Vector3(0, 0.62, -0.05), Vector3(0.35, 0.35, 0.33), M)
		f.hole(Vector3(0, 0.63, 0.30), Vector3(0.29, 0.21, 0.24), K)
		f.eye(Vector3(0, 0.63, 0.08), 0.25, Vector3(0.05, 0.0, 1), W, I)
		for sy: float in [-1.0, 1.0]:   # веки с зубами-ресницами
			for i in 9:
				var u := (i - 4) / 4.0
				var y := 0.63 + sy * 0.22 * sqrt(maxf(0.05, 1.0 - u * u * 0.9))
				f.spike(Vector3(u * 0.27, y, 0.25 - u * u * 0.05), Vector3(u * 0.24, y - sy * 0.12, 0.36 - u * u * 0.07), 0.024, B)
		for i in 5:   # сосуды рвутся вверх, как языки пламени
			tail(Vector3(-0.18 + i * 0.09, 0.90 - absf(i - 2) * 0.04, -0.08), Vector3(-0.10 + i * 0.05, 0.30 - absf(i - 2) * 0.07, -0.12), 0.05, [D, M, P, M, D][i], 0.3, i * 1.9)
		add(f, Vector3.ZERO, "breath", 0.04)
		for i in 6:
			var sx := -1.0 if i % 2 == 0 else 1.0
			var a := [0.8, 0.0, -0.8][i / 2] as float
			var d := Vector3(sx * cos(a), 0, sin(a))
			leg(d * 0.22 + Vector3(0, 0.42, -0.05), d * 0.26 + Vector3(0, 0.10, 0), d * 0.38 + Vector3(0, -0.40, 0), 0.05, sx, PI * float((i / 2 + i) % 2), 1)

	func cap() -> void:
		wide = 1.15
		var f := FleshMesh.new(Vector3(-0.6, 0.0, -0.6), Vector3(0.6, 1.1, 0.6), 0.04)
		f.lump = 0.02
		f.limb(Vector3(0, 0.12, 0), Vector3(0, 0.6, 0), 0.20, 0.16, D)
		for sx: float in [-1.0, 1.0]:   # извилины
			for i in 16:
				var a := i * 0.75
				var r := 0.40 * sqrt((i + 1) / 16.0)
				f.ball(Vector3(sx * (0.05 + absf(cos(a)) * r), 0.98 - r * r * 1.7, sin(a) * r), Vector3(0.12, 0.10, 0.12), P if i % 3 else M, 0.015)
		f.ball(Vector3(0, 0.74, 0), Vector3(0.40, 0.16, 0.40), M, 0.04)
		f.hole(Vector3(0, 0.40, 0.22), Vector3(0.13, 0.15, 0.13), K)
		teeth(f, Vector3(0, 0.40, 0.17), 0.13, 0.15, 0.0, TAU * 0.93, 12, 0.09, 0.03)
		f.eye(Vector3(-0.15, 0.63, 0.30), 0.065, Vector3(-0.2, -0.1, 1), W, I)
		f.eye(Vector3(0.14, 0.62, 0.31), 0.085, Vector3(0.2, -0.1, 1), W, I)
		add(f, Vector3.ZERO, "breath", 0.05)
		for i in 6:
			var a := TAU * i / 6.0 + 0.3
			tail(Vector3(cos(a) * 0.34, 0.66, sin(a) * 0.34), Vector3(cos(a) * 0.12, -0.34 - 0.08 * (i % 2), sin(a) * 0.12), 0.032, [D, P][i % 2], 0.3, i * 1.1)
		for i in 4:
			var sx := -1.0 if i % 2 == 0 else 1.0
			var fz := 1.0 if i < 2 else -1.0
			leg(Vector3(sx * 0.12, 0.22, fz * 0.10), Vector3(sx * 0.16, 0.06, fz * 0.10), Vector3(sx * 0.26, -0.20, fz * 0.2), 0.065, sx, 0.0 if i == 0 or i == 3 else PI, 2)
