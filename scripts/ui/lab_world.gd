extends VBoxContainer
# «Пульт экспериментов» → вкладка «Мир»: все файлы из config/ одним окном. Что показать — PAGES и SWITCHES ниже,
# строки собираются сами из полей ресурса, подпись — комментарий ##. Правки копятся здесь, пишутся в .tres по кнопке
# (меняются только строки изменённых полей), дальше игра подхватывает файл как после правки в инспекторе (07f_surface.gd → _surf_hot).

const W := "res://config/world.tres"
const GC := "res://config/game_config.tres"
const BIOMES := "res://config/surface_biomes/"
const GROUND := "res://config/ground.tres"
const CLIFFS := "res://config/cliffs/"
const REAL := "res://config/real_look.tres"
const SKYWAY := "res://config/skyway.tres"
const DAY := "res://config/day_cycle.tres"
const FOG_ROWS := ["fog_color", "fog_amount", "fog_near", "fog_far", "fog_curve", "fog_energy", "fog_sky_affect", "fog_low", "fog_low_top"]
const SMOG := "res://config/smog.tres"
const LOOKS := "res://config/ui_look.tres"   # светлый вид меню, окон и игрового экрана
const INK := "res://config/ink.tres"
const HITFX := "res://config/strike_fx.tres"
const JUICY := "res://config/juicy.tres"
const TRACKS := "res://config/tracks.tres"
const STEPS := "res://config/steps.tres"     # следы на песке и снегу
const DMGN := "res://config/damage_numbers.tres"
const LOOK := "res://config/hero_look.tres"
const ANIME := "res://config/anime.tres"
const FIGURES := "res://config/hero_figures/"
const NIGHT := "res://config/night_mobs/"
const WAY := "res://config/way_events/"
const SOUND := LabSound.FILE
const WHEEL := "res://config/wheel.tres"
const PROLOGUE := "res://config/prologue.tres"
const ANGEL := "res://config/angel.tres"
const GIRL := "res://config/story_girl.tres"
const SETS := "res://config/lab_sets/world/"
const UNDO := "user://lab_undo.json"
const UNDO_MAX := 20

# раздел → файл или папка. Группы world.tres добавляются сами
const PAGES := [
	["★ Вид меню и окон: цвета, яркость, подвинуть", LOOKS],
	["Жители", "res://config/villagers/"], ["Свои задания", "res://config/quests/"], ["Кольца вокруг старта: уровни, деревни, боссы", "res://config/zones/"],
	["Биомы: рельеф, деревья, цвета, мобы", "res://config/surface_biomes/"], ["Гладкая земля: трава, картинки, цветы", GROUND], ["Породы скал: картинки, рельеф, мох", CLIFFS], ["Камни на траве", LabRocks.DIR], ["Реалистичный вид: деревья, дома, камни", REAL], ["Находки и загадки", "res://config/finds/"],
	["Дорога с передышками: где тихо, где враги", "res://config/rhythm.tres"], ["Неожиданное в дороге: как часто", "res://config/way_events.tres"], ["Неожиданное в дороге: что бывает", WAY],
	["Доставка и приюты: правила", "res://config/delivery.tres"], ["Первые посылки: друг, мотоцикл, скала, погоня", "res://config/first_parcels.tres"], ["Приюты", "res://config/shelters/"], ["Грузы", "res://config/cargo/"], ["Места оживают от доставок", "res://config/growth.tres"], ["Чем полезно расцветшее место", "res://config/place_perks/"], ["Новые жители оживших мест", "res://config/newcomers/"],
	["Город в песках: мираж в небе и вход", "res://config/sand_city.tres"], ["Песчаная доска", "res://config/board.tres"], ["Мельница, рожь и овечки у начала пути", "res://config/mill.tres"], ["Ледяная корона: кристаллы, сияние, залы", "res://config/snow_crown.tres"], ["Тёплый фонарь и льдины", "res://config/warm_lantern.tres"], ["Гороступ: великан с ёлками на спине", "res://config/snow_giant.tres"], ["Великие деревья: сколько, где, кто вокруг", "res://config/great_tree.tres"], ["Храм с витражами: где, цвета, свет, ангел и надгробия", "res://config/chapel.tres"], ["Утёс на лугу: где, уступы, что наверху", "res://config/cliff.tres"], ["Расщелина на лугу: где, глубина, темнота, сундук", "res://config/ravine.tres"], ["Угольные шахты: сколько, где, сколько угольков", "res://config/coal_mine.tres"], ["Чудеса: луч, слухи, обычная добыча", "res://config/wonders.tres"], ["Чудеса: что умеют и где лежат", "res://config/wonders/"], ["Сердца логов: сколько с хозяина, слова", "res://config/hearts.tres"], ["Опасные земли: жара, мороз, пыльные бури", "res://config/survive.tres"], ["Опасный воздух: туман, пыльца, темнота", "res://config/dangers/"],
	["Замки и башни: сколько, вид камня, окна", "res://config/castles.tres"], ["Замки и башни: какие бывают", "res://config/castles/"], ["Замок с подземельем: огонёк, кто внизу, крюк", "res://config/keep.tres"],
	["Захваченные места", "res://config/captured/"], ["Путь вышек: трудность, ответ мира, Сердце", "res://config/tower_path.tres"], ["Вода: цвет, рябь, пена", "res://config/water.tres"], ["Мазутные озёра", "res://config/oil_lakes/"], ["Очиститель", "res://config/cleaner.tres"],
	["Вещи: сундуки, шансы, вид", "res://config/loot.tres"], ["Сочная добыча: вылетает, летит к тебе, звенит", JUICY], ["Вещи: какие бывают, где и с кого", "res://config/loot/"], ["Вещи: насколько сильнее медь, железо и звёздное", "res://config/gear.tres"], ["Усиление вещей рудой: сколько, где, находки", "res://config/upgrade.tres"], ["Четыре стихии: сила, защита, значки", "res://config/elements.tres"], ["Стихии связывают всё: огонь, вода, ток, лёд, связки друзей", "res://config/mix.tres"], ["Иконки вещей: кубики, поворот, свет", "res://config/icons.tres"], ["Дневные слизни: как часто, откуда, сила", "res://config/day_slimes.tres"], ["Лёгкое начало: кто слабее, пеньки, поленья", "res://config/easy_start.tres"], ["Обычная ночь: кто в темноте, цветы, костёр, сон дома", "res://config/calm_night.tres"], ["Ночные чудища", "res://config/night_mobs/"], ["Страшная ночь: твари и злые друзья", LabDread.N], ["Палатка и костёр", "res://config/camp.tres"], ["Костры: огонь и дым", "res://config/fire.tres"], ["Погода: какая бывает", "res://config/weather/"],
	["Бой: заряд, выносливость, приёмы, счётчик", "res://config/fight.tres"], ["Как дерётся каждый тип оружия", "res://config/weapon_styles/"], ["Приёмы врагов", "res://config/moves/"],
	["Готовка и крафт: правила", "res://config/craft.tres"], ["Рецепты: еда, поделки, ковка", "res://config/recipes/"], ["Материалы: где растут, с кого падают", "res://config/materials/"],
	["Рубка деревьев: сколько ударов, дерево с них", "res://config/axe.tres"], ["Брёвна на траве: сколько, где, поленья", "res://config/logs.tres"], ["Старый хлам: сколько мест, забор, удары", "res://config/scrap.tres"], ["Старый хлам: какой бывает и что внутри", "res://config/scrap/"], ["Добыча киркой: порода, завалы, карта", "res://config/mining.tres"], ["Добыча киркой: какие бывают жилы", "res://config/veins/"],
	["Рыбалка на хлам: заброс, поклёвка, вид", "res://config/fishing.tres"],
	["Свой дом: сколько, цвета, свет", "res://config/home.tres"], ["Свой дом: что строят и из чего", "res://config/home_parts/"],
	["Сад и ягоды: сколько растёт, чем кормить друзей", "res://config/garden.tres"], ["Сад: что растёт на грядках", "res://config/crops/"],
	["Сутки и небо", "res://config/day_cycle.tres"], ["Серое небо завода вдали", SMOG], ["Страшная ночь: как часто, где спокойно", LabDread.D], ["Страшная ночь: виды", LabDread.LOOKS], ["Корень кошмара", LabDread.R], ["Заброшенная вышка", LabDread.T], ["Виды дорог", "res://config/roads/"], ["Хайвей на столбах", "res://config/skyway.tres"],
	["Конусы и автоматы у дорог", "res://config/roadside.tres"], ["Автоматы: какие бывают", "res://config/vending/"],
	["Фигуры людей: пропорции и лицо", FIGURES], ["Гладкий аниме-вид: рот, линия, свет", ANIME], ["Живые движения героя: стойка, бег, прыжок, удары", "res://config/hero_motion.tres"], ["Надетые вещи на герое: что видно", "res://config/worn.tres"], ["Надетые вещи на герое: как сидит каждая", "res://config/worn/"], ["Звук и музыка", SOUND], ["Обводка персонажей: толщина, цвет, кого", INK], ["Эффекты ударов: свет за клинком, вспышки, искры, лучи стрел", HITFX], ["Цифры урона: размер, цвет, как летят", DMGN], ["Оповещения о новом: тексты, время, место", "res://config/news.tres"], ["За что опыт: слова в журнале", "res://config/xp.tres"], ["Создатели: кто делал игру", "res://config/credits.tres"], ["Колесо действий: клавиша, что в нём, вид", WHEEL],
	["Рост героя: семя грёз, что даёт надетое, прибавки друзей", "res://config/hero_grow.tres"],
	["Мысли героя: вид, время", "res://config/guide.tres"], ["Мысли героя: дела по порядку", "res://config/guide_steps/"], ["Мысли героя: к случаю", "res://config/guide_tips/"],
	["Смерть: что пропадает, когда просыпаешься", "res://config/death.tres"],
	["Мусор: где лежит, сбор, сдача", "res://config/litter.tres"], ["Мусор: какой бывает", "res://config/litter/"],
	["Зоны: сила, логова, награда, имена", "res://config/realms.tres"], ["Зоны: кто живёт в логовах", "res://config/lairs/"],
	["Зачем драться: опыт, еда для отвлечения, свободные поляны", "res://config/purpose.tres"], ["Лагеря: сколько, кто стережёт сундук", "res://config/mob_camps.tres"], ["Птицы на возвышениях: где, полёт, броски", "res://config/high_birds.tres"], ["Поляны монстров: где, сколько, боссы", "res://config/glades.tres"], ["Поляны монстров: кто живёт", "res://config/glades/"],
	["Существа: сколько, знакомство, друзья", "res://config/creatures.tres"], ["Существа: какие бывают", "res://config/creatures/"], ["Друзья: большие умения и ветки", "res://config/friend_trees/"], ["Друзья: черты характера", "res://config/friend_traits/"], ["Следы редких зверей: как часто, вид, тайник", TRACKS], ["Следы на песке и снегу: чьи, сколько держатся, вид", STEPS],
	["Поляны топотунов", "res://config/bird_fields.tres"], ["Топотуны: какие бывают", "res://config/birds/"],
	["Как достаётся транспорт", "res://config/transport.tres"], ["Машина с большими колёсами", "res://config/car_big.tres"], ["Машина: прежний внедорожник", "res://config/car.tres"], ["Мотоцикл", "res://config/moto.tres"], ["Зонтик на машине и мотоцикле", "res://config/umbrella_ride.tres"], ["Бензин и заправки", "res://config/fuel.tres"], ["Карабкаться на камни и уступы", "res://config/climb.tres"], ["Верёвка", "res://config/rope.tres"], ["Светящиеся палочки", "res://config/glow.tres"], ["Прицел, лук и броски", "res://config/physical.tres"],
	["История: общие слова", "res://config/story_dream_fields.tres"], ["Начало с пастушкой: слова, кто когда приходит", GIRL], ["Ангел: слова во сне, вид, статуя в поле", ANGEL], ["Завод в начале: номер, крик, длина, звук", PROLOGUE], ["Развитие героя", "res://config/progress.tres"], ["С чем начинают все герои (без классов)", "res://config/hero_start.tres"],
	["Подземелья: какие есть", "res://config/locations/"], ["Подземелья: биомы и мобы", "res://config/biomes/"], ["Вид пещер и камера в них", "res://config/cave_look.tres"],
]
# первая страница вкладки «★ Главные настройки»: [подпись, файл, поле]. Есть ли вещь в игре — не здесь, а в LabStuff.LIST («Что есть в игре»)
# (вместо файла папка — по галочке на каждый файл в ней)
const SWITCHES := [
	["Как далеко друг от друга"], ["Первый приют от старта, м", "res://config/delivery.tres", "shelter_first"], ["Между приютами, м", "res://config/delivery.tres", "shelter_gap"],
	["Между лагерями, м", "res://config/mob_camps.tres", "gap"], ["Между стаями птиц на возвышениях, м", "res://config/high_birds.tres", "gap"], ["Между полянами монстров, м", "res://config/glades.tres", "gap"], ["Между стаями в полях, м", W, "pack_gap"], ["Между замками, м", "res://config/castles.tres", "gap"],
	["Между находками, клеток (клетка 2 м)", W, "finds_gap"], ["Вышки и дороги не ближе к деревне, м", W, "clear_home"], ["Сказка вокруг деревни, м", W, "tale_home"],
	["Тихий кусок дороги, м", "res://config/rhythm.tres", "quiet_len"], ["Событие в дороге: через сколько метров, от и до", "res://config/way_events.tres", "every"],
	["Сколько всего вокруг"], ["Приюты", "res://config/delivery.tres", "shelter_count"], ["Лагеря с сундуком, на квадратный километр", "res://config/mob_camps.tres", "per_km"], ["Птицы на возвышениях, стай на квадратный километр", "res://config/high_birds.tres", "per_km"], ["Поляны монстров", "res://config/glades.tres", "count"],
	["Стаи в полях: множитель", W, "mob_density"], ["Густота друзей (существа-компаньоны): на какой доле земли кто-то живёт", "res://config/creatures.tres", "density"],
	["Замки и башни: множитель", "res://config/castles.tres", "many"], ["Угольные шахты", "res://config/coal_mine.tres", "count"], ["Находки: множитель всех", W, "finds_density"], ["Летающие острова", W, "sky_islands"],
	["Находки, привалы с костром и загадки: сколько каждых"], ["", "res://config/finds/", "count"],
	["Время суток"], ["", DAY, "hold_hour"], ["Остановить время", DAY, "hold_time"], ["День сменяет ночь", W, "day_night"],
	["Деревни и люди"], ["Жители сидят кругом у кристалла (пока нет домов)", W, "village_circle"],
	["Таверны в других деревнях (доля)", W, "village_inns"],
	["Деревня на горе", W, "hill_village"],
	["Дела"], ["Начинать в поле, а не в деревне", W, "wild_start"], ["Ангел из кубиков (без галочки — гладкий)", ANGEL, "voxel"], ["После гибели просыпаться у статуи, пока не спал в палатке или приюте (без галочки — в деревне)", ANGEL, "wake"],
	["Доставка"], ["Сказочный домик почты", "res://config/delivery.tres", "post_fairy"],
	["Существа"], ["Друзья помогают в дороге", "res://config/creatures.tres", "help"], ["Друзья помогают в бою", "res://config/creatures.tres", "fight"],
	["Друзья живые в дороге: визжат, спят, мёрзнут, смотрят по сторонам", "res://config/creatures.tres", "alive"], ["Привалы: друзья устраиваются у костра и вокруг тебя", "res://config/creatures.tres", "camp"], ["На привале любимчик спит у тебя на коленях", "res://config/creatures.tres", "camp_lap"],
	["Кого из врагов можно приручить"], ["", "res://config/enemies/", "tameable"],
	["Опасности и добыча"], ["Расти от путешествий, а не от убийств: у боя есть причина (без галочки — опыт за врагов, как раньше)", "res://config/purpose.tres", "enabled"],
	["Выживание"],
	["Биты и трубы рядом с мечами: 0 — только сделать, 1 — наравне", "res://config/craft.tres", "junk_weapons"],
	["Иконки вещей из кубиков (без галочки — пиксельные картинки)", "res://config/icons.tres", "enabled"], ["Настоящие модели вместо кубиков на иконках оружия и одежды", "res://config/icons.tres", "fine"], ["Окошко с крутящейся моделью при наведении на вещь", "res://config/icons.tres", "card_on"], ["Настоящий огонь у костров (без галочки — из кубиков)", "res://config/fire.tres", "fire"], ["Настоящий дым у костров (без галочки — из кубиков)", "res://config/fire.tres", "smoke"],
	["Бой"], ["Новый бой: снять — всё точно как раньше, все пять новинок разом", "res://config/fight.tres", "on"],
	["Бить туда, куда стоит герой (без галочки — туда, куда смотрит камера)", GC, "hit_own_way"], ["Помощь: доворот к врагу рядом, градусы (0 — без помощи)", GC, "hit_help"],
	["Заряженный удар: попадания наполняют синюю полоску, держи левую кнопку и отпусти", "res://config/fight.tres", "charge_on"], ["Удары почти не тратят выносливость", "res://config/fight.tres", "light_on"], ["Каждое оружие дерётся по-своему", "res://config/fight.tres", "styles_on"], ["Счётчик попаданий: без промахов бьёшь больнее", "res://config/fight.tres", "streak_on"],
	["Герой"], ["Фигура героя и всех людей", LOOK, "figure"], ["Герой из файла VRoid (папка models/vroid)", ANIME, "hero"], ["Живые движения у героя из файла (без галочки — процедурные, как раньше)", "res://config/hero_motion.tres", "on"], ["Волосы, шарф и хвост героя из файла качаются", ANIME, "hair"], ["Насколько свободно качаются волосы", ANIME, "hair_soft"], ["Ветер в волосах (0 — нет)", ANIME, "hair_wind"], ["Гладкие аниме-враги (без галочки — из кубиков)", ANIME, "mobs"], ["Враги бывают взрослыми (без галочки — все выглядят маленькими)", ANIME, "mobs_grown"], ["Свет на герое из файла, его вещах и гладких мобах", ANIME, "look"], ["Насколько темнеют герой, мобы, друзья, камни и растения в чужой тени (0 — как раньше)", ANIME, "cast_dark"], ["Гладкие аниме-друзья и дикие существа (без галочки — из кубиков)", ANIME, "friends"], ["Прицел из-за плеча, натяжение лука, метание оружия", "res://config/physical.tres", "enabled"],
	["Транспорт"], ["Транспорт с самого начала (без галочки начинаешь пешком)", "res://config/transport.tres", "from_start"], ["После смерти транспорт перемещается к тебе", "res://config/transport.tres", "after_death"],
	["Машина с большими колёсами (без галочки — прежний внедорожник)", "res://config/transport.tres", "car_big"],
	["Птица летает", W, "mount_fly"], ["Птиц надо приручать", "res://config/bird_fields.tres", "tame"],
	["Как двигаться"], ["Прежнее лазание по скалам (когда карабканье выключено)", GC, "wall_climb"],
	["Плавание", GC, "swim_enabled"], ["Красться", GC, "sneak_on"], ["Кувырок", GC, "dodge_enabled"], ["Пинок ногой", GC, "kick_on"],
	["Вещи и сундуки"], ["Сундук — модель с крышкой (без галочки — картинка)", "res://config/loot.tres", "chest_model"], ["Одинокие сундуки, на квадратный километр (при лагерях убраны)", "res://config/loot.tres", "more_chests"], ["Шансы выпасть с врага: множитель", "res://config/loot.tres", "mob_k"], ["С хозяев полян и пещер всегда что-нибудь падает", "res://config/loot.tres", "boss_sure"], ["Вещи выпрыгивают из побеждённых врагов", "res://config/loot.tres", "mob_hop"], ["Размер того, что выпало с врага", "res://config/loot.tres", "mob_size"], ["Добыча сама летит к тебе", JUICY, "magnet"], ["Откуда летит выпавшее, м", JUICY, "far"], ["Ноты при подборе", JUICY, "notes"], ["Вспышка у редкой вещи", JUICY, "rare"], ["Случайные «+5» вместо вещи из списка, доля", "res://config/loot.tres", "random_share"], ["Редкие вещи на земле светятся", "res://config/loot.tres", "shine"], ["", "res://config/loot/", "enabled"],
	["Чудеса"], ["Все чудеса сразу (попробовать)", "res://config/wonders.tres", "start_all"], ["Где находятся", "res://config/wonders.tres", "way"], ["Луч света над чудом", "res://config/wonders.tres", "beam"], ["Жители рассказывают, где искать", "res://config/wonders.tres", "rumors"], ["Вместо колец и сапог «+5» чаще полезное, доля", "res://config/wonders.tres", "fewer_plain"],
	["Дороги"],
	["Шоссе от деревни, м", W, "highway_home"], ["Шоссе не видно из деревни", W, "highway_hidden"],
	["Экран"], ["Название земли при входе тонкими буквами (без галочки — маленькая надпись)", "res://config/realms.tres", "big_title"], ["Кнопка «Сохранить» на паузе", GC, "save_button"], ["«Продолжить» возвращает на то же место (без галочки — в деревню)", GC, "save_place"], ["Главное меню: «Редактор уровней»", GC, "menu_editor"], ["Главное меню: «Как играть»", GC, "menu_help"], ["Настройки: кнопка «Создатели»", GC, "menu_credits"], ["Колесо действий: держать C", WHEEL, "enabled"], ["Меню с вкладками на Tab", GC, "menu_on"], ["Мышь крутит камеру при открытом инвентаре", GC, "inv_mouse_look"], ["Оповещения о новом: плашка и точка на вкладке", "res://config/news.tres", "enabled"], ["Короткие подсказки справа внизу вместо журнала", GC, "hint_on"], ["Подсказка держится, с", GC, "hint_time"], ["Градусы наверху и стрелка: теплеет или холодает", GC, "place_temp"], ["Температура и бодрость слева внизу", GC, "state_bars"], ["Объяснять непонятное, когда случилось впервые", "res://config/guide.tres", "explain"], ["Сообщений в журнале слева внизу", GC, "log_lines"], ["Журнал пишет, за что опыт", "res://config/xp.tres", "enabled"], ["Подписи и цифры на полосках: HP, ST, MP, XP", GC, "bar_text"], ["Полоска HP вспыхивает при потере", GC, "hp_flash"], ["Журнал гаснет через, с (0 — не гаснет)", GC, "log_time"], ["Время, погода, биом и место наверху", GC, "place_on"], ["Погода в строке наверху", GC, "place_weather"], ["Портрет героя рядом с полосками", GC, "hero_portrait"], ["Портреты жителей в разговоре", W, "npc_portrait"],
	["Обводка персонажей"], ["Чёрная обводка у героя, жителей, врагов, существ и друзей", INK, "enabled"], ["Толщина обводки, м (0.012 — как у машины)", INK, "width"],
	["Эффекты ударов"], ["Вид следа", HITFX, "look"], ["Как исчезает побеждённый враг", HITFX, "gone"], ["Сколько искр", HITFX, "motes"],
	["Цифры урона"], ["Как летят", DMGN, "motion"], ["Размер", DMGN, "size"], ["Сколько секунд видны", DMGN, "time"],
	["Карта"], ["Карта открывается по мере пути", W, "fog_of_war"], ["Контур суши виден и на неоткрытой карте", GC, "map_coast"],
	["Звук"], ["Готовые звуки (без галочки слышны только твои файлы)", SOUND, "stock"], ["Голос героя: вскрики в бою и прыжке", SOUND, "voice"], ["Чей голос, если при создании не выбран", LOOK, "voice"],
]
# вкладки «Мира»: [название, заголовки из SWITCHES, страницы (путь из PAGES или название)]. Новая галочка под знакомым заголовком
# сама попадёт на его вкладку; заголовок или страница, которых здесь нет, соберутся на вкладке «Остальное»
const TABS := [
	["Земля", [], [LAND, LabGround.PAGE, LabRocks.PAGE, LabShore.PAGE, LabFairy.PAGE, "★ Биомы", BIOMES, "★ Текстуры: размер и расположение", GROUND, STEPS, REAL, "res://config/water.tres", "Мир: Основное", "Мир: Карта: размер и земля", "Мир: Скалы и горы",
		"Мир: Сказочный рельеф", "Мир: Край мира: пляж и океан", "Мир: Биомы и земли"]],
	["Что есть в игре", [], [LabStuff.PAGE]],
	["Страшная ночь", [], [LabDread.PAGE]],
	["Сколько и где", ["Как далеко друг от друга", "Сколько всего вокруг", "Находки, привалы с костром и загадки: сколько каждых"], []],
	["Деревня", ["Деревни и люди"], [NAMES_PAGE, "res://config/villagers/", "res://config/mill.tres", "Мир: Родная деревня", "Мир: Жители деревни", "Мир: Как далеко от деревни"]],
	["Дела", ["Дела"], ["res://config/guide.tres", "res://config/guide_steps/", "res://config/guide_tips/", "res://config/quests/", "Мир: Задания", "Мир: Заметки героя: что вокруг", "res://config/story_dream_fields.tres", GIRL, ANGEL, PROLOGUE, "res://config/tower_path.tres", "res://config/captured/",
		"res://config/oil_lakes/", "res://config/cleaner.tres"]],
	["Доставка", ["Доставка"], ["res://config/delivery.tres", "res://config/first_parcels.tres", "res://config/shelters/", "res://config/cargo/", "res://config/growth.tres", "res://config/place_perks/", "res://config/newcomers/"]],
	["В пути", [], ["res://config/rhythm.tres", "res://config/finds/", "res://config/sand_city.tres", "res://config/snow_crown.tres", "res://config/snow_giant.tres", "res://config/great_tree.tres", "res://config/chapel.tres", "res://config/cliff.tres", "res://config/ravine.tres", "res://config/coal_mine.tres", "res://config/castles.tres", "res://config/castles/", "res://config/keep.tres", "res://config/way_events.tres", WAY, "Мир: Места на карте"]],
	["Враги", ["Опасности и добыча"], [LabMobs.PAGE, "res://config/realms.tres", "res://config/lairs/", "res://config/purpose.tres", "res://config/zones/", "Мир: Враги: уровни и сколько их", "res://config/mob_camps.tres", "res://config/high_birds.tres", "res://config/glades.tres", "res://config/glades/", "res://config/moves/", "res://config/day_slimes.tres", "res://config/easy_start.tres", NIGHT]],
	["Существа", ["Существа", "Кого из врагов можно приручить"], [LabFriends.WHERE, LabFriends.PAGE, "res://config/creatures.tres", "res://config/creatures/", "res://config/friend_trees/", "res://config/friend_traits/", TRACKS]],
	["Добыча", ["Вещи и сундуки", "Чудеса"], ["res://config/elements.tres", "res://config/mix.tres", "res://config/upgrade.tres", "res://config/gear.tres", "res://config/loot.tres", JUICY, "res://config/loot/", "res://config/hearts.tres", "res://config/wonders.tres", "res://config/wonders/"]],
	["Герой", ["Бой", "Герой", "Как двигаться"], [LabStart.PAGE, "res://config/fight.tres", "res://config/weapon_styles/", FIGURES, ANIME, "res://config/hero_motion.tres", "res://config/worn.tres", "res://config/worn/", "res://config/hero_grow.tres", "res://config/progress.tres", "res://config/physical.tres", "res://config/climb.tres", "res://config/rope.tres", "res://config/board.tres", "res://config/warm_lantern.tres", "res://config/glow.tres", "Мир: Начало игры"]],
	["Выживание", ["Выживание"], ["res://config/survive.tres", "res://config/dangers/", "res://config/calm_night.tres", "res://config/death.tres", "Мир: Усталость, холод и жара", "res://config/camp.tres", "res://config/fire.tres", "res://config/craft.tres", "res://config/recipes/", "res://config/axe.tres", "res://config/logs.tres", "res://config/scrap.tres", "res://config/scrap/", "res://config/mining.tres", "res://config/veins/", "res://config/fishing.tres", "res://config/home.tres", "res://config/home_parts/", "res://config/garden.tres", "res://config/crops/", "res://config/materials/"]],
	["Транспорт", ["Транспорт"], ["res://config/transport.tres", "res://config/car_big.tres", "res://config/car.tres", "res://config/moto.tres", "res://config/umbrella_ride.tres", "res://config/fuel.tres",
		"Мир: Ездовая птица", "res://config/bird_fields.tres", "res://config/birds/"]],
	["Дороги", ["Дороги"], ["res://config/roads/", "Мир: Дороги", SKYWAY, "res://config/roadside.tres", "res://config/vending/", "res://config/litter.tres", "res://config/litter/"]],
	["Небо", ["Время суток"], ["★ Небо и туман биомов", LabGlow.PAGE, DAY, SMOG, "res://config/weather/", "Мир: Погода", "Мир: Облака", "Мир: День и ночь, факелы", "Мир: Вид и даль"]],
	["Пещеры", [], ["res://config/cave_look.tres", "Мир: Пещеры", "res://config/locations/", "res://config/biomes/"]],
	["Экран и звук", ["Экран", "Обводка персонажей", "Эффекты ударов", "Цифры урона", "Карта", "Звук"], [LOOKS, WHEEL, INK, HITFX, DMGN, SOUND, "res://config/news.tres", "res://config/xp.tres", "res://config/credits.tres", "res://config/icons.tres", "Мир: Карта (M): что открыто"]],
	["Наборы и отмена", [], ["★ Наборы мира и отмена"]],
]
const REST := "Остальное"
const LAND := "★ Поляны, холмы, горы, вода, дороги"   # world_maker.gd, с превью
const NAMES_PAGE := "★ Названия мест"
# страница «★ Названия мест»: [заголовок], дальше [файл или папка, поле, подпись]
const NAMES := [
	["Деревни"], ["res://config/delivery.tres", "home_name", "Родная деревня"], ["res://config/zones/", "village", "Первая деревня земли"], ["res://config/zones/", "more_villages", "Ещё деревни этой земли, по одной в строке"],
	[W, "village_names", "Запасные: для больших карт, берутся по порядку"],
	["Зоны"], ["res://config/realms.tres", "home_name", "Первая зона, где начинается игра"], ["res://config/realms.tres", "names", "Зелёные, по одному в строке"], ["res://config/realms.tres", "names_hot", "Жаркие"], ["res://config/realms.tres", "names_cold", "Снежные"], ["res://config/lairs/", "title", "Логово"],
	["Биомы"], [BIOMES, "title", "Биом"],
	["Приюты"], ["res://config/shelters/", "title", "Приют"], ["res://config/shelters/", "keeper", "Кто там живёт"],
	["Замки и башни"], ["res://config/castles/", "title", "Первый такой"], ["res://config/castles/", "more_titles", "Следующие такие же, по одному в строке"],
	["Город в песках"], ["res://config/sand_city.tres", "title", "Город под миражом"],
	["Снега"], ["res://config/snow_crown.tres", "title", "Ледяная корона"], ["res://config/snow_giant.tres", "title", "Великан с ёлками на спине"], ["res://config/warm_lantern.tres", "title", "Фонарь из короны"],
	["Угольные шахты"], ["res://config/coal_mine.tres", "title", "Угольная шахта"],
	["Храм"], ["res://config/chapel.tres", "title", "Храм с витражами"],
	["Утёс"], ["res://config/cliff.tres", "title", "Утёс на лугу"],
	["Расщелина"], ["res://config/ravine.tres", "title", "Расщелина на лугу"],
	["Захваченные места"], ["res://config/captured/", "title", "Пока захвачено"], ["res://config/captured/", "free_title", "Когда свободно"],
	["Поляны монстров"], ["res://config/glades/", "title", "Поляна"],
	["Боссы"], ["res://config/lairs/", "boss_title", "Хозяин зоны"], ["res://config/zones/", "boss_title", "Хозяин земли"], ["res://config/glades/", "boss_title", "Хозяин поляны"], ["res://config/biomes/", "boss_title", "Хозяин пещеры"],
	["Озёра"], ["res://config/oil_lakes/", "title", "Пока грязное"], ["res://config/oil_lakes/", "clean_title", "Когда отмыто"],
	["Дороги"], [W, "highway_title", "Шоссе"], [SKYWAY, "title", "Хайвей на столбах"],
	["Пещеры и башни"], ["res://config/locations/", "title", "Пещера или башня"],
	["Находки и места на карте"], [W, "name_tower", "Смотровая вышка"], [W, "name_shrine", "Святилище"], [W, "name_ruin", "Руины"], [W, "name_birds", "Поляна топотунов"], ["res://config/finds/", "title", "Находка"],
	["Имена жителей"], [W, "npc_names_f", "Женские"], [W, "npc_names_m", "Мужские"],
]
const ALL := "Всё"
# в этих файлах постройка мира нужна только этим полям, остальное действует сразу
const BUILD_PROPS := {
	"res://config/hero_motion.tres": [], "res://config/worn.tres": [], "res://config/worn/": [],
	"res://config/car.tres": ["enabled"], "res://config/car_big.tres": [], "res://config/moto.tres": ["enabled"], "res://config/fuel.tres": ["enabled", "stations", "from_village"],
	"res://config/keep.tres": [], JUICY: [], TRACKS: [], STEPS: [], "res://config/loot.tres": ["more_chests", "chest_gap", "chest_model", "chest_size", "chest_plain", "chest_iron", "chest_gold"], "res://config/mill.tres": ["rye_size"], "res://config/sand_city.tres": [], "res://config/snow_crown.tres": [], "res://config/warm_lantern.tres": ["count"], "res://config/snow_giant.tres": [], "res://config/great_tree.tres": [], "res://config/chapel.tres": [], "res://config/cliff.tres": [], "res://config/ravine.tres": [], "res://config/coal_mine.tres": [], "res://config/mob_camps.tres": [], "res://config/mining.tres": [], "res://config/night_root.tres": [], "res://config/dead_tower.tres": [], "res://config/scrap.tres": [], "res://config/scrap/": [], "res://config/veins/": [], "res://config/realms.tres": [], "res://config/lairs/": [],
	"res://config/enemies/": ["enabled"], LabRocks.DIR: ["space", "collision"], "res://config/fairy_trees/": ["lands", "often", "plant", "tall", "vary", "crown_wide"], "res://config/fairy_look.tres": ["enabled", "many"],
	"res://config/castles.tres": ["enabled", "many", "from_home", "gap"], "res://config/castles/": ["enabled", "count", "plan", "high", "biomes"],
	"res://config/tower_path.tres": ["enabled", "first_far", "last_share", "heart_share", "spread", "home_clean"],
	"res://config/transport.tres": ["shed", "shed_from", "shed_band", "parts", "parts_from", "parts_to", "car_where"],
	"res://config/delivery.tres": ["shelters", "shelter_count", "shelter_gap", "shelter_first", "shelter_near", "way_far", "way_hard", "way_dry", "way_round", "way_off", "post_fairy", "post_owl", "post_lights", "post_wood", "post_roof", "post_cloth", "own_model"], "res://config/craft.tres": ["wild_food"], "res://config/garden.tres": ["berries", "near_start", "start_far"], "res://config/crops/": ["wild"], "res://config/game_config.tres": []}
