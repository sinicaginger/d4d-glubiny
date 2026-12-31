class_name LabStuff
extends RefCounted
## Пульт → «Мир» → «Что есть в игре»: всё, чем наполнен мир, одним списком, по галочке на каждую вещь, и «Выключить всё».
## Это те же поля в config/, второй копии у них нет: на других страницах пульта вместо такого поля — кнопка сюда (lab_world.gd → owner_of).
## ПРАВИЛО: добавили в игру новое место, существо, событие, босса — добавить строку сюда. Без строки здесь оно спрятано от автора игры.

const PAGE := "★ Что есть в игре"
const W := "res://config/world.tres"
const GC := "res://config/game_config.tres"
# [раздел] или [название, файл или папка, поле, что это]. «·» в начале — часть того, что строкой выше без точки.
# Папка — строка на каждый файл, что это — TELL или поле does/about в самом файле
const LIST := [
	["Боссы"],
	["Боссы земель", W, "on_field_bosses", "По одному огромному врагу на землю. Стоят в поле, их видно издалека"],
	["Хозяева полян", "res://config/glades.tres", "bosses", "Боссы на полянах с монстрами. Поляны — ниже, во «Врагах»"],
	["Башня колдуна", W, "wizard_tower", "Башня у дальнего края мира с последним боссом внутри"],
	["Враги"],
	["Зоны со своим логовом", "res://config/realms.tres", "enabled", "Мир поделён на места со своей силой врагов, в каждом одно логово, за победу вещи лучше. Решается, когда мир создаётся"],
	["· Логова", "res://config/realms.tres", "lairs", "Хозяин зоны: в пещере, в замке или на поляне"],
	["·", "res://config/lairs/", "enabled", ""],
	["Стаи в полях", W, "on_packs", "Обычные враги, которые бродят по лугам"],
	["· Пеньки", "res://config/enemies/stump.tres", "enabled", "Ходячие пеньки на Полях грёз и в Лугах. С них падают поленья для факелов и костра"],
	["· Угольки", "res://config/enemies/ember.tres", "enabled", "Прыгучие угольки на Полях грёз и в Лугах. С них падает горячий уголь"],
	["· Угольные шахты", "res://config/coal_mine.tres", "enabled", "Старые входы в холме с вагонеткой и углём. Угольков там большая компания, остальные бродят по полям"],
	["Лёгкое начало", "res://config/easy_start.tres", "enabled", "Рядом с местом, где начинается игра, слизни, пеньки и угольки слабее, пеньков больше и поленьев с них тоже. Докуда и насколько — «Враги» → «Лёгкое начало»"],
	["Дневные слизни", "res://config/day_slimes.tres", "enabled", "Днём в биомах, где живут слизни, они по одному, по двое не спеша припрыгивают с обеих сторон. У деревни, приюта, дома, палатки и костра спокойно"],
	["Приёмы врагов", "res://config/fight.tres", "moves_on", "У каждого вида свой особый удар, у хозяев по два-три. На земле видно, куда он придётся. Числа — «Герой» → «Бой»"],
	["·", "res://config/moves/", "enabled", ""],
	["Живой бой", "res://config/fight.tres", "live_on", "От частых ударов враг не замирает, а делает своё. От замаха уходишь вбок, враг промахивается и шатается — вот тогда бей. Числа — в «Герой» → «Бой»"],
	["Супер-удары у слизней, пеньков и угольков", "res://config/fight.tres", "moves_small", "Без галочки самые простые враги бьют только обычно: ни прыжка сверху, ни углей с неба, ни корней, ни красного тяжёлого удара"],
	["Лагеря врагов", W, "on_camps", "Палатки, костёр, охрана и сундук"],
	["Поляны с монстрами", "res://config/glades.tres", "enabled", "Просторные поляны, где живёт одна компания врагов"],
	["·", "res://config/glades/", "enabled", ""],
	["Ночные тени", W, "night_shadows", "Тёмные фигуры, которые ночью выходят рядом с героем"],
	["Ночные чудища", "", "", "Выходят ночью, каждый в своих биомах"],
	["·", "res://config/night_mobs/", "enabled", ""],
	["Небо"],
	["Летающие острова", W, "on_islands", "Куски земли в небе. Сколько их — на вкладке «Сколько и где»"],
	["· Сундуки на островах", W, "island_chests", "Награда тому, кто долетел"],
	["Серое небо завода", "res://config/smog.tres", "enabled", "Дым на горизонте в той стороне, где главный завод"],
	["· Очертание завода", "res://config/smog.tres", "factory", "Под дымом видны трубы"],
	["Страшная ночь", "res://config/dread.tres", "enabled", "Примерно каждая третья ночь (как часто — на вкладке «Страшная ночь»), днём перед ней предупреждение. Мир превращается: мёртвая земля, чёрные корни, красное небо, пепел. Мобы и не пойманные друзья становятся страшными, спасают дом и палатка. К рассвету всё возвращается. Снята — всё как раньше: и ночь, и мобы, и друзья, и палатка без крафта. Начинается волной: дневной цвет отслаивается и улетает. Всё настраивается на вкладке «Страшная ночь»"],
	["· Корень кошмара", "res://config/night_root.tres", "enabled", "Ночное дело, пока один на пробу. В страшную ночь в соседней земле просыпается корень, его свет видно издалека. Дойди и продержись рядом, пока он не уснёт: утром эта земля расцветёт, там поселится редкий друг или откроется жила, и страшных ночей в ней больше не будет. Не пойдёшь — ничего не потеряешь. Настройки и кнопка «Показать» — на вкладке «Страшная ночь»"],
	["· Заброшенная вышка", "res://config/dead_tower.tres", "enabled", "Старая опора во мху стоит там, где растёт корень кошмара, рядом ржавые контейнеры и куски сетчатого забора. Днём она молчит. В страшную ночь оживает: свет бежит по проводам, прожектор оказывается глазом, попал в его луч — придут твари, за контейнером не видно. Отключишь её ночью, утром там всё расцветёт. Без галочки корень растёт один"],
	["Горы на горизонте", W, "horizon", "Нарисованные горы и холмы дальше обычной видимости"],
	["Радуга", "res://config/day_cycle.tres", "rainbow", "Встаёт напротив солнца, чаще у воды"],
	["Замки, крепости, подземелья"],
	["Замки и башни", "res://config/castles.tres", "enabled", "Из серого кирпича, стоят на холмах, вечером светятся окна"],
	["·", "res://config/castles/", "enabled", ""],
	["Замок с подземельем", "res://config/keep.tres", "enabled", "Большой замок у деревни: огонёк в башне, три яруса подземелья, крюк в награду. Нужны замки"],
	["Пещеры", W, "on_caves", "Входы в подземелья по всему миру. Над каждым входом стоит своя скала, до 10 м: на полянах она заметна издалека"],
	["Руины", W, "on_ruins", "Развалины со стражем и сундуком"],
	["Святилища", W, "on_shrines", "Алтари, которые дают силу на время"],
	["Смотровые вышки", W, "on_towers", "Деревянные вышки: залез и открыл карту вокруг"],
	["Ледяная корона", "res://config/snow_crown.tres", "enabled", "Огромные кристаллы посреди снегов, внутри залы"],
	["· Сияние над ней", "res://config/snow_crown.tres", "aurora", "Полярное сияние ночью"],
	["Льдины со спящими", "res://config/warm_lantern.tres", "ice", "В снегах стоят глыбы льда, в них кто-то вмёрз"],
	["Город в песках", "res://config/sand_city.tres", "enabled", "В пустыне из песка торчат купола, внутри подземелье"],
	["· Перевёрнутый город в небе", "res://config/sand_city.tres", "mirage", "Над ним вверх ногами висит город-мираж"],
	["Великие деревья", "res://config/great_tree.tres", "enabled", "Огромные деревья, видны издалека. Вокруг больше мирных существ, и чаще редкие"],
	["Захватчики и завод"],
	["Захваченные места", W, "on_captured", "Дворы за забором с вышкой и наблюдателями"],
	["·", "res://config/captured/", "enabled", ""],
	["Путь вышек", "res://config/tower_path.tres", "enabled", "Вышки по порядку, с подарками, в конце главный завод. Выключен — захваченные места сами по себе"],
	["Мазутные озёра", W, "on_oil_lakes", "Чёрные озёра с насосом, их можно отмыть"],
	["Очиститель", "res://config/cleaner.tres", "enabled", "Вещь, которой отмывают мазут"],
	["Находки, загадки, сундуки"],
	["Находки на полянах", W, "on_finds", "Мелочи, к которым хочется свернуть. Сколько каждых — на вкладке «Сколько и где»"],
	["· Загадки", W, "on_riddles", "Четыре последние находки из списка ниже, за каждую сундук"],
	["·", "res://config/finds/", "enabled", ""],
	["Много разных вещей", "res://config/loot.tres", "enabled", "Вещи из списка в сундуках и с врагов. Сам список, шансы и сколько ещё сундуков — на вкладке «Добыча»"],
	["Вещи и оружие ощутимы", "res://config/gear.tres", "enabled", "Медь, железо и звёздное заметно сильнее друг друга, враги дальних земель крепче, друзья помогают, но не дерутся за тебя. Выключено — прежние числа. Настройки на вкладке «Добыча»"],
	["Чудеса", "res://config/wonders.tres", "enabled", "Особые вещи, спрятанные в мире: меняют то, как играешь"],
	["·", "res://config/wonders/", "enabled", ""],
	["Сундуки на холмах", W, "on_hill_chests", "На макушках холмов"],
	["Сундуки на вершинах", W, "on_peak_chests", "Там, куда не дойти пешком"],
	["Лагерь и сундуки у старта", W, "on_start_pois", "Первое, чем заняться рядом с деревней"],
	["Травы, ягоды, руда", W, "on_gather", "Всё, что растёт и лежит на земле и собирается на E"],
	["· То, что нужно для рецептов", "res://config/craft.tres", "wild_food", "Ягоды, грибы, травы и руда для готовки и поделок"],
	["Неожиданное в дороге"],
	["События в пути", "res://config/way_events.tres", "enabled", "Пройдено достаточно, и впереди что-то случается"],
	["·", "res://config/way_events/", "enabled", ""],
	["Дорога с передышками", "res://config/rhythm.tres", "enabled", "На пути с посылкой тихие куски чередуются с опасными"],
	["Доставка"],
	["Доставка и грузы", "res://config/delivery.tres", "enabled", "Почта, посылки, путь на карте"],
	["· Приюты", "res://config/delivery.tres", "shelters", "Домики в пути: туда несут посылки, там отдыхают"],
	["· Отряды на коротком пути", "res://config/delivery.tres", "guards", "Короткую дорогу к месту сторожат враги"],
	["· Дорогие посылки", "res://config/delivery.tres", "rich", "Изредка груз, за которым охотятся, и плата больше"],
	["· Потерянный ящик", "res://config/delivery.tres", "lost_parcel", "Чужая посылка лежит в поле, её можно отнести"],
	["· Первые четыре посылки", "res://config/first_parcels.tres", "enabled", "Приключения по порядку: друг, мотоцикл, скала, погоня"],
	["· Места оживают", "res://config/growth.tres", "enabled", "После доставок у места появляются свет, сад и новые жители"],
	["Существа и друзья"],
	["Существа-компаньоны", "res://config/creatures.tres", "enabled", "Мирные, живут в мире. С ними дружат, и они идут рядом. Ниже — каждый вид отдельно"],
	["·", "res://config/creatures/", "enabled", ""],
	["· У каждого свой способ подружиться", "res://config/creatures.tres", "ways", "Одного накормить любимым, другого догнать, третьего дождаться. Без галочки — всех угощают"],
	["· Редкие окрасы", "res://config/creatures.tres", "rare", "Изредка встречается другой цвет. С кем уже дружишь, у того чаще"],
	["· Друг растёт с тобой", "res://config/creatures.tres", "grow", "Уровни от дороги и боёв вместе, сила растёт"],
	["· Вырастает и меняет облик", "res://config/creatures.tres", "grow_look", "На нужном уровне один раз становится взрослым"],
	["· Друг открывает путь", "res://config/creatures.tres", "paths", "Каплюш перевозит через воду, Громушек поднимает на скалы. Сам вид тоже должен быть включён выше"],
	["· Стихии", "res://config/creatures.tres", "elements", "Огонь силён в снегах и против льда, молния бьёт тех, кто в воде"],
	["· Своя способность у каждого", "res://config/creatures.tres", "gifts", "В бою друг сам делает своё: мячик, пузырь, вихрь, сонное облако. Какую — в файле вида"],
	["· Грозовой шар Молнёнка", "res://config/creatures.tres", "storm_ball", "В бою вокруг тебя шар с молниями: бьёт током тех, кто подошёл вплотную, и притягивает вещи"],
	["· Молния поджигает деревянное", "res://config/creatures.tres", "spark_fire", "Пенёк от удара Молнёнка с шансом загорается, дерево рядом тоже. Дома и палатка не горят"],
	["Приручать врагов", "res://config/creatures.tres", "tame", "Ослабевшего врага можно угостить и взять с собой"],
	["HP у друзей", "res://config/creatures.tres", "hp_on", "Враги могут ранить друга. Кончилось HP — он устаёт и не помогает, пока не отдохнёт"],
	["Гороступ", "res://config/snow_giant.tres", "enabled", "Мирный великан с ёлками на спине, бродит по снегам"],
	["Ездовая птица у деревни", W, "mount", "На неё можно сесть"],
	["Поляны с ездовыми птицами", "res://config/bird_fields.tres", "enabled", "Луга с гнёздами, где пасутся топотуны"],
	["Шарик-спутник", GC, "pet_on", "Светящийся шарик, который летает за героем"],
	["Деревня и люди"],
	["Другие деревни", W, "far_villages", "Деревни, кроме родной. Какие — в файлах земель"],
	["Жители", W, "village_npcs", "Люди в деревнях: разговоры, просьбы, торговля"],
	["Торговец и доска без жителей", W, "square_old", "Пока жителей нет, на площади всё равно стоят торговец и доска заданий"],
	["Квесты", W, "quests_on", "Доска заданий, вкладка «Квесты» в меню и список справа. Жители и История показывают их и без этой галочки"],
	["Жилые дома", W, "on_houses", "В деревнях, можно зайти"],
	["Таверна", W, "on_inn", "В родной деревне. Без неё хозяин стоит на площади"],
	["Колодец", W, "on_well", "Посреди площади"],
	["Доска у таверны", W, "village_board", "Доска заданий рядом с жителями"],
	["Мельница в деревне", W, "windmill", "Обычная, для вида"],
	["Кристалл над площадью", W, "village_crystal", "Парит в воздухе и светится"],
	["Мельница у начала пути", "res://config/mill.tres", "enabled", "Стоит рядом с местом, где просыпается герой. Решается, когда мир создаётся"],
	["· Поле ржи", "res://config/mill.tres", "rye", "Рожь можно собирать и молоть"],
	["· Овечки", "res://config/mill.tres", "sheep", "Стадо из семи овечек"],
	["История и начало"],
	["История", "res://config/story_dream_fields.tres", "enabled", "«Поля Грёз»: шаги истории и слова жителей про неё"],
	["· Встреча в начале", "res://config/story_dream_fields.tres", "intro", "Рассказывают, кто ты, и ведут в деревню"],
	["· Пастушка", "res://config/story_girl.tres", "enabled", "Героя находит одна пастушка, остальные приходят потом. Для нового героя"],
	["· Костёр на высоте", "res://config/story_girl.tres", "journey", "Пастушка сразу просит зажечь сигнальный костёр. Для нового героя"],
	["Сон с ангелом", "res://config/angel.tres", "dream", "Сцена перед началом у нового героя"],
	["Ролик про завод", "res://config/prologue.tres", "enabled", "Сцена перед сном у нового героя"],
	["Статуя ангела", "res://config/angel.tres", "statue", "Стоит там, где просыпается герой"],
	["· Надгробия рядом", "res://config/angel.tres", "graves", "Кресты и камни вокруг статуи"],
	["Мысли героя и значок под картой", "res://config/guide.tres", "enabled", "Тихо, без советов: чего герою не хватает. Из чего и где взять, видно в меню на Tab → «Крафт»"],
	["· Мысль героя", "res://config/guide.tres", "thoughts", "Пара слов при входе и при перемене, через несколько секунд тают"],
	["· Мысли к случаю", "res://config/guide.tres", "tips", "Вечереет, холодно, рядом дикое существо. Каждая изредка и несколько раз за игру"],
	["· Значок", "res://config/guide.tres", "icon", "Маленькая картинка без слов: костёр, палатка, дом, кирка. Гаснет, когда дело сделано"],
	["Заметки «что вокруг»", W, "goals_on", "Строчки справа: что герой видит рядом"],
	["Ежедневные и недельные дела", "res://config/progress.tres", "weekly", "Список дел с наградой"],
	["Дороги и обочины"],
	["Шоссе", W, "highway", "Старое шоссе через весь мир. В мире с «Дикой землёй» его нет"],
	["Хайвей на столбах", "res://config/skyway.tres", "enabled", "Широкая эстакада над миром. В мире с «Дикой землёй» его нет"],
	["· Захватчики на хайвее", "res://config/skyway.tres", "guarded", "Заслоны и дозоры на эстакаде"],
	["Мостки на тропах", W, "foot_bridges", "Доски там, где тропа ныряет в ложбину"],
	["Обочина", "res://config/roadside.tres", "enabled", "То, что стоит у дорог"],
	["· Конусы", "res://config/roadside.tres", "cones", "Оранжевые, разлетаются от удара"],
	["· Старые автоматы", "res://config/roadside.tres", "machines", "С газировкой и орешками"],
	["Мусор и баки", "res://config/litter.tres", "enabled", "Кучи мусора, которые можно собрать и сдать"],
	["Транспорт"],
	["Машина", "res://config/car.tres", "enabled", "Какая — в «Транспорте»"],
	["Мотоцикл", "res://config/moto.tres", "enabled", ""],
	["Деревянный сарай с вывеской GAS", "res://config/transport.tres", "shed", "Похож на маленькую заправку: навес, старая колонка, ржавый мотоцикл внутри"],
	["Бензин и заправки", "res://config/fuel.tres", "enabled", "Бак кончается, у дорог стоят заправки. Выключено — ездишь без бензина"],
	["Зонтик-парашют для машины", "res://config/umbrella_ride.tres", "glide", "Машина и мотоцикл плавно спускаются с обрыва"],
	["Зонтик-мотор на воде", "res://config/umbrella_ride.tres", "boat", "Машина и мотоцикл плывут"],
	["Вещи и умения героя"],
	["Эффекты ударов", "res://config/strike_fx.tres", "enabled", "Белый полупрозрачный свет за клинком, вспышки попаданий, искры, лучи за стрелами и магией. Только вид"],
	["Надетые вещи видны на герое", "res://config/worn.tres", "enabled", "Шапки, одежда, обувь и украшения. Выключено — только внешность, выбранная при создании"],
	["Верёвка", "res://config/rope.tres", "enabled", "Спуститься с обрыва или закинуть наверх"],
	["Карабкаться на камни", "res://config/climb.tres", "enabled", "Герой сам лезет на уступ, если в него упереться"],
	["Зонтик", GC, "umbrella", "Планировать с высоты и прятаться от солнца"],
	["Катание на щите", GC, "shield_surf", "В прыжке со щитом съезжаешь с горки"],
	["Песчаная доска", "res://config/board.tres", "enabled", "Склон сам несёт. Лежит в городе под миражом"],
	["Тёплый фонарь", "res://config/warm_lantern.tres", "enabled", "Греет и топит лёд. Лежит в ледяной короне"],
	["Светящиеся палочки", "res://config/glow.tres", "enabled", "Бросаешь в темноту, и там светло"],
	["Без уровней: сила от вещей и друзей", "res://config/hero_grow.tres", "enabled", "У героя нет опыта, уровня и характеристик. HP и выносливость дают одежда и друзья, которых взял с собой, урон — оружие, семя грёз прибавляет чуть-чуть. Снимешь — уровни вернутся такими, какими были"],
	["Скиллы", "res://config/progress.tres", "skills_on", "Умения на клавишах и дерево. Изученное не пропадёт"],
	["Классы героя", GC, "classes_on", "Выбор при создании. Выключены — все начинают с мечом и луком"],
	["Лагерь, готовка, выживание"],
	["После смерти ни с чем", "res://config/death.tres", "enabled", "Просыпаешься без всего, что было с собой: рюкзак, нижний ряд, надетое, золото. Друзья, уровень, дом и сундук в нём остаются. Выключено — теряешь только рюкзак и часть золота"],
	["Вещи лежат на месте гибели", "res://config/death.tres", "leave", "Всё потерянное лежит там, где тебя убили, и отмечено на карте: подойди и забери. Выключено — пропадает насовсем"],
	["Усталость, холод и жара", W, "needs_enabled", "Герой устаёт, мёрзнет и перегревается"],
	["Палатка", "res://config/camp.tres", "tent_on", "Ставится где угодно, в ней спят до утра"],
	["Добыча киркой", "res://config/mining.tres", "enabled", "В мире редко стоят жилы руды, их разбивают киркой. Кирка получше берёт породу покрепче. Землю кирка не роет"],
	["·", "res://config/veins/", "enabled", ""],
	["· Заваленные пещерки", "res://config/mining.tres", "grots", "Скалы с заваленным входом, внутри сундук. Нужна кирка по цвету породы"],
	["Брёвна на траве", "res://config/logs.tres", "enabled", "Большие упавшие стволы на лугах, несколько рядом с началом игры. Топор раскалывает бревно на поленья. Сколько их — «Выживание» → «Брёвна на траве»"],
	["Старый хлам и сетчатые заборы", "res://config/scrap.tres", "enabled", "Брошенные места: ржавые бочки, ящики, холодильники, машины, куски забора. Днём всё это разбивают чем угодно и собирают детали для крафта"],
	["·", "res://config/scrap/", "enabled", ""],
	["· Поделки из деталей", "res://config/scrap.tres", "crafts", "Нашёл доску, трубу или гвозди, и в «Крафте» видно, что из них мастерят"],
	["Рубка деревьев", "res://config/axe.tres", "enabled", "Топором можно свалить дерево и расчистить место. Полено с него падает редко, дерево добывают с пеньков"],
	["Рыбалка на хлам", "res://config/fishing.tres", "enabled", "Удочкой достают из воды банки, доски, сапоги. Рыбы нет"],
	["· Поделки из улова", "res://config/fishing.tres", "crafts", "Выловил хлам, и в «Крафте» видно, что из него мастерят. Остальной хлам для этого не нужен"],
	["Свой дом", "res://config/home.tres", "enabled", "Вкладка «Дом» в крафте: свой дом и мебель из полен. Выключено — дома не видно, но мир их помнит"],
	["· Дом из частей", "res://config/home.tres", "by_parts", "Включено — складываешь сам: пол, стены, окна, двери, крыша. Выключено — готовый домик и комнаты. Построенное остаётся"],
	["· Что строят", "res://config/home_parts/", "enabled", ""],
	["Ягоды на кустах", "res://config/garden.tres", "berries", "Черника на лугах, опунция в песках, снежная ягода в снегах. Едят сырыми, на кусте потом вырастают новые, в кустах бывают семена. Лечебное ест и клавиша H, когда нет зелий"],
	["Грядки", "res://config/garden.tres", "enabled", "Делают в «Крафте» из полена. Урожай спасает от жары, мороза и усталости и кормит друзей"],
	["· Кормить друзей", "res://config/garden.tres", "feed_on", "Урожай в руке, друг рядом, E: лечится, растёт и на время сильнее"],
	["· Что растёт", "res://config/crops/", "enabled", ""],
	["Отвар на костре", "res://config/camp.tres", "brew_on", ""],
	["Крафт в меню", "res://config/craft.tres", "menu_on", "Вкладка «Крафт» в меню на Tab: факел и костёр мастерят где угодно. Выключено — поделки у костра"],
	["Простые вещи из полен и цветов", "res://config/craft.tres", "simple_on", "Там же, в «Крафте»: бита, лук, стрелы, щит, зелье лечения. С ними снова встают на ноги после смерти"],
	["Готовка у костра", "res://config/craft.tres", "cook_on", ""],
	["Остальные поделки", "res://config/craft.tres", "craft_on", "Стрелы, верёвка, тёплые вещи. Там же, где факел и костёр"],
	["Ковка у кузнеца", "res://config/craft.tres", "smith_on", "Из своей руды"],
	["Хлам: биты, трубы, кола", "res://config/craft.tres", "junk_on", "Оружие и поделки из мусора"],
	["Погода меняется", W, "weather_on", "Дождь, гроза, туман. Выключено — всегда ясно"],
]
const TELL := {
	"scrap/10_bochka": "Труба, гвозди, уголь", "scrap/20_yashchiki": "Доски, гвозди, изолента", "scrap/30_holodilnik": "Трубы, медь, кола и персики", "scrap/40_televizor": "Медь и изолента",
	"scrap/50_stiralka": "Труба, медь, иногда сапог", "scrap/60_avtomat": "Кола, шоколадки, монеты", "scrap/70_mashina": "Трубы, железо, иногда дорожный знак",
	"crops/10_chernika": "Лечит", "crops/20_myata": "Снимает усталость", "crops/30_opunciya": "Спасает от жары", "crops/40_snezhnaya": "Спасает от мороза", "crops/50_tykva": "Любимая еда всех друзей",
	"veins/01_med": "Рыжие самородки в сером камне, берёт простая кирка", "veins/02_zhelezo": "Белый металл в рыжем камне, нужна медная кирка", "veins/03_zvezda": "Светится в синем камне у логов, нужна железная кирка", "veins/04_ugol": "Чёрный камень у угольных шахт",
	"finds/01_ogonek": "Огонёк, который манит за собой", "finds/02_kamni": "Круг камней, который гудит", "finds/03_valun": "Огромный валун, который оживает",
	"finds/04_strannik": "Костёр, у которого кто-то греется", "finds/05_zvezda": "Ночью падает рядом, до рассвета виден столб света", "finds/06_obzor": "Куча камней на высоте: открывает карту вокруг",
	"finds/07_istochnik": "Тёплая вода возвращает HP и силы", "finds/08_pesnya": "Загадка: повтори песню на камнях", "finds/09_bliznecy": "Загадка: верни камень в узор",
	"finds/10_zveri": "Загадка: поверни всех мордой к середине", "finds/11_golova": "Загадывает загадки словами",
	"way_events/01_meshochnik": "Мешок на ножках, полный монет, убегает", "way_events/02_putnik": "На путника напали враги", "way_events/03_svetlyachki": "Рой огоньков в темноте",
	"way_events/04_zvezdopad": "Ночью падают звёзды, осколки можно подобрать", "way_events/05_kit": "Над головой проплывает кит", "way_events/06_torgovec": "Отдыхает у дороги и торгует редким",
	"way_events/07_klad": "Лопата и рыхлая земля: здесь что-то спрятано", "way_events/08_stayka": "Поперёк пути несётся стая зверьков",
	"castles/01_big": "Большой замок со стенами и двором", "castles/02_small": "Маленький замок", "castles/03_tower": "Одинокая башня", "castles/04_broken": "Полуразрушенный замок",
	"night_mobs/01_tall": "Очень высокая тень, идёт следом", "night_mobs/02_listener": "Слепой, приходит на звук", "night_mobs/03_burrower": "Ползёт под песком. Пустыня", "night_mobs/04_frostbride": "Снега",
	"captured/01_ferma": "Первое, самое лёгкое", "captured/02_zastava": "Второе", "captured/03_kopi": "Третье", "captured/04_serdce": "Главный завод, конец пути",
}

