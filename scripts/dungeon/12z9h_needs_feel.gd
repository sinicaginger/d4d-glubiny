extends "res://scripts/dungeon/12z9g_hearts.gd"
# ХОЛОД И УСТАЛОСТЬ ВИДНО (world.tres → «Усталость, холод и жара»): иней по краям экрана, пар изо рта, дрожь, слипающиеся глаза,
# и усталость съедает конец полоски выносливости. Сколько холодеет и что от этого бывает — в 12b_world.gd, здесь только вид.

const NF_COLD := 88.0        # с этого тепла появляется иней: в тёплой одежде за ночь доходит только до него
const NF_TIRED := 50.0       # с этой бодрости укорачивается выносливость
const NF_SLEEPY := 25.0      # и с этой слипаются глаза

var _nf_rect: ColorRect = null
var _nf_mat: ShaderMaterial = null
var _nf_frost := 0.0
var _nf_blink := 6.0         # через сколько секунд моргнёт
var _nf_lid := -1.0          # сколько секунд уже моргает; −1 — нет
var _nf_air: CPUParticles3D = null
var _nf_air_t := 1.0
var _nf_shake := 0.0         # поворот от дрожи, который сейчас добавлен модели
var _nf_t := 0.0

func _nf_on() -> bool:
	return world_on and _wdef().needs_enabled

# сколько выносливости доступно усталому
func _st_cap() -> float:
	if not _nf_on() or need_rest >= NF_TIRED:
		return MAX_STAMINA
	return MAX_STAMINA * (1.0 - _wdef().tired_stamina * (1.0 - need_rest / NF_TIRED))

func _needs_tick(delta: float) -> void:
	super(delta)
	stamina = minf(stamina, _st_cap())
	var wd := _wdef()
	_nf_t += delta
	var out := _nf_on() and surface and not _indoors(player.global_position) and not _dom_inside_any()
	var want := clampf((NF_COLD - need_warm) / NF_COLD, 0.0, 1.0) * wd.cold_look if _nf_on() and surface else 0.0
	_nf_frost = move_toward(_nf_frost, want, delta * 0.35)
	_nf_draw(delta)
	_nf_breath(delta, out and wd.cold_breath and _clim < 0.01 and (_is_night() or _clim < -0.2))
	_nf_shiver(_nf_on() and wd.cold_shiver and need_warm < 30.0 and surface)

func _dom_inside_any() -> bool:
	return _tent_inside()

func _nf_draw(delta: float) -> void:
	var lids := 0.0
	if _nf_on() and _wdef().tired_look and need_rest < NF_SLEEPY and scr == "play":
		if _nf_lid >= 0.0:
			_nf_lid += delta
			lids = sin(clampf(_nf_lid / 1.3, 0.0, 1.0) * PI) * lerpf(0.85, 0.5, need_rest / NF_SLEEPY)
			if _nf_lid > 1.3:
				_nf_lid = -1.0
				_nf_blink = randf_range(7.0, 12.0) + need_rest * 0.3
		elif not _gd_foe():   # в драке не моргает
			_nf_blink -= delta
			if _nf_blink <= 0.0:
				_nf_lid = 0.0
	else:
		_nf_lid = -1.0
	var show := _nf_frost > 0.004 or lids > 0.004
	if not show:
		if _nf_rect != null:
			_nf_rect.visible = false
		return
	if _nf_rect == null:
		_nf_rect = ColorRect.new()
		_nf_rect.name = "NeedsFeel"
		_nf_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_nf_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nf_mat = ShaderMaterial.new()
		_nf_mat.shader = load("res://shaders/frost_edge.gdshader")
		_nf_rect.material = _nf_mat
		var under := CanvasLayer.new()   # под всеми полосками и надписями: их видно и в мороз
		under.layer = -1
		add_child(under)
		under.add_child(_nf_rect)
	_nf_rect.visible = true
	_nf_mat.set_shader_parameter("frost", _nf_frost)
	_nf_mat.set_shader_parameter("lids", lids)
	_nf_mat.set_shader_parameter("aspect", _nf_rect.size.x / maxf(1.0, _nf_rect.size.y))