# этим папкам и файлам постройка нужна всегда
const BUILD_FILES := ["res://config/world.tres", "res://config/zones/", "res://config/surface_biomes/", "res://config/roads/", "res://config/finds/", "res://config/shelters/", "res://config/captured/",
	"res://config/oil_lakes/", "res://config/villagers/", "res://config/materials/", "res://config/skyway.tres"]
const RESTART_FILES := ["res://config/locations/", "res://config/biomes/"]
const NEW_WORLD := ["biomes_far", "size_cells", "world_seed", "start_field", "start_field_size", "from_start", "start_crater", "start_view_high", "start_view_wide", "start_view_home"]
# уже начатое идёт по-старому, новое — по-новому
const NEXT_FILES := ["res://config/quests/", "res://config/way_events/", "res://config/cargo/", "res://config/night_mobs/"]
const NEW_HERO := ["start_time", "torches_start"]
const CAVE_GROUPS := ["Генератор", "Этажи", "Биомы на этаже", "Наполнение этажа", "Ловушки", "Большая пещера", "Пещеры:", "Разрушаемые"]
const LabLang := preload("res://scripts/ui/lab_lang.gd")
const LabMobs := preload("res://scripts/ui/lab_mobs.gd")
# что значит пустой список: как у _res_list
const MOB_EMPTY := {"field_mobs": ["", "врага", "никого: врагов на полях нет", true], "camp_kinds": ["", "врага", "те же, что на полях этого биома", true], "night_kinds": ["", "врага", "те же, что водятся в этом биоме", true], "hosts": ["", "хозяина", "никто из хозяев", false]}
const MOB_LISTS := ["mobs", "hosts", "field_mobs", "camp_kinds", "night_kinds"]
# списки файлов: класс → [папка, что добавить, что значит пустой список, имеет ли смысл «доля» (повтор = чаще)]
const FILE_LISTS := {"SurfaceBiomeDef": [BIOMES, "биом", "в любых биомах", false], "TreeDef": ["res://config/trees/", "дерево", "деревьев нет", true], "RockDef": ["res://config/rocks/", "камень", "только простые валуны", true]}
const PLACE_LISTS := ["places", "in_chests"]   # где бывают сундуки: вещи и чудеса
# подписи полей, у которых в скрипте нет комментария
const PLAIN := {"enabled": "Есть в игре", "title": "Название", "color": "Цвет", "damage": "Урон", "gold": "Золото", "xp": "Опыт", "count": "Сколько", "level": "Уровень", "biome": "Биом", "sound": "Звук",
	"night": "Ночь", "dawn_phase": "Рассвет", "day": "День", "dusk_phase": "Закат"}
