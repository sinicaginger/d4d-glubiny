class_name MeltAway
## ПОБЕЖДЁННЫЙ РАССЫПАЕТСЯ: тает само тело со своей раскраской, а не картинка перед ним.
## К шейдеру моба дописывается несколько строк (melt_bits.gdshaderinc): в каждой точке тело исчезает в свой миг. Размер не меняется.

static var _made := {}   # исходный шейдер → он же, но тающий

static func shader_of(src: Shader) -> Shader:
	var key := src.resource_path if src.resource_path != "" else str(src.get_instance_id())
	if _made.has(key):
		return _made[key]
	var code := _flat(src.code)
	code = code.replace("cull_back", "cull_disabled")   # сквозь прорехи видна изнанка
	var a := code.find("void fragment()")
	var open := code.find("{", a)
	var depth := 0
	var end := -1
	for i in range(open, code.length()):
		if code[i] == "{":
			depth += 1
		elif code[i] == "}":
			depth -= 1
			if depth == 0:
				end = i
				break
	code = code.substr(0, a) + "#include \"res://shaders/melt_bits.gdshaderinc\"\n" + code.substr(a, open + 1 - a) \
		+ "\n\tfloat mlt_left = mlt_when((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) - mlt_k;\n\tif (mlt_left < 0.0) { discard; }\n" \
		+ code.substr(open + 1, end - open - 1) \
		+ "\n\tmlt_edge(mlt_left, ALBEDO, EMISSION);\n" + code.substr(end)
	var sh := Shader.new()
	sh.code = code
	_made[key] = sh
	return sh

# вложенные файлы — внутрь: строки дописываются и в них
static func _flat(code: String) -> String:
	var out := PackedStringArray()
	for line in code.split("\n"):
		var t := line.strip_edges()
		if t.begins_with("#include"):
			out.append(_flat((load(t.get_slice("\"", 1)) as ShaderInclude).code))
		else:
			out.append(line)
	return "\n".join(out)

## все тела под node начинают таять; вернёт материалы, которым надо двигать mlt_k от 0 до 1
static func start(node: Node3D, set_up: Dictionary) -> Array[ShaderMaterial]:
	var done := {}
	var out: Array[ShaderMaterial] = []
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.name == "HpBar":
			continue
		if mi.name == "Ink":
			mi.hide()
			continue
		if mi.material_override != null:
			mi.material_override = _swap(mi.material_override, set_up, done, out)
			continue
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, _swap(mi.get_active_material(s), set_up, done, out))
	return out

static func _swap(m: Material, set_up: Dictionary, done: Dictionary, out: Array[ShaderMaterial]) -> Material:
	if not m is ShaderMaterial or (m as ShaderMaterial).shader == null:
		return m
	if not done.has(m):
		var n := m.duplicate() as ShaderMaterial
		n.shader = shader_of((m as ShaderMaterial).shader)
		for k: String in set_up:
			n.set_shader_parameter(k, set_up[k])
		done[m] = n
		out.append(n)
	return done[m]
