class_name LabGlow
extends RefCounted
## Пульт → «Мир» → «Небо» → «★ Свечение (глоу)»: ореолы вокруг яркого наверху, видно сразу.
## Числа лежат в config/surface_env.tres (Environment сцены scenes/surface_look.tscn): те же, что в инспекторе.
## В пещерах окружение своё: WorldEnvironment в scenes/dungeon.tscn.

const PAGE := "★ Свечение (глоу)"
const KEY := "glow"
const ENV := "res://config/surface_env.tres"
# [поле, тип, подсказка, границы или варианты, подпись]
const ROWS := [
	["glow_enabled", TYPE_BOOL, PROPERTY_HINT_NONE, "", "Свечение включено"],
	["glow_strength", TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,2,0.01", "Размах ореола (Strength). Меняет сильнее всего: пока он около половины, остальные ползунки заметны слабо, от единицы светится ярко и широко"],
	["glow_intensity", TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,8,0.01", "Яркость свечения (Intensity)"],
	["glow_bloom", TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,1,0.01", "Светится всё подряд (Bloom): 0 — только яркое, больше — вся картинка в дымке"],
	["glow_hdr_threshold", TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,4,0.01", "С какой яркости начинает светиться (HDR Threshold): меньше — светится больше всего вокруг"],
	["glow_blend_mode", TYPE_INT, PROPERTY_HINT_ENUM, "Прибавить (ярче всего):0,Осветлить (мягче):1,Мягкий свет (контрастнее):2,Только само свечение:3,Смешать с картинкой:4", "Как ложится на картинку (Blend Mode)"],
]

static func has(path: String, nm: String) -> bool:
	return path == ENV and ROWS.any(func(r: Array) -> bool: return r[0] == nm)

# у Environment нет своего скрипта с подписями, поэтому поля описаны здесь (в том же виде, что lab_world.gd → props)
static func props() -> Array:
	return ROWS.map(func(r: Array) -> Dictionary:
		return {"name": r[0], "top": "Свечение", "group": "Свечение", "desc": r[4], "type": r[1], "hint": r[2], "hint_string": r[3], "def": null})

static func fill(w: Control, rows: Control) -> void:
	var ui: Control = w.ui
	var g: Node = w.g
	w._head.text = "Крути и смотри: видно сразу. Понравилось — «Сохранить». Одно на весь мир и на всё время суток."
	if not g.surface:
		rows.add_child(ui._note("Ты в пещере, там свечение своё: сцена scenes/dungeon.tscn, узел WorldEnvironment. Это увидишь, когда выйдешь."))
	if not bool(Gfx.value("glow")):
		rows.add_child(w._box("Свечения сейчас не видно совсем: в окне «Настройки» выключено «Свечение и размытие вдали». Отметь здесь или там.", "Свечение и размытие вдали", false, func(v: bool) -> void:
			Gfx.put("glow", v)
			w.fill.call_deferred()))
	for r: Array in ROWS:
		rows.add_child(w._row(ENV, w._prop(ENV, r[0])))
		if r[0] == "glow_enabled" and not w.val(ENV, r[0]):
			rows.add_child(ui._note("Пока галочка снята, ползунки ниже ничего не меняют."))