func _gd_foe() -> bool:
	return _ds_fight(player.global_position)

func _nf_breath(delta: float, on: bool) -> void:
	if not on or not is_instance_valid(tp_root) or not tp_root.is_visible_in_tree() or driving or swimming:
		return
	_nf_air_t -= delta
	if _nf_air_t > 0.0:
		return
	_nf_air_t = 1.5 if Vector2(player.velocity.x, player.velocity.z).length() > MOVE_SPEED * 1.1 else 2.8
	if not is_instance_valid(_nf_air):
		_nf_air = CPUParticles3D.new()
		_nf_air.name = "Breath"
		_nf_air.top_level = true
		_nf_air.one_shot = true
		_nf_air.emitting = false
		_nf_air.amount = 7
		_nf_air.lifetime = 1.5
		_nf_air.explosiveness = 0.75
		_nf_air.direction = Vector3(0, 0.12, -1)
		_nf_air.spread = 14.0
		_nf_air.gravity = Vector3(0, 0.18, 0)
		_nf_air.initial_velocity_min = 0.35
		_nf_air.initial_velocity_max = 0.7
		_nf_air.damping_min = 0.4
		_nf_air.damping_max = 0.6
		_nf_air.scale_amount_min = 0.7
		_nf_air.scale_amount_max = 1.2
		var cv := Curve.new()
		cv.add_point(Vector2(0, 0.25))
		cv.add_point(Vector2(1, 1))
		_nf_air.scale_amount_curve = cv
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.34), Color(1, 1, 1, 0)])
		_nf_air.color_ramp = g
		var soft := Gradient.new()
		soft.set_color(0, Color.WHITE)
		soft.set_color(1, Color(1, 1, 1, 0))
		var tx := GradientTexture2D.new()
		tx.gradient = soft
		tx.width = 32
		tx.height = 32
		tx.fill = GradientTexture2D.FILL_RADIAL
		tx.fill_from = Vector2(0.5, 0.5)
		tx.fill_to = Vector2(1.0, 0.5)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = tx
		m.albedo_color = Color(0.85, 0.92, 1.0)
		var qm := QuadMesh.new()
		qm.size = Vector2(0.34, 0.34)
		qm.material = m
		_nf_air.mesh = qm
		_nf_air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.add_child(_nf_air)
	_nf_air.global_transform = Transform3D(Basis(Vector3.UP, player.rotation.y), _nf_mouth())
	_nf_air.restart()

# рот: у модели с костями — кость головы, иначе по высоте взгляда
func _nf_mouth() -> Vector3:
	var fw := Vector3.FORWARD.rotated(Vector3.UP, player.rotation.y)
	var md: Node = tp_root.get_node_or_null("Model")
	var sk: Variant = md.get("skel") if md != null else null
	if sk is Skeleton3D:
		var b := (sk as Skeleton3D).find_bone("Head")
		if b >= 0:
			return (sk as Skeleton3D).global_transform * (sk as Skeleton3D).get_bone_global_pose(b).origin + fw * 0.16 + Vector3(0, 0.06, 0)
	return head.global_position + fw * 0.2 - Vector3(0, 0.08, 0)

func _nf_shiver(on: bool) -> void:
	var md: Node3D = tp_root.get_node_or_null("Model") if is_instance_valid(tp_root) else null
	if md == null:
		return
	var now := 0.0
	if on:   # приступами: дрожит, отпускает
		now = sin(_nf_t * 52.0) * 0.022 * (1.0 - need_warm / 30.0 * 0.6) * smoothstep(-0.3, 0.5, sin(_nf_t * 1.4))
	if now == 0.0 and _nf_shake == 0.0:
		return
	md.rotation.y += now - _nf_shake
	_nf_shake = now
