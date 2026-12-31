extends MeshInstance3D
## РАЗРЯД: зубчатая светящаяся дуга между двумя точками, вспыхивает и гаснет за четверть секунды. Ставит 12n2_friends.gd (_fr_zap).

const LIFE := 0.26
const EVERY := 0.05          # раз в столько секунд ломается по-новому

var a := Vector3.ZERO
var b := Vector3.ZERO
var _t := 0.0
var _next := 0.0
var _mat: StandardMaterial3D

static func shoot(root: Node3D, from: Vector3, to: Vector3, col: Color) -> void:
	var s := new()
	s.a = from
	s.b = to
	s.mesh = ImmediateMesh.new()
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s._mat = StandardMaterial3D.new()
	s._mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s._mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	s._mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s._mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	s._mat.vertex_color_use_as_albedo = true
	s._mat.albedo_color = col
	root.add_child(s)
	s.global_transform = Transform3D.IDENTITY

func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	_mat.albedo_color.a = 1.0 - pow(_t / LIFE, 2.0)
	if _t >= _next:
		_next = _t + EVERY
		_draw_arc()

func _draw_arc() -> void:
	var im: ImmediateMesh = mesh
	im.clear_surfaces()
	var v := b - a
	if v.length() < 0.05:
		return
	var n := clampi(int(v.length() / 0.45), 3, 24)
	var side := v.cross(Vector3.UP).normalized() if absf(v.normalized().y) < 0.95 else Vector3.RIGHT
	var up := side.cross(v).normalized()
	var pts: Array[Vector3] = []
	for i in n + 1:
		var k := float(i) / float(n)
		var w := 0.0 if i == 0 or i == n else 0.24
		pts.append(a + v * k + (side * randf_range(-1.0, 1.0) + up * randf_range(-1.0, 1.0)) * w)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)
	# широкая слабая полоса и узкая яркая внутри, крест-накрест: видно с любой стороны
	for q: Array in [[0.11, Color(1, 1, 1, 0.3)], [0.035, Color(1.8, 1.8, 1.8, 1.0)]]:
		for o: Vector3 in [side, up]:
			for i in n:
				var e := o * float(q[0])
				for p: Vector3 in [pts[i] - e, pts[i] + e, pts[i + 1] + e, pts[i] - e, pts[i + 1] + e, pts[i + 1] - e]:
					im.surface_set_color(q[1])
					im.surface_add_vertex(p)
	im.surface_end()
