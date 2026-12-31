@tool
class_name CreditsDef
extends Resource
## СОЗДАТЕЛИ: кто делал игру и чьё в ней лежит. Кнопка — внизу окна «Настройки». Файл — res://config/credits.tres, все тексты правятся здесь.
## [b]так[/b] — жирно, [i]так[/i] — курсивом. Пустой раздел не показывается. Она включается в game_config → menu_credits.
## Тексты лицензий Godot и библиотек внутри него игра берёт из самого движка: они всегда от той версии, на которой собрана игра.

@export var button := "Создатели"               ## надпись на кнопке в «Настройках»
@export var title := "Dreamfields"              ## заголовок окна
@export_multiline var people := ""              ## кто делал игру
@export_multiline var used := ""                ## чужое, что лежит в игре: движок, шрифты, звуки
@export_multiline var thanks := ""              ## благодарности

@export_group("Лицензии")
@export var licenses_button := "Лицензии"       ## надпись на кнопке, которая открывает полные тексты
@export var engine_license := true              ## текст лицензии Godot и библиотек внутри него. Когда раздаёшь игру, он нужен: здесь или файлом рядом с игрой
@export_multiline var font_license := ""        ## лицензия шрифта: тоже должна ехать вместе с игрой
@export_multiline var more_licenses := ""       ## сюда — лицензии того, что добавишь сама
