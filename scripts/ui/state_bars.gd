extends Control
## СОСТОЯНИЕ ГЕРОЯ слева внизу, без слов: температура (градусник, от холода к жару) и бодрость (Zz).
## mode 0 — видно, только когда меняется или уже опасно; 1 — всегда. Числа даёт 12b_world.gd (_needs_tick).
## Редкое и временное (отвар, выспался дома) — своей строкой с подписью.

const NeedLine := preload("res://scripts/ui/need_line.gd")
const BAR := 120.0
const ROW := 24.0
const STAY := 5.0          # сколько держится после перемены
const STEP := 0.1          # перемена — это десятая часть полоски

var mode := 0
var _rows := {}            # ключ → {v, step, t, a, text, col, on}

## list: [{key, v, text, col}]; key: "temp" — от середины −1..1, "rest" — 0..1, остальное — временное, 0..1
func put(list: Array) -> void:
	for k: String in _rows:
		_rows[k]["on"] = false
	for it: Dictionary in list:
		var k: String = it["key"]
		var v: float = it["v"]
		if not _rows.has(k):
			_rows[k] = {"v": v, "step": v, "t": 0.0 if k in ["temp", "rest"] else STAY, "a": 0.0}
		var r: Dictionary = _rows[k]
		r["v"] = v
		r["on"] = true
		r["text"] = it.get("text", "")
		r["col"] = it.get("col", NeedLine.REST)
		if absf(v - float(r["step"])) >= STEP:
			r["step"] = v
			r["t"] = STAY

static func bad(key: String, v: float) -> bool:
	return absf(v) > 0.5 if key == "temp" else key == "rest" and v < 0.35

func _init() -> void:
	name = "StateBars"
	set_meta("look_glass", true)   # рисует свою подложку
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 20.0
	offset_right = 420.0
	offset_top = -140.0
	offset_bottom = -20.0

func _process(delta: float) -> void:
	var was := 0.0
	for k: String in _rows.keys():
		var r: Dictionary = _rows[k]
		r["t"] = maxf(0.0, float(r["t"]) - delta)
		var show_: bool = r["on"] and (mode == 1 or bad(k, r["v"]) or float(r["t"]) > 0.0)
		r["a"] = move_toward(float(r["a"]), 1.0 if show_ else 0.0, delta * 1.6)
		was += float(r["a"])
		if not bool(r["on"]) and float(r["a"]) <= 0.0:
			_rows.erase(k)
	if was > 0.0 or visible:
		visible = was > 0.0
		queue_redraw()

