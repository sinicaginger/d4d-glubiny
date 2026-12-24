class_name GaitStore
extends RefCounted
## Куда мастерская (scenes/hero_anim_lab.tscn) записывает числа процедурной походки. Те же места, откуда их берёт игра:
## поля gait_… в config/game_config.tres (если там включено gait_from_config), остальное — корень models/hero_rig.tscn.
## В файле меняются только строки с этими числами.

const CONFIG := "res://config/game_config.tres"
const RIG := "res://models/hero_rig.tscn"
const IN_CONFIG := ["walk_hop", "step_height", "bob", "step_time", "run_speed", "run_flight", "run_hop", "run_bob", "run_lift", "step_time_run", "run_sway"]

## vals: поле ProcRig → число
static func save(vals: Dictionary, from_config: bool) -> Error:
	var a := {}
	var b := {}
	for f: String in vals:
		if from_config and f in IN_CONFIG:
			a["gait_" + f] = vals[f]
		else:
			b[f] = vals[f]
	var e := _patch(CONFIG, "[resource]", a)
	return e if e != OK else _patch(RIG, "[node name=\"HeroRig\" type=\"Node3D\"", b)

# заменить или дописать «поле = число» в разделе, который начинается с head
static func _patch(path: String, head: String, vals: Dictionary) -> Error:
	if vals.is_empty():
		return OK
	var lines := FileAccess.get_file_as_string(path).split("\n")
	var at := -1
	for i in lines.size():
		if lines[i].begins_with(head):
			at = i
			break
	if at < 0:
		return ERR_INVALID_DATA
	var end := at + 1
	while end < lines.size() and not lines[end].begins_with("["):
		end += 1
	var last := at   # новые строки — после script и остальных полей
	for i in range(at + 1, end):
		if lines[i].strip_edges() != "":
			last = i
	for f: String in vals:
		var row := "%s = %s" % [f, var_to_str(snappedf(float(vals[f]), 0.0001))]
		var had := false
		for i in range(at + 1, end):
			if lines[i].begins_with(f + " = "):
				lines[i] = row
				had = true
		if not had:
			last += 1
			end += 1
			lines.insert(last, row)
	var out := FileAccess.open(path, FileAccess.WRITE)
	if out == null:
		return FileAccess.get_open_error()
	out.store_string("\n".join(lines))
	return OK