const WHEN := {"live": "сразу", "build": "на прогулке и в новых мирах", "world": "только в новом мире", "hero": "у нового героя", "restart": "после перезапуска игры", "cave": "в следующей пещере", "next": "в следующий раз"}

var g: Node = null
var ui: Control = null          # lab_panel.gd: его ползунки и кнопки
var en := {}                    # «путь|поле» → английские строки: изменено, но ещё не записано (lab_lang.gd)
var pend := {}                  # путь → {поле: значение}: изменено, но ещё не записано
var _cur := {}                  # путь → [md5, ресурс из файла]
var _props := {}                # скрипт → список полей
var _topics: Array = []         # [название, путь, группа world.tres]
var _topic := 0
var _tab: String = TABS[0][0]    # открытая вкладка из TABS
var _strip: OptionButton        # разделы из TABS
var _sub: HFlowContainer        # вкладки внутри длинной страницы
var _file := ""
var _find := ""
var _like := ""                 # с какого биома делать новый
var _tex := GROUND + "|rock"      # какую картинку крутим: файл|начало имён полей
var _look_file := ""             # чью землю крутим на странице «★ Вид земли»
var _look_kind := ""             # песок это, снег или луг
var _look_view: GroundPreview    # её превью
var _shore_file := ""            # берег какого биома открыт на странице «★ Песок у озёр»
var _shore_view: ShorePreview     # её превью
var _fairy_file := ""            # какое растение открыто на странице «★ Деревья и кусты»
var _fairy_kind := ""
var _fairy_view: FairyView       # его превью
var _rock_view: RockView         # превью страницы «★ Камни»
var _rock_file := ""             # какой камень на ней открыт,
var _rock_world := false         # форму камня смотрят в мире, а не на превью
var _rock_biome := ""            # чьи камни
var _cliff_file := ""            # и какая порода склонов
var _rock_style := 0
var _sky_file := ""              # чьё небо крутим на странице «★ Небо и туман биомов»
var _sky_ph := "day"            # и в какое время суток
var _hour: HSlider             # «который час» на странице «★ Главные настройки»
var _undo: Array = []           # прежние тексты файлов: [{путь: текст}, …], последняя запись — в конце
var _pages: OptionButton
var _find_box: LineEdit
var _files: OptionButton
var _copy: Button
var _head: Label
var _rows: VBoxContainer
var _b_write: Button
var _b_try: Button
var _b_more: MenuButton         # MORE: то, что нужно редко
var _msg: Label
var _maker: WorldMaker          # страница «Земля» с превью
var _b_back: Button
var _ask: ConfirmationDialog

func setup() -> void:
	var u: Variant = JSON.parse_string(FileAccess.get_file_as_string(UNDO)) if FileAccess.file_exists(UNDO) else null
	if u is Array:
		_undo = u
	_topics = [["★ Главные настройки", "", ""], ["★ Биомы", BIOMES, "list"], ["★ Наборы мира и отмена", "", ""], [LAND, "", "land"], ["★ Текстуры: размер и расположение", GROUND, "tex"], ["★ Небо и туман биомов", BIOMES, "sky"], [LabGround.PAGE, "", "look"], [LabShore.PAGE, "", LabShore.KEY], [LabFairy.PAGE, "", LabFairy.KEY], [LabRocks.PAGE, "", LabRocks.KEY], [LabFriends.PAGE, "", "walk"], [LabFriends.WHERE, "", "where"], [LabMobs.PAGE, "", "mobs"], [NAMES_PAGE, "", "names"], [LabStuff.PAGE, "", "stuff"]]
	_topics.append([LabDread.PAGE, "", LabDread.KEY])
	_topics.append([LabStart.PAGE, "", LabStart.KEY])
	_topics.append([LabGlow.PAGE, LabGlow.ENV, LabGlow.KEY])
	for pg: Array in PAGES:
		if not LabDread.mine(pg[1]) and not pg[1] in [LabStart.HERO, CLIFFS, LabRocks.DIR] and (String(pg[1]).ends_with("/") or FileAccess.file_exists(pg[1])):
			_topics.append([pg[0], pg[1], ""])
	var seen := {}
	for p: Dictionary in props(W):
		if not seen.has(p["top"]) and not owner_of(W, p["name"]) in ["maker", LabShore.KEY]:   # раздел, который весь на страницах «Земля» и «Песок у озёр», отдельной страницей не нужен
			seen[p["top"]] = true
			_topics.append(["Мир: " + String(p["top"]), W, p["top"]])
	add_theme_constant_override("separation", 5)
	_strip = ui._pick_tabs(_tab_names(), _go_tab, _tab_hot)
	var h := HBoxContainer.new()
	add_child(h)
	h.add_child(_strip)
	var o := OptionButton.new()
	_pages = o
	o.focus_mode = Control.FOCUS_NONE
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.clip_text = true
	o.fit_to_longest_item = false
	h.add_child(o)
	var f := LineEdit.new()
	f.placeholder_text = "поиск по всему"
	f.clear_button_enabled = true
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.text_changed.connect(func(t: String) -> void:
		_find = t.strip_edges().to_lower()
		fill())
	ui.top.add_child(f)
	ui.top.move_child(f, 0)
	_find_box = f
	o.item_selected.connect(func(i: int) -> void: _open(o.get_item_id(i), ""))
	_topic = _tab_topics(_tab)[0]
	var h2 := HBoxContainer.new()
	add_child(h2)
	_files = OptionButton.new()
	_files.focus_mode = Control.FOCUS_NONE
	_files.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_files.clip_text = true
	_files.fit_to_longest_item = false
	_files.item_selected.connect(func(i: int) -> void:
		_file = _files.get_item_metadata(i)
		fill())
	h2.add_child(_files)
	_copy = ui._button("+ ещё один такой", func() -> void: _duplicate())
	_copy.tooltip_text = "Новый файл — копия этого. Дальше меняй его как хочешь"
	h2.add_child(_copy)
	_rows = ui._scroll(self)
	_maker = WorldMaker.new()
	_maker.hide()
	_maker.changed.connect(count)
	add_child(_maker)
	_look_view = GroundPreview.new()
	_look_view.hide()
	add_child(_look_view)
	_look_view.setup(g, ui)
	_shore_view = ShorePreview.new()
	_shore_view.hide()
	add_child(_shore_view)
	_shore_view.setup(g, ui)
	_fairy_view = FairyView.new()
	_fairy_view.hide()
	add_child(_fairy_view)
	_fairy_view.setup(g, ui)
	_rock_view = RockView.new()
	_rock_view.hide()
	add_child(_rock_view)
	_rock_view.setup(g, ui)
	_dialogs()
	_msg = ui._note("")
	add_child(_msg)
	# Здесь настраивают правила, по которым создаются миры, а не какой-то один мир. Поэтому кнопок две и называются они всегда одинаково
	var b := HBoxContainer.new()
	add_child(b)
	_b_back = ui._button("Вернуться", func() -> void:
		await _leave()
		Game.trial_end())
	_b_back.tooltip_text = "Закончить прогулку: в свой мир и к своему герою"
	_b_try = ui._button("Погулять", _try)
	_b_try.tooltip_text = "Погулять по миру с тем, что сейчас накручено. Гуляет копия героя: твой мир, герой и файлы игры не меняются"
	_b_write = ui._button("Сохранить", save)
	_b_write.tooltip_text = "По этим правилам будут создаваться все новые миры, у тебя и у игроков"
	_b_more = MenuButton.new()
	_b_more.text = "Ещё"
	_b_more.flat = false
	_b_more.focus_mode = Control.FOCUS_NONE
	for x: Button in [_b_back, _b_try, _b_write, _b_more]:
		x.add_theme_font_size_override("font_size", Game.ui_px(15))
		x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_child(x)
	var m := _b_more.get_popup()
	for it: Array in MORE:
		m.add_item(it[0])
		m.set_item_tooltip(m.item_count - 1, it[1])
	m.index_pressed.connect(func(i: int) -> void: [_drop, undo, _ask_this][i].call())
	_recall.call_deferred()

const MORE := [["Забыть несохранённое", "Все правки, которые ещё не сохранены"], ["Отменить последнее сохранение", "Файлы станут такими, как до него. Можно нажимать несколько раз подряд"],
	["Переделать мой мир по этим правилам", "Нужно редко: мир, в котором ты уже играешь, сам не меняется. Прежний останется рядом"]]

# несохранённое переживает переход в другой мир: попробовал, вернулся — всё на месте
func _exit_tree() -> void:
	var e := _maker.edited()
	Game.lab_keep = {} if pend.is_empty() and en.is_empty() and e.is_empty() else {"pend": pend, "land": e, "en": en}

func _recall() -> void:
	if Game.lab_keep.is_empty():
		return
	pend = Game.lab_keep["pend"]
	en = Game.lab_keep.get("en", {})
	_maker.v.merge(Game.lab_keep["land"], true)
	Game.lab_keep = {}
	for path: String in pend:
		for nm: String in pend[path]:
			_show_now(path, nm, pend[path][nm])
	fill()

func _drop() -> void:
	if pend.has(DAY) and g._cycle().hold_time:
		g._clock_set(_file_val(DAY, "hold_hour"))
	_forget()
	_msg.text = "Несохранённые правки забыты."
	fill()

# ───── вкладки ─────

# что лежит на вкладке: запись TABS; «Остальное» — всё, чего в TABS нет
func _tab_def(tab: String) -> Array:
	for t: Array in TABS:
		if t[0] == tab:
			return t
	var heads: Array = SWITCHES.filter(func(s: Array) -> bool: return s.size() == 1).map(func(s: Array) -> String: return s[0])
	var pages: Array = _topics.slice(1).map(_page_id)
	if tab != ALL:
		for t: Array in TABS:
			heads = heads.filter(func(x: String) -> bool: return not (t[1] as Array).has(x))
			pages = pages.filter(func(x: String) -> bool: return not (t[2] as Array).has(x))
	return [tab, heads, pages]

# страница папки или файла узнаётся по пути, остальные — по названию
func _page_id(t: Array) -> String:
	return t[1] if t[2] == "" and t[1] != "" else t[0]

func _tab_names() -> Array:
	var out: Array = TABS.map(func(t: Array) -> String: return t[0])
	var rest := _tab_def(REST)
	if not (rest[1] as Array).is_empty() or not (rest[2] as Array).is_empty():
		out.append(REST)
	return out + [ALL]

# номера страниц вкладки, по порядку из TABS. Первая — галочки, если они у вкладки есть
func _tab_topics(tab: String) -> Array:
	var def := _tab_def(tab)
	var out: Array = [] if (def[1] as Array).is_empty() else [0]
	for id: String in def[2]:
		var i := _topics.find_custom(func(t: Array) -> bool: return _page_id(t) == id)
		if i > 0:
			out.append(i)
	return out

# галочки вкладки вместе с заголовками
func _tab_switches(tab: String) -> Array:
	var heads: Array = _tab_def(tab)[1]
	var out: Array = []
	var on := tab == ALL
	for s: Array in SWITCHES:
		if s.size() == 1:
			on = heads.has(s[0])
		if on:
			out.append(s)
	return out

func _go_tab(tab: String) -> void:
	_tab = tab
	_open(_tab_topics(tab)[0], "")

# на вкладке есть несохранённая правка
func _tab_hot(tab: String) -> bool:
	if tab == TABS[0][0] and _maker.edits() > 0:
		return true
	if pend.is_empty() or tab == ALL:
		return false
	var has := func(at: String, path: String) -> bool: return at == path or at.ends_with("/") and path.begins_with(at)
	var sw := _tab_switches(tab)
	var pages := _tab_topics(tab)
	for path: String in pend:
		for nm: String in pend[path]:
			for s: Array in sw:
				if s.size() > 1 and s[2] == nm and has.call(s[1], path):
					return true
			for i: int in pages:
				var t: Array = _topics[i]
				if t[2] == "stuff" and LabStuff.has(path, nm) or t[2] == "look" and LabGround.has(path, nm) or t[2] == LabShore.KEY and LabShore.has(path, nm) or t[2] == LabFairy.KEY and LabFairy.has(path, nm) or t[2] == LabRocks.KEY and LabRocks.has(path, nm) or t[2] == "mobs" and LabMobs.has(path, nm) or t[2] == LabDread.KEY and LabDread.has(path, nm) or t[2] == LabStart.KEY and LabStart.has(path, nm):
					return true
				if i > 0 and has.call(t[1], path) and (path != W or _prop(path, nm).get("top", "") == t[2]):
					return true
	return false

# список страниц открытой вкладки
func _list_pages() -> void:
	var mine := _tab_topics(_tab)
	if not mine.has(_topic):   # сюда пришли по кнопке с другой вкладки
		for n: String in _tab_names():
			if _tab_topics(n).has(_topic):
				_tab = n
				mine = _tab_topics(n)
				break
	_pages.clear()
	for i: int in mine:
		_pages.add_item(_topics[i][0], i)
	_pages.selected = _pages.get_item_index(_topic)
	_pages.visible = mine.size() > 1
	_strip.size_flags_horizontal = Control.SIZE_FILL if _pages.visible else Control.SIZE_EXPAND_FILL
	ui._pick_mark(_strip, _tab)

# ───── страница ─────

func fill() -> void:
	ui._wipe(_rows)
	_sub = null
	_list_pages()
	var t: Array = _topics[_topic]
	var list: bool = t[2] == "list"
	var dir: bool = String(t[1]).ends_with("/") and _find == "" and not list and t[2] != "sky"
	_files.get_parent().visible = dir
	var on_land: bool = t[2] == "land" and _find == "" and g.try_biome == null
	(_rows.get_parent() as Control).visible = not on_land
	var on_look: bool = t[2] == "look" and _find == "" and g.surface and g.sg_on
	var on_fairy: bool = t[2] == LabFairy.KEY and _find == "" and g.surface and g.sg_on
	var on_shore: bool = t[2] == LabShore.KEY and _find == "" and g.surface and g.sg_on
	if not on_shore:
		_shore_view.hide()
	var on_rock: bool = t[2] == LabRocks.KEY and _find == "" and g.surface and g.sg_on and LabRocks.views(self)
	if not on_fairy:
		_fairy_view.hide()
	if not on_rock:
		_rock_view.hide()
	if not on_look:
		_look_view.hide()        # раньше «Земли»: кто показан последним, тот и прячет игру
	if on_land and _maker.visible:
		_maker.sync()            # файлы могли смениться: отмена записи, набор
	_maker.visible = on_land
	_look_view.visible = on_look
	_shore_view.visible = on_shore
	_fairy_view.visible = on_fairy and LabFairy.current(self) != ""
	_rock_view.visible = on_rock
	_head = ui._note("")         # листается вместе со строками
	_rows.add_child(_head)
	if g.try_biome != null:
		_rows.add_child(_try_bar())
	if g.sky_show != null and (_find != "" or not t[2] in ["sky", "look", LabShore.KEY, LabFairy.KEY] and not on_rock):
		g._sky_preview(null)   # ушли со страницы неба — вернуть настоящее
	if _find != "":
		_fill_find()
	elif _topic == 0:
		_head.text = "Справа — когда подействует. Остальное — во втором списке сверху."
		if _tab_topics(_tab).has(1):
			_rows.add_child(ui._button("Биомы: включить, посмотреть, добавить →", func() -> void: _open(1, "")))
		var walk := _topics.find_custom(func(x: Array) -> bool: return x[2] == "walk")
		if _tab_topics(_tab).has(walk):
			_rows.add_child(ui._button("Кто идёт со мной: отметить любых, без ловли →", func() -> void: _open(walk, "")))
		var told := []            # про что уже сказано, что выключено
		for s: Array in _tab_switches(_tab):
			if s.size() > 1:
				var off := _gates(s[1] if not String(s[1]).ends_with("/") else String(s[1]) + "x", "", s[2]).filter(func(x: Array) -> bool:
					return not told.has(x) and LabStuff.has(x[0], x[1]))
				told.append_array(off)
				_off_boxes(off, "часть настроек ниже сейчас не действует")
			if s.size() == 1:
				_rows.add_child(ui._label(s[0], 17))
				if s[0] == "Существа":
					_rows.add_child(how_many("res://config/creatures.tres|density"))
					_rows.add_child(_way_to("where"))
			elif s[2] == "hold_hour":
				_rows.add_child(_clock())
			elif String(s[1]).ends_with("/"):      # папка: галочка на каждый файл
				for pth: String in Game._list_res(String(s[1]).trim_suffix("/")):
					var fp := _prop(pth, s[2])
					if not fp.is_empty():
						_rows.add_child(_row(pth, fp, _title(pth)))
			elif FileAccess.file_exists(s[1]):
				var p := _prop(s[1], s[2])
				if not p.is_empty():
					_rows.add_child(_row(s[1], p, s[0]))
	elif list:
		_fill_biomes()
	elif _topic == 2:
		_fill_sets()
	elif t[2] == "tex":
		_fill_tex()
	elif t[2] == "sky":
		_fill_sky()
	elif t[2] == "look":
		LabGround.fill(self, _rows)
	elif t[2] == LabShore.KEY:
		LabShore.fill(self, _rows)
	elif t[2] == LabFairy.KEY:
		LabFairy.fill(self, _rows)
	elif t[2] == LabRocks.KEY:
		LabRocks.fill(self, _rows)
	elif t[2] == "walk":
		LabFriends.fill(self, _rows)
	elif t[2] == "where":
		LabFriends.fill_where(self, _rows)
	elif t[2] == "mobs":
		LabMobs.fill(self, _rows)
	elif t[2] == LabDread.KEY:
		LabDread.fill(self, _rows)
	elif t[2] == LabStart.KEY:
		LabStart.fill(self, _rows)
	elif t[2] == LabGlow.KEY:
		LabGlow.fill(self, _rows)
	elif t[2] == "names":
		_fill_names()
	elif t[2] == "land":
		pass    # всё в world_maker.gd
	elif t[2] == "stuff":
		LabStuff.fill(self, _rows)
	elif dir:
		if t[1] == BIOMES:
			_rows.add_child(ui._button("← ко всем биомам", func() -> void: _open(1, "")))
			_rows.add_child(ui._button("Небо и туман: рассвет, день, закат, ночь →", func() -> void: _open_sky(_file)))
		_fill_files(t[1])
		if t[1] == WAY:
			_rows.add_child(ui._button("Показать рядом (закрой пульт и смотри вперёд)", func() -> void:
				var no: String = g._wev_show(_file)
				_msg.text = no if no != "" else "Началось. Закрой пульт: это впереди."))
		_fill_file(_file, "")
	else:
		if t[1] == "res://config/craft.tres":
			_off_boxes(_gates(t[1], "", "junk_weapons"), "хлама в мире нет")
			_rows.add_child(ui._button("Дать хлам для пробы: банки, доски, гвозди, трубы, кола", func() -> void: _msg.text = g._junk_trial()))
		if t[1] == "res://config/home.tres":
			_rows.add_child(ui._button("Дать материалы для пробы: на один дом со всем, что внутри", func() -> void: _msg.text = g._dom_trial()))
		if t[1] == "res://config/hearts.tres":
			_rows.add_child(ui._button("Дать сердце для пробы", func() -> void: _msg.text = g._hrt_trial()))
		if t[1] == "res://config/survive.tres":
			_rows.add_child(ui._button("Дать всё для опасных земель: зонтик, очки, противогаз, факелы, тулуп, ушанку, валенки", func() -> void: _msg.text = g._sv_trial()))
			_rows.add_child(ui._button("Пусть буря придёт сейчас", func() -> void: _msg.text = g._sv_storm_now()))
		if t[1] == "res://config/mining.tres":
			_rows.add_child(ui._button("Дать все три кирки для пробы", func() -> void: _msg.text = g._mng_trial()))
			_rows.add_child(ui._button("Наполнить жилы в этом мире снова", func() -> void: _msg.text = g._mng_refill()))
		if t[1] == "res://config/garden.tres":
			_rows.add_child(ui._button("Дать всё для двора: материалы, лейку, семена, плоды", func() -> void: _msg.text = g._gar_trial()))
			_rows.add_child(ui._button("Пусть всё созреет сейчас", func() -> void: _msg.text = g._gar_all_ripe()))
		if t[1] == "res://config/fishing.tres":
			_rows.add_child(ui._button("Дать удочку для пробы", func() -> void: _msg.text = g._fish_trial()))
		if t[1] == "res://config/scrap.tres":
			_rows.add_child(ui._button("Перенестись к ближайшему хламу", func() -> void: _msg.text = g._scr_trial()))
			_rows.add_child(ui._button("Вернуть разбитое в этом мире", func() -> void: _msg.text = g._scr_again()))
		if t[1] == TRACKS:
			_rows.add_child(ui._button("Проложить следы рядом (закрой пульт и смотри вперёд)", func() -> void: _msg.text = g._trk_trial()))
		if t[1] == "res://config/mob_camps.tres":
			_rows.add_child(ui._button("Перенестись к ближайшему лагерю", func() -> void: _msg.text = g._camp_trial()))
		if t[1] == "res://config/high_birds.tres":
			_rows.add_child(ui._button("Перенестись к ближайшей стае", func() -> void: _msg.text = g._hb_trial()))
		if t[1] == "res://config/axe.tres":
			_rows.add_child(ui._button("Дать топор для пробы", func() -> void: _msg.text = g._axe_trial()))
			_rows.add_child(ui._button("Вернуть срубленные деревья в этом мире", func() -> void: _msg.text = g._axe_regrow()))
		_fill_file(t[1], t[2])
	count()

