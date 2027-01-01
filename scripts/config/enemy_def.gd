@tool
class_name EnemyDef
extends Resource
## Враг. Цифры — на первом этаже; дальше они растут (см. difficulty в game_config).

@export var enabled := true                      ## бродит в полях, если стоит в списке биома. Выкл — на полях его нет
@export var id := "rat"                          ## id, на который ссылаются биомы и уровни
@export var title := "Пещерная крыса"            ## имя врага
## как воюет. (auto — сам по id; melee — подходит и бьёт; swarm — стайный; ranged — стреляет; leaper — прыгает; exploder — взрывается;
## guard — щит спереди; charger — разбег; caster — колдует и призывает; ambusher — прячется. Русские подписи — lab_panel.gd → WORDS)
@export_enum("auto", "melee", "swarm", "ranged", "leaper", "exploder", "guard", "charger", "caster", "ambusher") var ai := "auto"   ## как воюет

@export_group("Сила")
@export var hp := 6.0                            ## здоровье на первом уровне
@export var damage := 3.0                        ## урон за удар на первом уровне
@export_range(0.0, 0.9, 0.05) var armor := 0.0   ## броня: доля поглощённого урона
@export_range(0.0, 1.0, 0.05) var poise := 0.0   ## устойчивость: 1 — удары не сбивают замах
@export var xp := 3                              ## опыт за победу
@export var gold := 1                            ## золото за победу

@export_group("Удар")
@export_range(0.3, 8.0, 0.05) var reach := 1.3   ## радиус атаки, м: с такого расстояния начинает бить. У стрелков и колдунов вместо него «стреляет с такого расстояния» (вкладка «Выстрел»)
@export_range(0.0, 3.0, 0.05) var hit_extra := 0.5   ## запас радиуса, м: на столько дальше достаёт сам удар, если герой отступил во время замаха (у тяжёлого красного удара ещё +0.4)
@export_range(-1.0, 5.0, 0.05) var lunge := -1.0     ## рывок к герою в конце замаха, м (−1 — как у всех: «Бой и герой»; 0 — бьёт с места)
@export var windup := 0.4                        ## замах перед ударом, с: больше — легче увернуться
@export_range(-1.0, 5.0, 0.05) var rest := -1.0      ## передышка после удара, с (−1 — обычная: 0.7, у стайных 0.45)
@export_range(0.5, 2.0, 0.05) var aggression := 1.0  ## как часто атакует: больше — чаще
@export_range(-1.0, 1.0, 0.05) var heavy := -1.0     ## шанс тяжёлого красного удара (−1 — как у всех: «Бой и герой»; стайные не умеют)
@export var leap_from := Vector2(2.5, 7.5)       ## прыгает на героя с расстояния от и до, м (только прыгуны)
@export var charge_from := Vector2(4.0, 11.0)    ## разбегается с расстояния от и до, м (только с разбегом)
@export_range(3.0, 25.0, 0.5) var charge_speed := 11.0   ## скорость разбега, м/с (только с разбегом)
@export_range(0.5, 8.0, 0.1) var explode_at := 2.3   ## поджигает себя с такого расстояния, м (только взрывники)

@export_group("Движение")
@export var speed := 3.4                         ## скорость ходьбы, м/с
@export_range(0.0, 2.0, 0.05) var hop := 0.0     ## передвигается прыжками такой высоты, м (0 — идёт). Средняя скорость та же, что в «скорость ходьбы»
@export var hop_time := Vector2(0.45, 0.4)       ## сколько летит и сколько потом сидит на земле, с (только прыжками)
@export var flying := false                      ## летает: не боится пропастей и высот
@export_range(0.0, 10.0, 0.1) var climb := 0.65  ## на какую высоту запрыгивает, м. Пауки — 2.5
@export var erratic := false                         ## мечется зигзагом (летучие мыши)
@export var opens_doors := true                      ## открывает двери, когда гонится
@export var smashes_doors := false                   ## выбивает двери с размаху (огр, голем)

@export_group("Характер")
@export_range(1.0, 40.0, 0.5) var sight := 13.0      ## радиус зрения, м: замечает героя на таком расстоянии (общий множитель — «Бой и герой»)
@export_range(0.0, 1.0, 0.05) var dodge := 0.35      ## шанс отскочить от замаха героя (не умеют стрелки, колдуны и щитоносцы)
@export_range(0.0, 0.9, 0.05) var flee_below := 0.0  ## при здоровье ниже этой доли убегает (0 — бьётся до конца)

