@tool
class_name AnimeFace
extends RefCounted
## Лицо гладких аниме-людей: рисуется векторами (SVG) по цвету глаз и волос, 1000 × 1000 = 20 × 20 см спереди.
## Шесть видов глаз — те же номера, что у лиц из кубиков (HeroLookDef.face).

# [ширина, высота, наклон уголка вверх, веко сверху (0–1), высота глаза на лице, расстояние от середины, бровь: сдвиг и наклон]
const LOOKS := [
	[1.14, 1.22, 5.0, 0.00, 588.0, 182.0, -24.0, 0.0],      # обычные
	[1.16, 1.32, -3.0, 0.00, 596.0, 184.0, -44.0, -5.0],    # круглые, добрые
	[1.20, 1.04, 9.0, 0.05, 588.0, 182.0, -14.0, 9.0],     # ясные, собранные, как в Final Fantasy
	[1.24, 1.38, 2.0, 0.00, 594.0, 188.0, -48.0, -3.0],    # большие
	[1.18, 1.18, -1.0, 0.30, 596.0, 184.0, -34.0, -6.0],   # сонные
	[1.16, 1.14, 0.0, 0.00, 592.0, 184.0, -36.0, -4.0],    # довольные
]

static func svg(d: HeroLookDef, mouth: bool, shut: bool) -> String:
	var L: Array = LOOKS[clampi(d.face, 0, LOOKS.size() - 1)]
	var eye := d.eyes
	# слишком тёмные глаза: цвет радужки всё равно должен читаться
	if eye.v < 0.45:
		eye.v = lerpf(eye.v, 0.5, 0.75)
	var top := eye.lerp(Color(0.05, 0.03, 0.10), 0.72)
	var mid := eye.lerp(Color(0.05, 0.03, 0.10), 0.18)
	var low := eye.lerp(Color(1.0, 0.97, 0.88), 0.50)
	var lash := d.hair.lerp(Color(0.10, 0.05, 0.08), 0.80)
	var brow := d.hair.lerp(Color(0.16, 0.08, 0.10), 0.42)
	var line := d.skin.lerp(Color(0.55, 0.18, 0.18), 0.55)
	var o := "<svg xmlns='http://www.w3.org/2000/svg' width='1000' height='1000' viewBox='0 0 1000 1000'><defs>"
	o += "<linearGradient id='i' x1='0' y1='-66' x2='0' y2='72' gradientUnits='userSpaceOnUse'><stop offset='0' stop-color='#%s'/><stop offset='0.5' stop-color='#%s'/><stop offset='1' stop-color='#%s'/></linearGradient>" % [_h(top), _h(mid), _h(low)]
	o += "<radialGradient id='b' cx='0' cy='0' r='74' gradientUnits='userSpaceOnUse'><stop offset='0' stop-color='#ff6f6a' stop-opacity='0.30'/><stop offset='1' stop-color='#ff6f6a' stop-opacity='0'/></radialGradient>"
	o += "<clipPath id='w'><path d='%s'/></clipPath></defs>" % WHITE
	for s in [1.0, -1.0]:
		var x: float = 500.0 + s * float(L[5])
		o += "<g transform='translate(%.1f %.1f) scale(1 0.62)'><circle cx='0' cy='0' r='74' fill='url(#b)'/></g>" % [500.0 + s * 232.0, 706.0]
		o += "<g transform='translate(%.1f %.1f) scale(%.3f 1)'><g transform='rotate(%.1f) scale(%.3f %.3f)'>" % [x, L[4], s, -float(L[2]), L[0], L[1]]
		if shut or d.face == 5:
			o += _closed(lash, d.face == 5)
		else:
			o += _open(float(L[3]), s, top, low, lash, line)
		o += "</g><path d='M-66,%.0f C-30,%.0f 30,%.0f 98,%.0f C40,%.0f -20,%.0f -66,%.0fZ' fill='#%s' fill-opacity='0.92'/></g>" % [
			-112.0 + L[6] + L[7], -134.0 + L[6], -142.0 + L[6], -112.0 + L[6] - L[7], -128.0 + L[6], -118.0 + L[6], -100.0 + L[6] + L[7], _h(brow)]
	# нос — только тень под кончиком, рот — короткая дужка
	o += "<path d='M491,694 Q501,701 511,693' stroke='#%s' stroke-width='5' stroke-linecap='round' fill='none' stroke-opacity='0.55'/>" % _h(line)
	if mouth:
		var up := 13.0 if d.face != 4 else 5.0
		o += "<path d='M466,%.0f Q500,%.0f 534,%.0f' stroke='#%s' stroke-width='6.5' stroke-linecap='round' fill='none' stroke-opacity='0.9'/>" % [812.0, 812.0 + up * 1.5, 812.0, _h(line.lerp(Color(0.4, 0.1, 0.12), 0.35))]
		o += "<path d='M487,839 Q500,843 513,839' stroke='#%s' stroke-width='5' stroke-linecap='round' fill='none' stroke-opacity='0.35'/>" % _h(line)
	return o + "</svg>"

