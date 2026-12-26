extends Control
## Одна строка в окне торговца (scenes/ui/shop_item.tscn).

signal buy_pressed(perk: PerkDef)

var perk: PerkDef

func setup(p: PerkDef) -> void:
	perk = p
	var owned := Game.has_perk(p.id)
	%Name.text = p.title
	%Desc.text = p.description
	%Price.text = "куплено" if owned else "%d зол." % p.price
	%Icon.texture = p.icon
	%Icon.visible = p.icon != null
	%Buy.disabled = owned or int(Game.sv["gold"]) < p.price
	%Buy.text = "✓" if owned else "Купить"
	if not %Buy.pressed.is_connected(_on_buy):
		%Buy.pressed.connect(_on_buy)

func _on_buy() -> void:
	buy_pressed.emit(perk)
