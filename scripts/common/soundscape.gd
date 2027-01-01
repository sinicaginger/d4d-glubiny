class_name Soundscape
extends RefCounted
## ЧТО СЛЫШНО ВОКРУГ ГЕРОЯ: выбирает музыку и фон по месту, тянет костры, прибой, гул вышек, дождь и ветер,
## подаёт голоса птиц и подкладывает под шаг звук земли. Сами файлы и громкость — Audio и config/audio.tres.
## Живёт в dungeon.gd (_audio_ctx). Новое место: добавь его имя в _place — остальное решают имена файлов.

var g: Node                  # dungeon.gd
var _t := 0.0
var _combat := 0.0
var _call_t := 6.0
var _calls: Array = []
var _was := Vector3.INF
var _speed := 0.0
var _lake := Vector3.INF
var _lake_at := Vector3.INF
var _echo: AudioEffectReverb
var _muffle: AudioEffectLowPassFilter

func _init(game: Node) -> void:
	g = game
	_echo = _effect("SFX", "AudioEffectReverb") as AudioEffectReverb
	_echo.room_size = 0.75
	_echo.damping = 0.55
	_echo.wet = 0.0
	_muffle = _effect("Ambient", "AudioEffectLowPassFilter") as AudioEffectLowPassFilter
	_muffle.cutoff_hz = 20500.0

# эффект на шине: один на всю игру, сколько бы миров ни сменилось
func _effect(bus: String, cls: String) -> AudioEffect:
	var b := AudioServer.get_bus_index(bus)
	for i in AudioServer.get_bus_effect_count(b):
		if AudioServer.get_bus_effect(b, i).get_class() == cls:
			return AudioServer.get_bus_effect(b, i)
	AudioServer.add_bus_effect(b, ClassDB.instantiate(cls))
	return AudioServer.get_bus_effect(b, AudioServer.get_bus_effect_count(b) - 1)

func tick(delta: float) -> void:
	_t -= delta
	_combat = maxf(0.0, _combat - delta)
	if _t > 0.0 or g.player == null:
		return
	_t = 0.25
	var ad: AudioDef = Audio.def
	var pp: Vector3 = g.player.global_position
	_speed = lerpf(_speed, pp.distance_to(_was) / 0.25 if _was != Vector3.INF and pp.distance_to(_was) < 25.0 else 0.0, 0.5)
	_was = pp
	var open: bool = g.world_on and g.surface
	var inside: bool = open and g._indoors(pp)
	_place(ad, pp, open)
	_cover = 0
	if open:
		_around(ad, pp)
		_weather(ad, pp, inside)
	_call(ad, pp, inside)
	var on := not open and ad.cave_echo > 0.0
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("SFX"), _slot("SFX", _echo), on)
	_echo.wet = ad.cave_echo * 0.6
	var clear := 20500.0
	if inside and g._rain_roof(pp):
		clear = 900.0
	elif _cover > 0 and ad.rain_cover < 1.0:   # дождь снаружи, а тут сухо
		clear = [20500.0, 4500.0, 2500.0, 900.0][_cover]
	_muffle.cutoff_hz = lerpf(_muffle.cutoff_hz, clear, 0.5)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Ambient"), _slot("Ambient", _muffle), _muffle.cutoff_hz < 19000.0)

func _slot(bus: String, e: AudioEffect) -> int:
	var b := AudioServer.get_bus_index(bus)
	for i in AudioServer.get_bus_effect_count(b):
		if AudioServer.get_bus_effect(b, i) == e:
			return i
	return 0

# ───── МУЗЫКА И ФОН ─────

func _place(ad: AudioDef, pp: Vector3, open: bool) -> void:
	var boss := false
	for e: Dictionary in g.enemies:
		if not bool(e.get("aggro", false)) or e.has("stroll") or float(e.get("hp", 0.0)) <= 0.0 or not is_instance_valid(e["node"]):
			continue
		var d := (e["node"] as Node3D).global_position.distance_to(pp)
		if d < ad.combat_range * 1.5 and (e.has("fboss") or e.has("gboss") or String(e.get("kind", "")) == "boss"):
			boss = true
		if d < ad.combat_range:
			_combat = maxf(0.3, ad.combat_linger)
	var mus: Array = [String(g.loc.get("biome", "")), "cave"]   # у подземелья может быть своя музыка: имя — id его биома
	var amb: Array = ["cave"]
	_calls = ["calls_cave"]
	if open:
		var night: bool = g._is_night()
		var id: String = g._surf_biome_at(g._cell_of(pp)).id
		mus = ["%s_night" % id, "night"] if night else [id, "road", "day"]
		amb = ["%s_night" % id, "night"] if night else [id, "day"]
		if _village(g._cell_of(pp)):
			mus = ["village_night", "village"] if night else ["village", "road", "day"]
			amb = ["village_night", "village"] if night else ["village", "day"]
		elif g._blight_at(pp) > 0.35:
			mus = ["captured"] + mus
			amb = ["captured"]
			var heart: Dictionary = g._heart_place()
			if not heart.is_empty() and not bool(heart["done"]) and pp.distance_to(heart["o"]) < (heart["def"] as CapturedDef).blight_radius:
				mus = ["heart"] + mus
		elif g._wx_active() and g._wx_f("rain", 0.0) > 0.85:
			mus = ["storm"] + mus
		if g.sitting and g._in_firelight(pp):
			mus = ["camp"] + mus
		_calls = amb.map(func(a: String) -> String: return "calls_" + a)
	if _combat > 0.0:
		mus = ["combat"] + mus
	if boss:
		mus = ["boss", "combat"] + mus
	Audio.set_context(mus, amb)