# ───── построить: этот мир, пробный, новый ─────

func _remake() -> void:
	await _leave()
	Game.world_remake(_maker.opts())     # сид и размер у мира остаются свои

# погулять, ничего не сохраняя
func _try() -> void:
	await _leave()
	var e := pend.duplicate(true)
	for path: String in _maker.v["·files"]:
		e[path] = (e.get(path, {}) as Dictionary).merged(_maker.v["·files"][path], true)
	Game.lab_tried = str([pend, _maker.edited()])
	Game.trial_start(_maker.opts(), e)

# в файлы игры. Свой мир остаётся как есть: правила — для новых
func save() -> void:
	var seen: bool = Game.trial() and Game.lab_tried == str([pend, _maker.edited()])
	await write()
	if _count() > 0:
		return                   # что-то не сохранилось, об этом уже сказано
	if seen:
		g.hot_waits = false      # мир для прогулки уже с этими правками
	if g.lab_at != "":
		return                   # write уже сказал
	_msg.text = "Сохранено. По этим правилам создаются все новые миры, у тебя и у игроков.%s" % (" Здесь видно не всё: остальное появится, когда зайдёшь в этот мир снова." if g.hot_waits else "")

func _ask_this() -> void:
	_ask.dialog_text = "Мир «%s», где ты сейчас, станет таким, как настроено. Герой и вещи останутся, начнёшь у старта. Деревня, дороги и места могут встать иначе. Прежний мир останется рядом, в списке миров." % Game.sv["world"].get("name", "")
	_ask.popup_centered()

# правок, которых в файлах ещё нет, и нужна ли им постройка мира
func _count() -> int:
	var n := _maker.edits() + en.size()
	for path: String in pend:
		n += (pend[path] as Dictionary).size()
	return n

func _dialogs() -> void:
	_ask = ConfirmationDialog.new()
	_ask.dialog_autowrap = true
	_ask.min_size = Vector2i(520, 0)
	_ask.ok_button_text = "Переделать"
	_ask.cancel_button_text = "Оставить как есть"
	_ask.confirmed.connect(_remake)
	add_child(_ask)

func _to_land(nm := "") -> void:
	_open(_find_page("land"), "")
	if nm != "":
		await _show_row(_maker, W + "|" + nm)

