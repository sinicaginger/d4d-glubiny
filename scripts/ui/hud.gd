extends Control
## HUD ПОДЗЕМЕЛЬЯ (scenes/ui/hud.tscn): полоски, надписи, прицел.
## Подземелье каждый кадр вызывает update_*; внешний вид полосок — в теме или прямо у узлов
## (ProgressBar → Theme Overrides → Styles: fill/background; можно поставить StyleBoxTexture со своей картинкой).

func set_bars(hp: float, max_hp: float, stamina: float, max_stamina: float, mana: float, max_mana: float, xp_ratio: float, tired: bool) -> void:
	%Health.max_value = max_hp
	%Health.value = hp
	%HealthText.text = "Здоровье %d / %d" % [int(ceil(hp)), int(max_hp)]
	%Stamina.max_value = max_stamina
	%Stamina.value = stamina
	%Stamina.modulate = Color(0.6, 0.55, 0.5) if tired else Color.WHITE
	%Mana.max_value = max_mana
	%Mana.value = mana
	%Xp.value = xp_ratio * 100.0

func set_info(text: String) -> void:
	%Info.text = text

func set_weapon(text: String, col: Color, blocking: bool) -> void:
	%Weapon.text = text
	%Weapon.add_theme_color_override("font_color", col)
	%Block.visible = blocking

func set_interact(text: String) -> void:
	%Interact.text = text
	%Interact.visible = text != ""

func set_banner(text: String, alpha: float) -> void:
	%Banner.text = text
	%Banner.modulate.a = clampf(alpha, 0.0, 1.0)
	%Banner.visible = alpha > 0.0 and text != ""

func set_boss(name_: String, ratio: float, col: Color, show_: bool) -> void:
	%Boss.visible = show_
	if show_:
		%BossName.text = name_
		%BossBar.value = ratio * 100.0
		%BossBar.self_modulate = col

func set_effects(lines: Array) -> void:
	var t := ""
	for l in lines:
		t += String(l) + "\n"
	%Effects.text = t

func set_play_visible(on: bool) -> void:
	%Bars.visible = on
	%Crosshair.visible = on
	%Bottom.visible = on
	if not on:
		%Interact.visible = false
		%Boss.visible = false

## портрет героя в рамке слева вверху (как в старых данжн-кроулерах); узел %Portrait в hud.tscn
func set_portrait(tex: Texture2D) -> void:
	var pr := get_node_or_null("%Portrait") as TextureRect
	if pr != null:
		pr.texture = tex