## все галочки списка: [название, файл, поле, что это, номер той, чья это часть (−1 — ничья)]
static func items() -> Array:
	var out: Array = []
	var top := -1
	for s: Array in LIST:
		if s.size() == 1:
			out.append(s)
			continue
		var part := String(s[0]).begins_with("·")
		if not part:
			top = out.size()
		if s[1] == "":            # галочки у самой строки нет, только у частей
			out.append([s[0], "", "", s[3], -1])
		elif String(s[1]).ends_with("/"):
			for p: String in Game._list_res(String(s[1]).trim_suffix("/")):
				out.append(["", p, s[2], "", top])
		else:
			out.append([String(s[0]).trim_prefix("·").strip_edges(), s[1], s[2], s[3], top if part else -1])
	return out

## есть ли поле в этом списке
static func has(path: String, nm: String) -> bool:
	for s: Array in LIST:
		if s.size() > 1 and s[2] == nm and (s[1] == path or String(s[1]).ends_with("/") and path.get_base_dir() + "/" == s[1]):
			return true
	return false

static func _own(it: Array) -> bool:
	return it.size() > 1 and it[1] != "" and FileAccess.file_exists(it[1])

# включено на самом деле: и сама галочка, и та, чья это часть
static func _on(w: Control, all: Array, it: Array) -> bool:
	return bool(w.val(it[1], it[2])) and (int(it[4]) < 0 or not _own(all[it[4]]) or bool(w.val(all[it[4]][1], all[it[4]][2])))

