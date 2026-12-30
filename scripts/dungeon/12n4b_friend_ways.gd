extends "res://scripts/dungeon/12n4_tame.gd"
# У КАЖДОГО СВОЙ СПОСОБ ПОДРУЖИТЬСЯ и РЕДКИЕ ОКРАСЫ.
# Способ — поле way у вида (config/creatures/*.tres), галочки — config/creatures.tres: ways, rare.
# Когда условие выполнено, у записи c["trust"] становится 1, и дальше всё как всегда: E и кольцо.
# Доверие заслуживают и иначе: выдержать лоб упрямого, победить ночью страшную версию (12z_night_turn.gd), — тогда способ уже не нужен.

enum {WAY_ANY, WAY_FEED, WAY_SIT, WAY_TAG, WAY_NIGHT, WAY_STORM, WAY_BUTT}
const WAY_SIT_FAR := 9.0        # сидеть рядом — не дальше этого, м
const WAY_TAG_FAR := 2.4        # догнал — ближе этого, м

func _way_of(k: CreatureDef) -> int:
	if not _crd().ways or k.id.begins_with("m:"):
		return WAY_ANY
	if k.way == WAY_NIGHT and not _way_nights() or k.way == WAY_BUTT and k.temper != 2:
		return WAY_ANY       # ночью здесь никто не меняется или бодаться некому: просто угостить
	return k.way

# превращаются ли существа ночью (12z_night_turn.gd)
func _way_nights() -> bool:
	return has_method("_nt_on") and bool(call("_nt_on")) and bool((call("_ntd") as Resource).get("creatures"))

func _way_storm() -> bool:
	var w := _cr_when()
	return w.ends_with("+rain") if _wdef().weather_on else w.begins_with("dusk")

func _way_done(c: Dictionary) -> bool:
	return int(c["trust"]) > 0 or c.has("fp") or c.has("foe")     # fp — друг из первой посылки

func _cr_nofood(k: CreatureDef) -> bool:
	match _way_of(k):
		WAY_ANY: return super(k)
		WAY_FEED: return false
	return true

# накормить любимым: чужое не берёт
func _cr_gift(k: CreatureDef) -> String:
	var food := super(k)
	return food if _way_of(k) != WAY_FEED or _cr_loves(k, food) else ""

func _cr_way_say(c: Dictionary) -> String:
	var k: CreatureDef = c["def"]
	if _way_done(c) or not cr_meet.is_empty():
		return ""
	match _way_of(k):
		WAY_SIT: return "%s ещё не доверяет. Постой или посиди рядом" % k.title
		WAY_TAG: return "%s хочет играть. Догони: %d из %d" % [k.title, int(c.get("way", 0.0)), k.way_need]
		WAY_NIGHT: return "%s уважает смелых. Победи его ночью, когда он страшный" % k.title
		WAY_STORM: return "%s ждёт грозу. Постой рядом" % k.title if _way_storm() else "%s подпустит только %s" % [k.title, "в дождь" if _wdef().weather_on else "на рассвете и закате"]
		WAY_BUTT: return "%s упрямый. Дай ему разбежаться и увернись или закройся щитом" % k.title
	return ""

# для бестиария: чем его взять
func _way_text(k: CreatureDef) -> String:
	match _way_of(k):
		WAY_FEED: return "Подружиться: накормить любимым"
		WAY_SIT: return "Подружиться: посидеть рядом %d с" % k.way_need
		WAY_TAG: return "Подружиться: догнать %d раза" % k.way_need if k.way_need in [2, 3, 4] else "Подружиться: догнать %d раз" % k.way_need
		WAY_NIGHT: return "Подружиться: победить ночью"
		WAY_STORM: return "Подружиться: дождаться %s и постоять рядом" % ("дождя" if _wdef().weather_on else "зари")
		WAY_BUTT: return "Подружиться: выдержать его лоб"
	return ""

