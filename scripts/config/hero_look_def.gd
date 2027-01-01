@tool
class_name HeroLookDef
extends Resource
## ВНЕШНОСТЬ ГЕРОЯ ИЗ КУБИКОВ для модели со скелетом (models/hero_rig.tscn).
## Файл — config/hero_look.tres; он указан в game_config → «Герой: модель и вещи на нём» → hero_look. Смотреть — scenes/hero_preview.tscn.
## Части тела строятся кубиками на костях скелета, поэтому шагают и машут так же, как раньше.

@export var enabled := true                               ## выкл — фигура из ящиков, как нарисована в hero_rig.tscn
## простой вид: все части — коробки с плоскими гранями (форма ниже не действует), без глаз, рта и румянца,
## волосы — гладкая шапка, цвета ровные. Выкл — форма частей, лицо и разброс яркости как настроено ниже
@export var minimal := true
## ФИГУРА ГЕРОЯ И ВСЕХ ЛЮДЕЙ. «Прежняя» — формы и пропорции из этого файла, как раньше. Остальные собирает аниме-генератор: большие глаза,
## причёска прядями, талия, крупные сапоги; их пропорции — в config/hero_figures, а здешние «Форма частей», «Пропорции», «Скелет» и «Лицо» спрятаны.
## У героя со своими частями из MagicaVoxel фигура всегда прежняя: части нарисованы под неё
@export_enum("Прежняя", "Лёгкое аниме", "Аниме", "Как друзья", "Кубики как у друзей", "Гладкое аниме", "Милое гладкое аниме") var figure := 0:
	set(v):
		figure = v
		notify_property_list_changed()
## ЛИЦО у аниме-фигур: рисунки — config/hero_faces, их можно править
@export_enum("Кубики", "Бусинки", "Ясные", "Большие", "Сонные", "Довольные") var face := 0
## ГОЛОС: вскрики в бою и прыжке. «По виду» — девушка, если юбка или причёска длиннее короткой, иначе парень; у модели из файла VRoid — по самой модели.
## Какие записи — config/audio.tres → «Голос героя»
@export_enum("По виду", "Девушка", "Парень", "Молчит", "Писклявый") var voice := 0
## АНИМЕ-ГЕРОЙ: «» — тот, что выбран в config/anime.tres → hero; «Кубики» — обычная фигура; «Свой герой» — собранный из частей ниже; иначе имя файла из models/vroid
@export var doll := ""

## СВОЙ ГЕРОЙ ИЗ ЧАСТЕЙ (scripts/common/hero_maker.gd, части — models/hero_maker). Выбирается в окне создания, здесь — с чего оно начинает
@export_group("Свой герой", "mk_")
@export_enum("Светлые", "Тёмные") var mk_race := 0           ## раса: у тёмных своя стойка (config/hero_motion.tres), краски и глаза расы ставит окно создания — HeroMaker.RACES
@export_enum("Девушка", "Парень") var mk_sex := 0
@export_range(0.9, 1.1, 0.005) var mk_height := 1.0       ## рост (1 — как у готовых героев)
@export_range(-1.0, 1.0, 0.05) var mk_build := 0.0        ## телосложение: тоньше / крепче
@export_range(0.9, 1.12, 0.01) var mk_head := 1.0         ## голова: меньше / больше
@export_enum("Мягкая", "Вихры", "Ровная", "Набок", "Прямая", "Пышная") var mk_front := 0          ## чёлка
@export_enum("Каре", "Круглая", "Мягкие", "Вихры", "Прямые", "Длинные") var mk_back := 0          ## волосы сзади
@export_enum("Нет", "Два хвоста", "Хвост набок", "Два пучка") var mk_extra := 0                   ## хвосты и пучки
@export_enum("Нет", "Кошачьи", "Лисьи", "Кроличьи", "Острые", "Длинные острые") var mk_ears := 0                              ## ушки
@export_enum("Нет", "Кошачий", "Лисий") var mk_tail := 0                                          ## хвост
@export_enum("Круглые", "Миндальные", "Лисьи", "Добрые", "Сонные", "Большие", "Хищные", "Холодные") var mk_eye_shape := 0      ## форма глаз
@export_range(0.85, 1.12, 0.01) var mk_eye_size := 1.0
@export_enum("Ясные", "Глубокие", "Звёзды", "Кольцо", "Кошачьи") var mk_iris := 0                  ## рисунок радужки
@export_enum("Обычные", "Тонкие", "Густые", "Грустные", "Строгие", "Злые") var mk_brow := 0
@export_range(-1.0, 1.0, 0.05) var mk_face := 0.0         ## овал лица: уже / круглее
@export_range(-1.0, 1.0, 0.05) var mk_smile := 0.0        ## уголки губ: вниз / вверх
@export_enum("Нет", "Корсет / рубаха с жилетом", "Жилет / куртка", "Платье / мантия") var mk_top := 1      ## верх: у девушки / у парня
@export_enum("Нет", "Шорты / штаны", "Юбка / бриджи") var mk_bottom := 1
@export_enum("Нет", "Сапоги", "Туфли", "Башмаки") var mk_shoes := 1
@export_enum("Нет", "Чулки", "Гольфы") var mk_socks := 0
@export_enum("Нет", "Шарф", "Ошейник с камнем") var mk_neck := 0
@export var mk_belts := true                              ## ремни и сумка
@export var mk_bracers := true                            ## наручи
@export var mk_skin := Color(1.0, 0.86, 0.78)
@export var mk_hair := Color(0.80, 0.52, 0.26)
@export var mk_tips_on := false                           ## кончики другого цвета
@export var mk_tips := Color(0.95, 0.62, 0.72)
@export var mk_eyes := Color(0.20, 0.50, 0.85)
@export var mk_odd_eyes := false                          ## глаза разного цвета
@export var mk_eye2 := Color(0.45, 0.72, 0.25)
@export var mk_cloth := Color(0.62, 0.14, 0.20)           ## одежда: главный цвет
@export var mk_cloth2 := Color(0.96, 0.92, 0.84)          ## рубашка, рукава
@export var mk_low := Color(0.36, 0.25, 0.18)             ## низ
@export var mk_legs := Color(0.24, 0.17, 0.22)            ## чулки
@export var mk_leather := Color(0.52, 0.31, 0.16)         ## кожа: ремни, сапоги, наручи
@export var mk_scarf := Color(0.16, 0.38, 0.55)           ## шарф, бант