static var sec := ""          # открытый раздел списка, "" — все сразу
const ALL := "Все разделы"

## как называется строка списка с этой галочкой; "" — такой нет
static func name_of(w: Control, path: String, nm: String) -> String:
	for it: Array in items():
		if it.size() > 1 and it[1] == path and it[2] == nm:
			return it[0] if it[0] != "" else w._title(path)
	return ""

## включить из другой страницы. После «Выключить всё» сняты и все виды: одной общей галочки мало, никто бы не появился
static func turn_on(w: Control, path: String, nm: String) -> void:
	w.put(path, nm, true)
	var all := items()
	for i in all.size():
		if all[i].size() > 1 and all[i][1] == path and all[i][2] == nm and _mute(w, all, i):
			for x: Array in all:
				if x.size() > 1 and int(x[4]) == i and x[0] == "":
					w.put(x[1], x[2], true)

## строки списка, где есть это слово: номера в items()
# у чего есть «сколько»: ползунок на другой вкладке → как назвать переход к нему
const MANY := {"res://config/scrap.tres|per_km": "Сколько мест с хламом", "res://config/night_root.tres|count": "Сколько корней", "res://config/day_slimes.tres|every": "Как часто слизни", "res://config/creatures.tres|density": "Густота друзей", "res://config/glades.tres|count": "Сколько полян", "res://config/castles.tres|many": "Сколько замков", "res://config/coal_mine.tres|count": "Сколько шахт",
	"res://config/world.tres|mob_density": "Сколько стай", "res://config/world.tres|finds_density": "Сколько находок"}
