class_name WorldText
extends RefCounted
# НАДПИСИ В МИРЕ (имена, полоски, знаки, вывески) рисуются после всего прозрачного: воды, мазута, дыма, радуги.
# Иначе вода ложится поверх чёрной обводки (Godot рисует её раньше самого текста), а бывает, и поверх букв.
# Горы и дома по-прежнему закрывают надпись, если у неё включена проверка глубины. Предмет в руке — поверх надписей (от 10).
# Новая Label3D в мире → WorldText.on_top(lab).

const LINE := 7   # обводка
const TEXT := 8   # буквы и полоски

static func on_top(l: Label3D) -> void:
	l.outline_render_priority = LINE
	l.render_priority = TEXT