@export_group("")
@export_range(0.01, 0.2, 0.005) var voxel := 0.025        ## размер кубика, м (меньше — подробнее и виднее грани формы)
@export_range(0.0, 0.3, 0.01) var shade := 0.08           ## разброс яркости кубиков (0 — ровный цвет)

## Свои части из MagicaVoxel: файлы models/hero/<папка>/<имя>.vox, как рисовать — ЧАСТИ_ГЕРОЯ.md. Пусто — встроенная часть.
## Здесь — что надето у всех героев; у каждого героя своё выбирается в окне создания.
## Рядом со своими частями встроенные берут пропорции, форму и лицо из config/hero_template.tres — из него же сделаны шаблоны
@export_group("Свои части (MagicaVoxel)")
@export var own_hair := ""                                ## models/hero/hair — причёска
@export var own_head := ""                                ## models/hero/head — голова с лицом
@export var own_hat := ""                                 ## models/hero/hat — поверх головы: шапка, очки, рога
@export var own_body := ""                                ## models/hero/body — туловище или целый герой
@export var own_arms := ""                                ## models/hero/arms — руки
@export var own_legs := ""                                ## models/hero/legs — ноги
@export var own_back := ""                                ## models/hero/back — за спиной: плащ, рюкзак, крылья
@export_range(0.01, 0.2, 0.001) var own_voxel := 0.02     ## размер кубика своих частей, м (0.02 — как пиксель нарисованного героя). В имени файла важнее: braid@25.vox — кубик 25 мм
@export_range(0.0, 0.3, 0.01) var own_shade := 0.0        ## разброс яркости их кубиков (0 — цвета ровно как в файле)

# список файлов из папки — в выпадающем списке инспектора
func _validate_property(p: Dictionary) -> void:
	var nm := String(p["name"])
	if nm.begins_with("own_") and int(p["type"]) == TYPE_STRING:
		p["hint"] = PROPERTY_HINT_ENUM_SUGGESTION
		p["hint_string"] = ",".join(HeroParts.list(nm.trim_prefix("own_")))
	# у аниме-фигур эти числа ни на что не влияют
	if figure > 0 and (nm in HeroAnime.FIELDS or nm in HeroAnime.OLD_FACE or nm == "minimal" or nm.ends_with("_sides") or nm.ends_with("_bevel")):
		p["usage"] = int(p["usage"]) & ~PROPERTY_USAGE_EDITOR

## Форма частей — всё из кубиков. «Сторон» — сколько сторон у части, если смотреть сверху:
## 4 — коробка, 6 — шестигранник, 8 — восьмигранник, 12+ — почти круг. «Скосов» — пояса фасок сверху и снизу:
## 0 — прямые стенки, 1 — срезанные углы, 2–4 — всё круглее. Грани видны, если часть шире 5–6 кубиков (см. voxel)
@export_group("Форма частей")
@export_range(3, 24) var head_sides := 8                  ## голова: сторон
@export_range(0, 6) var head_bevel := 2                   ## голова: скосов сверху и снизу
@export_range(3, 24) var body_sides := 8                  ## туловище и таз: сторон
@export_range(0, 6) var body_bevel := 1                   ## туловище и таз: скосов
@export_range(3, 24) var limb_sides := 8                  ## руки, ноги, кисти: сторон
@export_range(0, 6) var limb_bevel := 0                   ## руки, ноги: скосов
@export_range(0, 4) var foot_bevel := 1                   ## ступни (коробка): скосов