func _draw() -> void:
	var y := size.y
	for k: String in ["rest", "temp"] + _rows.keys().filter(func(q: String) -> bool: return not q in ["rest", "temp"]):
		if not _rows.has(k) or float(_rows[k]["a"]) <= 0.0:
			continue
		var r: Dictionary = _rows[k]
		var a := smoothstep(0.0, 1.0, float(r["a"]))
		y -= ROW * a
		var v: float = r["v"]
		var mid := y + ROW * 0.5
		var hot := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006) if (absf(v) > 0.75 if k == "temp" else k == "rest" and v < 0.2) else 0.0   # совсем плохо — дышит
		draw_style_box(_back(a), Rect2(0.0, y + 1.0, BAR + 48.0, ROW - 3.0))
		var x := 36.0
		if k == "temp":
			_temp(Vector2(17.0, mid - 0.5), v, a)
			_track(x, mid, a)
			var at := x + BAR * (0.5 + 0.5 * clampf(v, -1.0, 1.0))
			draw_circle(Vector2(at, mid), 5.5 + hot * 1.5, Color(0.05, 0.05, 0.08, 0.7 * a), true, -1.0, true)
			draw_circle(Vector2(at, mid), 4.0 + hot * 1.5, Color(1.0, 0.98, 0.94, a), true, -1.0, true)
		else:
			var c: Color = (NeedLine.LOW if v < 0.25 else NeedLine.REST) if k == "rest" else r["col"]
			if k == "rest":
				zz(self, Vector2(9.0, mid - 7.0), 14.0, Color(c.lerp(Color.WHITE, 0.35 + 0.4 * hot), a))
			else:
				draw_circle(Vector2(17.0, mid), 4.0, Color(c, a), true, -1.0, true)
			_bar(x, mid, BAR, Color(1, 1, 1, 0.2 * a))
			_bar(x, mid, BAR * clampf(v, 0.0, 1.0), Color(c.lerp(Color.WHITE, 0.4 * hot), 0.95 * a))
			if String(r["text"]) != "":
				var f := get_theme_font("font", &"SmallLabel")
				draw_string_outline(f, Vector2(BAR + 58.0, mid + 5.0), tr(r["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.5 * a))
				draw_string(f, Vector2(BAR + 58.0, mid + 5.0), tr(r["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(c.lerp(Color.WHITE, 0.3), a))

var _box: StyleBoxFlat = null
func _back(a: float) -> StyleBoxFlat:
	if _box == null:
		_box = StyleBoxFlat.new()
		_box.set_corner_radius_all(8)
	_box.bg_color = Color(0.05, 0.05, 0.08, 0.4 * a)
	return _box

func _bar(x: float, y: float, w: float, c: Color) -> void:
	if w > 1.0:
		draw_line(Vector2(x, y), Vector2(x + w, y), c, 4.0, true)

# от синего через светлое к рыжему
func _track(x: float, y: float, a: float) -> void:
	var n := 24
	for i in n:
		var k := (i + 0.5) / n * 2.0 - 1.0
		var c := Color(0.95, 0.95, 0.9).lerp(Color(0.35, 0.66, 1.0) if k < 0.0 else Color(1.0, 0.45, 0.2), smoothstep(0.1, 0.9, absf(k)))
		draw_rect(Rect2(x + BAR * i / n, y - 2.0, BAR / n + 0.5, 4.0), Color(c, 0.85 * a))

# градусник: столбик тем выше, чем теплее
func _temp(c: Vector2, v: float, a: float) -> void:
	var col := Color(0.95, 0.95, 0.9).lerp(Color(0.45, 0.72, 1.0) if v < 0.0 else Color(1.0, 0.5, 0.25), clampf(absf(v) * 1.6, 0.0, 1.0))
	draw_line(c + Vector2(0, -6.5), c + Vector2(0, 4), Color(1, 1, 1, 0.9 * a), 6.0, true)
	draw_circle(c + Vector2(0, -6.5), 3.0, Color(1, 1, 1, 0.9 * a), true, -1.0, true)
	draw_circle(c + Vector2(0, 5), 5.0, Color(1, 1, 1, 0.9 * a), true, -1.0, true)
	draw_line(c + Vector2(0, -6.5), c + Vector2(0, 4), Color(0.12, 0.12, 0.17, a), 3.4, true)
	draw_circle(c + Vector2(0, 5), 3.7, Color(col, a), true, -1.0, true)
	draw_line(c + Vector2(0, 4), c + Vector2(0, lerpf(3.0, -7.0, clampf(0.5 + 0.5 * v, 0.0, 1.0))), Color(col, a), 2.6, true)

## «Zz»: одинаковый знак сна здесь и на заштрихованном конце полоски ST (hud.gd)
static func zz(to: CanvasItem, at: Vector2, h: float, c: Color) -> void:
	for z: Array in [[Vector2(0.0, 0.38), 0.62], [Vector2(0.66, 0.0), 0.42]]:
		var p := at + (z[0] as Vector2) * h
		var s := float(z[1]) * h
		var pts := PackedVector2Array([p, p + Vector2(s * 0.85, 0), p + Vector2(0, s), p + Vector2(s * 0.85, s)])
		to.draw_polyline(pts, Color(0.05, 0.05, 0.08, 0.6 * c.a), maxf(2.6, h * 0.24), true)
		to.draw_polyline(pts, c, maxf(1.3, h * 0.12), true)