# прокрутить до строки и моргнуть ею
func _show_row(root: Control, field: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	for r: Control in root.find_children("*", "Control", true, false):
		if r.get_meta("field", "") == field:
			var sc := r.get_parent()
			while sc != null and not sc is ScrollContainer:
				sc = sc.get_parent()
			if sc != null:
				(sc as ScrollContainer).scroll_vertical += int(r.global_position.y - (sc as Control).global_position.y) - 90
			var tw := r.create_tween().set_loops(3)
			tw.tween_property(r, "modulate:a", 0.25, 0.25)
			tw.tween_property(r, "modulate:a", 1.0, 0.25)
			return

# уйти из этого мира: несохранённые правки — в файлы, герой сохранён.
# Уйти можно откуда угодно, как через паузу: из-за руля, из пещеры, с пробы биома
func _leave() -> void:
	_msg.text = "Строю мир, около минуты."
	await _paint()
	if g.try_biome != null:
		Game.sv["gold"] = g._try_was["gold"]   # на пробе биома ничего не нажито
	g._hero_save()

# ползунок «который час»: небо меняется сразу. Время остановлено — час ещё и ждёт записи в day_cycle.tres (hold_hour)
func _clock() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	var lbl: Label = ui._label("", 15)
	var info: Label = ui._label("", 12)
	info.modulate.a = 0.6
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hour = HSlider.new()
	_hour.max_value = 23.75
	_hour.step = 0.25
	_hour.focus_mode = Control.FOCUS_NONE
	_hour.scrollable = false
	var stands := func() -> bool: return val(DAY, "hold_time") == true
	var tell := func() -> void:
		var m := roundi(g.day_time * 1440.0) % 1440
		lbl.text = "Который час: %02d:%02d, %s" % [m / 60, m % 60, g._phase_name()]
		lbl.modulate = Color(1.0, 0.85, 0.45) if pend.has(DAY) and (pend[DAY] as Dictionary).has("hold_hour") else Color.WHITE
		if stands.call():
			info.text = "Видно сразу. Время остановлено: чтобы этот час остался и потом, нажми «Сохранить»."
		elif not g._wdef().day_night and not g._cycle().hold_time:
			info.text = "День не сменяет ночь, всегда полдень. Чтобы выбрать час, отметь «Остановить время» и нажми «Сохранить»."
		else:
			info.text = "Видно сразу. Дальше время идёт само."
	var go := func(h: float) -> void:
		g._clock_set(h)
		if stands.call():
			put(DAY, "hold_hour", h)
		tell.call()
	_hour.set_value_no_signal(g.day_time * 24.0)
	_hour.value_changed.connect(go)
	_hour.set_meta("tell", tell)
	vb.add_child(lbl)
	vb.add_child(_hour)
	var h := HBoxContainer.new()
	vb.add_child(h)
	var dc: DayCycleDef = g._cycle()
	for it: Array in [["Рассвет", dc.dawn * 24.0 + 0.25], ["Полдень", 12.0], ["Закат", dc.dusk * 24.0 - 0.25], ["Полночь", 0.0]]:
		var b: Button = ui._button(it[0], func() -> void:
			_hour.set_value_no_signal(it[1])
			go.call(_hour.value))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	vb.add_child(info)
	tell.call()
	return vb

# часы идут и при открытом пульте, если бой не на паузе
func _process(_delta: float) -> void:
	if g.sky_show != null and not is_visible_in_tree():
		g._sky_preview(null)   # пульт закрыли — небо снова настоящее
	if is_instance_valid(_hour) and _hour.is_visible_in_tree() and absf(_hour.value - g.day_time * 24.0) > 0.25:
		_hour.set_value_no_signal(g.day_time * 24.0)
		(_hour.get_meta("tell") as Callable).call()
	if _msg.visible != (_msg.text != ""):      # пустая строка места не занимает
		_msg.visible = _msg.text != ""

func _open(topic: int, file: String) -> void:
	_topic = topic
	_file = file
	_find = ""
	_find_box.text = ""
	fill()
	(_rows.get_parent() as ScrollContainer).scroll_vertical = 0

# ───── биомы ─────

# полоска сверху, пока идёт проба
func _try_bar() -> Control:
	var b: Button = ui._button("← Вернуться в свой мир (сейчас проба биома «%s»: только он сам, рельефа мира здесь нет)" % g.try_biome.title, func() -> void:
		_msg.text = "Возвращаюсь. Окно замрёт, это нормально."
		await _paint()
		g._try_end()
		fill())
	return b

func _paint() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

# все биомы: [файл, поле-галочка, ресурс игры]. Биом, сделанный прямо внутри земли, — в файле этой земли
func _biome_list() -> Array:
	var out: Array = []
	for pth: String in Game._list_res(BIOMES.trim_suffix("/")):
		out.append([pth, "enabled", load(pth)])
	for pth: String in Game._list_res("res://config/zones"):
		var b: Variant = (load(pth) as Resource).get("biome")
		if b is SurfaceBiomeDef and (b as Resource).resource_path.contains("::"):
			out.append([pth, "biome/enabled", b])
	return out

func _fill_biomes() -> void:
	_head.text = "Настроить биом и походить по нему. Проба — отдельная маленькая полянка: на ней только сам биом, без гор и вершин твоего мира."
	_rows.add_child(ui._button("Какие биомы есть в мире → Земля", _to_land.bind("·biomes")))
	var list := _biome_list()
	var whole := maxf(1.0, float(g.surf_bmap.size()))
	var bs: Array = g._surf_biomes()
	for it: Array in list:
		_rows.add_child(_biome_row(it, float(g.surf_bmap.count(bs.find(it[2]))) / whole if bs.has(it[2]) and g.surface else 0.0))
	_rows.add_child(HSeparator.new())
	_rows.add_child(ui._label("Новый биом", 17))
	var h := HBoxContainer.new()
	_rows.add_child(h)
	var e := LineEdit.new()
	e.placeholder_text = "название"
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(e)
	h.add_child(ui._label("похож на", 14))
	var o := _options()
	o.focus_mode = Control.FOCUS_NONE
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for pth: String in Game._list_res(BIOMES.trim_suffix("/")):
		o.add_item(_title(pth))
		o.set_item_metadata(o.item_count - 1, pth)
		if pth == _like:
			o.selected = o.item_count - 1
	h.add_child(o)
	h.add_child(ui._button("Создать", func() -> void:
		_like = o.get_item_metadata(o.selected)
		_file = _like
		var was := _file
		await _duplicate(e.text.strip_edges())
		if _file != was:
			_msg.text = "Биом «%s» создан. «Настроить» — цвета, холмы, деревья, климат, враги. «Попробовать» — походить по нему. В этом мире он появится, когда его перестроишь." % _title(_file)))

func _biome_row(it: Array, part: float) -> Control:
	var path: String = it[0]
	var b: SurfaceBiomeDef = it[2]
	var own := path.begins_with(BIOMES)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	var h := HBoxContainer.new()
	vb.add_child(h)
	var sw := ColorRect.new()
	sw.color = val(path, "grass_color" if own else "biome/grass_color")
	sw.custom_minimum_size = Vector2(22, 22)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(sw)
	var changed := func() -> bool: return pend.has(path) and (pend[path] as Dictionary).has(it[1])
	if own:      # есть ли биом в мире, решает страница «Земля»
		var l: Label = ui._label(_title(path), 15)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.modulate.a = 1.0 if part > 0.0 or _maker.has_biome(path) else 0.5
		h.add_child(l)
	else:        # биом, сделанный внутри земли: в странице «Земля» его нет
		var c: CheckBox = ui._check(_title(path), val(path, it[1]), func(on: bool) -> void: put(path, it[1], on))
		c.toggled.connect(func(_on: bool) -> void: c.modulate = Color(1.0, 0.85, 0.45) if changed.call() else Color.WHITE)
		c.modulate = Color(1.0, 0.85, 0.45) if changed.call() else Color.WHITE
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.clip_text = true
		h.add_child(c)
	var h2 := HBoxContainer.new()
	vb.add_child(h2)
	var info: Label = ui._label("", 12)
	info.modulate.a = 0.6
	info.clip_text = true
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h2.add_child(info)
	var go: Button = ui._button("Перейти", func() -> void:
		var no: String = g._try_no()
		if no == "":
			g._go_cell(g._biome_spot(b))
			g._set_scr("play")
		else:
			_msg.text = no)
	go.tooltip_text = "Сразу оказаться в этом биоме в своём мире"
	go.disabled = part <= 0.0 or g.try_biome != null
	h2.add_child(go)
	var tr: Button = ui._button("Попробовать", func() -> void:
		var no: String = g._try_no()
		if no != "":
			_msg.text = no
			return
		_msg.text = "Строю полянку с этим биомом, пара секунд."
		await _paint()
		g._try_start(b)
		g._set_scr("play"))
	tr.tooltip_text = "Маленькая полянка, где есть только этот биом. Твой мир и герой не изменятся"
	tr.disabled = g.try_biome == b
	h2.add_child(tr)
	h2.add_child(ui._button("Настроить", func() -> void: _open(_topics.find_custom(func(t: Array) -> bool: return t[1] == path.get_base_dir() + "/" and t[2] == ""), path)))
	var facts: Array[String] = []
	if g.try_biome == null:
		facts.append("нет в этом мире" if part <= 0.0 else "%d%% мира" % maxi(1, roundi(part * 100.0)))
		if part > 0.0 and g._surf_biomes()[0] == b:
			facts.append("здесь начало")
	if own and not _maker.has_biome(path):
		facts.append("в новых мирах не будет")
	if b.climate > 0.0:
		facts.append("жарко")
	elif b.climate < 0.0:
		facts.append("холодно")
	if b == g._wdef().beach_biome:
		facts.append("берег" if g._wdef().ocean else "нужен океан: он ниже, в разделе про воду")
	info.text = ", ".join(facts)
	return vb

# ───── небо и туман: каждому биому — своё в каждое время суток ─────

func _open_sky(path: String) -> void:
	_sky_file = path
	_open(_topics.find_custom(func(t: Array) -> bool: return t[2] == "sky"), "")

func _sky_hour(ph: String) -> float:
	var dc: DayCycleDef = g._cycle()
	return {"dawn": dc.dawn * 24.0, "day": 12.0, "dusk": dc.dusk * 24.0, "night": 0.0}[ph]

func _fill_sky() -> void:
	_head.text = "Выбери биом и время суток: небо вокруг сразу станет таким. Крути и смотри, потом «Сохранить»."
	if not g.surface:
		_rows.add_child(ui._note("Ты в пещере: небо будет видно, когда выйдешь."))
	var list := _biome_list()
	var here: SurfaceBiomeDef = g._surf_biome_at(g._cell_of(g.player.global_position)) if g.surface else null
	var it: Array = []
	for b: Array in list:
		if b[0] == _sky_file or (_sky_file == "" and b[2] == here):
			it = b
	if it.is_empty():
		it = list[0]
	_sky_file = it[0]
	var path: String = it[0]
	var bio: SurfaceBiomeDef = it[2]
	var pre := "" if it[1] == "enabled" else "biome/"
	var o := _options()
	o.focus_mode = Control.FOCUS_NONE
	for b: Array in list:
		o.add_item(_title(b[0]) + ("" if val(b[0], b[1]) else "   (нет в мире)"))
		if b == it:
			o.selected = o.item_count - 1
	o.item_selected.connect(func(i: int) -> void:
		_sky_file = list[i][0]
		fill())
	_rows.add_child(o)
	var h := HBoxContainer.new()
	_rows.add_child(h)
	for ph: String in SurfaceBiomeDef.SKY_PHASES:
		var b: Button = ui._button(SurfaceBiomeDef.SKY_PHASES[ph] + (" ✓" if val(path, pre + ph + "_own") else ""), func() -> void:
			_sky_ph = ph
			fill())
		b.toggle_mode = true
		b.set_pressed_no_signal(ph == _sky_ph)
		b.tooltip_text = "✓ — у биома в это время своё небо"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	g._sky_preview(bio, _sky_hour(_sky_ph))
	if here != null and here != bio:
		_rows.add_child(ui._note("Небо показано от «%s», а земля вокруг — «%s». Увидеть вместе: «★ Биомы» → «Попробовать»." % [bio.title, here.title]))
	var own := pre + _sky_ph + "_own"
	var on: bool = val(path, own)
	var c: CheckBox = ui._check("Своё небо и туман: %s" % String(SurfaceBiomeDef.SKY_PHASES[_sky_ph]).to_lower(), on, func(v: bool) -> void:
		if v and _sky_untouched(path, pre):
			_sky_take(path, pre, bio)
		put(path, own, v)
		fill())
	c.modulate = Color(1.0, 0.85, 0.45) if pend.has(path) and (pend[path] as Dictionary).has(own) else Color.WHITE
	_rows.add_child(c)
	if on:
		_sky_rows(path, pre, "Небо", ["sky_top", "sky_horizon", "ground_horizon", "ground_bottom", "sky_energy", "sun_rays", "stars", "milky_way", "cloud_alpha", "cloud_tint"])
		_sky_rows(path, pre, "Туман", FOG_ROWS)
		_rows.add_child(ui._button("Дальше чем на %d м туман не отодвинуть: насколько видно мир →" % int(val(W, "view_far")), func() -> void: _open(_find_page("Мир: Вид и даль"), "")))
		_rows.add_child(ui._button("Начать заново от общего неба", func() -> void:
			put(path, own, false)
			_sky_take(path, pre, bio)
			put(path, own, true)
			fill()))
	else:
		_rows.add_child(ui._note("Сейчас здесь общее небо со страницы «Сутки и небо» с оттенками ниже. Отметь галочку — появятся все цвета, и начнёшь с того, что видишь."))
		_rows.add_child(ui._label("Оттенки поверх общего неба", 17))
		for nm in ["sky_tint", "fog_tint", "fog_density_mul"]:
			_rows.add_child(_row(path, _prop(path, pre + nm)))
		var day: String = {"dawn": "dawn_phase", "dusk": "dusk_phase"}.get(_sky_ph, _sky_ph)
		_rows.add_child(ui._label("Общий туман: %s, во всех биомах без своего" % String(SurfaceBiomeDef.SKY_PHASES[_sky_ph]).to_lower(), 17))
		for nm: String in FOG_ROWS:
			_rows.add_child(_row(DAY, _prop(DAY, day + "/" + nm)))
		_rows.add_child(ui._button("Дальше чем на %d м туман не отодвинуть: насколько видно мир →" % int(val(W, "view_far")), func() -> void: _open(_find_page("Мир: Вид и даль"), "")))
	_rows.add_child(_way_to(LabGlow.KEY))
	_rows.add_child(ui._label("Свет биома, весь день и всю ночь", 17))
	for nm in ["light_tint", "light_mul"]:
		_rows.add_child(_row(path, _prop(path, pre + nm)))

func _sky_rows(path: String, pre: String, ttl: String, names: Array) -> void:
	_rows.add_child(ui._label(ttl, 17))
	for nm: String in names:
		_rows.add_child(_row(path, _prop(path, "%s%s_%s" % [pre, _sky_ph, nm])))

# своих цветов в это время ещё никто не выбирал
func _sky_untouched(path: String, pre: String) -> bool:
	return SurfaceBiomeDef.SKY_KEYS.keys().all(func(nm: String) -> bool:
		var full := "%s%s_%s" % [pre, _sky_ph, nm]
		return _same(val(path, full), _prop(path, full)["def"]))

# начать с того, что видно без своих цветов: общее небо с оттенками биома
func _sky_take(path: String, pre: String, bio: SurfaceBiomeDef) -> void:
	var was: bool = bio.get(_sky_ph + "_own")
	bio.set(_sky_ph + "_own", false)
	var v: Dictionary = g._sky_look(_sky_ph, bio, bio) if g.surface else {}
	bio.set(_sky_ph + "_own", was)
	for nm: String in SurfaceBiomeDef.SKY_KEYS:
		if v.has(SurfaceBiomeDef.SKY_KEYS[nm]):
			put(path, "%s%s_%s" % [pre, _sky_ph, nm], 0.0 if nm == "fog_far" and float(v["ffar"]) >= maxf(float(g._dn_base["fde"]), g._wdef().view_far) else v[SurfaceBiomeDef.SKY_KEYS[nm]])

# правка неба, тумана или света биома: видна сразу
func _is_sky(path: String, nm: String) -> bool:
	return (path.begins_with(BIOMES) or nm.begins_with("biome/")) and SurfaceBiomeDef.sky_field(nm.get_file())

# вид воды, огня, облаков, погоды и суток: видно сразу, пока крутишь
func _is_look(path: String, nm: String) -> bool:
	if path == DAY:
		return not nm.begins_with("hold_")   # часами ведает _clock
	if path == W:
		return g.HOT_LOOK.has(nm) and (nm.begins_with("cloud_") or nm.begins_with("cirrus_") or nm.begins_with("sky_cloud"))
	if path == g.LAB_CAR:
		return nm in ["door_text", "tail_text"]
	return path in ["res://config/water.tres", "res://config/fire.tres", LOOKS, SMOG, INK, HITFX, JUICY, TRACKS, STEPS, DMGN, ANIME, "res://config/hero_motion.tres"] or LabDread.has(path, nm) or path == LabDread.D or path == LabDread.R or path == LabDread.T or path == LOOK and nm in ["figure", "voice"] or path.begins_with(FIGURES) or path.begins_with("res://config/worn") or path.begins_with("res://config/weather/")

# ───── текстуры: размер и расположение ─────

# все картинки поверхностей: [название, файл, начало имён полей, поле картинки]
func _tex_list() -> Array:
	var out: Array = [["Скалы и обрывы (cliff)", GROUND, "rock", "rock_tex"], ["Трава: земля под травинками", GROUND, "grass", "grass_tex"]]   # песок — на странице «★ Песок у озёр»
	for it: Array in _biome_list():
		var pre := "" if it[1] == "enabled" else "biome/"
		var ttl: String = (it[2] as SurfaceBiomeDef).title if pre == "" else _title(it[0])
		out.append(["Биом «%s»: скалы" % ttl, it[0], pre + "cliff", pre + "cliff_tex"])
		out.append(["Биом «%s»: земля" % ttl, it[0], pre + "ground", pre + "ground_tex"])
	for pth: String in Game._list_res("res://config/roads"):
		out.append(["Дорога «%s»" % _title(pth), pth, "road", "road_tex"])
	if FileAccess.file_exists(SKYWAY):
		out.append(["Хайвей на столбах", SKYWAY, "road", "road_tex"])
	if FileAccess.file_exists(REAL):
		for r: Array in [["камни", "rock"], ["кора деревьев", "bark"], ["доски домов", "planks"], ["каменная кладка", "masonry"], ["штукатурка", "plaster"], ["черепица", "tiles"]]:
			out.append(["Реалистичный вид: " + String(r[0]), REAL, r[1], String(r[1]) + "_tex"])
	return out

# это размер или место картинки: правка видна сразу
func _is_tex(path: String, nm: String) -> bool:
	if path.begins_with(CLIFFS):
		return nm != "title"
	if nm.get_file() == "cliff_look":
		return true
	if path == GROUND and (nm in ["rock_look", "rock_relief", "rock_detail", "rock_voxels", "rock_voxel_size", "rock_voxel_pic", "rock_voxel_grass", "rock_big", "grass_mix"] or LabGround.has(path, nm) or LabShore.has(path, nm)):
		return true
	var cut := nm.rfind("_")
	if cut < 0 or not nm.substr(cut) in ["_size", "_scale", "_stretch", "_turn", "_shift"]:
		return false
	var pre := nm.left(cut)
	if path == GROUND:
		return pre in ["rock", "grass", "sand"]
	if path == REAL:
		return pre in ["rock", "bark", "planks", "masonry", "plaster", "tiles"]
	return pre.get_file() in ["cliff", "ground"] or (pre == "road" and (path == SKYWAY or path.contains("/roads/")))

func _fill_tex() -> void:
	_head.text = "Крути и смотри на мир слева: видно сразу. Понравилось — «Сохранить»."
	var o := _options()
	o.focus_mode = Control.FOCUS_NONE
	_rows.add_child(o)
	var here: SurfaceBiomeDef = g._surf_biome_at(g._cell_of(g.player.global_position)) if g.surface else null
	if here != null:
		_rows.add_child(ui._note("Ты сейчас в биоме «%s»." % here.title))
	var it: Array = []
	for s: Array in _tex_list():
		o.add_item(s[0])
		o.set_item_metadata(o.item_count - 1, "%s|%s" % [s[1], s[2]])
		if "%s|%s" % [s[1], s[2]] == _tex:
			it = s
			o.selected = o.item_count - 1
	if it.is_empty():
		it = _tex_list()[0]
		o.selected = 0
	o.item_selected.connect(func(i: int) -> void:
		_tex = o.get_item_metadata(i)
		fill())
	var path: String = it[1]
	var pre: String = it[2]
	var own := pre.get_file() in ["cliff", "ground"]
	var pic: Variant = val(path, it[3])
	# скалы: сначала — из какой они породы. Картинка и размер тогда у породы, здесь — только поворот и сдвиг
	var look_nm: String = pre + "_look" if pre.get_file() == "cliff" else ("rock_look" if path == GROUND and pre == "rock" else "")
	var look: CliffLookDef = null
	if look_nm != "":
		look = val(path, look_nm)
		var br: Button = ui._button("Порода: «%s». Сменить, цвет, рельеф, глыбы → Камни" % (_title(look.resource_path) if look != null else "нет"), func() -> void:
			_cliff_file = look.resource_path if look != null else ""
			LabRocks.open_tab(self, "Порода"))
		br.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # длинное название не раздвигает пульт
		_rows.add_child(br)
		if look != null:
			pic = look.rock_tex
	if own and pic == null:
		_rows.add_child(ui._note("Своей картинки у биома нет, лежит общая. Здесь её можно положить иначе только в этом биоме."))
	var note := _tex_note(path, pre)
	if note != "":
		_rows.add_child(ui._note(note))
	if pic is Texture2D:
		_rows.add_child(_thumb(pic))
	var add := " (прибавляется к общему)" if own else ""
	var up := "вверх" if pre.get_file() in ["rock", "cliff"] or path == REAL else "на север"
	for c: Array in [["_size", "Размер: сколько метров занимает одна картинка" + (" (0 — как у общей)" if own else "")],
			["_scale", "Размер рисунка целиком: 2 — вдвое крупнее, 0.5 — вдвое мельче" + ("" if own else " (на всех скалах сразу)")],
			["_stretch", "Вытянуть в высоту: 2 — вдвое выше, 0.5 — вдвое ниже" + (" (умножается на общее)" if own else "")],
			["_turn", "Повернуть по часовой стрелке, градусов" + add], ["_shift", "Сдвинуть вправо и %s, в долях картинки%s" % [up, add]]]:
		var p := _prop(path, pre + String(c[0]))
		if look != null and (c[0] == "_size" or (path == GROUND and c[0] != "_scale")):
			continue
		if not p.is_empty():
			_rows.add_child(_row(path, p, c[1]))
	if path == GROUND and pre == "rock":
		_rows.add_child(_way_to(LabRocks.KEY, GROUND, "rock_blocks"))
	if path == GROUND and pre == "rock" and look == null:
		_rows.add_child(_row(path, _prop(path, "rock_big"), "Крупный рисунок поверх мелкого: 0 — картинка ровно как нарисована"))
	elif path == GROUND and pre == "grass":
		_rows.add_child(_row(path, _prop(path, "grass_mix"), "Подмешать ту же картинку крупнее и под углом: 0 — ровно как нарисована"))
	_rows.add_child(_way_to(LabShore.KEY))

# картинка и её имя
func _thumb(pic: Texture2D) -> Control:
	var h := HBoxContainer.new()
	var tr := TextureRect.new()
	tr.texture = pic
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	tr.custom_minimum_size = Vector2(72, 72)
	h.add_child(tr)
	var l: Label = ui._note(pic.resource_path.trim_prefix("res://"))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h

# эти две галочки живут в окне «Настройки» (Esc) и действуют сразу
func _gfx_box(key: String, nm: String) -> void:
	_rows.add_child(_box("Сейчас этой картинки не видно: в окне «Настройки» выключено «%s»." % nm, nm, false, func(v: bool) -> void:
		Gfx.put(key, v)
		get_tree().create_timer(0.5).timeout.connect(fill)))

# почему правки может быть не видно
func _tex_note(path: String, pre: String) -> String:
	if path == REAL:
		if not g._rl_on:
			_gfx_box("real", "Реалистичный вид")
		return ""
	if path == SKYWAY:
		_off_boxes(_gates(SKYWAY), "сейчас этой картинки не видно")
		return ""
	if not g.sg_on:
		_gfx_box("ground", "Гладкая земля и трава")
		return ""
	if path == GROUND and pre == "rock":
		var own: Array[String] = []
		for it: Array in _biome_list():
			var b: SurfaceBiomeDef = it[2]
			if b.enabled and (b.cliff_look != null or b.cliff_tex != null or b.cliff_size > 0.0):
				own.append(b.title)
		if not own.is_empty():
			return "Свои скалы у биомов: %s. Их меняй отдельно, в списке сверху." % ", ".join(own)
	return ""

# все названия мест одной страницей; файлов папки, где поле пустое, тут нет
func _fill_names() -> void:
	_head.text = "Название меняется везде: на карте, на указателях, в посылках. Взятые задания и посылки не теряются. Под русским — английское, для игры на английском."
	for s: Array in NAMES:
		if s.size() == 1:
			_rows.add_child(ui._label(s[0], 17))
			continue
		for pth: String in (Game._list_res(String(s[0]).trim_suffix("/")) if String(s[0]).ends_with("/") else [s[0]]):
			var p := _prop(pth, s[1])
			if not p.is_empty() and (String(s[0]) == pth or not val(pth, s[1]).is_empty() or pend.has(pth)):
				_rows.add_child(_row(pth, p, s[2] if String(s[0]) == pth else "%s · %s" % [s[2], pth.get_file().get_basename()]))

func _fill_files(dir: String) -> void:
	var fs: Array[String] = Game._list_res(dir.trim_suffix("/"))
	if not fs.has(_file):
		_file = fs[0] if not fs.is_empty() else ""
	_files.clear()
	for pth: String in fs:
		var off: bool = val(pth, "enabled") == false if not pth.begins_with(BIOMES) else not _maker.has_biome(pth)
		_files.add_item(_title(pth) + (("   (выключено)" if not pth.begins_with(BIOMES) else "   (нет в новых мирах)") if off else ""))
		_files.set_item_metadata(_files.item_count - 1, pth)
		if pth == _file:
			_files.selected = _files.item_count - 1
	_copy.visible = not RESTART_FILES.has(dir)

func _fill_file(path: String, group: String) -> void:
	if path == "":
		return
	_head.text = path.trim_prefix("res://")
	var note := _story_note(path)
	if path == SOUND:
		note = "Громкость и смена музыки. На первой вкладке — что играет сейчас и громкость каждого звука, его можно послушать."
	if note != "":
		_rows.add_child(ui._note(note))
	var list: Array = _all(path).filter(func(p: Dictionary) -> bool:
		if group != "" and p["top"] != group:
			return false
		return true)
	_off_note(path, group)
	list = _own_only(path, list)
	var subs: Dictionary = ui._sub_tabs(path.get_base_dir() if _topics[_topic][1] != path else path + group, list, ["Что играет и каждый звук"] if path == SOUND else [])
	if not subs.is_empty():
		for p: Dictionary in subs["first"]:
			_rows.add_child(_row(path, p))
		_sub = ui._strip(subs["names"], func(n: String) -> void:
			ui.sub_open[subs["key"]] = n
			fill()
			(_rows.get_parent() as ScrollContainer).scroll_vertical = 0, func(n: String) -> bool:
				return (subs["tabs"] as Dictionary).get(n, []).any(func(p: Dictionary) -> bool: return (pend.get(path, {}) as Dictionary).has(p["name"])))
		ui._strip_mark(_sub, subs["cur"])
		_rows.add_child(_sub)
		list = subs["list"]
	if path == SOUND and (subs.is_empty() or subs["cur"] in ["Что играет и каждый звук", ALL]):
		LabSound.fill(self, _rows)
	if path == DAY and subs.get("cur", "") == "Радуга":
		_rows.add_child(ui._button("Повернуться к радуге", func() -> void:
			var no: String = g._lab_to_rainbow()
			_msg.text = no if no != "" else "Радуга перед тобой. Крути: видно сразу."))
	if path == ANIME:
		_rows.add_child(ui._button("Изменить внешность героя", func() -> void:
			var no: String = g._lab_to_create()
			if no != "":
				_msg.text = no))
	if path == SMOG:
		_rows.add_child(ui._button("Повернуться к серому небу", func() -> void:
			var no: String = g._lab_to_smog()
			_msg.text = no if no != "" else "Завод там. Крути: видно сразу."))
	var grp: String = subs.get("cur", "")
	for p: Dictionary in list:
		var gt: String = p["group"]
		if gt != grp:
			grp = gt
			_rows.add_child(ui._label(grp, 17))
		_rows.add_child(_row(path, p))

# история говорит за жителя: его слова и просьбы из файла не видны, пока она включена
func _story_note(path: String) -> String:
	if not path.contains("/villagers/"):
		return ""
	var st: Resource = res(W).get("story")
	if st == null or not st.get("enabled"):
		return ""
	for n: Resource in st.get("npcs"):
		if n.get("role") == val(path, "role"):
			var what: Array[String] = []
			if String(n.get("hello")) != "":
				what.append("приветствие")
			if not (n.get("gives") as Array).is_empty():
				what.append("виды просьб")
			if not what.is_empty():
				return "Сейчас идёт история: %s этого жителя берутся из %s, а не отсюда. Чтобы действовало здешнее, выключи историю на вкладке «Что есть в игре»." % [" и ".join(what), st.resource_path.trim_prefix("res://")]
	return ""

# ───── ОДНА НАСТРОЙКА — ОДНО МЕСТО ─────

# чего ждут числа страницы: [папка, файл или «Мир: раздел», файл галочки, поле]. Галочка снята — страница об этом говорит
const NEEDS := [
	["res://config/moves/", "res://config/fight.tres", "on"], ["res://config/weapon_styles/", "res://config/fight.tres", "on"], ["res://config/moves/", "res://config/fight.tres", "moves_on"], ["res://config/weapon_styles/", "res://config/fight.tres", "styles_on"], ["res://config/fight.tres|charge_on", "res://config/fight.tres", "on"], ["res://config/fight.tres|light_on", "res://config/fight.tres", "on"], ["res://config/fight.tres|moves_on", "res://config/fight.tres", "on"], ["res://config/fight.tres|styles_on", "res://config/fight.tres", "on"], ["res://config/fight.tres|streak_on", "res://config/fight.tres", "on"],
	["res://config/lairs/", "res://config/realms.tres", "lairs"], ["res://config/night_root.tres", LabDread.D, "enabled"], ["res://config/dead_tower.tres", LabDread.R, "enabled"],
	["res://config/glades/", "res://config/glades.tres", "enabled"], ["res://config/castles/", "res://config/castles.tres", "enabled"], ["res://config/keep.tres", "res://config/castles.tres", "enabled"],
	["res://config/wonders/", "res://config/wonders.tres", "enabled"], ["res://config/hearts.tres", "res://config/wonders.tres", "enabled"], ["res://config/hearts.tres", "res://config/realms.tres", "lairs"], ["res://config/creatures/", "res://config/creatures.tres", "enabled"], [TRACKS, "res://config/creatures.tres", "enabled"], ["res://config/friend_trees/", "res://config/creatures.tres", "asks"], ["res://config/friend_traits/", "res://config/creatures.tres", "traits"], ["res://config/finds/", W, "on_finds"],
	["res://config/captured/", W, "on_captured"], ["res://config/tower_path.tres", W, "on_captured"], ["res://config/oil_lakes/", W, "on_oil_lakes"], ["res://config/shelters/", "res://config/delivery.tres", "shelters"],
	["res://config/cargo/", "res://config/delivery.tres", "enabled"], ["res://config/first_parcels.tres", "res://config/delivery.tres", "enabled"], ["res://config/growth.tres", "res://config/delivery.tres", "enabled"],
	["res://config/place_perks/", "res://config/growth.tres", "enabled"], ["res://config/newcomers/", "res://config/growth.tres", "enabled"], [WAY, "res://config/way_events.tres", "enabled"],
	["res://config/litter/", "res://config/litter.tres", "enabled"], ["res://config/home_parts/", "res://config/home.tres", "enabled"], ["res://config/crops/", "res://config/garden.tres", "enabled"], ["res://config/scrap/", "res://config/scrap.tres", "enabled"], ["res://config/vending/", "res://config/roadside.tres", "machines"], ["res://config/birds/", "res://config/bird_fields.tres", "enabled"],
	["res://config/guide_steps/", "res://config/guide.tres", "enabled"], ["res://config/guide_tips/", "res://config/guide.tres", "tips"],
	["res://config/villagers/", W, "village_npcs"], ["res://config/weather/", W, "weather_on"], ["Мир: Погода", W, "weather_on"], ["Мир: Усталость, холод и жара", W, "needs_enabled"],
	["Мир: Ездовая птица", W, "mount"], ["Мир: Жители деревни", W, "village_npcs"], ["Мир: Заметки героя: что вокруг", W, "goals_on"], ["Мир: Пещеры", W, "on_caves"], [GIRL, "res://config/story_dream_fields.tres", "enabled"],
	[GC + "|start_umbrella", GC, "umbrella"], [GC + "|pet_start", GC, "pet_on"], ["res://config/enemies/", "res://config/creatures.tres", "tame"], [W + "|mount_fly", W, "mount"], [W + "|finds_density", W, "on_finds"], [W + "|finds_gap", W, "on_finds"], [W + "|village_inns", W, "far_villages"],
	[W + "|mob_density", W, "on_packs"], [W + "|pack_gap", W, "on_packs"], ["res://config/craft.tres|junk_weapons", "res://config/craft.tres", "junk_on"], [W + "|village_circle", W, "village_npcs"],
]
static var _maker_fields: Array = []

# где живёт поле, если не на странице своего файла: "maker" — страница «Земля», "stuff" — «Что есть в игре», "settings" — окно «Настройки»,
# "names", "sky", "tex" — страницы со звёздочкой, "head:…" — первая страница вкладки, под этим заголовком. "" — на странице файла
func owner_of(path: String, nm: String) -> String:
	if _maker_fields.is_empty():
		_maker_fields = WorldMaker.owned()
	if path == W and _maker_fields.has(nm) or path.begins_with(BIOMES) and nm == "enabled":
		return "maker"
	if path == GROUND and nm == "smooth" or path == REAL and nm == "real":
		return "settings"
	if LabStuff.has(path, nm):
		return "stuff"
	var here := func(at: String) -> bool: return at == path or at.ends_with("/") and path.get_base_dir() + "/" == at
	for s: Array in NAMES:
		if s.size() > 1 and s[1] == nm and here.call(s[0]):
			return "names"
	if _is_sky(path, nm) or path == DAY and nm.contains("/") and FOG_ROWS.has(nm.get_file()):
		return "sky"
	if LabShore.has(path, nm):
		return LabShore.KEY
	if LabGround.has(path, nm):
		return "look"
	if LabFairy.has(path, nm):
		return LabFairy.KEY
	if LabRocks.has(path, nm):
		return LabRocks.KEY
	if _is_tex(path, nm):
		return "tex"
	if path.begins_with("res://config/creatures/") and nm in ["biomes", "often"]:
		return "where"
	if LabMobs.has(path, nm):
		return "mobs"
	if LabDread.has(path, nm):
		return LabDread.KEY
	if LabStart.has(path, nm):
		return LabStart.KEY
	if LabGlow.has(path, nm):
		return LabGlow.KEY
	var head := ""
	for s: Array in SWITCHES:
		if s.size() == 1:
			head = s[0]
		elif s[2] == nm and here.call(s[1]):
			return "head:" + head
	return ""

func _find_page(id: String) -> int:
	return _topics.find_custom(func(t: Array) -> bool: return t[2] == id or _page_id(t) == id)

# на странице файла остаются только поля, которых больше нигде нет; вместо остальных — кнопки туда, где они
func _own_only(path: String, list: Array) -> Array:
	var away := {}
	var out := list.filter(func(p: Dictionary) -> bool:
		var o := owner_of(path, p["name"])
		if o != "":
			away[o] = away.get(o, p["name"])
		return o == "")
	for o: String in away:
		var b := _way_to(o, path, away[o])
		if b is Button:
			(b as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # длинная подпись не раздвигает пульт
		_rows.add_child(b)
	return out

func _way_to(o: String, path := "", nm := "") -> Control:
	match o:
		"maker": return ui._button("Поляны, горы, биомы, вода, дороги → Земля", _to_land.bind("·biomes" if path.begins_with(BIOMES) else nm))
		"stuff": return ui._button("Галочка «есть в игре» → Что есть в игре", show_stuff.bind(path, nm))
		"mobs": return ui._button("Кто из врагов где водится →", func() -> void: _open(_find_page("mobs"), ""))
		"where": return ui._button("В каком биоме какие друзья →", func() -> void: _open(_find_page("where"), ""))
		LabDread.KEY: return ui._button("Как она выглядит, кто приходит, как часто → Страшная ночь", func() -> void: _open(_find_page(LabDread.KEY), ""))
		LabStart.KEY: return ui._button("С чем герой начинает игру → Вещи в начале игры", func() -> void: _open(_find_page(LabStart.KEY), ""))
		LabGlow.KEY: return ui._button("Свечение (глоу): ореолы вокруг яркого →", func() -> void: _open(_find_page(LabGlow.KEY), ""))
		"names": return ui._button("Название, русское и английское → Названия мест", func() -> void: _open(_find_page("names"), ""))
		"sky": return ui._button("Небо и туман по времени суток →", func() -> void: _open_sky(path if path.begins_with(BIOMES) else _sky_file))
		"tex": return ui._button("Картинки: размер, поворот, порода → Текстуры", func() -> void: _open(_find_page("tex"), ""))
		LabShore.KEY: return ui._button("Песок у воды: цвет, ширина, мокрый край, картинка → Песок у озёр", func() -> void:
			_shore_file = path if path.begins_with(BIOMES) else _shore_file
			_open(_find_page(LabShore.KEY), ""))
		LabFairy.KEY: return ui._button("Собрать дерево, куст или гриб → Деревья и кусты", func() -> void: _open(_find_page(LabFairy.KEY), ""))
		LabRocks.KEY: return ui._button("Камень в склонах, породы скал, камни на траве → Камни", func() -> void:
			if path.begins_with(BIOMES):
				_rock_biome = path
			LabRocks.open_tab(self, LabRocks.where(path, nm)))
		"look": return ui._button("Песок, снег, цвет земли, пятна, дюны и сугробы → Вид земли", func() -> void:
			_look_file = path if path.begins_with(BIOMES) else _look_file
			_open(_find_page("look"), ""))
		"settings": return ui._note("Включается в окне «Настройки» (Esc): «Гладкая земля и трава», «Реалистичный вид».")
	var head := o.trim_prefix("head:")
	for t: Array in TABS:
		if (t[1] as Array).has(head):
			var b: Button = ui._button("Ещё отсюда: «%s» → вкладка «%s»" % [head, t[0]], func() -> void: open_head(t[0]))
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			return b
	return ui._note("Ещё отсюда: «%s»" % head)

func open_head(tab: String) -> void:
	_tab = tab
	_open(0, "")

# галочки, без которых этот файл, раздел world.tres или поле ни на что не влияет и которые сейчас сняты: [[файл, поле], …], главная — первой
func _gates(path: String, group := "", nm := "") -> Array:
	var out := []
	var add := func(p: String, f: String) -> void:
		if [p, f] != [path, nm] and not out.has([p, f]) and _file_val(p, f) is bool and not (val(p, f) and _file_val(p, f)):
			out.append([p, f])
	for n: Array in NEEDS:
		if n[0] == path or n[0] == path.get_base_dir() + "/" or group != "" and n[0] == "Мир: " + group or nm != "" and n[0] == path + "|" + nm:
			if n[1] != path:
				for x: Array in _gates(n[1]):   # и то, от чего зависит сама эта галочка
					add.call(x[0], x[1])
			add.call(n[1], n[2])
	if FileAccess.file_exists(path):
		add.call(path, "enabled")
	return out

# «это выключено» и тут же сама галочка. Она та же, что в списке «Что есть в игре»: меняется здесь — меняется и там
func _off_boxes(gates: Array, what := "настройки ниже ни на что не влияют") -> void:
	for gt: Array in gates:
		var nm := LabStuff.name_of(self, gt[0], gt[1])
		var listed := nm != ""
		if not listed:
			nm = String(_prop(gt[0], gt[1]).get("desc", "")).get_slice(". ", 0)
			nm = _title(gt[0]) if nm == "" else nm.left(1).to_upper() + nm.substr(1)
		var on: bool = val(gt[0], gt[1])
		_rows.add_child(_box("«%s»: отмечено. Заработает, когда нажмёшь «Сохранить»%s." % [nm, " и мир построится" if when(gt[0], _prop(gt[0], gt[1])) == "build" else ""] if on
			else "Выключено: «%s». Поэтому %s." % [nm, what], nm, on, func(v: bool) -> void:
				if v and listed:
					LabStuff.turn_on(self, gt[0], gt[1])
				else:
					put(gt[0], gt[1], v)
				fill.call_deferred(), show_stuff.bind(gt[0], gt[1]) if listed else Callable()))

func _box(why: String, nm: String, on: bool, set_v: Callable, go := Callable()) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.85, 0.45, 0.1)
	sb.border_color = Color(1.0, 0.85, 0.45, 0.6)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(7)
	sb.set_content_margin_all(8)
	pc.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	pc.add_child(vb)
	vb.add_child(ui._note(why))
	var h := HBoxContainer.new()
	vb.add_child(h)
	var c: CheckBox = ui._check(nm, on, set_v)
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(c)
	if go.is_valid():
		h.add_child(ui._button("Показать в списке →", go))
	return pc

# открыть «Что есть в игре» прямо на этой галочке
# к ползунку на первой странице вкладки: сам он только там, отсюда — переход
func how_many(key: String) -> Button:
	var t := ""
	for s: Array in SWITCHES:
		if s.size() == 1:
			t = s[0]
		elif s[1] + "|" + s[2] == key:
			break
	var b: Button = ui._button(LabStuff.MANY[key] + " →", func() -> void:
		for x: Array in TABS:
			if (x[1] as Array).has(t):
				open_head(x[0])
		await _show_row(_rows, key))
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return b

func show_stuff(path: String, nm: String) -> void:
	LabStuff.sec = ""
	_open(_find_page("stuff"), "")
	await _show_row(_rows, path + "|" + nm)

# страница есть, а то, что она настраивает, выключено: сказать сразу и дать включить
func _off_note(path: String, group: String) -> void:
	if path.begins_with(BIOMES):
		_rows.add_child(ui._note(LabMobs.status(self, load(path), path)))
		_rows.add_child(ui._button("Какие биомы есть в новых мирах → Земля", _to_land.bind("·biomes")))
		return
	_off_boxes(_gates(path, group))
	if path == "res://config/creatures.tres" or path.begins_with("res://config/creatures/"):
		_rows.add_child(how_many("res://config/creatures.tres|density"))
	if path == W and group == "Дороги" and val(W, "wild_land"):
		_rows.add_child(ui._note("В новых мирах включена «Дикая земля»: шоссе, хайвея и горных дорог в них нет, числа про них действуют только без неё."))
		_rows.add_child(ui._button("Показать галочку «Дикая земля» →", _to_land.bind("wild_land")))
	elif path == W and group.begins_with("День и ночь") and val(DAY, "hold_time"):
		_rows.add_child(_box("Время остановлено: день и ночь сейчас не сменяются.", "Остановить время", true, func(v: bool) -> void:
			put(DAY, "hold_time", v)
			fill.call_deferred()))

# есть ли в тексте все слова запроса; у длинных слов окончание не важно: «друзей» и «друзья», «компаньоны» и «компаньон»
static func found(text: String, what: String) -> bool:
	text = text.to_lower()
	for word: String in what.split(" ", false):
		if not text.contains(word.left(-2) if word.length() >= 6 else word):
			return false
	return true

func _fill_find() -> void:
	var n := 0
	var sky := false
	var maker := false
	var where := false
	var mobs := false
	_head.text = "Ищу «%s» во всех настройках" % _find
	var had := {}
	var all := LabStuff.items()
	var hits := LabStuff.search(self, _find)
	for s: Array in SWITCHES:    # числа с понятной подписью — первыми: «густота друзей» ищут чаще, чем поле файла
		if s.size() > 1 and s[0] != "" and not s[1].ends_with("/") and found(s[0], _find) and owner_of(s[1], s[2]).begins_with("head:"):
			var p := _prop(s[1], s[2])
			if p.is_empty() or int(p["type"]) == TYPE_BOOL:
				continue
			had[s[1] + "|" + s[2]] = true
			_rows.add_child(_row(s[1], p, s[0]))
			n += 1
	if found(LabMobs.PAGE + " мобы монстры стаи", _find):
		mobs = true
		_rows.add_child(_way_to("mobs"))
		n += 1
	if found(LabFairy.PAGE + " дерево куст гриб листва сакура лес цветы ягоды аниме genshin растение", _find):
		_rows.add_child(_way_to(LabFairy.KEY))
		n += 1
	if found(LabRocks.PAGE + " камень валун скала скалы порода глыба обрыв утёс мох", _find):
		_rows.add_child(_way_to(LabRocks.KEY))
		n += 1
	if found(LabStart.PAGE + " старт стартовые предметы снаряжение герой", _find):
		_rows.add_child(_way_to(LabStart.KEY))
		n += 1
	if found(LabGlow.PAGE + " glow bloom блум ореол сияние светится environment энвайронмент окружение", _find):
		_rows.add_child(_way_to(LabGlow.KEY))
		n += 1
	if found(LabFriends.WHERE + " существа компаньоны друг", _find):
		where = true
		_rows.add_child(_way_to("where"))
		n += 1
	if not hits.is_empty():
		_rows.add_child(ui._label("Есть ли это в игре", 17))
	for i: int in hits:
		had[all[i][1] + "|" + all[i][2]] = true
		var r := LabStuff.row(self, all, i)
		if r != null:
			_rows.add_child(r)
			n += 1
	for s: Array in WorldMaker.ROWS:
		if s.size() > 1 and found(s[1], _find):
			var b: Button = ui._button("%s → Земля" % s[1], _to_land.bind(s[0]))
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_rows.add_child(b)
			n += 1
	if not ui._enemy.is_empty():    # настройки врага — свои у каждого, правятся на вкладке «Враг»
		var hit: Array = g._lab_list(ui._enemy_path()).filter(func(p: Dictionary) -> bool: return String(p["name"]) != "id" and found(String(p["desc"]) + " " + String(p["name"]) + " врага врагов моба мобов монстра " + String(p["group"]), _find))
		if not hit.is_empty() and hit.size() < 20:
			_rows.add_child(ui._label("У каждого врага своё (вкладка «Враг»)", 17))
			for p: Dictionary in hit:
				var cap2 := String(p["desc"]).get_slice(":", 0).get_slice(" (", 0)
				var b2: Button = ui._button(cap2.left(1).to_upper() + cap2.substr(1) + " → Враг", func() -> void: ui.open_enemy(ui._enemy, _find))
				b2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				_rows.add_child(b2)
				n += 1
	var names := {}               # подписи с первых страниц вкладок: ищем и по ним
	for s: Array in SWITCHES:
		if s.size() > 1 and s[0] != "":
			names[s[1] + "|" + s[2]] = s[0]
	var paths: Array[String] = [W, GC]
	for pg: Array in PAGES:
		if String(pg[1]).ends_with("/"):
			paths.append_array(Game._list_res(String(pg[1]).trim_suffix("/")))
		elif FileAccess.file_exists(pg[1]):
			paths.append(pg[1])
	for path: String in paths:
		var head := false
		for p: Dictionary in _all(path):
			var cap: String = names.get(path + "|" + String(p["name"]), "")
			if had.has(path + "|" + String(p["name"])) or not found(cap + " " + String(p["desc"]) + " " + String(p["name"]) + " " + String(p["group"]), _find):
				continue
			if _is_sky(path, p["name"]) and SurfaceBiomeDef.sky_phase(String(p["name"]).get_file()) != "":
				if not sky:   # их больше полусотни у каждого биома: одна кнопка вместо всех
					sky = true
					n += 1
					_rows.add_child(ui._button("Небо и туман биомов по времени суток →", func() -> void:
						_open_sky(_sky_file)))
				continue
			var own := owner_of(path, p["name"])
			if own == "mobs":
				if not mobs:
					mobs = true
					n += 1
					_rows.add_child(_way_to(own))
				continue
			if own == "where":
				if not where:
					where = true
					n += 1
					_rows.add_child(_way_to(own))
				continue
			if own == "maker" or own == "settings":
				if not maker or own == "settings":
					maker = maker or own == "maker"
					n += 1
					_rows.add_child(_way_to(own))
				continue
			if not head:
				head = true
				_rows.add_child(ui._label(_title(path) + "  ·  " + path.trim_prefix("res://config/"), 17))
			_rows.add_child(_row(path, p, cap))
			n += 1
			if n >= 60:
				_rows.add_child(ui._note("Показаны первые 60. Уточни слово."))
				return
	if n == 0:
		_rows.add_child(ui._note("Ничего не нашлось"))

func _title(path: String) -> String:
	if path.begins_with("res://config/zones/"):   # кольцо — не место: на экране его имени нет, зовётся по расстоянию
		var from := float(val(path, "from"))
		return "Кольцо от самого старта" if from <= 0.0 else "Кольцо с %d %% пути до края мира" % roundi(from * 100.0)
	if path.begins_with("res://config/crops/"):    # растение на грядке зовут как его плод
		var md: MaterialDef = g._materials().get(String(val(path, "crop")))
		return md.title if md != null else path.get_file().get_basename()
	for nm in ["title", "title_f", "enemy", "id"]:
		var v: Variant = val(path, nm)
		if v is String and v != "":
			return String(v) if nm != "enemy" or not Game.enemy_defs.has(v) else String(Game.enemy_defs[v].title)
	for pg: Array in PAGES:
		if pg[1] == path:
			return pg[0]
	return {LabGlow.ENV: "Свечение (глоу)", W: "Мир", GC: "Герой, бой, интерфейс"}.get(path, path.get_file().get_basename())

func count() -> void:
	if _look_view != null and _look_view.visible:
		LabGround.show(self)
	if _shore_view != null and _shore_view.visible:
		LabShore.show(self)
	if _fairy_view != null and _fairy_view.visible:
		LabFairy.show(self)
	if _rock_view != null and _rock_view.visible:
		LabRocks.show(self)
	ui._pick_mark(_strip)
	if _sub != null:
		ui._strip_mark(_sub)
	var n := _count()
	var wait: bool = g.hot_waits
	_b_write.disabled = n == 0
	_b_try.disabled = g.try_biome != null
	_b_try.visible = g.lab_at == ""      # из меню гулять некому
	_b_back.visible = Game.trial()
	var m := _b_more.get_popup()
	m.set_item_disabled(0, n == 0)
	m.set_item_disabled(1, _undo.is_empty())
	m.set_item_disabled(2, Game.trial() or g.try_biome != null or n > 0 or g.lab_at != "")     # сначала сохранить
	if n > 0 and g.lab_at != "":
		_msg.text = "Изменено: %d. Чтобы осталось, нажми «Сохранить»." % n
	elif n > 0:
		_msg.text = "Изменено: %d. «Погулять» — пройтись по такому миру, ничего не сохраняя. «Сохранить» — так будет во всех новых мирах." % n
	elif Game.trial():
		_msg.text = "Ты на прогулке: твой мир и герой целы. «Вернуться» — обратно к ним."
	elif wait:
		_msg.text = "Сохранено, но здесь видно не всё: остальное появится, когда зайдёшь в этот мир снова."
	else:
		_msg.text = ""

# ───── значения ─────

func res(path: String) -> Resource:
	var m := FileAccess.get_md5(path)
	if not _cur.has(path) or _cur[path][0] != m:
		_cur[path] = [m, ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)]
	return _cur[path][1]