func _village(c: Vector2i) -> bool:
	var v: Vector2i = g.village_cell
	if absi(v.x - c.x) + absi(v.y - c.y) < 12:
		return true
	for z: Dictionary in g.surf_villages:
		v = z["cell"]
		if absi(v.x - c.x) + absi(v.y - c.y) < 12:
			return true
	return false

# ───── ГОЛОСА: птица, сова, волк, чайка — раз в несколько секунд, с разных сторон ─────

func _call(ad: AudioDef, pp: Vector3, inside: bool) -> void:
	if ad.calls_every.y <= 0.0:
		return
	_call_t -= 0.25
	if _call_t > 0.0:
		return
	_call_t = maxf(1.0, randf_range(ad.calls_every.x, maxf(ad.calls_every.x, ad.calls_every.y)))
	var id := Audio.first(_calls, "ambient")
	if id == "" or inside or g._wx_f("rain", 0.0) > 0.3 and id != "calls_captured" and id != "calls_cave":
		return
	var a := randf() * TAU
	var d := randf_range(14.0, 40.0)
	Audio.play(id, pp + Vector3(cos(a) * d, randf_range(2.0, 8.0), sin(a) * d), -6.0, 1.0, "ambient")

# ───── ЧТО ЗВУЧИТ ИЗ СВОЕГО МЕСТА ─────

func _around(ad: AudioDef, pp: Vector3) -> void:
	var v := ad.places_volume
	var best := 28.0
	var at := Vector3.INF
	for f: Dictionary in g._fire_all:
		if is_instance_valid(f["node"]) and (f["node"] as Node3D).is_visible_in_tree() and pp.distance_to(f["pos"]) < best:
			best = pp.distance_to(f["pos"])
			at = f["pos"]
	if at != Vector3.INF:
		Audio.hold("fire", v, at)
	best = 125.0
	at = Vector3.INF
	for p: Dictionary in g.captured_places:
		if not bool(p["done"]) and pp.distance_to(p["o"]) < best:
			best = pp.distance_to(p["o"])
			at = p["o"]
	if at != Vector3.INF:
		Audio.hold("tower_hum", v, at + Vector3(0, 6, 0))
	best = 65.0
	at = Vector3.INF
	for p: Dictionary in g.oil_lakes:
		if not bool(p["closed"]) and p["pump"] is Vector3 and pp.distance_to(p["pump"]) < best:
			best = pp.distance_to(p["pump"])
			at = p["pump"]
	if at != Vector3.INF:
		Audio.hold("pump", v, at)
	# прибой — от ближней точки берега
	var c: Vector2i = g._cell_of(pp)
	var s := _coast(c)
	if s < 120.0:
		var to := Vector3(_coast(c + Vector2i(-2, 0)) - _coast(c + Vector2i(2, 0)), 0.0, _coast(c + Vector2i(0, -2)) - _coast(c + Vector2i(0, 2)))
		Audio.hold("surf", v, pp + to.normalized() * maxf(0.0, s) + Vector3(0, -2, 0))
	elif not g.pool_map.is_empty():
		if _lake_at == Vector3.INF or pp.distance_to(_lake_at) > 3.0:
			_lake_at = pp
			_lake = _water_near(c, pp)
		if _lake != Vector3.INF:
			Audio.hold("lake", v, _lake)

# сколько метров до моря (в море — меньше нуля)
func _coast(c: Vector2i) -> float:
	if g.coast_s.is_empty():
		return 1.0e6
	return g.coast_s[g._idx(clampi(c.x, 0, g.MAP_W - 1), clampi(c.y, 0, g.MAP_H - 1))]