@export_group("Пропорции")
@export var head_size := Vector3(0.34, 0.34, 0.32)        ## голова: ширина, высота, глубина, м
@export_range(0.2, 0.6, 0.01) var torso_width := 0.4      ## плечи / грудь, м
@export_range(0.1, 0.4, 0.01) var torso_depth := 0.22     ## толщина туловища, м
@export_range(0.15, 0.5, 0.01) var hips_width := 0.33     ## таз, м
@export_range(0.05, 0.2, 0.005) var arm_thick := 0.11     ## толщина рук, м
@export_range(0.06, 0.25, 0.005) var leg_thick := 0.14    ## толщина ног, м
@export_range(0.05, 0.2, 0.005) var hand_size := 0.1
@export var foot_size := Vector3(0.15, 0.09, 0.26)        ## ступня: ширина, высота, длина

@export_group("Скелет")
## длины костей (1 — как в models/hero_rig.tscn). Ступни остаются на земле: длиннее ноги — выше таз.
## Картинки в hero.aseprite не съезжают — каждая часть просто едет вместе со своей костью
@export_range(0.5, 2.0, 0.01) var leg_length := 1.0       ## ноги (бедро и голень)
@export_range(0.5, 2.0, 0.01) var arm_length := 1.0       ## руки (плечо и предплечье)
@export_range(0.5, 2.0, 0.01) var torso_length := 1.0     ## туловище (от таза до плеч)
@export_storage var waist := 0.68          # эти три — только у аниме-фигур, правятся в config/hero_figures
@export_storage var neck_thick := 0.085
@export_storage var shoulder_slope := 0.6
@export_range(0.3, 2.5, 0.01) var neck_length := 1.0      ## шея (от груди до головы)
@export_range(0.5, 2.0, 0.01) var shoulder_width := 1.0   ## ширина плеч (где крепятся руки)
@export_range(0.3, 2.5, 0.01) var hip_width := 1.0        ## ширина бёдер (где крепятся ноги)

@export_group("Лицо")
@export_range(0.0, 0.2, 0.005) var eye_gap := 0.08        ## расстояние глаз от середины
@export_range(0.0, 1.0, 0.01) var eye_height := 0.5       ## высота глаз на лице (0 — низ, 1 — верх)
@export_range(1, 6) var eye_w := 2                        ## ширина глаза, кубиков
@export_range(1, 8) var eye_h := 3                        ## высота глаза, кубиков
@export var eye_white := false                            ## белок рядом со зрачком
@export var mouth := false                                ## рот (одна чёрточка)
@export_range(1, 6) var mouth_w := 2                      ## ширина рта, кубиков
@export var blush := false                                ## румянец на щеках

@export_group("Причёска")
@export_enum("Нет", "Короткие", "Каре", "Длинные", "Хвост", "Пучок", "Две косички", "Вихры", "Два хвоста", "Растрёпанные") var hair_style := 1
@export var bangs := true                                 ## чёлка
@export_range(0.0, 0.8, 0.01) var hair_length := 0.3      ## длина волос ниже головы (длинные, хвост, косички), м
@export_range(1, 6) var hair_thick := 2                   ## толщина волос, кубиков

@export_group("Одежда")
@export_enum("Короткие", "Длинные", "Без рукавов") var sleeves := 1
@export var gloves := false
@export var belt := true
@export var skirt := false                                ## юбка поверх штанов
@export_range(0.05, 0.6, 0.01) var skirt_length := 0.3
@export_range(0.0, 0.5, 0.01) var boot_height := 0.18     ## высота сапог, м (0 — ботинки)
@export var collar := false                               ## воротник
@export var cape := false                                 ## плащ на спине
@export var backpack := false                             ## рюкзак на спине
@export var backpack_size := Vector3(0.3, 0.34, 0.16)     ## рюкзак: ширина, высота, толщина, м
@export_range(-0.3, 0.3, 0.01) var backpack_height := -0.06 ## выше / ниже на спине, м
@export var bedroll := true                               ## скатка поверх рюкзака
@export var backpack_color := Color(0.5, 0.36, 0.2)
@export var bedroll_color := Color(0.55, 0.25, 0.2)
@export_range(0.2, 1.2, 0.01) var cape_length := 0.8

@export_group("Цвета")
@export var skin := Color(0.95, 0.78, 0.62)
@export var hair := Color(0.36, 0.22, 0.14)
@export var eyes := Color(0.08, 0.06, 0.08)
@export var shirt := Color(0.24, 0.36, 0.62)
@export var trim := Color(0.85, 0.8, 0.6)                 ## воротник, юбка, плащ
@export var pants := Color(0.3, 0.26, 0.22)
@export var boots := Color(0.2, 0.14, 0.1)
@export var glove_color := Color(0.45, 0.3, 0.16)
@export var belt_color := Color(0.45, 0.3, 0.16)
