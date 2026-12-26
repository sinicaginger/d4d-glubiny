@tool
class_name AsepriteReader
extends RefCounted
## Читает .aseprite прямо из файла (без экспорта): слои, кадры, теги. Только цветной режим RGBA.
## read(path) → {w, h, layers: [имя], frames: [{dur (с), cels: {номер слоя: {img: Image, x, y}}}], tags: [{name, from, to}]}

static func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	f.big_endian = false
	f.get_32()
	if f.get_16() != 0xA5E0:
		return {}
	var nframes := f.get_16()
	var w := f.get_16()
	var h := f.get_16()
	var depth := f.get_16()
	if depth != 32:
		push_warning("Aseprite: нужен цветной режим RGBA (Sprite → Color Mode → RGB Color): " + path)
		return {}
	f.seek(128)
	var layers: Array = []
	var frames: Array = []
	var tags: Array = []
	for fi in nframes:
		var fstart := f.get_position()
		var fsize := f.get_32()
		f.get_16()
		var old_n := f.get_16()
		var dur := f.get_16()
		f.get_16()
		var new_n := f.get_32()
		var n := new_n if new_n != 0 else old_n
		var cels := {}
		for ci in n:
			var cstart := f.get_position()
			var csize := f.get_32()
			var ctype := f.get_16()
			match ctype:
				0x2004:   # слой
					var flags := f.get_16()
					var ltype := f.get_16()
					f.get_16(); f.get_16(); f.get_16(); f.get_16()
					f.get_8()
					f.get_buffer(3)
					var name := f.get_buffer(f.get_16()).get_string_from_utf8()
					layers.append({"name": name, "visible": (flags & 1) != 0, "group": ltype == 1})
				0x2005:   # кусок картинки слоя в кадре
					var li := f.get_16()
					var x := _s16(f.get_16())
					var y := _s16(f.get_16())
					f.get_8()
					var t := f.get_16()
					f.get_16()
					f.get_buffer(5)
					if t == 0 or t == 2:
						var cw := f.get_16()
						var chh := f.get_16()
						var left := csize - int(f.get_position() - cstart)
						var data := f.get_buffer(left)
						if t == 2:
							data = data.decompress(cw * chh * 4, FileAccess.COMPRESSION_DEFLATE)
						if data.size() == cw * chh * 4 and cw > 0 and chh > 0:
							cels[li] = {"img": Image.create_from_data(cw, chh, false, Image.FORMAT_RGBA8, data), "x": x, "y": y}
					elif t == 1:   # ссылка на тот же кусок в другом кадре
						var src := f.get_16()
						if src < frames.size() and (frames[src]["cels"] as Dictionary).has(li):
							cels[li] = frames[src]["cels"][li]
				0x2018:   # теги
					var nt := f.get_16()
					f.get_buffer(8)
					for k in nt:
						var a := f.get_16()
						var b := f.get_16()
						f.get_8(); f.get_16(); f.get_buffer(6); f.get_buffer(3); f.get_8()
						var tn := f.get_buffer(f.get_16()).get_string_from_utf8()
						tags.append({"name": tn, "from": a, "to": b})
			f.seek(cstart + csize)
		frames.append({"dur": maxf(0.01, float(dur) / 1000.0), "cels": cels})
		f.seek(fstart + fsize)
	return {"w": w, "h": h, "layers": layers, "frames": frames, "tags": tags}

static func _s16(v: int) -> int:
	return v - 65536 if v >= 32768 else v
