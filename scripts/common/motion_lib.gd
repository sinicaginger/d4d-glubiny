@tool
class_name MotionLib
extends Resource
## ЗАПИСАННЫЕ ДВИЖЕНИЯ ГЕРОЯ (animations/hero_motion.res) — целиком, кадр за кадром, на полном человеческом скелете.
## Файл собирает tools/motion/bake.gd из .glb; играет их HeroMotion (hero_motion.gd). Клипы из hero_clips.tres — отдельно, их это не трогает.
## Поворот кости — относительно родителя, от позы «руки в стороны»; таз — сдвиг от покоя в долях высоты таза.

const ROLES := ["hips", "spine", "chest", "upperChest", "neck", "head",
	"leftShoulder", "leftUpperArm", "leftLowerArm", "leftHand", "rightShoulder", "rightUpperArm", "rightLowerArm", "rightHand",
	"leftUpperLeg", "leftLowerLeg", "leftFoot", "leftToes", "rightUpperLeg", "rightLowerLeg", "rightFoot", "rightToes"]
const PARENT := [-1, 0, 1, 2, 3, 4, 3, 6, 7, 8, 3, 10, 11, 12, 0, 14, 15, 16, 0, 18, 19, 20]
const N := 22

@export var fps := 30.0
@export var clips := {}      # имя → {n: кадров, rot: PackedFloat32Array (n × 22 × 4), hip: PackedVector3Array, loop, …}

func has(nm: String) -> bool:
	return clips.has(nm)

func length(nm: String) -> float:
	return float(int(clips[nm]["n"]) - 1) / fps

## поза клипа в момент t, с: q — 22 поворота, возвращает сдвиг таза
func sample(nm: String, t: float, q: Array[Quaternion]) -> Vector3:
	var c: Dictionary = clips[nm]
	var n: int = c["n"]
	var f := t * fps
	f = fposmod(f, n - 1) if bool(c["loop"]) else clampf(f, 0.0, n - 1)
	var i := mini(int(f), n - 2)
	var k := f - i
	var r: PackedFloat32Array = c["rot"]
	var a := i * N * 4
	var b := a + N * 4
	for j in N:
		q[j] = Quaternion(r[a], r[a + 1], r[a + 2], r[a + 3]).slerp(Quaternion(r[b], r[b + 1], r[b + 2], r[b + 3]), k)
		a += 4
		b += 4
	var h: PackedVector3Array = c["hip"]
	return h[i].lerp(h[i + 1], k)

## стоит ли ступня (0 — левая, 1 — правая) в этот миг записи
func planted(nm: String, t: float, side: int) -> bool:
	var d: PackedByteArray = (clips[nm] as Dictionary).get("down", PackedByteArray())
	return d.is_empty() or d[clampi(roundi(t * fps), 0, d.size() - 1)] & (1 << side) != 0
