@tool
class_name VoxFile
extends RefCounted
## Чтение и запись файлов MagicaVoxel (.vox) со сценой: несколько объектов, их имена, места, повороты и скрытость.
## Координаты — как в MagicaVoxel (x — вправо, y — вглубь, z — вверх), в кубиках от середины сцены.

## {"palette": Array[Color] (256; номер цвета 1…255), "objects": [{"name", "group", "hidden", "cells": {Vector3i: номер цвета}}]}
## или {"error": "что не так"}
static func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"error": "файл не открывается"}
	if f.get_length() < 20 or f.get_buffer(4).get_string_from_ascii() != "VOX ":
		return {"error": "это не файл MagicaVoxel (.vox)"}
	f.get_32()
	var sizes: Array[Vector3i] = []
	var vox: Array[PackedByteArray] = []
	var pal: Array[Color] = [Color.BLACK]
	var nodes := {}      # номер узла → {"kind": "t"/"g"/"s", …}
	var layers := {}     # номер слоя → скрыт
	while f.get_position() + 12 <= f.get_length():
		var id := f.get_buffer(4).get_string_from_ascii()
		var n := f.get_32()
		f.get_32()
		var end := f.get_position() + n
		if end > f.get_length():
			return {"error": "файл обрезан"}
		match id:
			"SIZE":
				sizes.append(Vector3i(f.get_32(), f.get_32(), f.get_32()))
			"XYZI":
				vox.append(f.get_buffer(f.get_32() * 4))
			"RGBA":
				for k in 255:
					pal.append(Color8(f.get_8(), f.get_8(), f.get_8()))
					f.get_8()
			"nTRN":
				var i := f.get_32()
				var a := _dict(f)
				var child := f.get_32()
				f.get_32()
				var layer := f.get_32()
				var fr := _dict(f) if f.get_32() > 0 else {}
				nodes[i] = {"kind": "t", "name": String(a.get("_name", "")), "hidden": String(a.get("_hidden", "0")) == "1",
					"child": child, "layer": layer, "t": _vec(String(fr.get("_t", "0 0 0"))), "r": _rot(int(String(fr.get("_r", "4"))))}
			"nGRP":
				var i := f.get_32()
				_dict(f)
				var ch: Array[int] = []
				for k in f.get_32():
					ch.append(f.get_32())
				nodes[i] = {"kind": "g", "children": ch}
			"nSHP":
				var i := f.get_32()
				_dict(f)
				nodes[i] = {"kind": "s", "model": f.get_32() if f.get_32() > 0 else -1}   # кадры анимации: берётся первый
			"LAYR":
				var i := f.get_32()
				layers[i] = String(_dict(f).get("_hidden", "0")) == "1"
		f.seek(end)
	if vox.is_empty() or sizes.size() < vox.size():
		return {"error": "в файле нет кубиков"}
	while pal.size() < 256:
		pal.append(Color(0.7, 0.7, 0.7))
	var out: Array[Dictionary] = []
	if nodes.has(0):
		_walk(nodes, layers, 0, "", false, [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)], Vector3i.ZERO, sizes, vox, out, "", 0)
	else:   # старый формат без сцены: объект стоит на земле по центру
		for m in vox.size():
			out.append({"name": "", "group": "", "hidden": false,
				"cells": _cells(sizes[m], vox[m], [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)], Vector3i(0, 0, sizes[m].z / 2))})
	return {"palette": pal, "objects": out}

static func _dict(f: FileAccess) -> Dictionary:
	var d := {}
	for k in f.get_32():
		var key := f.get_buffer(f.get_32()).get_string_from_utf8()
		d[key] = f.get_buffer(f.get_32()).get_string_from_utf8()
	return d

static func _vec(s: String) -> Vector3i:
	var p := s.split(" ", false)
	return Vector3i(int(p[0]), int(p[1]), int(p[2])) if p.size() == 3 else Vector3i.ZERO

# поворот — строки матрицы: биты 0–1 и 2–3 — где единица в первой и второй строке, 4–6 — знаки
static func _rot(b: int) -> Array[Vector3i]:
	var i0 := b & 3
	var i1 := (b >> 2) & 3
	if i0 > 2 or i1 > 2 or i0 == i1:
		i0 = 0
		i1 = 1
	var out: Array[Vector3i] = [Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO]
	out[0][i0] = -1 if b & 16 else 1
	out[1][i1] = -1 if b & 32 else 1
	out[2][3 - i0 - i1] = -1 if b & 64 else 1
	return out

static func _mul(r: Array[Vector3i], v: Vector3i) -> Vector3i:
	return Vector3i(r[0].x * v.x + r[0].y * v.y + r[0].z * v.z, r[1].x * v.x + r[1].y * v.y + r[1].z * v.z, r[2].x * v.x + r[2].y * v.y + r[2].z * v.z)

