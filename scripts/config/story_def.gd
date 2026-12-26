@tool
class_name StoryDef
extends Resource
## ИСТОРИЯ: цепочка шагов, что ведёт героя по миру, и то, как в ней говорят жители.
## Какая история идёт — world.tres → «Задания» → «История» (story). Их может быть сколько угодно: config/story_dream_fields.tres («Поля Грёз»),
## config/story.tres (прежняя). Шаги — по порядку в steps (StoryStepDef). Прогресс у героя свой в каждой истории: вернёшь прежнюю — продолжится с того же места.

@export var enabled := true
@export var steps: Array[StoryStepDef] = []
## как подписана глава в списке под картой и в окне заданий: {n} — номер, {name} — название. Пусто — одно название
@export var chapter_title := "Глава {n}. {name}"
@export_multiline var done_text := "Вводная история пройдена. Дальше — куда захочешь: доска заданий, пещеры, дальние земли."

@export_group("Начало: встреча и дорога в деревню")
## Самое начало игры: рядом с новым героем стоит житель и сам заговаривает: кто ты, где ты и что делать. Потом ведёт в деревню.
## Один раз на героя в каждом мире, пока не пройден ни один шаг истории. Выкл — герой появляется один, как раньше
@export var intro := false
@export_enum("hunter", "herbalist", "miner", "smith", "merchant", "keeper") var intro_who := "hunter"   ## кто встречает
## герой лежит в траве без памяти: сперва темно и слышен голос (первая реплика intro_wake), потом глаза открываются. Выкл — стоит на ногах
@export var intro_lie := true
@export_multiline var intro_wake: Array[String] = []       ## чем его окликают, пока лежит. Дальше садится и слушает intro_says
@export_range(0.0, 10.0, 0.1) var intro_after := 1.5      ## через сколько секунд после появления заговорит сам (если intro_lie выкл)
## что говорит: одна строка — одна реплика (дальше по клику или E, Esc — пропустить всё).
## Вставки: {hero} — имя героя, {hunter}, {herbalist}, {miner}, {smith}, {merchant}, {keeper} — имя и занятие жителя
@export_multiline var intro_says: Array[String] = []
@export_multiline var intro_box: Array[String] = []        ## потом это, если рядом лежит ящик почтальона (первый шаг «Ящик к кристаллу»)
@export_multiline var intro_go: Array[String] = []         ## и в конце: зовёт за собой. Это же повторит, если заговорить по дороге. Пойдёт, когда ящик у героя за спиной
@export var box_to := "Кристалл в деревне"                 ## куда нести ящик: так написано у посылки
@export var box_put := "Поставить ящик под кристалл"       ## подсказка у кристалла (E)
@export_multiline var box_hush := ""                       ## что шепчут в кругу, пока ящик не донесли (пусто — говорят как обычно)
@export var guide := true                                  ## ведёт в деревню сам. Выкл — ждёт на месте, а в деревне окажется, когда отойдёшь
@export_range(1.0, 8.0, 0.1) var guide_speed := 3.2        ## как быстро идёт, м/с (герой шагом — game_config → move_speed)
@export_range(3.0, 40.0, 1.0) var guide_wait := 9.0        ## отстанешь дальше этого — остановится и подождёт, м
## сколько шагов добавлено в начало истории с её первой версии: на столько сдвигается место в истории у старых сохранений.
## Вставляешь шаг перед всеми — прибавь 1, убираешь из начала — отними
@export var added_first := 0

@export_group("Между делом: испытать верёвку")
## Побочное задание: появляется, когда шаг истории дал верёвки (gives_rope). Главную цель не заслоняет: в списке ниже, на большой карте маленькое кольцо.
## Потеряется верёвка — тот же житель даст новую. Выкл — верёвки дают без задания
@export var rope_side := true
@export var rope_head := "Между делом"
@export var rope_title := "Испытать верёвку"
@export var rope_hint := "обрыв {cliff}, на краю или под скалой"     ## {cliff} — в какой он стороне от деревни
@export var rope_lost := "верёвки нет, новую даст {keeper}"          ## подсказка, если верёвки в рюкзаке не осталось
@export_multiline var rope_again := "Потерялась верёвка? Бывает. Держи другую."   ## слова того, кто даёт новую
@export_range(0, 500, 5) var rope_xp := 20

@export_group("Жители")
@export var npcs: Array[StoryNpcDef] = []                 ## кто что говорит и поручает (пусто — все как раньше)
@export_multiline var say_done := ""                      ## слова жителя, когда дело сделано (пусто — world.tres → npc_done)

@export_group("Просьбы жителей")
## Пусто — слова прежние. Вставки: {mob} — враг, {count} — сколько, {item} — материал, {cave} — пещера, {place} — захваченное место, {side} — в какой стороне
@export_multiline var say_hunt := ""
@export_multiline var say_gather := ""
@export_multiline var say_clear := ""
@export_multiline var say_delve := ""
@export_multiline var say_free := "Там, {side}, {place}. Пока вышка гудит, люди оттуда не вернутся."