@export_group("Выстрел")
## для ai = ranged и caster: держат дистанцию и стреляют
@export_range(2.0, 40.0, 0.5) var shoot_from := 15.0 ## радиус атаки стрелка, м: стреляет с такого расстояния (только стрелки и колдуны)
@export_range(2.0, 20.0, 0.5) var keep_distance := 8.0   ## старается стоять от героя на таком расстоянии, м (только стрелки и колдуны)
@export_range(1.0, 30.0, 0.5) var shot_speed := 10.0 ## скорость снаряда, м/с
@export_range(1, 9) var shots := 1                   ## снарядов за выстрел (веером)
@export_range(0.2, 3.0, 0.05) var shot_size := 0.8 ## размер снаряда
@export var shot_color := Color(0.9, 0.8, 0.5)   ## цвет снаряда
## что делает снаряд: arrow — стрела (её можно подобрать), burn — поджигает, poison — травит, slow — замедляет, homing — летит за героем
@export_enum("none", "arrow", "burn", "poison", "slow", "homing") var shot_effect := "none"   ## что делает снаряд

@export_group("Умение и смерть")
## особое умение: blink — телепорт к герою; summon — призыв; ring — кольцо снарядов вокруг; spray — веер снарядов в героя
@export_enum("none", "blink", "summon", "ring", "spray") var skill := "none"   ## особое умение
@export var skill_cooldown := Vector2(3.0, 5.0)      ## умение раз в столько секунд: от и до
@export var summon_id := "skeleton"                  ## кого призывает (только у кого умение «призыв»)
@export_range(1, 6) var summon_count := 2        ## сколько призывает за раз
## что бывает, когда умирает: explode — взрыв; spores — облако спор; split — делится на двух маленьких
@export_enum("none", "explode", "spores", "split") var on_death := "none"   ## что бывает, когда умирает

@export_group("Где и сколько")
## в каких пещерах появляется, кроме тех, где уже есть в списке самой пещеры.
## (На поверхности — в списке биома: P → «Мир» → «Враги» → «★ Враги по биомам».)
@export var appears_in: Array[String] = []
@export_range(1, 10) var appear_weight := 1     ## насколько часто среди врагов пещеры (2 — вдвое чаще)
## «цена» врага в комнате пещеры: крыса 1, скелет 2, лучник 3, огр 6. Чем больше, тем меньше врагов рядом с ним
@export_range(1, 12) var threat := 2
## стая в пещере: сколько особей приходит вместе (1–1 — одиночка). Стая стоит «цена» × число особей
@export var pack_size := Vector2i(1, 1)
## на полях и полянах в одной стае не больше стольких (0 — как у всех). Видно, когда мир построится заново
@export_range(0, 12) var field_max := 0

@export_group("Стихия")
## Чем его бить: круг стихий — config/elements.tres. Приручённый друг будет той же стихии
@export_enum("Никакая", "Огонь", "Вода", "Земля", "Гроза") var nature := 0   ## какой он стихии
## Из чего сделан. По этому решается, что с ним делают огонь, вода, холод и ток (правила — config/mix.tres): дерево и мазут горят, железо и желе проводят ток,
## камень глушит его, лёд тает, газ взрывается
@export_enum("Живое", "Дерево", "Железо", "Камень", "Лёд", "Желе и вода", "Мазут", "Газ") var made := 0   ## из чего сделан

@export_group("Приручить")
## Ослабел в бою — подойди и угости. Общие правила — config/creatures.tres → «Приручить врага»
@export var tameable := true                     ## можно приручить (хозяев земель и теней — нельзя никогда)
@export var tame_likes: Array[String] = ["meat"] ## любимое угощение (id из config/materials). Ягоды, цветы и грибы тоже возьмёт, но поймать момент труднее
@export_enum("Нет", "Легче бежать", "Легче плыть", "Легче лезть", "Несёт часть груза", "Находит растения и тайники", "Светит", "Греет", "Освежает", "Лечит") var tame_help := 0   ## чем поможет в дороге
@export_range(0.0, 1.0, 0.05) var tame_power := 0.25 ## сила помощи
@export_range(0.0, 2.0, 0.05) var tame_fight := 0.35 ## удар рядом с тобой, доля от удара твоего оружия (0 — не дерётся)
@export_range(0.2, 1.5, 0.05) var tame_size := 0.8   ## рост друга от роста врага

@export_group("Своё поведение (скрипт)")
## Скрипт-«мозг» поверх встроенного ИИ: свои правила, когда идти, бить, убегать, звать подмогу.
## Как сделать — в начале scripts/config/enemy_brain.gd. Пример — scripts/enemy_brains/hit_and_run.gd.
@export var brain: EnemyBrain

@export_group("Сцена")
## Своя сцена врага (scenes/entities/enemies/<id>.tscn). Внутри нужен Sprite3D с именем Sprite
## и (необязательно) Shadow. Пусто — общая сцена scenes/entities/enemy.tscn.
@export var scene: PackedScene

