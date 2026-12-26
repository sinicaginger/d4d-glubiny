class_name Angel
extends Node3D
# ФИГУРА АНГЕЛА (models/angel.glb): тело и два крыла, один материал на всех (shaders/angel.gdshader).
# life: 0 — каменная статуя, 1 — живой из сна. Настройки — config/angel.tres. Лицом к +Z, начало координат — у подола.

const FILE := "res://config/angel.tres"
const MODEL := "res://models/angel.glb"
const TALL := 2.04          # рост модели вместе с крыльями, м

var mat: ShaderMaterial
var _wings: Array[Node3D] = []
var _rest: Array[Basis] = []

static func def() -> AngelDef:
	return load(FILE) as AngelDef if ResourceLoader.exists(FILE) else null

static func make(d: AngelDef, life: float) -> Angel:
	var a := Angel.new()
	a.mat = ShaderMaterial.new()
	a.mat.shader = load("res://shaders/angel.gdshader")
	a.paint(d)
	a.live(life)
	var m := (load(MODEL) as PackedScene).instantiate() as Node3D
	a.add_child(m)
	for g: Node in m.find_children("*", "MeshInstance3D", true, false):
		(g as MeshInstance3D).material_override = a.mat
		if String(g.name).begins_with("Wing"):
			a._wings.append(g)
			a._rest.append((g as Node3D).basis)
	return a

func paint(d: AngelDef) -> void:
	for k: String in ["robe", "skin", "hair", "feather", "aura", "glow", "stone", "moss"]:
		mat.set_shader_parameter(k, d.get(k))

func live(k: float) -> void:
	mat.set_shader_parameter("life", k)

## крылья дышат: open — насколько раскрыты сверх обычного, рад
func wings(open: float, up := 0.0) -> void:
	for i in _wings.size():
		var s := 1.0 if _wings[i].position.x > 0.0 else -1.0
		_wings[i].basis = Basis.from_euler(Vector3(0.0, open * s, up * s)) * _rest[i]
