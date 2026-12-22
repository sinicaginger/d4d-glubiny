class_name SkillDef
extends Resource
## Умение (окно «Развитие», K). Активное — на клавише, действие выбирается из списка;
## пассивное — постоянные прибавки за каждый ранг. «за ранг» прибавляется к значению за каждый ранг выше первого.

@export var id := "dash"
@export var name := "Рывок"
@export_multiline var desc := ""
@export var icon: Texture2D               ## значок (пока не используется — под будущий интерфейс)
@export_range(1, 100) var need_level := 1 ## с какого уровня героя можно взять
@export_range(1, 20) var max_rank := 5

@export_group("Активное")
@export_enum("Пассивное", "Рывок", "Вихрь", "Клич") var action := 0
@export var key := ""                     ## клавиша (R, Q, B…); пока умение не выучено, клавиша работает как раньше
@export_range(0.0, 100.0, 1.0) var stamina := 15.0       ## выносливости за применение
@export_range(0.0, 120.0, 0.5) var cooldown := 7.0       ## перезарядка, с
@export_range(-10.0, 0.0, 0.1) var cooldown_rank := -0.6 ## перезарядка за ранг
@export_range(0.0, 5.0, 0.05) var power := 1.0           ## урон (× урона оружия); у клича — прибавка урона (0.2 — +20%)
@export_range(0.0, 2.0, 0.01) var power_rank := 0.25
@export_range(0.0, 20.0, 0.1) var reach := 4.0           ## рывок — дальность, вихрь — радиус, клич — радиус испуга, м
@export_range(0.0, 5.0, 0.05) var reach_rank := 0.5
@export_range(0.0, 30.0, 0.5) var duration := 8.0        ## клич — сколько длится, с
@export_range(0.0, 10.0, 0.5) var duration_rank := 1.0
@export_range(0.0, 3.0, 0.05) var stun := 0.3            ## оглушение врагов, с
@export_range(0.0, 20.0, 0.5) var push := 6.0            ## отбрасывание

@export_group("Пассивное (за ранг)")
@export var p_dmg := 0.0                  ## урон ближнего боя, доля
@export var p_armor := 0.0
@export var p_hp := 0.0
@export var p_crit := 0.0
@export var p_xp := 0.0                   ## опыт и золото, доля
@export var p_night := 0.0                ## урон по ночным теням, доля
