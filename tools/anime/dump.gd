extends SceneTree
## кубики всех врагов и друзей → /tmp/t/mobs_in.json (дальше mobs.py):  godot --headless --script tools/anime/dump.gd
func _init() -> void:
	go.call_deferred()
func go() -> void:
	var AM = load("res://scripts/common/anime_mob.gd")
	var MM = load("res://scripts/common/mob_model.gd")
	var CL = load("res://scripts/creatures/creature_look.gd")
	var out := {}
	var mat := StandardMaterial3D.new()
	for f in DirAccess.get_files_at("res://config/enemies"):
		var d = load("res://config/enemies/" + f)
		var id: String = f.get_basename()
		var shape: String = MM.auto_shape(id) if d.model3d == 1 else (MM.SHAPES[d.model3d] if d.model3d > 1 else "")
		if shape == "":
			print("нет модели: ", id); continue
		AM.record = {}
		var tex = d.texture if d.texture != null else load("res://scripts/common/mob_sprites.gd").tex(id)
		var H: float = d.model_height if d.model_height > 0.0 else (d.height_m if d.texture != null else load("res://scripts/common/mob_sprites.gd").height(id))
		for k in [1.0, 0.85]:         # в игре приземистые на 15 % ниже, от роста зависит округление
			MM.build(shape, H * k, d, [Color.BLACK] + d.model_colors(tex), mat, false).free()
		out["m:" + id] = AM.record
	for f in DirAccess.get_files_at("res://config/creatures"):
		var d = load("res://config/creatures/" + f)
		AM.record = {}
		var k: Dictionary = CL.kit_of(d, false)
		CL._shut_make(d, CL._key(d, false))
		out["f:" + f.get_basename()] = AM.record
	FileAccess.open("/tmp/t/mobs_in.json", FileAccess.WRITE).store_string(JSON.stringify(out))
	print("OK ", out.size())
	quit()
