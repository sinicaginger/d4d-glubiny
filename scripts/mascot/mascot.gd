extends Control
## ВСТРЕЧА С НЕЙ МЕЖДУ ЗАБЕГАМИ (scenes/mascot.tscn) — вместо таверны.
## Чёрный фон, сверху её портрет, снизу окно диалога в духе старых JRPG.
## Тексты, портреты по стадиям и магазин — в res://config/mascot.tres (MascotDef).
## Вид окна, шрифты, фон — узлы этой сцены, правь как хочешь.

@export var def: MascotDef = preload("res://config/mascot.tres")

@onready var portrait_rect: TextureRect = %Portrait
@onready var name_label: Label = %Name
@onready var text_label: Label = %Text
@onready var more: Label = %More
@onready var choices: Container = %Choices
@onready var shop: Control = %ShopPanel
@onready var departure: Control = %DeparturePanel
@onready var gold_label: Label = %Gold

# для окна магазина (shop_panel.gd ждёт от «продавца» эти поля)
var greeting := ""
var perks: Array[PerkDef] = []
var portrait: Texture2D

var queue: Array[String] = []
var typing := 0.0
var after_queue := Callable()
var talk_bag: Array[String] = []

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if def == null:
		def = MascotDef.new()
	greeting = def.shop_greeting
	perks = def.perks.duplicate()
	if perks.is_empty():
		for p: PerkDef in Game.cfg.perks:
			if p != null:
				perks.append(p)
	shop.closed.connect(_menu)
	departure.closed.connect(_menu)
	shop.hide()
	departure.hide()
	var sv := Game.sv
	var stage := int(sv.get("mascot_stage", 0))
	var lines: Array[String] = []
	var first := false
	if not bool(sv.get("mascot_met", false)):
		first = true
		lines.assign(def.first_meeting)
		sv["mascot_met"] = true
	elif Game.last_result == "win":
		if stage < def.stage_lines.size():
			lines.append(def.stage_lines[stage])
		elif not def.after_all_stages.is_empty():
			lines.append(def.after_all_stages.pick_random())
		stage += 1
		sv["mascot_stage"] = stage
	elif Game.last_result == "lose" and not def.after_death.is_empty():
		lines.append(def.after_death.pick_random())
	elif not def.greetings.is_empty():
		lines.append(def.greetings.pick_random())
	Game.last_result = ""
	Game.save_game()
	_set_portrait(stage)
	name_label.text = def.title if first else def.name_after_meeting
	$Descent.visible = not _dialog_on()
	if not _dialog_on():
		# разговор выключен (game_config → «Интерфейс» → mascot_dialog): только меню по центру
		%PortraitArea.hide()
		text_label.hide()
		more.hide()
		var box: Control = %Box
		box.set_anchors_preset(Control.PRESET_CENTER)
		box.offset_left = -170.0
		box.offset_right = 170.0
		box.offset_top = -97.0      # 3 кнопки по 46 + отступы рамки
		box.offset_bottom = 97.0
		box.grow_horizontal = Control.GROW_DIRECTION_BOTH
		box.grow_vertical = Control.GROW_DIRECTION_BOTH
		(choices as Control).custom_minimum_size.x = 280.0
		(choices as VBoxContainer).add_theme_constant_override("separation", 10)
		_menu()
		return
	_say(lines, _menu)

func _dialog_on() -> bool:
	return Game.cfg.mascot_dialog

func display_name() -> String:
	return def.name_after_meeting

func _set_portrait(stage: int) -> void:
	if def.portraits.is_empty():
		portrait = load("res://sprites/girl.png") as Texture2D
	else:
		portrait = def.portraits[clampi(stage, 0, def.portraits.size() - 1)]
	portrait_rect.texture = portrait
	if portrait != null:
		portrait_rect.custom_minimum_size = Vector2(portrait.get_width(), portrait.get_height()) * def.portrait_scale
		portrait_rect.size = portrait_rect.custom_minimum_size
	_place_portrait.call_deferred()

func _place_portrait() -> void:
	var area: Control = %PortraitArea
	portrait_rect.position = (area.size - portrait_rect.size) * 0.5 + def.portrait_offset

# ───── печать текста ─────

func _say(lines: Array[String], then: Callable) -> void:
	queue = lines.duplicate()
	after_queue = then
	_clear_choices()
	_next_line()

func _next_line() -> void:
	if queue.is_empty():
		var cb := after_queue
		after_queue = Callable()
		if cb.is_valid():
			cb.call()
		return
	text_label.text = queue.pop_front()
	text_label.visible_characters = 0
	typing = 0.0
	more.visible = false

func _is_typing() -> bool:
	return text_label.visible_characters >= 0 and text_label.visible_characters < text_label.get_total_character_count()

func _process(delta: float) -> void:
	gold_label.text = "Золото: %d" % int(Game.sv.get("gold", 0))
	if _is_typing():
		typing += delta * def.chars_per_second
		text_label.visible_characters = int(typing)
		if not _is_typing():
			text_label.visible_characters = -1
	more.visible = not _is_typing() and choices.get_child_count() == 0 and (not queue.is_empty() or after_queue.is_valid())
	if more.visible:
		more.modulate.a = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)

func _advance() -> void:
	if shop.visible or departure.visible or choices.get_child_count() > 0:
		return
	if _is_typing():
		text_label.visible_characters = -1
		return
	_next_line()

func _unhandled_input(ev: InputEvent) -> void:
	var press := false
	if ev is InputEventMouseButton:
		press = (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	elif ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo:
		var k := (ev as InputEventKey).keycode
		press = k == KEY_SPACE or k == KEY_ENTER or k == KEY_E or k == KEY_KP_ENTER
		if k == KEY_ESCAPE:
			if shop.visible:
				shop.close()
			elif departure.visible:
				departure.close()
	if press:
		_advance()
		get_viewport().set_input_as_handled()

# ───── выбор ─────

func _clear_choices() -> void:
	for c in choices.get_children():
		choices.remove_child(c)
		c.queue_free()

func _menu() -> void:
	%Box.show()
	$NameTag.visible = _dialog_on()
	if not _is_typing() and text_label.text == "":
		text_label.text = "…"
	_clear_choices()
	_choice("В путь", _go)
	if Game.cfg.perks_enabled:
		_choice("Улучшения", _open_shop)
	if _dialog_on():
		_choice("Поговорить", _talk)
	_choice("Главное меню", func() -> void: Game.go(Game.SCENE_MENU))
	var first := choices.get_child(0) as Button
	_focus.call_deferred(first)

func _choice(t: String, cb: Callable) -> void:
	var b := Button.new()
	if _dialog_on():
		b.text = "▸ " + t
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.flat = true
	else:
		b.text = t
		b.custom_minimum_size.y = 46.0
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(cb)
	choices.add_child(b)

func _talk() -> void:
	if talk_bag.is_empty():
		talk_bag.assign(def.talk)
		talk_bag.shuffle()
	if talk_bag.is_empty():
		return
	_say([talk_bag.pop_back()] as Array[String], _menu)

func _open_shop() -> void:
	_clear_choices()
	%Box.hide()
	$NameTag.hide()
	shop.open(self)

func _go() -> void:
	_clear_choices()
	%Box.hide()
	$NameTag.hide()
	departure.open()

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