func _water_near(c: Vector2i, pp: Vector3) -> Vector3:
	var out := Vector3.INF
	var best := 1.0e9
	for y in range(maxi(0, c.y - 7), mini(g.MAP_H, c.y + 8)):
		for x in range(maxi(0, c.x - 7), mini(g.MAP_W, c.x + 8)):
			if g.pool_map[g._idx(x, y)] != 1:
				continue
			var q: Vector3 = g._cc(Vector2i(x, y))
			q.y = float(g.liquid_lvl.get(Vector2i(x, y), pp.y))
			if q.distance_squared_to(pp) < best:
				best = q.distance_squared_to(pp)
				out = q
	return out

var _cover := 0   # идёт дождь, и герой под: 1 — кроной, 2 — скалой, 3 — крышей (_rain_cover)

func _weather(ad: AudioDef, pp: Vector3, inside: bool) -> void:
	var rain := 0.0
	var wind := 0.0
	if g._wx_active():
		rain = clampf(g._wx_f("rain", 0.0), 0.0, 1.0)
		wind = absf(g._wx_f("wind", 0.0))
	# ветер: погода, высота и скорость — на горе и в полёте он есть и в ясный день
	wind += smoothstep(22.0, 70.0, pp.y) * 0.5
	wind += smoothstep(9.0, 30.0, _speed) * 0.6
	var k := ad.weather_volume * (0.35 if inside else 1.0)
	_cover = g._rain_cover(pp) if rain > 0.02 else 0
	var rk: float = ad.weather_volume * [1.0, ad.rain_cover, ad.rain_cover * 0.85, 0.35][_cover]
	Audio.hold("rain", sqrt(rain) * rk if rain > 0.02 else 0.0)
	Audio.hold("wind", clampf(wind, 0.0, 1.0) * k)

# ───── ШАГ ─────

## шаг героя: какая земля — ground(), как идёт — gait()
func step(at: Vector3, vol := -4.0) -> void:
	_foot = not _foot
	foot(at, ground(at), gait(), Audio.def.step_whose, _foot, vol, g.riding)

var _foot := false

## один шаг. at — где (null — просто в уши, для пульта); how — "", "_run", "_sneak"; kind — как step_whose в audio.tres
static func foot(at: Variant, land: String, how: String, kind: int, left: bool, vol := -4.0, mount := false) -> void:
	var ad := Audio.def
	if kind == 0 or kind == 2 and randf() < 0.5 or Audio.streams(land).is_empty():   # твой шаг — ровно как в файле
		Audio.play("step", at, vol)
		if ad.step_under > 0.0:
			Audio.play(land, at, vol + linear_to_db(ad.step_under))
		return
	var vr: float = ad.step_vary
	vol += randf_range(-4.0, 1.5) * vr
	if how == "_sneak":
		vol += linear_to_db(maxf(0.001, ad.step_sneak))
	elif how == "_run":
		vol += 2.0
	if ad.step_new_volume <= 0.0:
		return
	vol += linear_to_db(ad.step_new_volume)
	var pitch := (0.85 if mount else 1.0) * (1.0 + randf_range(-0.12, 0.12) * vr) * (1.0 + (0.025 if left else -0.025) * vr)   # левая и правая чуть разные
	Audio.play(land, at, vol, pitch, "sfx", how)
	if randf() < ad.step_extra and not Audio.streams(land + "_extra").is_empty():
		Audio.play(land + "_extra", at, vol - 5.0, pitch)
	if how == "_run" and ad.step_gear > 0.0 and not mount:
		Audio.play("step_gear", at, vol - 2.0 + linear_to_db(ad.step_gear), pitch)

## "" — идёт, "_run" — бежит, "_sneak" — крадётся: хвост имени файла (step_grass_run)
func gait() -> String:
	if g.sneaking:
		return "_sneak"
	return "_run" if g.run_now else ""

## step_grass, step_dirt, step_sand, step_snow, step_stone, step_wood, step_water, step_mire, step_wastes; для своего биома хватит файла sounds/sfx/step_<id биома>
func ground(at: Vector3) -> String:
	var c: Vector2i = g._cell_of(at)
	if g._in_water(c) and at.y - 0.3 < float(g.liquid_lvl.get(c, -99.0)):
		return "step_water"
	if not (g.world_on and g.surface):
		return "step_stone"
	if g._indoors(at):
		return "step_wood"
	if g._road_at(at.x, at.z):
		return "step_stone" if g._road_high_at(at.x, at.z) else "step_dirt"
	var b: SurfaceBiomeDef = g._surf_biome_at(c)
	if not Audio.streams("step_" + b.id).is_empty():
		return "step_" + b.id
	if b.climate <= -0.3:
		return "step_snow"
	if b.climate >= 0.3 or b == g._coast_biome() or _coast(c) < 14.0:
		return "step_sand"
	return "step_grass"
