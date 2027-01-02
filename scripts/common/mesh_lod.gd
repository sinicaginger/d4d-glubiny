class_name MeshLod
extends RefCounted
## УПРОЩЕНИЯ ДЛЯ ДАЛИ. Сетка, собранная кодом, без них рисуется вдали такой же подробной, как вблизи: у кустика 4000 треугольников
## и за двести метров, где он размером в пару точек. Здесь к ней прикладываются упрощённые копии, и движок сам берёт ту,
## которую на экране не отличить (сдвиг меньше точки). Вблизи сетка та же самая.
## Можно звать в фоновых потоках: видеокарту не читает.

const MIN := 300      # мельче упрощать незачем

## добавить поверхность arr в mesh вместе с упрощениями
static func add(mesh: ArrayMesh, arr: Array, mat: Material = null) -> void:
	var lods := {}
	var cnt: int = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if arr[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	if cnt >= MIN * 3:
		if arr[Mesh.ARRAY_INDEX] == null:      # упрощать умеют только сетку с номерами вершин
			var st := SurfaceTool.new()
			st.create_from_arrays(arr)
			st.index()
			arr = st.commit_to_arrays()
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
		im.generate_lods(25.0, 60.0, [])
		for i in im.get_surface_lod_count(0):
			lods[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods)
	if mat != null:
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
