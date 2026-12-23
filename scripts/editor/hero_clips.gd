@tool
extends Node3D
## ПРАВКА КЛИПОВ ГЕРОЯ. Выдели AnimationPlayer — внизу откроется вкладка «Анимация», там выбери клип.
## Кости: HeroRig → Skeleton3D. Клипы лежат в animations/hero_clips.tres и сохраняются вместе со сценой (Ctrl+S).
## Здесь герой показан кубиками из hero_look — только чтобы видеть позу; в сцену они не записываются.

@export var look: HeroLookDef
@export var refresh := false:   ## нажми, если поменяла внешность героя
	set(v):
		_dress()

func _ready() -> void:
	_dress()

func _dress() -> void:
	var rig := get_node_or_null("HeroRig")
	if rig == null or look == null or not is_inside_tree():
		return
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.9
	# пропорции скелета не меняем: клип один на любой рост и длину ног
	var d := look.duplicate() as HeroLookDef
	for f: String in ["leg_length", "arm_length", "torso_length", "neck_length", "shoulder_width", "hip_width"]:
		d.set(f, 1.0)
	HeroVox.apply(rig, d, mat)