static func _walk(nodes: Dictionary, layers: Dictionary, i: int, nm: String, hid: bool, r: Array[Vector3i], t: Vector3i,
		sizes: Array[Vector3i], vox: Array[PackedByteArray], out: Array[Dictionary], group: String, depth: int) -> void:
	if not nodes.has(i) or depth > 64:
		return
	var nd: Dictionary = nodes[i]
	match String(nd["kind"]):
		"t":
			var c: Array[Vector3i] = nd["r"]
			# r · c: столбцы c, повёрнутые r
			var cols: Array[Vector3i] = []
			for k in 3:
				cols.append(_mul(r, Vector3i(c[0][k], c[1][k], c[2][k])))
			var rr: Array[Vector3i] = []
			for k in 3:
				rr.append(Vector3i(cols[0][k], cols[1][k], cols[2][k]))
			_walk(nodes, layers, int(nd["child"]), String(nd["name"]), hid or bool(nd["hidden"]) or bool(layers.get(int(nd["layer"]), false)),
				rr, t + _mul(r, nd["t"]), sizes, vox, out, group, depth + 1)
		"g":
			for ch: int in nd["children"]:
				_walk(nodes, layers, ch, "", hid, r, t, sizes, vox, out, nm if nm != "" else group, depth + 1)
		"s":
			var m := int(nd["model"])
			if m >= 0 and m < vox.size():
				out.append({"name": nm, "group": group, "hidden": hid, "cells": _cells(sizes[m], vox[m], r, t)})

# кубики объекта в сцене. Крутится объект вокруг угла клетки у середины (size / 2, вниз); считаем в половинках
static func _cells(size: Vector3i, pts: PackedByteArray, r: Array[Vector3i], t: Vector3i) -> Dictionary:
	var out := {}
	var half := size / 2
	for k in range(0, pts.size() - 3, 4):
		var p := _mul(r, (Vector3i(pts[k], pts[k + 1], pts[k + 2]) - half) * 2 + Vector3i.ONE)
		out[Vector3i((p.x - 1) / 2, (p.y - 1) / 2, (p.z - 1) / 2) + t] = pts[k + 3]
	return out

## записать сцену. objects: [{"name", "hidden", "lo": Vector3i — угол холста, "size": Vector3i — холст (1…256), "cells"}]
## palette — цвета с номера 1 (palette[0] не используется)
static func write(path: String, objects: Array, palette: Array) -> int:
	var body := StreamPeerBuffer.new()
	for o: Dictionary in objects:
		var size: Vector3i = o["size"]
		var lo: Vector3i = o["lo"]
		var c := StreamPeerBuffer.new()
		for k in 3:
			c.put_u32(size[k])
		_chunk(body, "SIZE", c)
		c = StreamPeerBuffer.new()
		var cells: Dictionary = o["cells"]
		c.put_u32(cells.size())
		for p: Vector3i in cells:
			for k in 3:
				c.put_u8(p[k] - lo[k])
			c.put_u8(int(cells[p]))
		_chunk(body, "XYZI", c)
	var s := StreamPeerBuffer.new()
	_trn(s, 0, {}, 1, -1, {})
	_chunk(body, "nTRN", s)
	s = StreamPeerBuffer.new()
	s.put_u32(1)
	_put_dict(s, {})
	s.put_u32(objects.size())
	for i in objects.size():
		s.put_u32(2 + i * 2)
	_chunk(body, "nGRP", s)
	for i in objects.size():
		var o: Dictionary = objects[i]
		var at: Vector3i = (o["lo"] as Vector3i) + (o["size"] as Vector3i) / 2
		var a := {"_name": String(o["name"])}
		if bool(o.get("hidden", false)):
			a["_hidden"] = "1"
		s = StreamPeerBuffer.new()
		_trn(s, 2 + i * 2, a, 3 + i * 2, 0, {"_t": "%d %d %d" % [at.x, at.y, at.z]})
		_chunk(body, "nTRN", s)
		s = StreamPeerBuffer.new()
		s.put_u32(3 + i * 2)
		_put_dict(s, {})
		s.put_u32(1)
		s.put_u32(i)
		_put_dict(s, {})
		_chunk(body, "nSHP", s)
	s = StreamPeerBuffer.new()
	for k in range(1, 257):
		var col: Color = palette[k] if k < palette.size() else Color(0.5, 0.5, 0.5)
		s.put_u8(col.r8)
		s.put_u8(col.g8)
		s.put_u8(col.b8)
		s.put_u8(255)
	_chunk(body, "RGBA", s)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer("VOX ".to_ascii_buffer())
	f.store_32(150)
	f.store_buffer("MAIN".to_ascii_buffer())
	f.store_32(0)
	f.store_32(body.get_size())
	f.store_buffer(body.data_array)
	f.close()
	return OK

static func _trn(s: StreamPeerBuffer, id: int, a: Dictionary, child: int, layer: int, frame: Dictionary) -> void:
	s.put_u32(id)
	_put_dict(s, a)
	s.put_u32(child)
	s.put_32(-1)
	s.put_32(layer)
	s.put_u32(1)
	_put_dict(s, frame)

static func _put_dict(s: StreamPeerBuffer, d: Dictionary) -> void:
	s.put_u32(d.size())
	for k: String in d:
		for t: String in [k, String(d[k])]:
			var b := t.to_utf8_buffer()
			s.put_u32(b.size())
			s.put_data(b)

static func _chunk(out: StreamPeerBuffer, id: String, data: StreamPeerBuffer) -> void:
	out.put_data(id.to_ascii_buffer())
	out.put_u32(data.get_size())
	out.put_u32(0)
	out.put_data(data.data_array)