@export_group("Вид")
@export var model_body := Color(0.5, 0.45, 0.4)       ## цвет тела: щёлкни по квадратику и выбери любой (работает, когда «взять с картинки» выключено)
## объёмная модель из кубиков вместо картинки (если в game_config включено mob_models).
## «Авто» — форма по id врага; «Нет» — картинка, как раньше; «Своя (из частей)» — монстр из model_parts ниже
## (собирать удобно в scenes/mob_preview.tscn: там же кнопка заготовки, с которой начать)
@export_enum("Нет (картинка)", "Авто", "Капля", "Зверь", "Человечек", "Паук/жук", "Летун", "Призрак", "Гриб", "Своя (из частей)") var model3d := 1
## части своего монстра: коробки, шары и палки; у каждой роль (нога шагает, крыло машет…). Только для «Своя (из частей)»
@export var model_parts: Array[MobPartDef] = []
@export var model_one_color := false                  ## остальные оттенки (светлый низ, румянец) игра подберёт сама от цвета тела. Выкл — задай их ниже
@export var model_auto_colors := true                 ## цвета взять с картинки врага (выкл — цвета отсюда)
@export var model_belly := Color(0.7, 0.65, 0.6)      ## брюхо, ноги, светлые места
@export var model_accent := Color(0.3, 0.25, 0.2)     ## рога, когти, пояс, пятна
@export var model_eyes := Color(1.0, 0.85, 0.3)       ## глаза
@export_range(0.0, 6.0, 0.05) var model_height := 0.0 ## рост модели, м (0 — как у картинки)
@export_range(0.4, 2.5, 0.05) var model_bulk := 1.0   ## толщина тела
@export_range(0.4, 2.5, 0.05) var model_head := 1.0   ## размер головы
@export_range(0.3, 2.5, 0.05) var model_legs_len := 1.0   ## длина ног
@export_range(0, 12) var model_legs := 0              ## сколько лап (0 — как у формы: зверь 4, паук 8)
@export_enum("Нет", "Уши", "Рога") var model_horns := 0 ## уши или рога
@export var model_flat_face := false                  ## глаза, румянец и блики — краской прямо по кубикам, без выступов; светлый низ — ступеньками цвета
@export var model_smooth := false                     ## гладкий, как желе: кубики сглажены в круглую форму. Выкл — видны кубики, как у всех
@export var model_hop := false                        ## прыгает, как капля: сплющивается и вытягивается (для «Своя (из частей)»)
@export var model_tail := false                       ## хвост
@export_range(0.0, 8.0, 0.1) var eyes_glow := 0.0       ## глаза светятся в темноте (части цвета «Глаза» у «Своя (из частей)»; 0 — нет)
@export_range(6, 40) var model_voxels := 14           ## кубиков на рост (больше — мельче кубики, подробнее)

@export_group("Графика")
## Своя картинка врага (билборд). Пусто — нарисованный кодом спрайт.
@export var texture: Texture2D
@export_range(0.2, 6.0, 0.05) var height_m := 1.0   ## высота картинки в метрах (только для своей текстуры)
@export_range(0.0, 3.0, 0.05) var hover_m := 0.0    ## висит над полом (летающие)
@export var ghostly := false                         ## полупрозрачный, светится сам
@export var light_color := Color(0, 0, 0, 0)         ## свой свет вокруг (прозрачный цвет — без света)

## краски модели: [тело, брюхо, акцент, глаза]. tex — картинка врага для «взять с картинки»
func model_colors(tex: Texture2D = null) -> Array:
	if model_auto_colors and tex != null:
		return MobModel.colors_from(tex)
	if not model_one_color:
		return [model_body, model_belly, model_accent, model_eyes]
	var b := model_body
	# румянец розовый на любом цвете, но с его оттенком
	var blush := Color.from_hsv(b.h, b.s, b.v * 0.9).lerp(Color(0.97, 0.33, 0.4), 0.72)
	return [b, b.lerp(Color.WHITE, 0.38), blush, model_eyes]

func to_stats() -> Dictionary:
	var st := {"hp": hp, "dmg": damage, "speed": speed, "reach": reach, "windup": windup, "xp": xp, "gold": gold, "name": title}
	if armor > 0.0:
		st["arm"] = armor
	st["ai"] = ai
	st["flying"] = flying
	st["climb"] = climb
	if hop > 0.0 and hop_time.x > 0.05:
		st["hop"] = hop
		st["hop_t"] = hop_time
	st["poise"] = poise
	st["aggr"] = aggression
	st["threat"] = threat
	st["sight"] = sight
	st["dodge"] = dodge
	st["flee_below"] = flee_below
	st["erratic"] = erratic
	st["opens_doors"] = opens_doors
	st["smashes_doors"] = smashes_doors
	st["keep_d"] = keep_distance
	st["shot"] = {"speed": shot_speed, "n": shots, "size": shot_size, "color": shot_color, "fx": shot_effect}
	st["skill"] = skill
	st["skill_cdr"] = skill_cooldown
	st["summon_id"] = summon_id
	st["summon_n"] = summon_count
	st["on_death"] = on_death
	st["hit_extra"] = hit_extra
	st["lunge"] = lunge
	st["rest"] = rest
	st["heavy_k"] = heavy
	st["leap_d"] = leap_from
	st["charge_d"] = charge_from
	st["charge_v"] = charge_speed
	st["boom_d"] = explode_at
	st["shoot_d"] = shoot_from
	st["ghostly"] = ghostly
	st["light"] = light_color
	return st
