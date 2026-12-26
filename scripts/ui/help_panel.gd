extends Control
## Окно «Как играть» (scenes/ui/help_panel.tscn). Текст правится прямо в сцене (узел %Text).
## Слова в фигурных скобках ({skills}, {hotbar}, {kick}, {torch}, {fire}, {tent}, {sit}, {sneak}, {drop}, {next}, {cleaner}, {hide_ui}, {rec}, {throw}, {wheel}) заменяются клавишами из game_config.

signal closed

func _ready() -> void:
	var c := Game.cfg
	var hot: PackedStringArray = c.hotbar_keys.split(" ", false)
	if not load("res://config/progress.tres").get("skills_on"):
		%Text.text = String(%Text.text).replace("{skills} и R Q B умения · ", "")
	var wh := load("res://config/wheel.tres") as WheelDef
	if wh == null or not wh.enabled:
		var t := String(%Text.text)
		var from := t.find("[b]КОЛЕСО.[/b]")
		if from >= 0:
			%Text.text = t.erase(from, t.find("\n\n", from) + 2 - from)
	%Text.text = String(%Text.text).format({
		"wheel": wh.key if wh != null else "",
		"skills": c.skill_keys, "kick": c.key_kick, "torch": c.key_torch, "fire": c.key_fire, "sit": c.key_sit, "sneak": c.key_sneak, "hide_ui": c.key_hide_ui, "rec": c.key_rec, "tent": "«%s»" % c.key_tent,
		"next": "«%s»" % String(load("res://config/delivery.tres").get("key_next")),
		"drop": "«%s»" % String(load("res://config/delivery.tres").get("key_drop")),
		"lure": "«%s»" % String(load("res://config/creatures.tres").get("key_lure")), "album": "«%s»" % String(load("res://config/creatures.tres").get("key_album")),
		"throw": load("res://config/physical.tres").get("key_throw"),
		"glow": "«%s»" % String(load("res://config/glow.tres").get("key")),
		"cleaner": "«%s»" % String(load("res://config/cleaner.tres").get("key")),
		"hotbar": "%s–%s" % [hot[0], hot[-1]] if hot.size() > 1 else c.hotbar_keys})
	%Back.pressed.connect(func() -> void:
		hide()
		closed.emit())
	visibility_changed.connect(func() -> void:
		if visible:
			_focus.call_deferred(%Back))

func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