# значение поля: своя несохранённая правка или то, что в файле. "night/sky" — поле вложенного ресурса
func val(path: String, nm: String) -> Variant:
	if pend.has(path) and (pend[path] as Dictionary).has(nm):
		return pend[path][nm]
	return _file_val(path, nm)

func _file_val(path: String, nm: String) -> Variant:
	var r: Variant = res(path)
	for part in nm.split("/"):
		if r == null:
			return null
		r = (r as Resource).get(part)
	return r

func put(path: String, nm: String, v: Variant) -> void:
	if not pend.has(path):
		pend[path] = {}
	if v is Array:
		v = (v as Array).duplicate()
	if _same(v, _file_val(path, nm)):
		(pend[path] as Dictionary).erase(nm)
		if (pend[path] as Dictionary).is_empty():
			pend.erase(path)
	else:
		pend[path][nm] = v
	if _is_tex(path, nm):
		g._lab_tex(path, nm, v)   # видно сразу, ещё до записи
	elif _is_sky(path, nm):
		g._lab_sky(path, nm, v)
	elif LabGlow.has(path, nm):
		g._lab_glow(nm, v)
	elif _is_look(path, nm):
		g._lab_look(path, nm, v)
	elif path == SOUND:
		Audio.try_out(nm, v)   # слышно сразу
	if LabRocks.live(path, nm):
		g._lab_rock(path, nm, v)
	if path == DAY and nm == "hold_time" and v == true:
		put(DAY, "hold_hour", snappedf(g.day_time * 24.0, 0.25))   # останавливается на том часе, что сейчас
	if path == DAY and is_instance_valid(_hour):
		(_hour.get_meta("tell") as Callable).call()
	count()

