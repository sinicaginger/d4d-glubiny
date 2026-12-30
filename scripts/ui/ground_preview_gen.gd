extends "res://scripts/dungeon/dungeon.gd"
# Клочок земли для страницы «★ Вид земли» (ground_preview.gd): дюны и сугробы считает тот же код, что и в настоящем мире (07f5_dunes.gd).
# В сцену не добавляется.

const SIDE := 64      # клеток
var pv_wd: WorldDef
var pv_bio: Array[SurfaceBiomeDef] = []

func _wdef() -> WorldDef:
	return pv_wd

func _nature() -> bool:
	return false

func _surf_biomes() -> Array[SurfaceBiomeDef]:
	return pv_bio

## высоты через полметра, сторона surf_hn. Земля ровная, на level метров выше воды, поверх — только дюны биома
func make(wd: WorldDef, b: SurfaceBiomeDef, level: float) -> PackedFloat32Array:
	pv_wd = wd
	pv_bio = [b]
	MAP_W = SIDE
	MAP_H = SIDE
	var k := int(round(CELL / HM_RES))
	surf_hn = SIDE * k + 1
	surf_loc = {"seed": 3}
	coast_s = PackedFloat32Array()
	surf_bmap = PackedByteArray()
	surf_bmap.resize(SIDE * SIDE)
	floor_h = PackedFloat32Array()
	floor_h.resize(SIDE * SIDE)
	floor_h.fill(wd.water_level + level)
	var rock := PackedFloat32Array()
	rock.resize(SIDE * SIDE)
	var o := PackedFloat32Array()
	o.resize(surf_hn * surf_hn)
	o.fill(wd.water_level + level)
	var du := _dunes_prep(rock)
	if not du.is_empty():
		_dunes_add(du, o, o.duplicate(), 0, SIDE, k)
	return o