const MANY_AT := {"res://config/scrap.tres|enabled": "res://config/scrap.tres|per_km", "res://config/night_root.tres|enabled": "res://config/night_root.tres|count", "res://config/day_slimes.tres|enabled": "res://config/day_slimes.tres|every", "res://config/coal_mine.tres|enabled": "res://config/coal_mine.tres|count", "res://config/creatures.tres|enabled": "res://config/creatures.tres|density", "res://config/glades.tres|enabled": "res://config/glades.tres|count",
	"res://config/castles.tres|enabled": "res://config/castles.tres|many", "res://config/world.tres|on_packs": "res://config/world.tres|mob_density", "res://config/world.tres|on_finds": "res://config/world.tres|finds_density"}

static func search(w: Control, what: String) -> Array:
	var all := items()
	return range(all.size()).filter(func(i: int) -> bool:
		var it: Array = all[i]
		return it.size() > 1 and it[1] != "" and _own(it) and w.found(String(it[0] if it[0] != "" else w._title(it[1])) + " " + _about(w, it), what))

static func _about(w: Control, it: Array) -> String:
	if it[0] != "":
		return it[3]
	var txt: String = TELL.get(String(it[1]).trim_prefix("res://config/").get_basename(), "")
	for nm: String in ["does", "about"]:
		if txt == "" and w.val(it[1], nm) is String:
			txt = String(w.val(it[1], nm)).trim_suffix(".")
	return txt

