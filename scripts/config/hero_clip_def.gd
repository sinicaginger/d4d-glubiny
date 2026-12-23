@tool
class_name HeroClipDef
extends Resource
## ОДИН КЛИП АНИМАЦИИ (движение по ключевым позам) и то, как он смешивается с процедурной анимацией.
## Лежит внутри config/hero_anim.tres (стойка, ходьба, бег, прыжок, удар, сидя, лазание).

## какой клип играть: имя из animations/hero_clips.tres или «файл: анимация» из папки animations/import
@export var clip := ""
@export_enum("Вместо процедурной", "Поверх процедурной") var mode := 0   ## «поверх» — повороты клипа прибавляются к нынешней походке
@export_range(0.0, 1.0, 0.05) var weight := 1.0   ## сила клипа целиком: 0 — только процедурная, 1 — клип, 0.5 — пополам
@export_range(0.0, 1.0, 0.05) var legs := 1.0     ## ноги и таз: 0 — процедурные, 1 — из клипа
@export_range(0.0, 1.0, 0.05) var body := 1.0     ## корпус
@export_range(0.0, 1.0, 0.05) var head := 1.0     ## голова
@export_range(0.0, 1.0, 0.05) var arms := 1.0     ## руки
@export_range(0.2, 3.0, 0.05) var speed := 1.0    ## скорость (у ходьбы и бега — чаще или реже шаги, у удара не действует)
@export_range(0.0, 1.0, 0.01) var from := 0.0     ## удар и прыжок: с какого места клипа начать
@export_range(0.0, 1.0, 0.01) var to := 1.0       ## удар и прыжок: на каком месте закончить

func _validate_property(p: Dictionary) -> void:
	if p.name == "clip":
		p.hint = PROPERTY_HINT_ENUM_SUGGESTION
		p.hint_string = ",".join(AnimClips.names())

static func make(c: String, l: float, b: float, h: float, a: float) -> HeroClipDef:
	var d := HeroClipDef.new()
	d.clip = c
	d.legs = l
	d.body = b
	d.head = h
	d.arms = a
	return d