const WHITE := "M-80,30 C-74,-30 -34,-66 14,-67 C58,-66 86,-32 91,6 C86,44 56,69 10,70 C-34,70 -66,56 -80,30Z"

static func _open(lid: float, s: float, top: Color, low: Color, lash: Color, line: Color) -> String:
	var o := "<path d='%s' fill='#fdfbfb'/><g clip-path='url(#w)'>" % WHITE
	o += "<ellipse cx='4' cy='4' rx='61' ry='73' fill='url(#i)'/>"
	o += "<ellipse cx='4' cy='4' rx='61' ry='73' fill='none' stroke='#%s' stroke-width='6' stroke-opacity='0.75'/>" % _h(top)
	o += "<ellipse cx='4' cy='4' rx='20' ry='30' fill='#%s' fill-opacity='0.92'/>" % _h(top.darkened(0.45))
	o += "<path d='M-34,34 Q4,74 42,34 Q34,66 4,68 Q-26,66 -34,34Z' fill='#%s' fill-opacity='0.75'/>" % _h(low.lightened(0.25))
	o += "<path d='M-90,-80 L100,-80 L100,-20 C70,-46 40,-50 10,-49 C-30,-46 -60,-24 -84,16Z' fill='#6a5a86' fill-opacity='0.34'/>"
	# блики с одной стороны у обоих глаз
	o += "<ellipse cx='%.0f' cy='-24' rx='17' ry='20' fill='#ffffff'/><circle cx='%.0f' cy='34' r='8.5' fill='#ffffff' fill-opacity='0.9'/>" % [4.0 - 22.0 * s, 4.0 + 24.0 * s]
	o += "</g>"
	var y := lid * 74.0
	if lid > 0.0:      # опущенное веко закрывает верх глаза
		o += "<path d='M-94,30 C-86,-40 -40,-86 16,-86 C70,-84 100,-40 104,0 L92,8 C70,%.0f 30,%.0f 4,%.0f C-30,%.0f -60,%.0f -80,30Z' fill='#%s'/>" % [y - 46.0, y - 62.0, y - 62.0, y - 58.0, y - 30.0, _h(line.lerp(Color(1.0, 0.86, 0.78), 0.8))]
	o += "<path d='M-90,34 C-80,%.0f -36,%.0f 14,%.0f C62,%.0f 94,%.0f 120,-16 C108,-14 100,-6 94,8 C84,%.0f 54,%.0f 12,%.0f C-30,%.0f -66,%.0f -79,32Z' fill='#%s'/>" % [
		y - 36.0, y - 80.0, y - 81.0, y - 80.0, y - 48.0, y - 26.0, y - 57.0, y - 58.0, y - 58.0, y * 0.8 - 26.0, _h(lash)]
	o += "<path d='M92,-22 C108,-30 118,-40 124,-50 C122,-34 112,-18 98,-6Z' fill='#%s'/>" % _h(lash)
	o += "<path d='M-60,-74 C-30,-98 30,-104 78,-78' stroke='#%s' stroke-width='5' stroke-linecap='round' fill='none' stroke-opacity='0.6'/>" % _h(line)
	o += "<path d='M30,74 C56,70 76,54 88,34' stroke='#%s' stroke-width='6' stroke-linecap='round' fill='none' stroke-opacity='0.75'/>" % _h(lash.lerp(line, 0.35))
	return o

static func _closed(lash: Color, happy: bool) -> String:
	if happy:
		return "<path d='M-84,26 C-60,-34 -20,-46 8,-46 C46,-46 78,-22 98,22 C70,-10 40,-28 8,-28 C-26,-28 -56,-10 -84,26Z' fill='#%s'/>" % _h(lash)
	return "<path d='M-86,24 C-50,56 50,62 108,10 C94,44 60,70 8,70 C-40,70 -72,52 -86,24Z' fill='#%s'/>" % _h(lash)

static func _h(c: Color) -> String:
	return c.clamp().to_html(false)