static func fill(w: Control, rows: Control) -> void:
	var ui: Control = w.ui
	var all := items()
	var names: Array = [ALL]
	var show := []                # что на странице: весь список или один раздел
	var cur := ""
	for i in all.size():
		if all[i].size() == 1:
			cur = all[i][0]
			names.append(cur)
		if sec == "" or sec == cur:
			show.append(i)
	var own := show.map(func(i: int) -> Array: return all[i]).filter(_own)
	rows.add_child(ui._note("Сними, что не нужно, или выключи всё и добавляй по одному. Потом «Сохранить»."))
	var o: OptionButton = w._options()
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in names.size():
		o.add_item(names[i])
		if names[i] == sec:
			o.selected = i
	o.item_selected.connect(func(i: int) -> void:
		sec = "" if i == 0 else names[i]
		w.fill()
		(rows.get_parent() as ScrollContainer).scroll_vertical = 0)
	rows.add_child(o)
	var n: Label = ui._label("", 17)
	var tell := func() -> void:
		n.text = "%s %d из %d" % ["Включено" if sec == "" else "Включено в этом разделе", own.filter(func(it: Array) -> bool: return _on(w, all, it)).size(), own.size()]
	rows.add_child(n)
	var h := HBoxContainer.new()
	rows.add_child(h)
	for on: bool in [false, true]:
		var b: Button = ui._button(("Включить" if on else "Выключить") + (" всё" if sec == "" else " весь раздел"), func() -> void:
			for it: Array in own:
				w.put(it[1], it[2], on)
			w.fill())
		b.tooltip_text = "Галочки станут такими сразу, а файлы — когда нажмёшь «Сохранить». Вернуть назад: «Ещё» → «Отменить последнее сохранение»"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	for i: int in show:
		if all[i].size() == 1:
			if sec == "":
				rows.add_child(ui._label(all[i][0], 17))
		else:
			var r := row(w, all, i, tell)
			if r != null:
				rows.add_child(r)
	tell.call()

