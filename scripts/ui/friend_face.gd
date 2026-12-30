class_name FriendFace
extends RefCounted
## МОРДОЧКА ДРУГА для полоски слева и окна с именем: один снимок головы в своём маленьком мире.
## Возвращённый узел надо держать в дереве, пока нужна картинка (get_texture()).

static func shoot(fig: CreatureLook, px: int) -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i(px, px)
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.92, 1.0)
	e.ambient_light_energy = 0.8
	we.environment = e
	v.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, PI + 0.5, 0)
	v.add_child(sun)
	v.add_child(fig)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	v.add_child(c)
	# рамка — по голове; у приручённых врагов головы отдельно нет, берём верх фигуры
	fig.rotation.y = 0.0
	v.ready.connect(func() -> void:
		fig.step(0.01, 0.0)
		var b := _head(fig)
		fig.rotation.y = 0.35
		var mid := fig.global_transform * b.get_center()
		c.size = maxf(0.1, maxf(b.size.x, b.size.y) * 1.12)
		c.look_at_from_position(mid + Vector3(0, 0.6, -6.0), mid), CONNECT_ONE_SHOT)
	return v

static func _head(fig: CreatureLook) -> AABB:
	var inv := fig.global_transform.affine_inverse()
	if fig.fig == null and fig.parts.has("head") and (fig.parts["head"] as MeshInstance3D).mesh != null:
		var m: MeshInstance3D = fig.parts["head"]
		return (inv * m.global_transform) * m.mesh.get_aabb()
	var b := fig._body_box()
	b.position.y += fig.def.hover
	if b.size.y > b.size.x * 1.2:
		var h := b.size.y * 0.5
		b.position.y += b.size.y - h
		b.size.y = h
	return b