func _way_trust(c: Dictionary) -> void:
	var lk: CreatureLook = c["node"]
	c["trust"] = 1
	c["alert"] = 0.0
	c["fed"] = 25.0
	c["do"] = 2
	c["t"] = 8.0
	lk.cheer = 1.4
	_cr_cry(c["def"], lk.position, -3.0, 1.15)
	_burst(lk.position + Vector3(0, lk.top, 0), Color(1.0, 0.7, 0.75), 12, 2.0)
	_popup(lk.position + Vector3(0, lk.top + 0.4, 0), "доверяет тебе", Color(1.0, 0.88, 0.6))

func _cr_live(c: Dictionary, pp: Vector3, speed: float, delta: float) -> void:
	_rare_count(c, pp)
	if _way_done(c) or int(c["do"]) == 8 or driving or riding:
		super(c, pp, speed, delta)
		return
	var k: CreatureDef = c["def"]
	var lk: CreatureLook = c["node"]
	var dist := Vector2(pp.x - lk.position.x, pp.z - lk.position.z).length()
	match _way_of(k):
		WAY_SIT:
			_way_wait(c, dist, delta * (2.0 if sitting else 1.0))
		WAY_STORM:
			if _way_storm():
				_way_wait(c, dist, delta * (2.0 if sitting else 1.0))
		WAY_TAG:
			# играет, а не боится: не прячется насовсем и ждёт, пока догонят
			c["alert"] = 0.0
			c["runs"] = 1
			if int(c["do"]) == 6:      # само не подходит, иначе и догонять некого
				c["do"] = 2
				c["t"] = 1.0
			if int(c["do"]) != 3 and dist < WAY_TAG_FAR and speed > 1.0:
				c["way"] = float(c.get("way", 0.0)) + 1.0
				if int(c["way"]) >= k.way_need:
					_way_trust(c)
				else:
					lk.cheer = 0.3
					lk.leap = 1.0
					lk.leap_h = 0.7
					_popup(lk.position + Vector3(0, lk.top + 0.3, 0), "поймал! %d из %d" % [int(c["way"]), k.way_need], Color(1.0, 0.92, 0.55))
					_burst(lk.position + Vector3(0, 0.5, 0), k.accent, 10, 2.5)
					_cr_flee(c, Vector3(pp.x - lk.position.x, 0, pp.z - lk.position.z))
			elif int(c["do"]) == 3 and dist < 4.0:
				c["t"] = maxf(float(c["t"]), 1.0)
	super(c, pp, speed, delta)

func _way_wait(c: Dictionary, dist: float, dt: float) -> void:
	if dist > WAY_SIT_FAR or _cr_still < 0.5:
		return
	var was := float(c.get("way", 0.0))
	c["way"] = was + dt
	c["alert"] = 0.0
	var lk: CreatureLook = c["node"]
	if was == 0.0:
		_popup(lk.position + Vector3(0, lk.top + 0.3, 0), "привыкает…", Color(0.85, 1.0, 0.85))
	if float(c["way"]) >= float((c["def"] as CreatureDef).way_need):
		_way_trust(c)

# ───── РЕДКИЕ ОКРАСЫ ─────
# С кем уже дружишь, у того редкий встречается чаще, и с каждым обычным, мимо которого прошёл, ещё чаще: искать его второй раз не зря

func _rare_one_in(k: CreatureDef, usual: int) -> int:
	if not _cr_friend(k.id):
		return usual
	var b: Dictionary = cr_book[k.id]
	if bool(b.get("rare", false)):
		return usual
	return mini(usual, maxi(2, _crd().rare_known - int(b.get("plain", 0))))

func _cr_is_rare(k: CreatureDef, roll: int, one_in: int) -> bool:
	return _crd().rare and super(k, roll, _rare_one_in(k, one_in))

func _rare_count(c: Dictionary, pp: Vector3) -> void:
	if c.has("counted") or (c["node"] as Node3D).position.distance_to(pp) > 20.0:
		return
	c["counted"] = true
	var id := (c["def"] as CreatureDef).id
	if not bool(c["rare"]) and _cr_friend(id) and not id.begins_with("m:"):
		cr_book[id]["plain"] = int((cr_book[id] as Dictionary).get("plain", 0)) + 1