## одна строка списка: и здесь, и в поиске пульта
static func row(w: Control, all: Array, i: int, tell := Callable()) -> Control:
	var it: Array = all[i]
	if it[1] == "":
		return w.ui._note("%s. %s" % [it[0], it[3]])
	var p: Dictionary = w._prop(it[1], it[2])
	if p.is_empty():
		return null
	p = p.duplicate()
	var txt := _about(w, it)
	if it[0] == "" and w.val(it[1], "count") is int and w.val(it[1], "count") == 0:
		txt += ". Сейчас 0 штук: число на вкладке «Сколько и где»"
	if int(it[4]) < 0 and i + 1 < all.size() and _mute(w, all, i):
		txt += (". " if txt != "" else "") + "Ниже никто не отмечен"
	p["desc"] = (it[0] if it[0] != "" else w._title(it[1])) + (". " + txt if txt != "" else "")
	var r: Control = w._row(it[1], p)
	var c := r.find_children("*", "CheckBox", true, false)[0] as CheckBox
	var top: Array = all[it[4]] if int(it[4]) >= 0 else []
	c.toggled.connect(func(on: bool) -> void:
		if on and _own(top) and not w.val(top[1], top[2]):   # часть без целого не появится: отметить и его
			w.put(top[1], top[2], true)
			w.fill.call_deferred()
		if tell.is_valid():
			tell.call())
	if it[1] == LabDread.D:
		r.add_child(w._way_to(LabDread.KEY))
	if MANY_AT.has(it[1] + "|" + it[2]):
		r.add_child(w.how_many(MANY_AT[it[1] + "|" + it[2]]))
	if int(it[4]) >= 0:
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 28)
		m.modulate.a = 0.5 if _own(top) and not w.val(top[1], top[2]) else 1.0
		m.add_child(r)
		return m
	return r

# включено, а все, из кого оно состоит (файлы папки), сняты
static func _mute(w: Control, all: Array, i: int) -> bool:
	var kids := all.filter(func(x: Array) -> bool: return x.size() > 1 and int(x[4]) == i and x[0] == "")
	return not kids.is_empty() and bool(w.val(all[i][1], all[i][2])) and not kids.any(func(x: Array) -> bool: return bool(w.val(x[1], x[2])))