# сразу много полей одного файла: пересчитать и показать один раз
func put_all(path: String, v: Dictionary) -> void:
	var p: Dictionary = pend.get(path, {})
	for nm: String in v:
		if _same(v[nm], _file_val(path, nm)):
			p.erase(nm)
		else:
			p[nm] = v[nm]
	if p.is_empty():
		pend.erase(path)
	else:
		pend[path] = p
	count()

# забыть несохранённое; картинки и небо, которые уже показаны по-новому, вернуть
func _forget() -> void:
	if _maker.edits() > 0:
		_maker.reset()
	Game.take_back()
	var was := pend
	pend = {}
	en = {}
	for path: String in was:
		for nm: String in was[path]:
			_show_now(path, nm, _file_val(path, nm))

# что видно сразу, без файла: картинки, небо, облик, звук
func _show_now(path: String, nm: String, x: Variant) -> void:
	if _is_tex(path, nm):
		g._lab_tex(path, nm, x)
	elif _is_sky(path, nm):
		g._lab_sky(path, nm, x)
	elif LabGlow.has(path, nm):
		g._lab_glow(nm, x)
	elif _is_look(path, nm):
		g._lab_look(path, nm, x)
	elif path == SOUND:
		Audio.try_out(nm, x)
	if LabRocks.live(path, nm):
		g._lab_rock(path, nm, x)

static func _same(a: Variant, b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return is_equal_approx(float(a), float(b))
	return typeof(a) == typeof(b) and a == b

# поля ресурса: {name, top (группа), group (с подгруппой), desc, type, hint, hint_string, def}
func props(path: String) -> Array:
	if path == LabGlow.ENV:
		return LabGlow.props()
	var r := res(path)
	return _script_props(r) if r != null and r.get_script() != null else []

func _script_props(r: Resource) -> Array:
	var sc := r.get_script() as Script
	if _props.has(sc.resource_path):
		return _props[sc.resource_path]
	var desc: Dictionary = g._lab_descs(sc.resource_path)
	var out: Array = []
	var top := "Основное"
	var sub := ""
	for p: Dictionary in r.get_property_list():
		var us := int(p["usage"])
		if us & PROPERTY_USAGE_GROUP:
			top = p["name"]
			sub = ""
		elif us & PROPERTY_USAGE_SUBGROUP:
			sub = p["name"]
		elif us & PROPERTY_USAGE_CATEGORY:
			top = "Основное"
			sub = ""
		elif us & PROPERTY_USAGE_STORAGE and us & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var nm: String = p["name"]
			if r is GameConfig and g._lab_temp(nm):
				continue
			out.append({"name": nm, "top": top, "group": top if sub == "" else top + " → " + sub, "desc": String(desc.get(nm, "")), "type": int(p["type"]),
				"hint": int(p["hint"]), "hint_string": String(p["hint_string"]), "def": r.property_get_revert(nm) if r.property_can_revert(nm) else sc.get_property_default_value(nm)})
	var first := String(sc.get_script_constant_map().get("FIRST_GROUP", ""))
	if first != "":   # эта группа — на самый верх страницы, над вкладками
		var up := out.filter(func(q: Dictionary) -> bool: return q["top"] == first)
		var rest := out.filter(func(q: Dictionary) -> bool: return q["top"] != first)
		for q: Dictionary in up:
			q["top"] = "Основное"
			q["group"] = "Основное"
		out = up + rest
	_props[sc.resource_path] = out
	return out

# все поля файла вместе с полями вложенных ресурсов (биом внутри земли, фазы суток)
func _all(path: String) -> Array:
	var out: Array = []
	var inner: Array = []
	for p: Dictionary in props(path):
		var r: Variant = _file_val(path, p["name"]) if int(p["type"]) == TYPE_OBJECT else null
		if r is Resource and (r as Resource).get_script() != null and (r as Resource).resource_path.contains("::") and not (pend.get(path, {}) as Dictionary).has(p["name"]):
			var ttl := String(p["desc"]).get_slice(":", 0).get_slice(".", 0)
			if r is SurfaceBiomeDef:
				ttl = "Биом этой земли"
				out.append(p)
			for q: Dictionary in _script_props(r):
				var c := q.duplicate()
				c["name"] = String(p["name"]) + "/" + String(q["name"])
				c["group"] = (ttl if ttl != "" else String(PLAIN.get(p["name"], p["name"]))) + " → " + String(q["group"])
				c["top"] = p["top"]
				inner.append(c)
		else:
			out.append(p)
	return out + inner

func _prop(path: String, nm: String) -> Dictionary:
	for p: Dictionary in (_all(path) if nm.contains("/") else props(path)):
		if p["name"] == nm:
			return p
	return {}

func when(path: String, p: Dictionary) -> String:
	var nm := String(p["name"]).get_file()
	if LabStart.has(path, nm):
		return LabStart.when(path, nm)
	if path == GC:
		for c in CAVE_GROUPS:
			if String(p["top"]).begins_with(c):
				return "cave"
		return "live"
	if path == W and (NEW_WORLD.has(nm) or Game.land_fields().has(nm)):
		return "world"
	if path == PROLOGUE or path == ANGEL and p["top"] != "Статуя в поле" and nm != "voxel":
		return "world"
	if path == W and NEW_HERO.has(nm):
		return "hero"
	if path == "res://config/cave_look.tres":
		return "cave" if nm in ["enabled", "detail", "tint", "floor_bumps"] else "live"
	if _is_sky(path, p["name"]):
		return "live"
	for f: String in RESTART_FILES:
		if path.begins_with(f):
			return "restart"
	for f: String in NEXT_FILES:
		if path.begins_with(f) and nm != "enabled":
			return "next"
	if BUILD_PROPS.has(path):
		return "build" if BUILD_PROPS[path].has(nm) else "live"
	if BUILD_PROPS.has(path.get_base_dir() + "/"):   # правило на всю папку
		return "build" if BUILD_PROPS[path.get_base_dir() + "/"].has(nm) else "live"
	for f: String in BUILD_FILES:
		if path.begins_with(f):
			if path == W and (g.HOT_LIVE.has(nm) or g.HOT_LOOK.has(nm)):
				return "live"
			if path.contains("/villagers/"):
				return "live" if g.HOT_VILLAGER.has(nm) else "build"
			if (path.contains("/zones/") and String(p["name"]).contains("/") or path.contains("/surface_biomes/") or path.contains("/roads/") or path == SKYWAY) and g.HOT_LOOK.has(nm):
				return "live"
			return "build"
	return "live"

# ───── строка настройки ─────

func _row(path: String, p: Dictionary, caption := "") -> Control:
	var nm: String = p["name"]
	var vb := VBoxContainer.new()
	vb.set_meta("field", path + "|" + nm)
	vb.add_theme_constant_override("separation", 0)
	var txt := caption if caption != "" else String(p["desc"])
	if txt == "":
		txt = PLAIN.get(nm.get_file(), nm.get_file())
	var d: Label = ui._label(txt.left(1).to_upper() + txt.substr(1), 15)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.tooltip_text = "%s · %s" % [path.trim_prefix("res://config/"), nm] + ("\n" + String(p["desc"]) if caption != "" else "")
	d.mouse_filter = Control.MOUSE_FILTER_PASS
	var one := int(p["type"]) == TYPE_BOOL   # подпись стоит у самой галочки: видно, что она включает
	if one and caption == "":
		txt = txt.trim_prefix("вкл — ").trim_prefix("включить: ")
		var cut := txt.find(". ")
		if cut > 0:   # первое предложение — у галочки, остальное — мелко под ней
			d.text = txt.substr(cut + 2)
			d.modulate.a = 0.6
			txt = txt.left(cut)
		else:
			d.text = ""
		txt = txt.left(1).to_upper() + txt.substr(1)
	d.visible = not one or caption == "" and d.text != ""
	var h := HBoxContainer.new()
	vb.add_child(h)
	vb.add_child(d)
	if not one:
		vb.move_child(d, 0)
	var back: Button = ui._button("↺", Callable())
	var info: Label = ui._label("", 12)
	info.modulate.a = 0.6
	var w_def: String = WHEN[when(path, p)]
	var mark := func() -> void:
		var ch: bool = pend.has(path) and (pend[path] as Dictionary).has(nm)
		var is_def: bool = _same(val(path, nm), p["def"]) or p["def"] == null
		back.disabled = not ch and is_def
		back.modulate.a = 0.25 if back.disabled else 1.0
		back.tooltip_text = "Вернуть, как сохранено" if ch else "Поставить исходное значение: %s" % _short(p["def"])
		info.text = w_def if one else "действует " + w_def + ("" if is_def or not int(p["type"]) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT] else "  ·  исходно: " + _short(p["def"]))
		(vb if one else d).modulate = Color(1.0, 0.85, 0.45) if ch else Color.WHITE
	var set_v := func(v: Variant) -> void:
		put(path, nm, v)
		mark.call()
		if vb.has_meta("en"):
			(vb.get_meta("en").get_meta("show") as Callable).call()
	var w := _editor(path, p, set_v)
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if w is BaseButton:
		w.focus_mode = Control.FOCUS_NONE
	h.add_child(w)
	if one:
		(w as CheckBox).text = txt
		(w as CheckBox).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.tooltip_text = d.tooltip_text
		h.add_child(info)
	h.add_child(back)
	back.pressed.connect(func() -> void:
		var ch: bool = pend.has(path) and (pend[path] as Dictionary).has(nm)
		put(path, nm, _file_val(path, nm) if ch else p["def"])
		var fresh := _row(path, p, caption)
		vb.add_sibling(fresh)
		vb.queue_free())
	if LabLang.has(self, path, p):
		var le := LabLang.row(self, path, nm)
		vb.set_meta("en", le)
		vb.add_child(le)
	if not one:
		vb.add_child(info)
	mark.call()
	return vb

func _short(v: Variant) -> String:
	if v is bool:
		return "вкл" if v else "выкл"
	if v is float:
		return str(snappedf(v, 0.0001))
	return "пусто" if v == null or str(v) == "" else str(v).left(40)

func _editor(path: String, p: Dictionary, set_v: Callable) -> Control:
	var v: Variant = val(path, p["name"])
	var nm := String(p["name"]).get_file()
	var hs: String = p["hint_string"]
	match int(p["type"]):
		TYPE_BOOL:
			return ui._check("включено", v, set_v)
		TYPE_INT, TYPE_FLOAT:
			if int(p["hint"]) != PROPERTY_HINT_ENUM:
				return ui._slider(p, float(v), set_v)
			var o := _options()
			var i := 0
			for s in hs.split(","):
				var kv := s.split(":")
				i = int(kv[1]) if kv.size() > 1 else i
				o.add_item(kv[0])
				o.set_item_metadata(o.item_count - 1, i)   # не номер пункта: у него не бывает −1
				if i == int(v):
					o.selected = o.item_count - 1
				i += 1
			o.item_selected.connect(func(k: int) -> void: set_v.call(o.get_item_metadata(k)))
			return o
		TYPE_STRING:
			if int(p["hint"]) == PROPERTY_HINT_ENUM:
				var o := _options()
				var opts := hs.split(",")
				for s in opts:
					o.add_item(s if s != "" else "нет")
				o.selected = opts.find(String(v))
				o.item_selected.connect(func(k: int) -> void: set_v.call(opts[k]))
				return o
			if int(p["hint"]) == PROPERTY_HINT_MULTILINE_TEXT:
				return _text(String(v), set_v)
			return _line_edit(path, nm, String(v), set_v)
		TYPE_COLOR:
			var cb := ColorPickerButton.new()
			cb.color = v
			cb.custom_minimum_size = Vector2(120, 28)
			cb.color_changed.connect(set_v)
			return cb
		TYPE_VECTOR2 when nm.ends_with("_shift"):
			var sv := VBoxContainer.new()
			var cur: Array[Vector2] = [v]
			for ax in 2:
				var sh := HBoxContainer.new()
				var sl: Label = ui._label(["вправо", "вверх"][ax], 13)
				sl.custom_minimum_size.x = 60
				sh.add_child(sl)
				var s: Control = ui._slider({"type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "-1,1,0.01"}, cur[0][ax], func(x: float) -> void:
					cur[0][ax] = x
					set_v.call(cur[0]))
				s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				sh.add_child(s)
				sv.add_child(sh)
			return sv
		TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR2I:
			var vh := HBoxContainer.new()
			var now: Array = [v]
			for ax in (3 if v is Vector3 else 2):
				vh.add_child(ui._spin(-2000, 2000, 1.0 if v is Vector2i else 0.01, v[ax], func(x: float) -> void:
					var c: Variant = now[0]
					c[ax] = x
					now[0] = c
					set_v.call(c)))
			return vh
		TYPE_PACKED_STRING_ARRAY:
			return _text("\n".join(v), func(t: String) -> void: set_v.call(PackedStringArray(Array(t.split("\n", false)))))
		TYPE_ARRAY:
			var kind: Script = (v as Array).get_typed_script()
			if kind != null and FILE_LISTS.has(String(kind.get_global_name())):
				return _res_list(v, set_v, FILE_LISTS[String(kind.get_global_name())])
			if (v as Array).get_typed_builtin() == TYPE_STRING:
				if MOB_LISTS.has(nm):
					return _mob_list(v, set_v, {}, MOB_EMPTY.get(nm, []))
				if nm == "start_weapons":
					return _mob_list(v, set_v, LabStart.weapons(g), ["", "оружие", "без оружия", false])
				if PLACE_LISTS.has(nm):
					return _mob_list(v, set_v, g._lt_place_names())
				var c: Control = _text("\n".join(v), func(t: String) -> void:
					var a: Array[String] = []
					a.assign(Array(t.split("\n", false)))
					set_v.call(a))
				c.tooltip_text = "Каждая строка — отдельная запись"
				return c
		TYPE_OBJECT:
			if hs == "SurfaceBiomeDef":
				return _biome_pick(v, set_v)
			if hs == "CliffLookDef":
				return _cliff_pick(v, set_v)
	var l: Label = ui._label("меняется в инспекторе: %s" % path.trim_prefix("res://"), 14)
	l.modulate.a = 0.6
	l.clip_text = true
	return l

func _options() -> OptionButton:
	var o := OptionButton.new()
	o.clip_text = true
	o.fit_to_longest_item = false
	return o

func _text(t: String, f: Callable) -> TextEdit:
	var e := TextEdit.new()
	e.text = t
	e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	e.custom_minimum_size.y = 74
	e.text_changed.connect(func() -> void: f.call(e.text))
	return e

# строка; рядом — список того, что сюда можно вписать
func _line_edit(path: String, nm: String, v: String, f: Callable) -> Control:
	var e := LineEdit.new()
	e.text = v
	e.text_changed.connect(f)
	var ids := _ids(path, nm)
	if ids.is_empty():
		return e
	var h := HBoxContainer.new()
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(e)
	var o := _options()
	o.focus_mode = Control.FOCUS_NONE
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.add_item("выбрать…")
	for k in ids:
		o.add_item("%s (%s)" % [ids[k], k])
		o.set_item_metadata(o.item_count - 1, k)
		if k == v:
			o.selected = o.item_count - 1
	o.item_selected.connect(func(i: int) -> void:
		if i > 0:
			e.text = o.get_item_metadata(i)
			f.call(e.text))
	h.add_child(o)
	return h

# что можно вписать в поле: id → название
func _ids(path: String, nm: String) -> Dictionary:
	var out := {}
	if nm in ["boss", "enemy", "watcher_enemy", "guard_enemy"] or (nm == "target" and val(path, "kind") == "hunt"):
		return _mobs()
	if nm == "target":
		for f: String in Game._list_res("res://config/materials" if val(path, "kind") == "gather" else "res://config/locations"):
			var r := load(f)
			out[r.get("id")] = r.get("title")
	elif nm.begins_with("need_") or nm == "item":
		var g0 := int(val(path, "gives")) if nm == "item" else 10
		if g0 == 6:
			for f: String in Game._list_res("res://config/clothes"):
				out[f.get_file().get_basename()] = val(f, "title")
		elif g0 == 8:
			out = {"shield": "Щит", "head": "Голова", "body": "Тело", "feet": "Ноги"}
		elif g0 == 12:
			for f: String in Game._list_res("res://config/wonders"):
				out[f.get_file().get_basename()] = val(f, "title")
		elif g0 == 13:
			for f: String in Game._list_res("res://config/loot"):
				out[f.get_file().get_basename()] = val(f, "title")
		elif g0 == 14:
			out = {"1": "Зонтик", "2": "Зеркальный зонтик"}
		elif g0 == 10:
			for f: String in Game._list_res("res://config/materials"):
				out[val(f, "id")] = val(f, "title")
	elif nm == "giver":
		for f: String in Game._list_res("res://config/villagers"):
			out[val(f, "role")] = val(f, "title_m")
	elif nm == "after":
		for f: String in Game._list_res("res://config/quests"):
			if f != path:
				out[f.get_file().get_basename()] = val(f, "title")
	return out

func _mobs() -> Dictionary:
	var ids: Array = Game.enemy_defs.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return Game.enemy_defs[a].title < Game.enemy_defs[b].title)
	var out := {}
	for k: String in ids:
		out[k] = Game.enemy_defs[k].title
	return out

