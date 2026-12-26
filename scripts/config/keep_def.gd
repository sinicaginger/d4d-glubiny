@tool
class_name KeepDef
extends Resource
## ЗАМОК С ПОДЗЕМЕЛЬЕМ И ТАЙНАМИ. Файл — res://config/keep.tres. Один большой замок (ближний к деревне) получает
## огонёк в высокой башне, запертую дверь в зале, подземелье в три яруса и крюк-кошку на его дне.
## Свои существа — config/enemies/keep_*.tres. Выключить — замок снова обычный, остальные замки не меняются никогда.

@export var enabled := true                                   ## замок с подземельем есть в мире

@export_range(0.0, 1500.0, 10.0) var near_village := 400.0    ## искать ему место не дальше от деревни, м (0 — где придётся); не нашлось — стоит, где стоял

@export_group("Издалека")
@export_range(0.0, 3.0, 0.1) var light := 1.0                 ## яркость огонька в башне (0 — не горит)
@export_range(50.0, 1500.0, 10.0) var light_dist := 900.0     ## с какого расстояния его видно, м
@export var light_color := Color(1.0, 0.68, 0.34)             ## его цвет
@export var windows_after := true                             ## огонёк ушёл с тобой — и в замке по вечерам светятся все окна

@export_group("Подземелье")
@export_range(0.2, 3.0, 0.05) var torch_light := 1.0          ## свет факелов
@export_range(0.0, 3.0, 0.05) var day_light := 1.0            ## дневной свет из отдушин
@export_range(0.0, 3.0, 0.05) var dim_light := 1.0            ## общий полумрак: больше — светлее в углах
@export var wake_at_castle := true                            ## погибла внизу — очнёшься у ворот замка, а не в деревне
@export_range(1, 30) var level := 3                           ## уровень всех, кто живёт внизу
@export var knights := true                                   ## каменные рыцари оживают
@export_range(0, 6) var candles := 3                          ## сколько свечников внизу
@export_range(0, 3) var mires := 2                            ## сколько тинников в затопленном зале
@export var giant := true                                     ## пустой доспех спит в нижнем зале

@export_group("Крюк-кошка")
@export_range(5.0, 60.0, 1.0) var hook_range := 24.0          ## докуда долетает, м
@export_range(4.0, 40.0, 1.0) var hook_speed := 17.0          ## как быстро подтягивает, м/с
@export_range(0.0, 60.0, 1.0) var hook_cost := 14.0           ## сколько выносливости уходит на бросок
@export_range(0.0, 60.0, 0.5) var hook_hang := 12.0           ## сколько секунд можно провисеть на отвесной стене (0 — сколько угодно)
@export var hook_outside := true                              ## работает и на поверхности: скалы, башни, деревья
