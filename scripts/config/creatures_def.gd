@tool
class_name CreaturesDef
extends Resource
## СУЩЕСТВА: сколько их в мире, как с ними знакомятся и как помогают друзья. Файл — res://config/creatures.tres.
## Какие бывают — файлы в res://config/creatures/. Любая правка здесь и там видна сразу, мир не перестраивается.

@export var enabled := true                                 ## существа есть в игре

@export_group("Где и сколько")
@export_range(0.0, 1.0, 0.05) var density := 0.4            ## на какой доле участков 40×40 м кто-то живёт
@export_range(0.0, 300.0, 5.0) var from_village := 25.0     ## ближе этого к деревне их нет, м
@export var fear_towers := true                             ## у работающих вышек никого нет: радость оттуда ушла. Погасишь вышку, и они вернутся
@export_range(5, 500) var rare_one_in := 40                 ## редкий окрас: один из стольких

@export_group("Знакомство")
@export var key_lure := ";"                                 ## бросить угощение на землю (на русской раскладке — «Ж»)
@export var key_album := "'"                                ## альбом существ (на русской раскладке — «Э»)
@export var treat := "treat"                                 ## лакомство, которое любят все: id из config/materials, варят у костра. Пусто — такого нет
@export_range(3.0, 40.0, 1.0) var smell := 16.0             ## с какого расстояния чуют угощение, м
@export_range(2.0, 30.0, 0.5) var eat_time := 9.0           ## сколько секунд едят и меньше боятся
@export_range(1.0, 4.0, 0.1) var reach := 2.6               ## с какого расстояния можно познакомиться, м
@export_range(0, 5) var misses := 1                         ## сколько раз можно промахнуться, прежде чем убежит
@export_range(1.0, 2.0, 0.05) var favourite := 1.4          ## любимое угощение: золотое кольцо шире во столько раз
@export_range(1.0, 2.0, 0.05) var quiet := 1.25             ## крадёшься или сидишь: ещё шире во столько раз

@export_group("Друзья рядом")
@export_range(1, 4) var team := 2                           ## сколько друзей идут с тобой сразу
@export var help := true                                    ## помогают в дороге
@export var fight := true                                   ## помогают в бою
@export_range(2.0, 25.0, 0.5) var fight_from := 9.0         ## бросаются на врага не дальше этого от тебя, м. На тех, кто тебя не заметил, не нападают
@export_range(0.0, 1.0, 0.05) var bond_help := 0.2          ## каждая ступень дружбы усиливает помощь и удар на столько
@export_range(5.0, 500.0, 5.0) var bond_walk := 40.0        ## столько метров вместе — одно сердечко дружбы. Ещё его дают ласка (E) и общий бой
@export var bond_steps: Array[int] = [20, 60, 140, 280, 500]   ## сколько сердечек нужно для каждой ступени

@export_group("Слова")
@export var no_food_text := "Угостить бы его. Любит: %s"
@export var ran_text := "%s убегает"
@export var friend_text := "%s теперь твой друг"
@export var again_text := "%s рад тебя видеть. Дружба крепче"