# мобы земли: кто и насколько часто (в файле повтор id = чаще)
# список файлов (деревья биома, биомы растения): выбирают по названию, как врагов
func _res_list(v: Array, f: Callable, how: Array) -> Control:
	var names := {}
	for pth: String in Game._list_res(String(how[0]).trim_suffix("/")):
		names[pth] = _title(pth)
	for r: Resource in v:
		if r != null and not names.has(r.resource_path):
			names[r.resource_path] = "своё, внутри файла"
	var mine := {}
	for r: Resource in v:
		if r != null:
			mine[r.resource_path] = r
	return _mob_list(v.filter(func(r: Resource) -> bool: return r != null).map(func(r: Resource) -> String: return r.resource_path), func(a: Array[String]) -> void:
		var out := v.duplicate()     # тип списка остаётся
		out.clear()
		for pth: String in a:
			out.append(mine[pth] if mine.has(pth) else load(pth))
		f.call(out), names, how)

func _mob_list(v: Array, f: Callable, places := {}, how := []) -> Control:
	var box := VBoxContainer.new()
	var n := {}
	for id: String in v:
		n[id] = int(n.get(id, 0)) + 1
	var names := _mobs() if places.is_empty() else places
	var send := func() -> void:
		var a: Array[String] = []
		for id: String in n:
			for i in int(n[id]):
				a.append(id)
		f.call(a)
	var build := [Callable()]
	build[0] = func() -> void:
		ui._wipe(box)
		for id: String in n:
			var h := HBoxContainer.new()
			var l: Label = ui._label(String(names.get(id, id + (" — такого врага нет" if places.is_empty() else " — такого места нет"))), 14)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			if places.is_empty() if how.is_empty() else how[3]:
				h.add_child(ui._label("доля", 13))
				h.add_child(ui._spin(1, 20, 1, n[id], func(x: float) -> void:
					n[id] = int(x)
					send.call()))
			h.add_child(ui._button("убрать", func() -> void:
				n.erase(id)
				send.call()
				(build[0] as Callable).call()))
			box.add_child(h)
		var o := _options()
		o.focus_mode = Control.FOCUS_NONE
		if not how.is_empty():
			o.add_item(("+ добавить %s…" if not n.is_empty() else String(how[2]) + ". + добавить %s…") % how[1])
		elif places.is_empty():
			o.add_item("+ добавить врага…" if not n.is_empty() else "никого. + добавить врага…")
		else:
			o.add_item("+ добавить место…" if not n.is_empty() else "любые места. + выбрать…")
		for id: String in names:
			if not n.has(id):
				o.add_item(names[id])
				o.set_item_metadata(o.item_count - 1, id)
		o.item_selected.connect(func(i: int) -> void:
			if i > 0:
				n[o.get_item_metadata(i)] = 1
				send.call()
				(build[0] as Callable).call())
		box.add_child(o)
	(build[0] as Callable).call()
	return box

func _biome_pick(v: Variant, f: Callable) -> Control:
	var o := _options()
	var own: bool = v is Resource and (v as Resource).resource_path.contains("::")
	o.add_item("свой, внутри этого файла" if own else "как у родной деревни")
	o.set_item_metadata(0, v if own else null)
	for pth: String in Game._list_res("res://config/surface_biomes"):
		o.add_item(_title(pth))
		o.set_item_metadata(o.item_count - 1, load(pth))
		if v is Resource and (v as Resource).resource_path == pth:
			o.selected = o.item_count - 1
	o.item_selected.connect(func(i: int) -> void: f.call(o.get_item_metadata(i)))
	return o

func _cliff_pick(v: Variant, f: Callable) -> Control:
	var o := _options()
	o.add_item("без породы: картинка скал, стены ровные")
	o.set_item_metadata(0, null)
	for pth: String in Game._list_res(CLIFFS.trim_suffix("/")):
		o.add_item(_title(pth))
		o.set_item_metadata(o.item_count - 1, load(pth))
		if v is Resource and (v as Resource).resource_path == pth:
			o.selected = o.item_count - 1
	o.item_selected.connect(func(i: int) -> void:
		f.call(o.get_item_metadata(i))
		fill.call_deferred())
	return o

# ───── запись ─────

func write() -> void:
	Game.take_back()             # в пробном мире правки уже действуют: сравнивать и писать — от того, что в файлах
	var before := {}
	var bad: Array[String] = []
	var n := 0
	var sky: bool = pend.get(SKYWAY, {}).has("enabled")
	var words := LabLang.changes(self)
	if not words.is_empty():
		var was_en := LabLang.write(self, words)
		if was_en.has(""):
			bad.append(String(was_en[""]).get_file())
			was_en.erase("")
		before.merge(was_en)
		n += en.size()
	if bad.is_empty():
		en = {}
	for path: String in pend.keys():
		var text := FileAccess.get_file_as_string(path)
		var t := text
		for nm: String in pend[path]:
			t = patch(t, res(path), nm, pend[path][nm])
		if t == "" or not _store(path, t):
			bad.append(path.get_file())
			continue
		before[path] = text
		n += (pend[path] as Dictionary).size()
		pend.erase(path)
	var land := _maker.edits()
	if land > 0:
		var was := _maker.flush()
		before.merge(was)
		n += land - _maker.edits()
		if was.is_empty():
			bad.append("world.tres")
	_undo_push(before)
	_late = false
	if sky:
		Game.set_world_opt("skyway", true)   # хайвей этого мира снова слушается своей галочки
	await _apply(before.keys())
	fill()
	if not bad.is_empty():
		_msg.text = "Не сохранилось: %s. Файл занят или защищён." % ", ".join(bad)
	elif _late:
		_msg.text = "Сохранено. Мир за окном этого пока не покажет: увидишь, когда зайдёшь в игру."
	elif land > 0:
		_msg.text = "Сохранено. Новые миры будут такими, и у игрока тоже."
	elif n > 0 and not g.hot_waits:
		_msg.text = "Сохранено. Не забудь закоммитить."
	g.hot_kept = 0

var _late := false              # сохранено поверх меню или создания, а увидеть это можно только в новом мире
# файлы на диске новые: пусть игра их возьмёт
func _apply(paths: Array) -> void:
	if paths.any(func(p: String) -> bool: return p.begins_with(LabLang.DIR)):
		LabLang.forget()
		Game.reload_language()
		paths = paths.filter(func(p: String) -> bool: return not p.begins_with(LabLang.DIR))
		if paths.is_empty():
			return
	if g.lab_at != "":
		_late = g._lab_wrote_over(paths)
		return
	if not g.surface:
		g._lab_wrote(paths)
		return
	g._surf_hot(2.0)
	# у этих файлов свои сторожа, а пока игра на паузе, они ждут: позвать сразу
	if paths.has(GROUND):
		g._sg_mtime = 0
		g._sg_hot(2.0)
	if paths.has(REAL):
		g._rl_mtime = 0
		g._rl_tick(2.0)
	if paths.has(DAY) or paths.has(LabGlow.ENV):
		g._sky_now()   # игра на паузе, а небо уже новое
	g._lab_wrote(paths)

func _store(path: String, text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	FileWatch.forget()
	return true

func _undo_push(before: Dictionary) -> void:
	if before.is_empty():
		return
	_undo.append(before)
	while _undo.size() > UNDO_MAX:
		_undo.pop_front()
	_store(UNDO, JSON.stringify(_undo))

func undo() -> void:
	if _undo.is_empty():
		return
	var d: Dictionary = _undo.pop_back()
	_store(UNDO, JSON.stringify(_undo))
	_forget()
	for path: String in d:
		if d[path] == null:
			DirAccess.remove_absolute(path)   # файл появился здесь же («ещё один такой»)
		else:
			_store(path, d[path])
	await _apply(d.keys())
	fill()
	if not g.hot_waits:
		_msg.text = "Вернулось, как было до последнего сохранения: файлов %d." % d.size()

# поменять одно поле в тексте .tres, остальное не трогая. "" — не вышло
static func patch(text: String, r: Resource, nm: String, v: Variant) -> String:
	if text == "":
		return ""
	var head := "[resource]"
	if nm.contains("/"):
		var own := nm.get_slice("/", 0)
		var re := RegEx.create_from_string("(?m)^%s = SubResource\\(\"([^\"]+)\"\\)" % own).search(text)
		if re == null:
			return ""
		var hm := RegEx.create_from_string("(?m)^\\[sub_resource [^\\n]*id=\"%s\"\\]" % re.get_string(1)).search(text)
		if hm == null:
			return ""
		head = hm.get_string()
		r = r.get(own)
		nm = nm.get_file()
	if v is Resource:   # чужой файл: сначала объявить его вверху
		var id := "lab_" + String((v as Resource).resource_path.get_file().get_basename())
		if not text.contains("id=\"%s\"]" % id):
			var at0 := text.find("\n[ext_resource")
			at0 = at0 if at0 >= 0 else text.find("\n[")
			text = text.insert(at0 + 1, "[ext_resource type=\"%s\" path=\"%s\" id=\"%s\"]\n" % ["Texture2D" if v is Texture2D else "Resource", (v as Resource).resource_path, id])
		v = "ExtResource(\"%s\")" % id
	elif v is Array and (v as Array).get_typed_script() != null:     # список файлов: объявить каждый и сам класс
		var parts: Array[String] = []
		for x: Resource in [v.get_typed_script()] + v:
			if x.resource_path.contains("::"):       # своё, внутри этого же файла
				parts.append("SubResource(\"%s\")" % x.resource_path.get_slice("::", 1))
				continue
			var re := RegEx.create_from_string("(?m)^\\[ext_resource [^\\n]*path=\"%s\"[^\\n]* id=\"([^\"]+)\"" % x.resource_path.replace(".", "\\.")).search(text)
			var id := re.get_string(1) if re != null else "lab_" + x.resource_path.get_file().get_basename()
			if re == null:
				var at0 := text.find("\n[ext_resource")
				at0 = at0 if at0 >= 0 else text.find("\n[")
				text = text.insert(at0 + 1, "[ext_resource type=\"%s\" path=\"%s\" id=\"%s\"]\n" % ["Script" if x is Script else "Resource", x.resource_path, id])
			parts.append("ExtResource(\"%s\")" % id)
		v = "" if (v as Array).is_empty() else "Array[%s]([%s])" % [parts[0], ", ".join(parts.slice(1))]
	else:
		v = "" if _same(v, (r.get_script() as Script).get_property_default_value(nm) if r.get_script() != null else ClassDB.class_get_property_default_value(r.get_class(), nm)) else var_to_str(v)
	var a := text.find("\n" + head)
	if a < 0:
		return ""
	a = text.find("\n", a + 1) + 1
	var b := text.find("\n[", a)
	b = b if b >= 0 else text.length()
	var lines := Array(text.substr(a, b - a).split("\n"))
	var order: Array[String] = []
	for p: Dictionary in r.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_STORAGE:
			order.append(String(p["name"]))
	var spans := _spans(lines)
	if spans.has(nm):
		var s: Vector2i = spans[nm]
		for i in range(s.y, s.x - 1, -1):
			lines.remove_at(i)
		if v != "":
			lines.insert(s.x, "%s = %s" % [nm, v])
	elif v != "":
		var pos := -1
		for k in range(order.find(nm) + 1, order.size()):
			if spans.has(order[k]):
				pos = (spans[order[k]] as Vector2i).x
				break
		if pos < 0:
			pos = lines.size()
			while pos > 0 and (String(lines[pos - 1]).strip_edges() == "" or String(lines[pos - 1]).begins_with("metadata/")):
				pos -= 1
		lines.insert(pos, "%s = %s" % [nm, v])
	return text.substr(0, a) + "\n".join(lines) + text.substr(b)

# поле → первая и последняя строка его значения (тексты и списки бывают в несколько строк)
static func _spans(lines: Array) -> Dictionary:
	var out := {}
	var i := 0
	while i < lines.size():
		var eq := String(lines[i]).find(" = ")
		if eq < 0:
			i += 1
			continue
		var from := i
		var quote := false
		var deep := 0
		while i < lines.size():
			var s := String(lines[i])
			var k := 0
			while k < s.length():
				var ch := s[k]
				if quote and ch == "\\":
					k += 1
				elif ch == "\"":
					quote = not quote
				elif not quote and ch in ["(", "[", "{"]:
					deep += 1
				elif not quote and ch in [")", "]", "}"]:
					deep -= 1
				k += 1
			if not quote and deep <= 0:
				break
			i += 1
		out[String(lines[from]).left(eq)] = Vector2i(from, mini(i, lines.size() - 1))
		i += 1
	return out

# ещё один житель, задание, земля…: копия файла под новым именем
func _duplicate(named := "") -> void:
	if _file == "":
		return
	if pend.has(_file):
		_msg.text = "Сначала сохрани или забудь правки этого файла."
		return
	var dir := _file.get_base_dir() + "/"
	var base := RegEx.create_from_string("^[0-9]+_|_[0-9]+$").sub(_file.get_file().get_basename(), "", true)
	var n := 2
	while Game._list_res(dir.trim_suffix("/")).any(func(f: String) -> bool: return f.get_file().get_basename().trim_prefix(f.get_file().get_slice("_", 0) + "_") == "%s_%d" % [base, n]):
		n += 1
	var num := 0
	for f: String in Game._list_res(dir.trim_suffix("/")):
		num = maxi(num, int(f.get_file().get_slice("_", 0)))
	var to := "%s%s%s_%d.tres" % [dir, "%02d_" % (num + 1) if num > 0 else "", base, n]
	var text := RegEx.create_from_string("(?m)^(\\[gd_resource[^\\n]*?) uid=\"[^\"]*\"").sub(FileAccess.get_file_as_string(_file), "$1")
	var r := res(_file)
	for nm in ["id", "role"]:   # эти имена должны быть свои у каждого
		if r.get(nm) is String:
			text = patch(text, r, nm, "%s_%d" % [r.get(nm), n])
	if r.get("title") is String:
		text = patch(text, r, "title", named if named != "" else "%s %d" % [r.get("title"), n])
	if r.get("enabled") is bool:
		text = patch(text, r, "enabled", true)
	if r is SurfaceBiomeDef and float(r.get("share")) <= 0.0:
		text = patch(text, r, "share", 0.18)   # с нулём новому биому не досталось бы места
	if text == "" or not _store(to, text):
		_msg.text = "Не получилось создать файл."
		return
	_undo_push({to: null})
	_file = to
	await _apply([to])
	fill()
	_msg.text = "Новый файл: %s. Меняй его поля и сохраняй." % to.trim_prefix("res://")

# ───── наборы: все файлы целиком ─────

func _set_files() -> Array[String]:
	var out: Array[String] = [W, GC]
	for pg: Array in PAGES:
		if String(pg[1]).ends_with("/"):
			out.append_array(Game._list_res(String(pg[1]).trim_suffix("/")))
		elif FileAccess.file_exists(pg[1]):
			out.append(pg[1])
	return out

func _fill_sets() -> void:
	_rows.add_child(ui._note("Набор — снимок всех настроек сразу: мира, жителей, заданий, земель, боя. Есть удачный вариант — сохрани и смело меняй дальше: вернуться можно одной кнопкой. Возврат тоже отменяется («Отменить последнюю запись»)."))
	var e := LineEdit.new()
	e.placeholder_text = "название, например «много мобов»"
	_rows.add_child(e)
	_rows.add_child(ui._button("Сохранить всё, как сейчас", func() -> void:
		var ok := set_save(e.text)
		fill()
		_msg.text = "Набор сохранён." if ok else "Напиши название набора."))
	_rows.add_child(HSeparator.new())
	for f in DirAccess.get_files_at(SETS) if DirAccess.dir_exists_absolute(SETS) else PackedStringArray():
		if not f.ends_with(".json"):
			continue
		var h := HBoxContainer.new()
		var l: Label = ui._label(f.trim_suffix(".json"), 15)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(ui._button("Вернуть", func() -> void:
			var n := await set_load(f.trim_suffix(".json"))
			fill()
			if n <= 0:
				_msg.text = "Всё и так как в этом наборе." if n == 0 else "Набор не читается."
			elif not g.hot_waits:
				_msg.text = "Вернулось файлов: %d." % n))
		_rows.add_child(h)
	_rows.add_child(HSeparator.new())
	_rows.add_child(ui._note("Отменить можно последних сохранений: %d. Наборы лежат в config/lab_sets/world, лишний просто удали." % _undo.size()))

func set_save(nm: String) -> bool:
	nm = nm.strip_edges().validate_filename()
	if nm == "":
		return false
	var d := {}
	for path in _set_files():
		d[path] = FileAccess.get_file_as_string(path)
	return _store(SETS + nm + ".json", JSON.stringify(d, "\t"))

# сколько файлов изменилось; −1 — набор не читается
func set_load(nm: String) -> int:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETS + nm + ".json"))
	if not d is Dictionary:
		return -1
	Game.freeze_worlds()         # в наборе может быть другая земля, а созданные миры стоят на своей
	var before := {}
	for path: String in d:
		if not path.begins_with("res://config/") or not path.ends_with(".tres"):
			continue
		var now: Variant = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else null
		if now != d[path] and _store(path, d[path]):
			before[path] = now
	_forget()
	_undo_push(before)
	await _apply(before.keys())
	return before.size()
