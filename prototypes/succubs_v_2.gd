extends Node3D
# ВНУТРЕННИЕ МИРЫ — рогалик от первого лица + новелла с пятью суккубами. Godot 4.2+, один скрипт на пустой Node3D, F5.
# WASD ходьба | мышь обзор | ЛКМ атака (клинок отбивает снаряды) | Пробел прыжок | Shift/ПКМ рывок | E сундук | H зелье
# 1-3/колесо оружие | Esc курсор | Backspace прервать забег.  Меню: клавиши 1-9, мышь, Пробел (допечатать), Esc (назад)
# Свои спрайты (необязательно) в res://sprites/: portrait_lilith|vespera|morgana|cassandra|nisa.png, w_blade|w_wand|w_scatter.png, grunt|bat|shooter|caster|charger|boss.png

const T := 2.0
const RN := 11
const CL := 4
const STRIDE := 15
const WH := 4.0
const SAVE := "user://inner_worlds.save"
const SPR := "res://sprites/"
const MOVE_SPEED := 7.6
const DASH_SPEED := 19.0
const DASH_TIME := 0.15
const DASH_COST := 26.0
const SENS := 0.0022
const GRAV := 24.0
const JUMP := 8.8
const MAX_STAM := 100.0
const FLOORS := 3
const TIER_AT := [5, 12, 22]
const STORY_REQ := [0, 6, 14]
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const GIFTS := [["Цветок", 10], ["Сладости", 15], ["Вино", 25], ["Книга", 30], ["Украшение", 45]]
const PERKS := {
	"hp": ["Закалка", "+2 макс. HP на старте", 80], "wand": ["Посох с собой", "начинать забег с Посохом", 60],
	"gold": ["Алчность", "+25% золота", 70], "potion": ["Фляга", "+1 зелье на старте", 50],
	"mana": ["Источник", "+25 макс. маны", 60], "shield": ["Оберег", "щит на старте", 90],
	"dmg": ["Заточка", "+1 к урону", 100], "map": ["Видение", "вся карта этажа видна", 80],
	"spd": ["Лёгкая поступь", "+10% скорости", 70], "dash": ["Быстрый рывок", "рывок перезаряжается на 25% быстрее", 90]
}
const ITEMS := {
	"horn": ["Бычий рог", "+25% урона"], "coffee": ["Крепкий кофе", "+15% скорости"],
	"metronome": ["Метроном", "+25% скорострельности"], "mushroom": ["Красный гриб", "+2 макс. HP и лечение"],
	"needle": ["Игла", "снаряды пробивают +1 врага"], "rubber": ["Резиновые пули", "рикошет от стен x2"],
	"lens": ["Магнит-линза", "самонаведение снарядов"], "fire": ["Огненное сердце", "поджигает врагов"],
	"ice": ["Ледяной шип", "замедляет врагов"], "bomb": ["Пороховая бочка", "снаряды взрываются"],
	"triple": ["Тройной тубус", "+2 снаряда за выстрел"], "fang": ["Вампирский зуб", "убийства роняют сердца"],
	"orbs": ["Орбиты", "шар-спутник бьёт врагов"], "thunder": ["Громовой рывок", "рывок бьёт волной"],
	"eye": ["Золотой глаз", "15% шанс крита x3"], "giant": ["Гигантская пуля", "снаряды крупнее и сильнее"],
	"chalice": ["Чаша маны", "+40 маны и реген"], "shield": ["Щит", "блок удара, перезарядка 12с"],
	"rage": ["Берсерк", "чем меньше HP — тем больше урон"], "clover": ["Клевер", "больше золота и дропа"]
}

var GIRLS: Array[Dictionary] = [
{"id": "lilith", "n": "Лилит", "t": "Хранительница порога", "c": Color(1.0, 0.4, 0.5), "skin": Color(0.96, 0.8, 0.78), "hair": Color(0.14, 0.07, 0.17), "eye": Color(1.0, 0.35, 0.3), "dress": Color(0.7, 0.1, 0.2), "horn": Color(0.92, 0.82, 0.72), "hs": 0, "hn": 1,
 "wall": Color(0.5, 0.23, 0.22), "floor": Color(0.3, 0.15, 0.14), "light": Color(1.0, 0.62, 0.35), "bg": Color(0.08, 0.02, 0.02), "pit": Color(1.0, 0.35, 0.05), "pd": 2, "pn": "лава", "world": "Багровые залы", "boss": "Пламя Одиночества", "gift": 2, "perks": ["hp", "wand"], "eve_item": "fire",
 "greet": ["Новое лицо у моего порога. Не делай такой вид — я кусаюсь только по приглашению.", "О, ты снова. Я почти начала скучать. Почти.", "Ты задержался дольше обычного. Мне это... нравится. Не воображай лишнего.", "Подойди ближе. Рядом с тобой даже камень в моих залах кажется тёплым."],
 "talk": [
  {"q": "Скажи, зачем ты лезешь в мой дом? За трофеями? Или тебе просто нравится смотреть, как я злюсь?", "o": [["«За тобой. Трофеи — приятный бонус.»", "Какая самоуверенность... Продолжай, я ещё не решила: смеяться или бросать тебя в лаву.", 2], ["«Мне интересно, что за красивой дерзостью.»", "Осторожно. За ней обычно ничего нет. Или слишком много — угадаешь ли?", 3], ["«Из любопытства. Здесь тихо.»", "Тихо... Это слово в моём доме звучит как приговор.", 1]]},
  {"q": "Ты видел мои залы с лавой. Тебя не пугает стена, которую я построила вокруг себя?", "o": [["«Огонь тебе к лицу. А стену можно перепрыгнуть.»", "Прыгуны мне встречались. Ты, пожалуй, первый, кто приземлился.", 3], ["«Пугает. Но я здесь не из-за страха.»", "Честно. Это ценнее любого комплимента.", 3], ["«Это защита. Я понимаю.»", "Не смей понимать меня так быстро. ...Но спасибо.", 2]]},
  {"q": "Если я попрошу тебя не исчезать после следующего забега... что ты ответишь?", "o": [["«Я вернусь. Всегда.»", "Лучше бы ты не обещал. ...Но я запомню.", 2], ["«А если я попрошу тебя пойти со мной?»", "Смелый. Подумаю. Слишком давно я сижу на этом пороге.", 3], ["«Смотря как ты попросишь.»", "Вот так, значит? Ладно. Тише, ближе. Останься.", 3]]}],
 "story": ["Я стояла у порога так давно, что забыла: за ним — не пустота, а дом. Каждого, кто уходил, я провожала взглядом. Никто не возвращался.", "Я решила не привязываться. Колкость — удобная броня: пока смеёшься над гостями, они не замечают, что ты просто ждёшь. Глупо, правда?", "Ты вернулся. Снова и снова. Знаешь, в моём доме впервые погасла лава — просто потому что мне перестало быть холодно."],
 "eve": "Она гасит свечи одним движением пальцев. «Только до рассвета, — шепчет Лилит. — Потом я снова стану язвительной.» Но до рассвета ты слышишь только её смех.", "lose": "Опять упал? Не вздумай умирать у меня на пороге — полы только отмыла.", "win": "Ты дошёл до сердца моего дома и вышел обратно. Такое не забывают."},
{"id": "vespera", "n": "Веспера", "t": "Счётчица трофеев", "c": Color(1.0, 0.8, 0.3), "skin": Color(0.96, 0.86, 0.8), "hair": Color(0.95, 0.8, 0.3), "eye": Color(0.9, 0.55, 0.1), "dress": Color(0.35, 0.12, 0.5), "horn": Color(1.0, 0.85, 0.3), "hs": 2, "hn": 2,
 "wall": Color(0.5, 0.4, 0.2), "floor": Color(0.3, 0.24, 0.12), "light": Color(1.0, 0.85, 0.4), "bg": Color(0.07, 0.05, 0.02), "pit": Color(0.45, 0.05, 0.7), "pd": 2, "pn": "пустота", "world": "Золотое хранилище", "boss": "Хранитель Хранилища", "gift": 4, "perks": ["gold", "potion"], "eve_item": "clover",
 "greet": ["Каждый гость — новая монета в моём счёте. Покажешь, сколько стоишь?", "О, мой любимый должник! Нет-нет, шучу. Почти.", "Я перестала считать твои визиты. Плохой знак для бухгалтера... и хороший — для женщины.", "Все сокровища пересчитаны. Лучшее из них стоит прямо передо мной."],
 "talk": [
  {"q": "Что ценнее: золото в мешке или то, ради чего его отдают?", "o": [["«То, ради чего отдают. Например, ради тебя.»", "Ах, ты умеешь торговаться! Принято. Скидка на следующий разговор. Или не только разговор.", 3], ["«Золото. Оно хотя бы не предаёт.»", "Какой практичный! ...И какой грустный. Я знаю этот тон.", 1], ["«Смотря какая цена.»", "Правильный ответ. Запомню, что ты не разбрасываешься.", 2]]},
  {"q": "Я храню в сундуках вещи тех, кто не вернулся. Это жутко?", "o": [["«Это трогательно. Ты помнишь их.»", "Помню каждую безделушку. Иначе от них не останется вообще ничего.", 3], ["«Жутко. Но тебе идёт.»", "Ха! Жуткая и красивая — моё любимое сочетание.", 2], ["«Они хотели бы, чтобы ты отпустила.»", "Может быть. Только отпустить — это потерять ещё раз.", 2]]},
  {"q": "Если бы я отдала тебе всё золото... ты бы остался считать его со мной?", "o": [["«Золото не нужно. Мне нужна ты.»", "Вот так, без торга? ...Опасный человек. Я, кажется, обеднела.", 3], ["«Оставил бы половину, чтобы вернуться.»", "Хитрец! Пусть так. У меня есть повод ждать.", 2], ["«Давай начнём с ужина.»", "С ужина! Как мило. Накрою на двоих.", 3]]}],
 "story": ["Я собираю чужие вещи, потому что своё прошлое оставила за порогом. Говорят, у каждой вещи есть голос. Я только слушаю.", "Когда-то я хранила архив. Меня заперли с тем, что нельзя хранить: с чужой болью. Золото — единственное, что молчит.", "Знаешь, чего я боялась? Что меня тоже сложат в сундук и забудут. Спасибо, что открыл крышку."],
 "eve": "Веспера задёргивает тяжёлый полог. «Не считай минуты, — улыбается она. — Сегодня я не веду счёт.» Золотой свет гаснет, и в хранилище остаётся только тихий смех.", "lose": "Упал с моего моста? Ничего, вещей за тобой я не заберу. Пока.", "win": "Ты прошёл всё хранилище... и ничего не украл. Я впечатлена и слегка оскорблена."},
{"id": "morgana", "n": "Моргана", "t": "Голос глубины", "c": Color(0.4, 0.8, 1.0), "skin": Color(0.8, 0.9, 0.96), "hair": Color(0.1, 0.35, 0.5), "eye": Color(0.4, 0.95, 1.0), "dress": Color(0.1, 0.25, 0.5), "horn": Color(0.85, 0.95, 1.0), "hs": 4, "hn": 0,
 "wall": Color(0.2, 0.35, 0.45), "floor": Color(0.12, 0.22, 0.3), "light": Color(0.5, 0.9, 1.0), "bg": Color(0.02, 0.05, 0.08), "pit": Color(0.1, 0.5, 1.0), "pd": 1, "pn": "вода", "world": "Затопленные чертоги", "boss": "Тоска Глубины", "gift": 0, "perks": ["mana", "shield"], "eve_item": "ice",
 "greet": ["Тише. Слышишь? Это стены повторяют твои шаги. Они давно ждали нового голоса.", "Ты пришёл... и принёс запах солнца. Я почти забыла, какой он.", "Рядом с тобой вода в залах будто светлеет.", "Я перестала слушать стены. Теперь слушаю только тебя."],
 "talk": [
  {"q": "Ты слышишь воду в моём доме? Что она тебе говорит?", "o": [["«Что здесь кто-то очень давно ждёт.»", "Да... Ты первый, кто это услышал. Если не уйдёшь — услышишь и остальное.", 3], ["«Что тебе нужна компания.»", "Может быть. Но компания — это обязательства.", 1], ["«Ничего. Но мне нравится слушать тебя.»", "Мягкий ответ. Мне подходит.", 2]]},
  {"q": "Когда-то это было море. Ты бы поплыл со мной, если бы оно вернулось?", "o": [["«Куда угодно, если ты рядом.»", "Тогда я постараюсь его вернуть. Ради такого пловца.", 3], ["«Я не умею плавать. Но научусь.»", "Ха... Какое трогательное упрямство. Научу.", 3], ["«Море не вернуть. Но можно построить новое.»", "Строить... Давно не слышала этого слова от живых.", 2]]},
  {"q": "Если я попрошу не оставлять меня одну в этой глубине... ты сможешь?", "o": [["«Я не оставлю.»", "Ты говоришь так, будто это просто. ...Но я хочу тебе верить.", 3], ["«Буду приходить, пока не станет светлее.»", "Светлее... Я забыла, что бывает светлее. Приходи.", 3], ["«Одиночество не вечно, Моргана.»", "Не вечно... Скажи это ещё раз, тише.", 2]]}],
 "story": ["Раньше здесь было море, и я пела над ним. Потом пришли те, кто счёл мой голос опасным. Они затопили зал — и оставили меня внутри.", "Я пела, чтобы звать корабли домой. Корабли не возвращались, а я продолжала петь пустоте. Эта вода — мои слёзы, ставшие стенами.", "Сегодня я впервые пела без страха. Для тебя. ...Не смейся, у меня получилось."],
 "eve": "Вода в залах стихает, будто затаив дыхание. Моргана тихо поёт — только для тебя. Ты засыпаешь под этот голос, и впервые ей не одиноко.", "lose": "Тебя унесло течением... Дыши. Я подержала тебя на поверхности.", "win": "Ты прошёл все мои глубины и не утонул. Мне хочется плакать — от радости."},
{"id": "cassandra", "n": "Кассандра", "t": "Пророчица чернил", "c": Color(0.8, 0.5, 1.0), "skin": Color(0.92, 0.84, 0.94), "hair": Color(0.5, 0.25, 0.75), "eye": Color(0.95, 0.9, 0.4), "dress": Color(0.25, 0.15, 0.4), "horn": Color(0.82, 0.72, 0.96), "hs": 1, "hn": 3,
 "wall": Color(0.35, 0.25, 0.5), "floor": Color(0.2, 0.14, 0.3), "light": Color(0.85, 0.6, 1.0), "bg": Color(0.04, 0.02, 0.07), "pit": Color(0.08, 0.06, 0.3), "pd": 2, "pn": "чернила", "world": "Библиотека Бездны", "boss": "Предсказанный Конец", "gift": 3, "perks": ["dmg", "map"], "eve_item": "lens",
 "greet": ["А... ты настоящий? Я видела тебя во сне. Прости, это звучит странно.", "Я видела, что ты придёшь. Не бойся: чем всё кончится, я не знаю. Только начало.", "Рядом с тобой я перестаю видеть будущее. Это... облегчение.", "Мне больше не нужны пророчества. У меня есть ты, сегодня."],
 "talk": [
  {"q": "Если бы я знала, как ты умрёшь, ты бы хотел услышать?", "o": [["«Нет. Расскажи лучше, как я буду жить.»", "Это самый добрый ответ за долгое время.", 3], ["«Да. Чтобы избежать.»", "Избежать нельзя. Можно только прожить иначе. Я тоже учусь.", 1], ["«Расскажи, если тебе станет легче.»", "Станет. Спасибо, что спросил о моём облегчении.", 2]]},
  {"q": "Я пишу будущее в книгах, но не умею его менять. Ты не думаешь, что я бесполезна?", "o": [["«Ты хранишь надежду. Это не бесполезно.»", "Надежду... Я не считала её своей работой.", 3], ["«Я помогу тебе менять.»", "Ты правда? Ладно. Давай попробуем вдвоём.", 3], ["«Иногда достаточно просто видеть.»", "Видеть и молчать — вся моя жизнь. Но с тобой хочется говорить.", 2]]},
  {"q": "Я видела наш финал. Рассказать — или оставим сюрприз?", "o": [["«Оставим сюрприз. Узнаем вместе.»", "Хорошо. Тогда я буду учиться не знать. С тобой.", 3], ["«Расскажи. Я хочу быть готов.»", "Он хороший. Но я хочу, чтобы ты выбрал его сам.", 2], ["«Давай напишем другой.»", "Давай. Я возьму чернила. Ты — руку.", 3]]}],
 "story": ["Каждое утро я просыпаюсь с чужими смертями в памяти. Твою я видела много раз. Не пугайся: это не пророчество, а мой страх.", "Я пыталась предупреждать. Мне не верили, а потом верили слишком — и делали всё, чтобы предсказание сбылось. Я научилась молчать.", "Сегодня я не вижу ничего. Белая страница. Впервые за вечность она чиста. Напиши на ней что-нибудь вместе со мной."],
 "eve": "Кассандра закрывает книгу и впервые не смотрит в будущее. «Ничего не вижу», — шепчет она с улыбкой. Остаток ночи вы пишете историю на двоих.", "lose": "Я видела, что ты упадёшь... Прости, что не сказала.", "win": "Ты шёл по моему лабиринту книг, будто знал дорогу. Может, ты и правда знал."},
{"id": "nisa", "n": "Ниса", "t": "Хозяйка арены", "c": Color(0.35, 1.0, 0.6), "skin": Color(0.88, 0.68, 0.52), "hair": Color(0.2, 0.8, 0.55), "eye": Color(0.4, 1.0, 0.5), "dress": Color(0.1, 0.5, 0.35), "horn": Color(1.0, 0.95, 0.7), "hs": 3, "hn": 4,
 "wall": Color(0.25, 0.42, 0.3), "floor": Color(0.15, 0.25, 0.17), "light": Color(0.7, 1.0, 0.5), "bg": Color(0.03, 0.07, 0.03), "pit": Color(0.5, 1.0, 0.1), "pd": 2, "pn": "кислота", "world": "Арена шипов", "boss": "Чемпион Арены", "gift": 1, "perks": ["spd", "dash"], "eve_item": "rage",
 "greet": ["Новичок! Я Ниса. Арена не любит скучных — так что не будь скучным.", "Ха, выжил! Ставки на тебя растут.", "Знаешь, я начала приберегать лучшие места на трибуне — для тебя.", "Слушай, я больше не хочу выходить на арену без тебя. Ни как боец, ни как..."],
 "talk": [
  {"q": "Спарринг или разговор? Выбирай, я мастерица и во втором!", "o": [["«Разговор. Но спарринг потом.»", "Договорились! Я выиграю — ты угощаешь.", 2], ["«Спарринг! Но только взглядами.»", "Ха-ха! Тогда я уже выиграла.", 3], ["«Что угодно, если ты улыбаешься.»", "Ну всё, теперь мне придётся улыбаться постоянно.", 3]]},
  {"q": "Когда меня впервые выбросили на арену, я поняла: если смеяться, страх уходит. Ты смеёшься над страхом?", "o": [["«Научи меня.»", "Правило первое: смотри в глаза. Правило второе: не моргай. Начинаем!", 3], ["«Иногда. Когда ты рядом.»", "Какой ты милый... Лови комплимент обратно!", 3], ["«Нет. Но я стараюсь.»", "Стараться — уже половина победы.", 2]]},
  {"q": "Если я уйду с арены насовсем... пойдёшь со мной?", "o": [["«Куда скажешь.»", "Тогда держись! Обойдём все миры.", 3], ["«Если не будешь драться со мной по утрам.»", "Не обещаю! Но по вечерам — пожалуйста.", 3], ["«А арена без тебя?»", "Арена переживёт. А вот я без тебя — не знаю.", 2]]}],
 "story": ["Меня привели на арену девчонкой. Я побеждала не потому, что хотела победы, а потому что боялась проиграть.", "Зрители любили, когда я смеюсь после боя. Я смеялась, чтобы не плакать. Потом разучилась и то, и другое.", "Сегодня я смеюсь по-настоящему. Потому что ты рядом. Это самый честный смех за всю арену."],
 "eve": "Ниса запрыгивает на край арены и хлопает по камню рядом. «Сегодня без боёв!» Вы смотрите на звёзды в проломе потолка, и её смех постепенно переходит в шёпот.", "lose": "Эй, не раскисай! Падения — тоже часть шоу. Вставай!", "win": "Чемпион! Зал встаёт! ...И я тоже. Правда."}
]

var W: Dictionary = {
	"blade": {"n": "Клинок", "t": 0, "mana": 0.0, "cd": 0.3, "rng": 3.6, "dmg": 4.0, "push": 11.0, "c": Color(0.92, 0.96, 1.0)},
	"wand": {"n": "Посох", "t": 1, "mana": 8.0, "cd": 0.26, "spd": 36.0, "dmg": 3.0, "pel": 1, "spr": 0.0, "c": Color(0.35, 0.88, 1.0)},
	"scatter": {"n": "Веер", "t": 1, "mana": 18.0, "cd": 0.62, "spd": 27.0, "dmg": 2.0, "pel": 5, "spr": 28.0, "c": Color(1.0, 0.72, 0.25)}
}
const WORDER := ["blade", "wand", "scatter"]

var scr := "title"
var sv: Dictionary = {}
var gi := 0
var menu: Array[String] = []
var menu_ids: Array[String] = []
var rects: Array[Rect2] = []
var dlg := ""
var dchars := 0.0
var vn_lines: Array = []
var vn_i := 0
var vn_after: Callable
var pend_k := 0
var portraits: Array[Texture2D] = []
var tcache: Dictionary = {}
var umat: Dictionary = {}
var pmat: Dictionary = {}

var player: CharacterBody3D
var head: Node3D
var cam: Camera3D
var vm: Sprite3D
var vm_id := ""
var vm_kick := 0.0
var env: Environment
var world: Node3D
var overlay: Control
var plight: OmniLight3D
var proj_mesh: SphereMesh
var fx_mesh: BoxMesh

var floor_n := 1
var score := 0
var kills := 0
var run_gold := 0
var hp := 10
var mana := 80.0
var stam := 100.0
var potions := 1
var shield := 0
var shield_t := 0.0
var S: Dictionary = {}
var items: Array[String] = []
var choices: Array[String] = []
var owned: Array[String] = ["blade"]
var wi := 0
var rooms: Dictionary = {}
var grid: Dictionary = {}
var cur_room := Vector2i.ZERO
var last_safe := Vector3.ZERO
var safe_t := 0.0
var boss_up := false
var boss_dead := false
var near_chest := false
var portal: Sprite3D
var enemies: Array[Dictionary] = []
var projs: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var traps: Array[Dictionary] = []
var chests: Array[Dictionary] = []
var fx: Array[Dictionary] = []
var torches: Array[OmniLight3D] = []
var orb_nodes: Array[Sprite3D] = []
var dash_t := 0.0
var dash_cd := 0.0
var atk_cd := 0.0
var iframes := 0.0
var push := Vector3.ZERO
var shake := 0.0
var hurt := 0.0
var flash := 0.0
var ban_t := 0.0
var ban_s := ""
var orb_a := 0.0
var pops := 0
var _t := 0.0

# ───────────────────────── СТАРТ, СОХРАНЕНИЕ ─────────────────────────

func _ready() -> void:
	randomize()
	_load()
	for g in GIRLS:
		portraits.append(_make_portrait(g))
	_init_3d()
	var layer := CanvasLayer.new()
	add_child(layer)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.draw.connect(_draw_overlay)
	layer.add_child(overlay)
	_go_title()

func _default_save() -> Dictionary:
	return {"gold": 40, "day": 1, "aff": [0, 0, 0, 0, 0], "tdone": [0, 0, 0, 0, 0], "tday": [0, 0, 0, 0, 0], "gday": [0, 0, 0, 0, 0],
		"eday": [0, 0, 0, 0, 0], "wins": [0, 0, 0, 0, 0], "story": [0, 0, 0, 0, 0], "perks": {}, "eve": "", "best": 0, "epi": false}

func _load() -> void:
	sv = _default_save()
	if FileAccess.file_exists(SAVE):
		var f := FileAccess.open(SAVE, FileAccess.READ)
		if f:
			var d: Variant = f.get_var()
			if d is Dictionary:
				for k in (d as Dictionary).keys():
					sv[k] = (d as Dictionary)[k]

func _save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_var(sv)

func _g(key: String, i: int) -> int:
	var a: Array = sv[key]
	return int(a[i])

func _s(key: String, i: int, v: int) -> void:
	var a: Array = sv[key]
	a[i] = v

func _tier(i: int) -> int:
	var t := 0
	for th in TIER_AT:
		if _g("aff", i) >= int(th):
			t += 1
	return t

func _affadd(i: int, n: int) -> String:
	var t0 := _tier(i)
	_s("aff", i, clampi(_g("aff", i) + n, 0, 60))
	return "[+%d близости]%s" % [n, " · НОВЫЙ УРОВЕНЬ БЛИЗОСТИ!" if _tier(i) > t0 else ""]

func _next_topic(i: int) -> int:
	for k in 3:
		if k <= _tier(i) and (_g("tdone", i) & (1 << k)) == 0:
			return k
	return -1

func _talk_ready(i: int) -> bool:
	return _g("tday", i) != int(sv["day"]) and _next_topic(i) >= 0

# ───────────────────────── ПИКСЕЛЬ-АРТ ─────────────────────────

func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
		img.set_pixel(x, y, c)

func _rect(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			_px(img, x, y, c)

func _ell(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
		for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
			var dx := (float(x) - cx) / rx
			var dy := (float(y) - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_px(img, x, y, c)

func _ln(img: Image, x0: float, y0: float, x1: float, y1: float, c: Color, th: int = 1) -> void:
	var n := int(maxf(absf(x1 - x0), absf(y1 - y0))) + 1
	for i in range(n + 1):
		var t := float(i) / float(n)
		var px := int(round(lerpf(x0, x1, t)))
		var py := int(round(lerpf(y0, y1, t)))
		_rect(img, px, py, px + th - 1, py + th - 1, c)

func _outline(img: Image, shade: bool) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var o := Image.create(w, h, false, Image.FORMAT_RGBA8)
	o.fill(Color(0, 0, 0, 0))
	var ol := Color(0.1, 0.04, 0.14)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				if shade and x >= w * 5 / 8 and y > h / 3:
					c = c.darkened(0.1)
				o.set_pixel(x, y, c)
			else:
				for d in DIRS:
					var nx := x + d.x
					var ny := y + d.y
					if nx >= 0 and nx < w and ny >= 0 and ny < h and img.get_pixel(nx, ny).a > 0.5:
						o.set_pixel(x, y, ol)
						break
	return o

func _make_portrait(g: Dictionary) -> Texture2D:
	var path := SPR + "portrait_" + str(g["id"]) + ".png"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var skin: Color = g["skin"]
	var hair: Color = g["hair"]
	var dress: Color = g["dress"]
	var eye: Color = g["eye"]
	var horn: Color = g["horn"]
	var hs: int = g["hs"]
	var hn: int = g["hn"]
	match hs:
		0:
			_ell(img, 16, 14, 11, 12, hair)
			_rect(img, 5, 14, 26, 31, hair)
		1:
			_ell(img, 16, 14, 10, 11, hair)
			_rect(img, 6, 14, 25, 22, hair)
		2:
			_ell(img, 16, 13, 10, 11, hair)
			_ell(img, 5, 19, 4, 9, hair)
			_ell(img, 27, 19, 4, 9, hair)
		3:
			_ell(img, 16, 13, 11, 11, hair)
			for i in 5:
				_ln(img, 6 + i * 5, 10, 6 + i * 5, [4, 1, 0, 1, 4][i], hair, 3)
		_:
			_ell(img, 16, 14, 12, 13, hair)
			_ell(img, 5, 24, 4, 6, hair)
			_ell(img, 27, 24, 4, 6, hair)
	_rect(img, 7, 27, 25, 31, dress)
	_ell(img, 16, 29, 10, 5, dress)
	_rect(img, 14, 21, 17, 27, skin.darkened(0.12))
	_ell(img, 16, 27, 4, 2.5, skin)
	_ell(img, 16, 15, 7, 8, skin)
	var segs: Array = []
	match hn:
		0: segs = [[10, 6, 8, 2, 2]]
		1: segs = [[10, 7, 6, 4, 2], [6, 4, 4, 8, 2], [4, 8, 6, 10, 1]]
		2: segs = [[11, 6, 9, 1, 2]]
		3: segs = [[9, 8, 4, 0, 2]]
		_: segs = [[10, 5, 8, 1, 2]]
	for sg in segs:
		_ln(img, sg[0], sg[1], sg[2], sg[3], horn, sg[4])
		_ln(img, 31 - sg[0], sg[1], 31 - sg[2], sg[3], horn, sg[4])
	if hn == 4:
		_ln(img, 16, 4, 16, 0, horn, 2)
	_ell(img, 16, 8, 8, 4, hair)
	_ell(img, 16, 11, 5, 2, skin)
	if hs == 0 or hs >= 4:
		_rect(img, 8, 11, 9, 23, hair)
		_rect(img, 22, 11, 23, 23, hair)
	for ex in [11, 18]:
		_rect(img, ex, 14, ex + 2, 16, Color.WHITE)
		_rect(img, ex + 1, 14, ex + 2, 16, eye)
		_px(img, ex + 1, 15, Color(0.1, 0.05, 0.1))
		_rect(img, ex - 1, 13, ex + 3, 13, Color(0.12, 0.05, 0.12))
	_px(img, 16, 17, skin.darkened(0.15))
	_rect(img, 15, 20, 17, 20, Color(0.82, 0.2, 0.32))
	_px(img, 14, 19, Color(0.82, 0.2, 0.32))
	_px(img, 18, 19, Color(0.82, 0.2, 0.32))
	_px(img, 10, 18, skin.lerp(Color(1, 0.4, 0.5), 0.5))
	_px(img, 22, 18, skin.lerp(Color(1, 0.4, 0.5), 0.5))
	return ImageTexture.create_from_image(_outline(img, true))

func _wtex(id: String) -> Texture2D:
	var path := SPR + "w_" + id + ".png"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	if tcache.has("w" + id):
		return tcache["w" + id]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var gold := Color(0.95, 0.75, 0.25)
	var wood := Color(0.45, 0.28, 0.15)
	match id:
		"blade":
			_ln(img, 26, 5, 10, 21, Color(0.78, 0.84, 0.95), 3)
			_ln(img, 27, 5, 11, 21, Color.WHITE, 1)
			_ln(img, 5, 18, 13, 26, gold, 2)
			_ln(img, 9, 22, 3, 28, wood, 2)
			_ell(img, 2, 29, 2, 2, gold)
		"wand":
			_ln(img, 6, 29, 21, 11, wood, 2)
			_ell(img, 23, 8, 4.5, 4.5, Color(0.35, 0.88, 1.0))
			_ell(img, 22, 7, 1.5, 1.5, Color.WHITE)
			_ln(img, 18, 14, 25, 13, gold, 1)
		_:
			_rect(img, 14, 24, 18, 31, wood)
			_ln(img, 16, 24, 5, 8, Color(1.0, 0.72, 0.25), 3)
			_ln(img, 16, 24, 16, 3, Color(1.0, 0.85, 0.4), 3)
			_ln(img, 16, 24, 27, 8, Color(1.0, 0.72, 0.25), 3)
			_ell(img, 16, 23, 3, 2, gold)
	var tx := ImageTexture.create_from_image(_outline(img, false))
	tcache["w" + id] = tx
	return tx

func _etex(kind: String, col: Color) -> Texture2D:
	var path := SPR + kind + ".png"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var key := kind + col.to_html()
	if tcache.has(key):
		return tcache[key]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 16:
		for x in 16:
			var dx := (float(x) - 7.5) / 7.5
			var dy := (float(y) - 8.0) / 7.5
			var ins := false
			match kind:
				"bat": ins = dx * dx * 5.0 + dy * dy < 0.9 or (absf(dy + 0.15) < 0.4 * absf(dx) and absf(dx) < 1.0)
				"charger": ins = (absf(dx) < 0.85 and absf(dy) < 0.8) or (y < 4 and (x < 4 or x > 11))
				"shooter": ins = dx * dx * 1.5 + dy * dy < 1.0
				"caster": ins = absf(dx) + absf(dy) < 1.0
				"boss": ins = absf(dx) < 0.95 and absf(dy) < 0.95
				_: ins = dx * dx + dy * dy < 1.0
			if not ins:
				continue
			var c := col if dx * dx + dy * dy < 0.65 else col.darkened(0.4)
			if (x == 4 or x == 5 or x == 10 or x == 11) and (y == 5 or y == 6):
				c = Color.WHITE
			if (x == 5 or x == 10) and y == 6:
				c = Color(0.05, 0.0, 0.1)
			if kind == "grunt" and y == 11 and x > 5 and x < 10:
				c = Color(0.2, 0.0, 0.0)
			img.set_pixel(x, y, c)
	var tx := ImageTexture.create_from_image(img)
	tcache[key] = tx
	return tx

func _shape_tex(shape: String) -> Texture2D:
	if tcache.has(shape):
		return tcache[shape]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 16:
		for x in 16:
			var nx := (float(x) - 7.5) / 6.5
			var ny := -(float(y) - 8.0) / 6.5
			var ins := false
			match shape:
				"heart":
					var yy := ny + 0.2
					ins = pow(nx * nx + yy * yy - 1.0, 3.0) - nx * nx * pow(yy, 3.0) <= 0.0
				"gem": ins = absf(nx) + absf(ny) < 1.0
				"potion": ins = (nx * nx + (ny + 0.3) * (ny + 0.3) < 0.7) or (absf(nx) < 0.3 and ny > 0.2 and ny < 0.95)
				_: ins = nx * nx + ny * ny < 1.0
			if ins:
				var sh := clampf(1.1 - (nx * nx + ny * ny) * 0.5, 0.6, 1.1)
				img.set_pixel(x, y, Color(sh, sh, sh, 1.0))
	var tx := ImageTexture.create_from_image(img)
	tcache[shape] = tx
	return tx

func _umat(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not umat.has(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		umat[k] = m
	return umat[k]

func _pmat(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not pmat.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 2.5
		pmat[k] = m
	return pmat[k]

func _icol(id: String) -> Color:
	return Color.from_hsv(float(absi(hash(id)) % 360) / 360.0, 0.65, 1.0)

# ───────────────────────── 3D-СЦЕНА ─────────────────────────

func _init_3d() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.27, 0.36)
	env.fog_enabled = true
	env.fog_density = 0.02
	env.glow_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	world = Node3D.new()
	add_child(world)
	player = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.5
	cs.shape = cap
	player.add_child(cs)
	head = Node3D.new()
	head.position = Vector3(0, 0.65, 0)
	player.add_child(head)
	cam = Camera3D.new()
	cam.fov = 86.0
	cam.far = 160.0
	head.add_child(cam)
	plight = OmniLight3D.new()
	plight.position = Vector3(0, 0.9, 0)
	plight.omni_range = 11.0
	plight.light_energy = 0.9
	player.add_child(plight)
	vm = Sprite3D.new()
	vm.pixel_size = 0.02
	vm.no_depth_test = true
	vm.render_priority = 5
	vm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	cam.add_child(vm)
	add_child(player)
	fx_mesh = BoxMesh.new()
	fx_mesh.size = Vector3(0.14, 0.14, 0.14)
	proj_mesh = SphereMesh.new()
	proj_mesh.radius = 0.2
	proj_mesh.height = 0.4

func _box(c: Vector3, sz: Vector3, col: Color, collide: bool = true, glow: float = 0.0) -> Node3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = glow
	m.material_override = mat
	if not collide:
		m.position = c
		world.add_child(m)
		return m
	var b := StaticBody3D.new()
	b.position = c
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	b.add_child(cs)
	b.add_child(m)
	world.add_child(b)
	return b

# ───────────────────────── МЕНЮ И НОВЕЛЛА ─────────────────────────

func _set_scr(s: String) -> void:
	scr = s
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if s == "play" else Input.MOUSE_MODE_VISIBLE

func _set_menu(labels: Array, ids: Array) -> void:
	menu.clear()
	menu_ids.clear()
	for l in labels:
		menu.append(str(l))
	for i in ids:
		menu_ids.append(str(i))

func _go_title() -> void:
	_set_scr("title")
	dlg = ""
	_set_menu(["Играть", "Как играть", "Сбросить сохранение", "Выход"], ["play", "help", "reset", "quit"])

func _go_hub() -> void:
	_set_scr("hub")
	dlg = ""
	var labels: Array = []
	var ids: Array = []
	for i in 5:
		labels.append(str(GIRLS[i]["n"]))
		ids.append(str(i))
	var done := 0
	for i in 5:
		done += _g("story", i)
	if done >= 15:
		labels.append("Эпилог")
		ids.append("epi")
	labels.append("К титулу")
	ids.append("back")
	_set_menu(labels, ids)

func _vn(lines: Array, after: Callable) -> void:
	vn_lines = lines
	vn_i = 0
	vn_after = after
	_set_scr("vn")
	_vn_show()

func _vn_show() -> void:
	dlg = str(vn_lines[vn_i])
	dchars = 0.0
	_set_menu(["Далее" if vn_i < vn_lines.size() - 1 else "Продолжить"], ["n"])

func _girl_menu() -> void:
	var g := GIRLS[gi]
	_set_scr("girl")
	var gr: Array = g["greet"]
	dlg = str(gr[_tier(gi)])
	dchars = 0.0
	var labels: Array = ["Поговорить" + (" (новое)" if _talk_ready(gi) else ""), "Подарить подарок", "Лавка"]
	var ids: Array = ["talk", "gift", "shop"]
	if _tier(gi) >= 3 and _g("eday", gi) != int(sv["day"]):
		labels.append("Провести вечер вместе")
		ids.append("eve")
	labels.append("Войти в её внутренний мир")
	ids.append("enter")
	labels.append("К остальным")
	ids.append("back")
	_set_menu(labels, ids)

func _gift_menu(text: String) -> void:
	_set_scr("gift")
	dlg = text
	dchars = 0.0
	var labels: Array = []
	var ids: Array = []
	for i in GIFTS.size():
		labels.append("%s — %d зол." % [GIFTS[i][0], GIFTS[i][1]])
		ids.append(str(i))
	labels.append("Назад")
	ids.append("back")
	_set_menu(labels, ids)

func _shop_menu(text: String) -> void:
	_set_scr("shop")
	dlg = text
	dchars = 0.0
	var g := GIRLS[gi]
	var pk: Dictionary = sv["perks"]
	var labels: Array = []
	var ids: Array = []
	var pl: Array = g["perks"]
	for k in 2:
		var id := str(pl[k])
		var p: Array = PERKS[id]
		if pk.has(id):
			labels.append("%s — куплено" % p[0])
		elif k == 1 and _tier(gi) < 2:
			labels.append("%s — откроется на 2 уровне близости" % p[0])
		else:
			labels.append("%s: %s — %d зол." % [p[0], p[1], p[2]])
		ids.append(str(k))
	labels.append("Назад")
	ids.append("back")
	_set_menu(labels, ids)

func _pick(i: int) -> void:
	if i < 0 or i >= menu.size():
		return
	var id := menu_ids[i]
	var g := GIRLS[gi]
	match scr:
		"title":
			match id:
				"play": _go_hub()
				"help":
					_set_scr("help")
					_set_menu(["Назад"], ["back"])
				"reset":
					_set_scr("reset")
					dlg = "Удалить весь прогресс: отношения, золото, улучшения?"
					_set_menu(["Да, всё удалить", "Нет, оставить"], ["yes", "no"])
				"quit": get_tree().quit()
		"help": _go_title()
		"reset":
			if id == "yes":
				sv = _default_save()
				_save()
			_go_title()
		"hub":
			match id:
				"back": _go_title()
				"epi":
					_vn(["Пять дверей открыты. Лилит, Веспера, Моргана, Кассандра и Ниса рассказали тебе то, что не говорили никому.", "В доме, где столетиями горели только лава, чернила и холодная вода, зажёгся тёплый свет — в каждом окне.", "Говорят, у порога теперь всегда стоят пять пар глаз. Они ждут тебя. Не как гостя — как своего."], _go_hub)
				_:
					gi = int(id)
					_girl_menu()
		"girl":
			match id:
				"back": _go_hub()
				"talk": _do_talk()
				"gift": _gift_menu(_gift_intro())
				"shop": _shop_menu("«Монеты не пахнут, но для тебя я поищу скидку.»" if gi == 1 else "Здесь можно купить то, что поможет в моём мире. Всё на постоянной основе.")
				"eve": _do_evening()
				"enter": _new_run(gi)
		"talk":
			var tp: Dictionary = (g["talk"] as Array)[pend_k]
			var o: Array = (tp["o"] as Array)[int(id)]
			var tx := _affadd(gi, int(o[2]))
			_s("tdone", gi, _g("tdone", gi) | (1 << pend_k))
			_s("tday", gi, int(sv["day"]))
			_save()
			_vn([str(o[1]) + "\n" + tx], _girl_menu)
		"gift":
			if id == "back":
				_girl_menu()
			else:
				_do_gift(int(id))
		"shop":
			if id == "back":
				_girl_menu()
			else:
				_do_buy(int(id))
		"vn":
			vn_i += 1
			if vn_i >= vn_lines.size():
				vn_after.call()
			else:
				_vn_show()
		"pick":
			_apply_item(choices[int(id)])
			floor_n += 1
			_gen_floor()
			_set_scr("play")
			_say("%s · этаж %d/%d" % [g["world"], floor_n, FLOORS], 3.0)

func _back() -> void:
	match scr:
		"hub", "help", "reset": _go_title()
		"girl": _go_hub()
		"talk", "gift", "shop": _girl_menu()

func _gift_intro() -> String:
	if _g("gday", gi) == int(sv["day"]):
		return "Сегодня ты уже дарил мне подарок. Один в день — иначе я решу, что меня подкупают."
	return "Подарок? Мне? Что ты принёс? (Один подарок в день. Любимое приносит больше близости.)"

func _do_talk() -> void:
	var day := int(sv["day"])
	if _g("tday", gi) == day:
		_vn(["Мы уже говорили сегодня. Приходи после следующего забега — или подари что-нибудь."], _girl_menu)
		return
	var k := _next_topic(gi)
	if k < 0:
		_s("tday", gi, day)
		var tx := _affadd(gi, 1)
		_save()
		_vn(["Новых тем у нас пока нет, и мы просто болтали о мелочах — тихо, у огня.\n" + tx + "\n(Новые темы откроются с ростом близости.)"], _girl_menu)
		return
	pend_k = k
	var g := GIRLS[gi]
	var tp: Dictionary = (g["talk"] as Array)[k]
	_set_scr("talk")
	dlg = str(tp["q"])
	dchars = 0.0
	var labels: Array = []
	for o in (tp["o"] as Array):
		labels.append(str((o as Array)[0]))
	_set_menu(labels, ["0", "1", "2"])

func _do_gift(idx: int) -> void:
	if _g("gday", gi) == int(sv["day"]):
		_gift_menu("Один подарок в день, помнишь? Приходи после следующего забега.")
		return
	var cost := int((GIFTS[idx] as Array)[1])
	if int(sv["gold"]) < cost:
		_gift_menu("Золота не хватает. Ничего страшного — иногда достаточно просто прийти.")
		return
	sv["gold"] = int(sv["gold"]) - cost
	_s("gday", gi, int(sv["day"]))
	var liked: bool = idx == int(GIRLS[gi]["gift"])
	var tx := _affadd(gi, 4 if liked else 1)
	_save()
	var txt := "Ты запомнил, что я люблю?.. Это именно то, чего мне хотелось. Спасибо." if liked else "Мило. Спасибо за внимание — правда."
	_vn([txt + "\n" + tx], _girl_menu)

func _do_buy(k: int) -> void:
	var pl: Array = GIRLS[gi]["perks"]
	var id := str(pl[k])
	var p: Array = PERKS[id]
	var pk: Dictionary = sv["perks"]
	if pk.has(id):
		_shop_menu("Это у тебя уже есть.")
	elif k == 1 and _tier(gi) < 2:
		_shop_menu("Это я продаю только тем, кого узнала лучше. Приходи, когда мы сблизимся.")
	elif int(sv["gold"]) < int(p[2]):
		_shop_menu("Не хватает золота. Заработай в моём мире — и возвращайся.")
	else:
		sv["gold"] = int(sv["gold"]) - int(p[2])
		pk[id] = true
		_save()
		_shop_menu("Договорились. «%s» теперь твоё: %s." % [p[0], p[1]])

func _do_evening() -> void:
	var g := GIRLS[gi]
	_s("eday", gi, int(sv["day"]))
	var tx := _affadd(gi, 2)
	var iid := str(g["eve_item"])
	sv["eve"] = iid
	_save()
	_vn([str(g["eve"]), "Утром ты чувствуешь прилив сил. Следующий забег начнётся с предметом «%s» (%s).\n%s" % [ITEMS[iid][0], ITEMS[iid][1], tx]], _girl_menu)

func _menu_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k := int(ev.keycode)
		if k >= KEY_1 and k <= KEY_9:
			_pick(k - KEY_1)
		elif k == KEY_SPACE or k == KEY_ENTER or k == KEY_KP_ENTER:
			if dchars < float(dlg.length()):
				dchars = float(dlg.length())
			elif menu.size() == 1:
				_pick(0)
		elif k == KEY_ESCAPE:
			_back()
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		for i in rects.size():
			if rects[i].has_point(ev.position):
				_pick(i)
				return
		if dchars < float(dlg.length()):
			dchars = float(dlg.length())

# ───────────────────────── ЗАБЕГ ─────────────────────────

func _say(t: String, d: float = 2.5) -> void:
	ban_s = t
	ban_t = d

func _new_run(g: int) -> void:
	gi = g
	floor_n = 1
	score = 0
	kills = 0
	run_gold = 0
	potions = 1
	shield = 0
	wi = 0
	owned = ["blade"]
	items.clear()
	S = {"dmg": 1.0, "rate": 1.0, "spd": 1.0, "big": 1.0, "pierce": 0, "bounce": 0, "homing": 0.0, "burn": false, "chill": false,
		"bomb": false, "pel": 0, "crit": 0.0, "steal": 0.0, "orbs": 0, "nova": false, "rage": false, "luck": 0.0, "regen": 1.0,
		"bonus": 0, "maxhp": 10, "maxmana": 80.0, "shmax": 0, "dcd": 1.0, "goldm": 1.0, "map": false}
	var pk: Dictionary = sv["perks"]
	if pk.has("hp"): S.maxhp += 2
	if pk.has("wand"): owned.append("wand")
	if pk.has("gold"): S.goldm = 1.25
	if pk.has("potion"): potions += 1
	if pk.has("mana"): S.maxmana += 25.0
	if pk.has("shield"): S.shmax = 1
	if pk.has("dmg"): S.bonus += 1
	if pk.has("map"): S.map = true
	if pk.has("spd"): S.spd += 0.1
	if pk.has("dash"): S.dcd = 0.75
	hp = int(S.maxhp)
	mana = float(S.maxmana)
	stam = MAX_STAM
	shield = int(S.shmax)
	if str(sv["eve"]) != "":
		_apply_item(str(sv["eve"]))
		sv["eve"] = ""
	_gen_floor()
	_set_scr("play")
	_say("%s · этаж 1/%d" % [GIRLS[gi]["world"], FLOORS], 3.5)

func _end_run(won: bool) -> void:
	if scr != "play":
		return
	var g := GIRLS[gi]
	var stats := "Этаж %d/%d · убито %d · золото +%d · счёт %d" % [floor_n, FLOORS, kills, run_gold, score]
	sv["day"] = int(sv["day"]) + 1
	var tx := _affadd(gi, 4 if won else 1)
	sv["best"] = maxi(int(sv["best"]), score)
	var lines: Array = []
	if won:
		_s("wins", gi, _g("wins", gi) + 1)
		lines.append("[ПОБЕДА] " + stats + "\n" + str(g["win"]) + "\n" + tx)
		var st := _g("story", gi)
		if st < 3 and _g("aff", gi) >= int(STORY_REQ[st]):
			_s("story", gi, st + 1)
			lines.append("Её внутренний мир — глава %d из 3:\n" % (st + 1) + str((g["story"] as Array)[st]))
		elif st < 3:
			lines.append("Она задерживает на тебе взгляд, но молчит. «Моя история ещё не для тебя. Узнай меня лучше — и возвращайся».")
	else:
		lines.append("[ЗАБЕГ ОКОНЧЕН] " + stats + "\n" + str(g["lose"]) + "\n" + tx)
	_save()
	_clear_world()
	_vn(lines, _girl_menu)

func _apply_item(id: String) -> void:
	items.append(id)
	match id:
		"horn": S.dmg += 0.25
		"coffee": S.spd += 0.15
		"metronome": S.rate += 0.25
		"mushroom":
			S.maxhp += 2
			hp = mini(int(S.maxhp), hp + 2)
		"needle": S.pierce += 1
		"rubber": S.bounce += 2
		"lens": S.homing += 4.0
		"fire": S.burn = true
		"ice": S.chill = true
		"bomb": S.bomb = true
		"triple": S.pel += 2
		"fang": S.steal += 0.12
		"orbs": S.orbs += 1
		"thunder": S.nova = true
		"eye": S.crit += 0.15
		"giant":
			S.big += 0.6
			S.dmg += 0.1
		"chalice":
			S.maxmana += 40.0
			mana += 40.0
			S.regen += 0.25
		"shield":
			S.shmax += 1
			shield = int(S.shmax)
		"rage": S.rage = true
		"clover":
			S.luck += 0.1
			S.goldm += 0.15

func _roll_item() -> String:
	var pool: Array[String] = []
	for id: String in ITEMS.keys():
		if not items.has(id) and not choices.has(id):
			pool.append(id)
	if pool.is_empty():
		return ""
	return pool[randi() % pool.size()]

# ───────────────────────── ГЕНЕРАЦИЯ ЭТАЖА ─────────────────────────

func _new_room(t: String) -> Dictionary:
	return {"type": t, "cleared": t == "start" or t == "treasure", "visited": t == "start", "spawned": false, "seed": randi(), "bt": [], "bar": []}

func _room_center(co: Vector2i) -> Vector3:
	return Vector3((float(co.x * STRIDE) + float(RN) * 0.5) * T, 0.0, (float(co.y * STRIDE) + float(RN) * 0.5) * T)

func _tile_pos(tx: int, ty: int) -> Vector3:
	return Vector3((float(tx) + 0.5) * T, 1.0, (float(ty) + 0.5) * T)

func _tile_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / T), floori(p.z / T))

func _code_at(p: Vector3) -> int:
	return int(grid.get(_tile_of(p), 3))

func _gen_floor() -> void:
	rooms.clear()
	grid.clear()
	choices.clear()
	var count := mini(5 + floor_n + randi() % 2, 9)
	var coords: Array[Vector2i] = [Vector2i.ZERO]
	rooms[Vector2i.ZERO] = _new_room("start")
	var guard := 0
	while coords.size() < count and guard < 900:
		guard += 1
		var base: Vector2i = coords[randi() % coords.size()]
		var n: Vector2i = base + DIRS[randi() % 4]
		if rooms.has(n):
			continue
		var nb := 0
		for d in DIRS:
			if rooms.has(n + d):
				nb += 1
		if nb > 1 and randf() < 0.8:
			continue
		rooms[n] = _new_room("fight")
		coords.append(n)
	var dist: Dictionary = {Vector2i.ZERO: 0}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in DIRS:
			var n2: Vector2i = c + d
			if rooms.has(n2) and not dist.has(n2):
				dist[n2] = int(dist[c]) + 1
				queue.append(n2)
	var ends: Array[Vector2i] = []
	for co in coords:
		if co == Vector2i.ZERO:
			continue
		var cnt := 0
		for d in DIRS:
			if rooms.has(co + d):
				cnt += 1
		if cnt == 1:
			ends.append(co)
	var boss_c := Vector2i.ZERO
	var bd := -1
	for co in (ends if not ends.is_empty() else coords):
		if co != Vector2i.ZERO and int(dist[co]) > bd:
			bd = int(dist[co])
			boss_c = co
	var br: Dictionary = rooms[boss_c]
	br["type"] = "boss"
	var tre: Array[Vector2i] = []
	for co in coords:
		if co != boss_c and co != Vector2i.ZERO and (ends.has(co) or tre.is_empty()):
			tre.append(co)
	var tc: Vector2i = tre[randi() % tre.size()]
	var tr: Dictionary = rooms[tc]
	tr["type"] = "treasure"
	tr["cleared"] = true
	for co in coords:
		_carve_room(co, rooms[co])
	for co in coords:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			if rooms.has(co + d):
				_carve_corr(co, d)
	var add: Array[Vector2i] = []
	for p: Vector2i in grid.keys():
		if int(grid[p]) == 3:
			continue
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var q := p + Vector2i(dx, dy)
				if not grid.has(q):
					add.append(q)
	for q in add:
		grid[q] = 3
	_clear_world()
	_build_geo()
	_populate()
	player.global_position = _room_center(Vector2i.ZERO) + Vector3(0, 1.0, 0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	last_safe = player.global_position
	cur_room = Vector2i.ZERO
	boss_up = false
	boss_dead = false
	push = Vector3.ZERO
	dash_t = 0.0
	atk_cd = 0.0

func _carve_room(co: Vector2i, r: Dictionary) -> void:
	var ox := co.x * STRIDE
	var oy := co.y * STRIDE
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r["seed"])
	for lx in RN:
		for ly in RN:
			grid[Vector2i(ox + lx, oy + ly)] = 1
	var rt: String = r["type"]
	var tpl := rng.randi() % 6
	if rt == "start" or rt == "treasure":
		tpl = 0
	elif rt == "boss":
		tpl = 3
	match tpl:
		0:
			for p in [Vector2i(2, 2), Vector2i(8, 2), Vector2i(2, 8), Vector2i(8, 8)]:
				grid[Vector2i(ox + p.x, oy + p.y)] = 3
		1:
			for lx in range(3, 8):
				for ly in range(3, 8):
					grid[Vector2i(ox + lx, oy + ly)] = 5
		2:
			for p in [Vector2i(1, 1), Vector2i(8, 1), Vector2i(1, 8), Vector2i(8, 8)]:
				for dx in 2:
					for dy in 2:
						grid[Vector2i(ox + p.x + dx, oy + p.y + dy)] = 2
			grid[Vector2i(ox + 3, oy + 3)] = 3
			grid[Vector2i(ox + 7, oy + 7)] = 3
		3:
			for lx in RN:
				for ly in RN:
					if maxi(absi(lx - 5), absi(ly - 5)) == 3:
						grid[Vector2i(ox + lx, oy + ly)] = 5
			grid[Vector2i(ox + 4, oy + 4)] = 3
			grid[Vector2i(ox + 6, oy + 6)] = 3
		4:
			for lx in range(1, 10):
				for ly in [3, 4]:
					grid[Vector2i(ox + lx, oy + ly)] = 5
		_:
			for p in [Vector2i(3, 3), Vector2i(3, 4), Vector2i(4, 3), Vector2i(7, 7), Vector2i(7, 6), Vector2i(6, 7), Vector2i(7, 3), Vector2i(7, 4), Vector2i(6, 3), Vector2i(3, 7), Vector2i(3, 6), Vector2i(4, 7)]:
				grid[Vector2i(ox + p.x, oy + p.y)] = 3
	for i in RN:
		for pt in [Vector2i(5, i), Vector2i(i, 5)]:
			var k := Vector2i(ox + pt.x, oy + pt.y)
			var cc: int = grid[k]
			if cc == 5:
				grid[k] = 4
			elif cc == 3 or cc == 2:
				grid[k] = 1

func _carve_corr(co: Vector2i, d: Vector2i) -> void:
	var ox := co.x * STRIDE
	var oy := co.y * STRIDE
	for k in range(RN, STRIDE):
		for w in range(4, 7):
			if d.x == 1:
				grid[Vector2i(ox + k, oy + w)] = 1
			else:
				grid[Vector2i(ox + w, oy + k)] = 1

func _clear_world() -> void:
	for c in world.get_children():
		c.queue_free()
	enemies.clear()
	projs.clear()
	pickups.clear()
	traps.clear()
	chests.clear()
	fx.clear()
	torches.clear()
	orb_nodes.clear()
	portal = null
	pops = 0

func _build_geo() -> void:
	var th := GIRLS[gi]
	var wc: Color = th["wall"]
	var fc: Color = th["floor"]
	var pc: Color = th["pit"]
	var mnx := 99999
	var mxx := -99999
	var mny := 99999
	var mxy := -99999
	for p: Vector2i in grid.keys():
		mnx = mini(mnx, p.x)
		mxx = maxi(mxx, p.x)
		mny = mini(mny, p.y)
		mxy = maxi(mxy, p.y)
	env.background_color = th["bg"]
	env.fog_light_color = th["bg"]
	for y in range(mny, mxy + 1):
		var x := mnx
		while x <= mxx:
			var k := Vector2i(x, y)
			if not grid.has(k):
				x += 1
				continue
			var code: int = grid[k]
			var x2 := x
			while grid.has(Vector2i(x2 + 1, y)) and int(grid[Vector2i(x2 + 1, y)]) == code:
				x2 += 1
			var w := float(x2 - x + 1) * T
			var cx := (float(x) + float(x2 - x + 1) * 0.5) * T
			var cz := (float(y) + 0.5) * T
			var par := float(posmod(y, 2))
			match code:
				1: _box(Vector3(cx, -1.25, cz), Vector3(w, 2.5, T), fc.darkened(0.07 * par))
				4: _box(Vector3(cx, -0.15, cz), Vector3(w, 0.3, T), Color(0.45, 0.3, 0.18).darkened(0.08 * par))
				2: _box(Vector3(cx, -0.8, cz), Vector3(w, 3.4, T), fc.lightened(0.18).darkened(0.05 * par))
				3: _box(Vector3(cx, WH * 0.5, cz), Vector3(w, WH, T), wc.darkened(0.06 * par))
				5: _box(Vector3(cx, -2.2, cz), Vector3(w, 0.2, T), pc, false, 1.7)
			x = x2 + 1
	_box(Vector3(float(mnx + mxx + 1) * 0.5 * T, WH + 0.25, float(mny + mxy + 1) * 0.5 * T), Vector3(float(mxx - mnx + 1) * T, 0.5, float(mxy - mny + 1) * T), fc.darkened(0.6), false)
	var lc: Color = th["light"]
	for co: Vector2i in rooms.keys():
		var r: Dictionary = rooms[co]
		var rc := _room_center(co)
		var cl := OmniLight3D.new()
		cl.position = rc + Vector3(0, 3.0, 0)
		cl.light_color = Color(1.0, 0.35, 0.3) if str(r["type"]) == "boss" else lc
		cl.light_energy = 2.0
		cl.omni_range = 20.0
		world.add_child(cl)
		for sx in [-1.0, 1.0]:
			var tp := rc + Vector3(sx * (float(RN) * T * 0.5 - 0.5), 2.3, sx * (float(RN) * T * 0.5 - 0.5))
			_box(tp, Vector3(0.35, 0.5, 0.35), lc, false, 2.2)
			var l := OmniLight3D.new()
			l.position = tp + Vector3(-sx * 0.6, 0.2, -sx * 0.6)
			l.light_color = lc
			l.light_energy = 2.0
			l.omni_range = 13.0
			world.add_child(l)
			torches.append(l)
		var ox := co.x * STRIDE
		var oy := co.y * STRIDE
		var has_pit := false
		for lx in RN:
			for ly in RN:
				if int(grid[Vector2i(ox + lx, oy + ly)]) == 5:
					has_pit = true
		if has_pit:
			var pl := OmniLight3D.new()
			pl.position = rc + Vector3(0, -0.6, 0)
			pl.light_color = pc
			pl.light_energy = 2.5
			pl.omni_range = 16.0
			world.add_child(pl)
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			if rooms.has(co + d):
				var cc := rc + Vector3(float(d.x), 0, float(d.y)) * (float(STRIDE) * T * 0.5)
				var cl2 := OmniLight3D.new()
				cl2.position = cc + Vector3(0, 2.6, 0)
				cl2.light_color = lc
				cl2.light_energy = 1.4
				cl2.omni_range = 9.0
				world.add_child(cl2)

func _populate() -> void:
	var fights: Array[Vector2i] = []
	for co: Vector2i in rooms.keys():
		var r: Dictionary = rooms[co]
		var rc := _room_center(co)
		if str(r["type"]) == "treasure":
			_box(rc + Vector3(0, 0.3, 0), Vector3(1.4, 0.6, 1.4), Color(0.6, 0.55, 0.45))
			var it := _roll_item()
			_drop("item" if it != "" else "heart", rc + Vector3(0, 0.8, 0), it)
		elif str(r["type"]) == "fight":
			fights.append(co)
	fights.shuffle()
	var missing: Array[String] = []
	for w in WORDER:
		if not owned.has(w):
			missing.append(w)
	var idx := 0
	for co in fights:
		for _t2 in 1 + floor_n / 2:
			_spawn_trap(_rand_tile(co, Vector3(9999, 0, 9999), 0.0))
		if idx < missing.size():
			_spawn_chest(_rand_tile(co, Vector3(9999, 0, 9999), 0.0), "weapon", missing[idx])
		elif randf() < 0.4:
			_spawn_chest(_rand_tile(co, Vector3(9999, 0, 9999), 0.0), "loot", "")
		idx += 1

func _rand_tile(co: Vector2i, from: Vector3, mind: float) -> Vector3:
	var ox := co.x * STRIDE
	var oy := co.y * STRIDE
	for t in 60:
		var lx := 1 + randi() % (RN - 2)
		var ly := 1 + randi() % (RN - 2)
		if lx == 5 or ly == 5:
			continue
		if int(grid[Vector2i(ox + lx, oy + ly)]) != 1:
			continue
		var p := _tile_pos(ox + lx, oy + ly)
		if Vector2(p.x - from.x, p.z - from.z).length() >= mind:
			return p
	return _room_center(co) + Vector3(0, 1, 0)

func _lock_room(co: Vector2i, on: bool) -> void:
	var r: Dictionary = rooms[co]
	if on:
		var ox := co.x * STRIDE
		var oy := co.y * STRIDE
		var bt: Array = []
		var bars: Array = []
		for d in DIRS:
			if not rooms.has(co + d):
				continue
			for w in range(4, 7):
				var t := Vector2i(ox + w, oy + w)
				if d.x == 1: t = Vector2i(ox + RN, oy + w)
				elif d.x == -1: t = Vector2i(ox - 1, oy + w)
				elif d.y == 1: t = Vector2i(ox + w, oy + RN)
				else: t = Vector2i(ox + w, oy - 1)
				bt.append(t)
				grid[t] = 3
				bars.append(_box(Vector3((float(t.x) + 0.5) * T, 1.6, (float(t.y) + 0.5) * T), Vector3(T, 3.2, T), Color(0.75, 0.1, 0.15), true, 1.3))
		r["bt"] = bt
		r["bar"] = bars
	else:
		for t in (r["bt"] as Array):
			grid[t] = 1
		for b in (r["bar"] as Array):
			if is_instance_valid(b):
				(b as Node).queue_free()
		r["bt"] = []
		r["bar"] = []

func _enter_room(co: Vector2i) -> void:
	cur_room = co
	var r: Dictionary = rooms[co]
	r["visited"] = true
	if not bool(r["cleared"]) and not bool(r["spawned"]):
		r["spawned"] = true
		_lock_room(co, true)
		_spawn_wave(co)
		if str(r["type"]) == "boss":
			_say(("%s!" % GIRLS[gi]["boss"]) if floor_n >= FLOORS else "СТРАЖ ЭТАЖА!", 3.0)
		else:
			_say("Двери закрылись!", 1.5)

func _ehp(base: int) -> int:
	return int(round(float(base) * (1.0 + 0.4 * float(floor_n - 1)) * (1.0 + 0.25 * float(_g("wins", gi)))))

func _spawn_wave(co: Vector2i) -> void:
	var r: Dictionary = rooms[co]
	var rc := _room_center(co)
	if str(r["type"]) == "boss":
		var bh := 36 + floor_n * 8 if floor_n < FLOORS else 120
		_spawn_enemy(rc + Vector3(0, 1.0, 0), "boss", int(round(float(bh) * (1.0 + 0.25 * float(_g("wins", gi))))), true, co)
		return
	var pool: Array[String] = ["grunt", "grunt", "bat", "shooter"]
	if floor_n >= 2:
		pool.append("charger")
	if floor_n >= 3:
		pool.append("caster")
		pool.append("shooter")
	var n := mini(3 + randi() % 3 + floor_n + _g("wins", gi) / 2, 10)
	for i in n:
		var k: String = pool[randi() % pool.size()]
		var base := 5
		match k:
			"bat": base = 3
			"shooter": base = 6
			"caster": base = 7
			"charger": base = 9
		_spawn_enemy(_rand_tile(co, player.global_position, 7.0), k, _ehp(base), false, co)

# ───────────────────────── ЛОВУШКИ, СУНДУКИ, ДРОП ─────────────────────────

func _spawn_trap(pos: Vector3) -> void:
	var base := _box(Vector3(pos.x, 0.04, pos.z), Vector3(1.5, 0.08, 1.5), Color(0.25, 0.22, 0.22), false) as MeshInstance3D
	var sp := _box(Vector3(pos.x, 0.1, pos.z), Vector3(1.1, 0.2, 1.1), Color(0.9, 0.2, 0.2), false, 0.6) as MeshInstance3D
	sp.visible = false
	traps.append({"pos": pos, "sp": sp, "base": base, "cyc": randf() * 2.8, "hit": 0.0})

func _update_traps(delta: float) -> void:
	for t: Dictionary in traps:
		t["cyc"] = float(t["cyc"]) + delta
		t["hit"] = maxf(0.0, float(t["hit"]) - delta)
		var c := fmod(float(t["cyc"]), 2.8)
		var warn := c >= 1.2 and c < 1.85
		var armed := c >= 1.85 and c < 2.45
		var sp: MeshInstance3D = t["sp"]
		var bs: MeshInstance3D = t["base"]
		sp.visible = armed or warn
		sp.scale = Vector3(1, 1.0 if armed else 0.3, 1)
		var bm := bs.material_override as StandardMaterial3D
		bm.albedo_color = Color(0.8, 0.12, 0.12) if armed else (Color(0.9, 0.55, 0.15) if warn else Color(0.25, 0.22, 0.22))
		if armed and float(t["hit"]) <= 0.0:
			var tp: Vector3 = t["pos"]
			if Vector2(player.global_position.x - tp.x, player.global_position.z - tp.z).length() < 0.95 and player.global_position.y < 1.6:
				t["hit"] = 0.8
				_damage(2)
				_say("Шипы!", 1.0)

func _spawn_chest(pos: Vector3, ctype: String, wid: String) -> void:
	var col := Color(0.25, 0.85, 1.0) if ctype == "weapon" else Color(0.9, 0.65, 0.25)
	var nd := _box(Vector3(pos.x, 0.45, pos.z), Vector3(1.1, 0.8, 0.8), col, true, 0.6)
	chests.append({"pos": pos, "type": ctype, "w": wid, "open": false, "n": nd})

func _try_interact() -> void:
	for ch: Dictionary in chests:
		if bool(ch["open"]):
			continue
		var cp: Vector3 = ch["pos"]
		if Vector2(player.global_position.x - cp.x, player.global_position.z - cp.z).length() > 2.4:
			continue
		ch["open"] = true
		score += 80
		var nd: Node3D = ch["n"]
		nd.scale = Vector3(1, 0.5, 1)
		if str(ch["type"]) == "weapon":
			var wid := str(ch["w"])
			if not owned.has(wid):
				owned.append(wid)
				wi = owned.size() - 1
				_say("Найдено оружие: %s! [1-3 / колесо]" % W[wid]["n"], 3.5)
				_burst(cp + Vector3(0, 0.6, 0), W[wid]["c"], 18, 5.0)
		else:
			var it := _roll_item()
			if it != "" and randf() < 0.5:
				_drop("item", cp + Vector3(0, 0.8, 1.4), it)
			else:
				_drop("potion", cp + Vector3(0, 0.8, 1.4))
			_gold(8 + randi() % 10, cp)
			_say("Сундук открыт!", 1.8)
		return

func _gold(n: int, at: Vector3) -> void:
	var v := int(round(float(n) * float(S.goldm)))
	sv["gold"] = int(sv["gold"]) + v
	run_gold += v
	_popup(at + Vector3(0, 1.4, 0), "+%d" % v, Color(1.0, 0.85, 0.25))

func _drop(kind: String, pos: Vector3, id: String = "") -> void:
	var col := Color(0.3, 0.75, 1.0)
	var shape := "orb"
	match kind:
		"heart":
			col = Color(1.0, 0.25, 0.35)
			shape = "heart"
		"potion":
			col = Color(0.3, 1.0, 0.5)
			shape = "potion"
		"item":
			col = _icol(id)
			shape = "gem"
	var sp := Sprite3D.new()
	sp.texture = _shape_tex(shape)
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.modulate = col
	sp.pixel_size = 0.1 if kind == "item" else 0.07
	sp.position = Vector3(pos.x, 0.8, pos.z)
	world.add_child(sp)
	if kind == "item":
		var l := OmniLight3D.new()
		l.light_color = col
		l.omni_range = 7.0
		sp.add_child(l)
	pickups.append({"n": sp, "kind": kind, "id": id, "ph": randf() * 6.0})

func _update_pickups(delta: float) -> void:
	var pp := player.global_position
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		var n: Sprite3D = pk["n"]
		if not is_instance_valid(n):
			pickups.remove_at(i)
			continue
		var kind: String = pk["kind"]
		var useful := not (kind == "heart" and hp >= int(S.maxhp))
		if useful and kind != "item" and pp.distance_to(n.global_position) < 6.0:
			n.global_position = n.global_position.move_toward(pp, 14.0 * delta)
		else:
			n.position.y = 0.8 + sin(_t * 3.0 + float(pk["ph"])) * 0.12
		if not useful or pp.distance_to(n.global_position) > 1.7:
			continue
		match kind:
			"heart": hp = mini(int(S.maxhp), hp + 2)
			"potion": potions += 1
			"mana":
				mana = minf(float(S.maxmana), mana + 30.0)
				stam = minf(MAX_STAM, stam + 30.0)
			"item":
				var id := str(pk["id"])
				_apply_item(id)
				_say("%s — %s" % [ITEMS[id][0], ITEMS[id][1]], 4.0)
				flash = 0.6
				_burst(n.global_position, _icol(id), 24, 6.0)
		n.queue_free()
		pickups.remove_at(i)

# ───────────────────────── ЭФФЕКТЫ ─────────────────────────

func _burst(pos: Vector3, col: Color, n: int, spd: float = 4.0) -> void:
	if fx.size() > 200:
		return
	var mat := _umat(col)
	for i in n:
		var m := MeshInstance3D.new()
		m.mesh = fx_mesh
		m.material_override = mat
		m.position = pos
		world.add_child(m)
		fx.append({"n": m, "life": 0.5, "vel": Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * spd})

func _update_fx(delta: float) -> void:
	for i in range(fx.size() - 1, -1, -1):
		var f: Dictionary = fx[i]
		var n: MeshInstance3D = f["n"]
		if not is_instance_valid(n):
			fx.remove_at(i)
			continue
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0:
			n.queue_free()
			fx.remove_at(i)
			continue
		var v: Vector3 = f["vel"]
		v.y -= 9.0 * delta
		f["vel"] = v
		n.position += v * delta
		n.scale = Vector3.ONE * (float(f["life"]) / 0.5)

func _popup(pos: Vector3, text: String, col: Color) -> void:
	if pops > 9:
		return
	pops += 1
	var l := Label3D.new()
	l.text = text
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.pixel_size = 0.01
	l.no_depth_test = true
	l.outline_size = 10
	l.position = pos
	world.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y + 1.2, 0.55)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.55)
	tw.tween_callback(_pop_done.bind(l))

func _pop_done(l: Label3D) -> void:
	pops = maxi(0, pops - 1)
	if is_instance_valid(l):
		l.queue_free()

func _nova(pos: Vector3, rad: float, dmg: float) -> void:
	_burst(pos, Color(1.0, 0.6, 0.2), 16, 7.0)
	shake = maxf(shake, 0.25)
	for e: Dictionary in enemies:
		var n: Node3D = e["n"]
		if is_instance_valid(n) and (n.global_position - pos).length() < rad:
			_hit_enemy(e, dmg, n.global_position - pos, 9.0)

# ───────────────────────── ВРАГИ ─────────────────────────

func _can_stand(x: float, z: float, fly: bool) -> bool:
	for o in [Vector2(0.45, 0), Vector2(-0.45, 0), Vector2(0, 0.45), Vector2(0, -0.45)]:
		var c := int(grid.get(Vector2i(floori((x + o.x) / T), floori((z + o.y) / T)), 3))
		if not (c == 1 or c == 4 or (fly and (c == 5 or c == 2))):
			return false
	return true

func _clamp_enemy(n: Node3D, old: Vector3, fly: bool) -> void:
	var p := n.global_position
	if _can_stand(p.x, p.z, fly):
		return
	if _can_stand(p.x, old.z, fly):
		n.global_position = Vector3(p.x, p.y, old.z)
	elif _can_stand(old.x, p.z, fly):
		n.global_position = Vector3(old.x, p.y, p.z)
	else:
		n.global_position = Vector3(old.x, p.y, old.z)

func _spawn_enemy(pos: Vector3, kind: String, hpv: int, boss: bool, co: Vector2i) -> void:
	var th := GIRLS[gi]
	var col := Color(0.95, 0.35, 0.3)
	var sz := 1.8
	var by := 0.9
	match kind:
		"boss":
			col = Color(1.0, 0.25, 0.45)
			sz = 3.6
			by = 1.8
		"bat":
			col = Color(0.55, 0.5, 0.9)
			sz = 1.2
			by = 1.7
		"charger": col = Color(1.0, 0.6, 0.2)
		"shooter": col = Color(0.85, 0.4, 0.98)
		"caster": col = Color(0.3, 0.9, 0.75)
	col = col.lerp(th["light"], 0.3)
	var sp := Sprite3D.new()
	sp.texture = _etex(kind, col)
	sp.pixel_size = sz / float(sp.texture.get_height())
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.position = Vector3(pos.x, by, pos.z)
	sp.scale = Vector3.ONE * 0.05
	world.add_child(sp)
	_burst(sp.position, col, 8, 3.0)
	enemies.append({"n": sp, "col": col, "hp": hpv, "mhp": hpv, "kind": kind, "boss": boss, "room": co, "vel": Vector3.ZERO,
		"cd": 1.0, "sp": 0.7, "burn": 0.0, "btick": 0.0, "slow": 0.0, "state": "idle", "tt": 0.0, "dirv": Vector3.ZERO,
		"hit": false, "atk": 0, "ph": randf() * 6.0, "ocd": 0.0, "y": by, "fl": 0.0})

func _hit_enemy(e: Dictionary, base: float, dir: Vector3, knock: float) -> void:
	if float(e["sp"]) > 0.0:
		return
	var dmg := base
	var is_crit := randf() < float(S.crit)
	if is_crit:
		dmg *= 3.0
	if bool(S.rage):
		dmg *= 1.0 + (1.0 - float(hp) / float(S.maxhp)) * 0.8
	var fin := maxi(1, int(round(dmg)))
	e["hp"] = int(e["hp"]) - fin
	e["vel"] = Vector3(dir.x, 0, dir.z).normalized() * (knock * (0.15 if bool(e["boss"]) else 1.0))
	e["fl"] = 0.08
	if bool(S.burn):
		e["burn"] = 3.0
	if bool(S.chill):
		e["slow"] = 2.5
	var n: Node3D = e["n"]
	if is_crit or fin >= 5:
		_popup(n.global_position + Vector3(0, 1.4, 0), str(fin) + ("!" if is_crit else ""), Color(1, 0.8, 0.2) if is_crit else Color.WHITE)
	_burst(n.global_position, e["col"], 3)

func _kill_enemy(i: int) -> void:
	var e: Dictionary = enemies[i]
	var n: Sprite3D = e["n"]
	var pos := n.global_position
	var boss: bool = e["boss"]
	score += 500 if boss else 30 + floor_n * 5
	kills += 1
	_burst(pos, e["col"], 20 if boss else 10, 6.0)
	shake = maxf(shake, 0.5 if boss else 0.12)
	_gold(40 if boss else 1 + randi() % 3 + floor_n, pos)
	if randf() < float(S.steal) + 0.06:
		_drop("heart", pos)
	elif randf() < 0.1 + float(S.luck):
		_drop("mana", pos)
	n.queue_free()
	enemies.remove_at(i)
	if boss:
		boss_dead = true
		for o: Dictionary in enemies:
			o["hp"] = 0
		for p: Dictionary in projs:
			if not bool(p["fp"]):
				p["life"] = 0.0

func _lose_hp(a: int) -> void:
	hp = maxi(0, hp - a)
	hurt = 0.6
	shake = maxf(shake, 0.4)
	if hp <= 0:
		_end_run(false)

func _damage(a: int, kb: Vector3 = Vector3.ZERO) -> void:
	if scr != "play" or iframes > 0.0 or dash_t > 0.0:
		return
	iframes = 0.7
	if shield > 0:
		shield -= 1
		shield_t = 12.0
		_burst(player.global_position, Color(0.4, 0.9, 1.0), 14, 5.0)
		return
	push += kb
	_lose_hp(a)

func _ai(e: Dictionary, en: Sprite3D, dir: Vector3, dist: float, delta: float, sl: float) -> void:
	e["cd"] = maxf(0.0, float(e["cd"]) - delta)
	var pp := player.global_position
	var md := 1 + floor_n / 2
	match str(e["kind"]):
		"grunt":
			if dist > 1.4:
				en.global_position += dir * 4.4 * sl * delta
			elif float(e["cd"]) <= 0.0:
				e["cd"] = 0.9
				_damage(md, dir * 6.0)
		"bat":
			en.global_position += dir.rotated(Vector3.UP, sin(_t * 4.0 + float(e["ph"]))) * 6.2 * sl * delta
			if dist < 1.3 and float(e["cd"]) <= 0.0:
				e["cd"] = 0.8
				_damage(1, dir * 4.0)
		"shooter":
			if dist > 10.0:
				en.global_position += dir * 3.4 * sl * delta
			elif dist < 6.0:
				en.global_position -= dir * 3.0 * sl * delta
			if float(e["cd"]) <= 0.0:
				e["cd"] = 1.5
				_proj(en.global_position + dir * 0.7, (pp - en.global_position).rotated(Vector3.UP, randf_range(-0.08, 0.08)), 13.0, false, float(md), Color(1.0, 0.25, 0.75))
		"caster":
			var sg := 1.0 if int(float(e["ph"])) % 2 == 0 else -1.0
			en.global_position += dir.rotated(Vector3.UP, 1.5708) * 2.6 * sg * sl * delta
			if dist < 6.0:
				en.global_position -= dir * 2.4 * sl * delta
			elif dist > 11.0:
				en.global_position += dir * 3.0 * sl * delta
			if float(e["cd"]) <= 0.0:
				e["cd"] = 2.0
				for a in [-0.3, 0.0, 0.3]:
					_proj(en.global_position + dir * 0.7, dir.rotated(Vector3.UP, a), 10.5, false, float(md), Color(0.3, 1.0, 0.8))
		"charger": _charge_ai(e, en, dir, dist, delta, sl, 2.4, md)
		"boss": _boss_ai(e, en, dir, dist, delta, sl)

func _charge_ai(e: Dictionary, en: Sprite3D, dir: Vector3, dist: float, delta: float, sl: float, walk: float, dmg: int) -> void:
	var s: String = e["state"]
	if s == "idle":
		if dist > 2.0:
			en.global_position += dir * walk * sl * delta
		if float(e["cd"]) <= 0.0 and dist < 13.0:
			e["state"] = "windup"
			e["tt"] = 0.7
	elif s == "windup":
		e["tt"] = float(e["tt"]) - delta
		if float(e["tt"]) <= 0.0:
			e["state"] = "charge"
			e["tt"] = 0.5
			e["dirv"] = dir
			e["hit"] = false
	else:
		e["tt"] = float(e["tt"]) - delta
		en.global_position += (e["dirv"] as Vector3) * 16.0 * delta
		if not bool(e["hit"]) and dist < 1.8:
			e["hit"] = true
			_damage(dmg, (e["dirv"] as Vector3) * 8.0)
		if float(e["tt"]) <= 0.0:
			e["state"] = "idle"
			e["cd"] = 1.5

func _boss_ai(e: Dictionary, en: Sprite3D, dir: Vector3, dist: float, delta: float, sl: float) -> void:
	var r := float(e["hp"]) / float(e["mhp"])
	var ph := 0 if r > 0.66 else (1 if r > 0.33 else 2)
	var bd := 2 + floor_n / 2
	if str(e["state"]) != "idle":
		_charge_ai(e, en, dir, dist, delta, sl, 0.0, bd)
		return
	if dist > 9.0:
		en.global_position += dir * 3.0 * sl * delta
	elif dist < 4.5:
		en.global_position -= dir * 2.4 * sl * delta
	if float(e["cd"]) > 0.0:
		return
	e["cd"] = [1.8, 1.5, 1.2][ph]
	var atk := int(e["atk"])
	e["atk"] = atk + 1
	var o := en.global_position
	var aim := player.global_position - o
	var pat := atk % 4
	if pat == 2 and enemies.size() >= 8:
		pat = 0
	match pat:
		0:
			var c := 3 + ph * 2
			for k in c:
				_proj(o + dir, aim.rotated(Vector3.UP, (float(k) - float(c - 1) * 0.5) * 0.22), 12.0, false, float(bd) * 0.5, Color(1.0, 0.25, 0.4))
		1:
			var c2 := 12 + ph * 4
			for k in c2:
				var a := TAU * float(k) / float(c2) + _t
				_proj(o, Vector3(cos(a), 0, sin(a)), 8.5, false, float(bd) * 0.5, Color(1.0, 0.5, 0.2))
		2:
			_spawn_enemy(o + Vector3(3, 0, 0), "grunt", _ehp(4), false, e["room"])
			_spawn_enemy(o + Vector3(-3, 0, 0), "bat", _ehp(3), false, e["room"])
		3:
			e["state"] = "windup"
			e["tt"] = 0.7

func _update_enemies(delta: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var en: Sprite3D = e["n"]
		if not is_instance_valid(en):
			enemies.remove_at(i)
			continue
		if float(e["burn"]) > 0.0:
			e["burn"] = float(e["burn"]) - delta
			e["btick"] = float(e["btick"]) - delta
			if float(e["btick"]) <= 0.0:
				e["btick"] = 0.5
				e["hp"] = int(e["hp"]) - 1
				_burst(en.global_position, Color(1.0, 0.5, 0.1), 2, 2.0)
		e["slow"] = maxf(0.0, float(e["slow"]) - delta)
		e["ocd"] = maxf(0.0, float(e["ocd"]) - delta)
		e["fl"] = maxf(0.0, float(e["fl"]) - delta)
		if int(e["hp"]) <= 0:
			_kill_enemy(i)
			continue
		if float(e["sp"]) > 0.0:
			e["sp"] = float(e["sp"]) - delta
			en.scale = Vector3.ONE * maxf(0.05, 1.0 - clampf(float(e["sp"]) / 0.7, 0.0, 1.0))
			continue
		en.scale = Vector3.ONE
		var old := en.global_position
		en.global_position += (e["vel"] as Vector3) * delta
		e["vel"] = (e["vel"] as Vector3).move_toward(Vector3.ZERO, 20.0 * delta)
		var to_p := player.global_position - en.global_position
		to_p.y = 0.0
		var dist := to_p.length()
		var dir := to_p.normalized() if dist > 0.01 else Vector3.FORWARD
		if dist < 26.0:
			_ai(e, en, dir, dist, delta, 0.5 if float(e["slow"]) > 0.0 else 1.0)
		var kind := str(e["kind"])
		_clamp_enemy(en, old, kind == "bat")
		var by: float = float(e["y"])
		if kind == "bat":
			by += sin(_t * 5.0 + float(e["ph"])) * 0.25
		en.global_position.y = by
		if float(e["fl"]) > 0.0:
			en.modulate = Color(3, 3, 3)
		elif str(e["state"]) == "windup":
			en.modulate = Color(2, 2, 0.5) if int(_t * 16.0) % 2 == 0 else Color.WHITE
		elif float(e["slow"]) > 0.0:
			en.modulate = Color(0.6, 0.8, 1.6)
		elif float(e["burn"]) > 0.0:
			en.modulate = Color(1.6, 0.9, 0.6)
		else:
			en.modulate = Color.WHITE
	var r: Dictionary = rooms[cur_room]
	if not bool(r["cleared"]) and bool(r["spawned"]):
		var cnt := 0
		for e: Dictionary in enemies:
			if e["room"] == cur_room:
				cnt += 1
		if cnt == 0:
			_clear_room(cur_room)

func _clear_room(co: Vector2i) -> void:
	var r: Dictionary = rooms[co]
	r["cleared"] = true
	score += 50
	shield = int(S.shmax)
	_lock_room(co, false)
	var rc := _room_center(co)
	var c := rc + Vector3(randf_range(-2, 2), 0.8, randf_range(-2, 2))
	var roll := randf()
	if roll < 0.3 + float(S.luck):
		_drop("heart", c)
	elif roll < 0.55 + float(S.luck):
		_drop("mana", c)
	elif roll < 0.68 + float(S.luck):
		_drop("potion", c)
	if str(r["type"]) == "boss":
		score += 300
		portal = Sprite3D.new()
		portal.texture = _shape_tex("orb")
		portal.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		portal.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		portal.modulate = Color(0.3, 1.0, 0.7)
		portal.pixel_size = 0.14
		portal.position = rc + Vector3(0, 1.2, -4.0)
		world.add_child(portal)
		var l := OmniLight3D.new()
		l.light_color = Color(0.3, 1.0, 0.7)
		l.omni_range = 9.0
		portal.add_child(l)
		_say("Босс повержен! Войди в портал", 4.0)
	else:
		_say("Комната зачищена!", 1.6)

# ───────────────────────── СНАРЯДЫ ─────────────────────────

func _proj(pos: Vector3, dir: Vector3, spd: float, fp: bool, dmg: float, col: Color, big: float = 1.0) -> void:
	var m := MeshInstance3D.new()
	m.mesh = proj_mesh
	m.scale = Vector3.ONE * big
	m.material_override = _pmat(col)
	m.position = pos
	world.add_child(m)
	projs.append({"n": m, "vel": dir.normalized() * spd, "fp": fp, "dmg": dmg, "life": 3.0, "big": big, "hits": [],
		"pierce": int(S.pierce) if fp else 0, "bounce": int(S.bounce) if fp else 0, "homing": float(S.homing) if fp else 0.0, "bomb": bool(S.bomb) and fp})

func _solid(p: Vector3) -> bool:
	return _code_at(p) == 3 or p.y < 0.1 or p.y > 3.6

func _update_projs(delta: float) -> void:
	for i in range(projs.size() - 1, -1, -1):
		var p: Dictionary = projs[i]
		var n: MeshInstance3D = p["n"]
		if not is_instance_valid(n):
			projs.remove_at(i)
			continue
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			n.queue_free()
			projs.remove_at(i)
			continue
		var fp: bool = p["fp"]
		var vel: Vector3 = p["vel"]
		if fp and float(p["homing"]) > 0.0:
			var best: Node3D = null
			var bd := 14.0
			for e: Dictionary in enemies:
				var en: Node3D = e["n"]
				if is_instance_valid(en) and float(e["sp"]) <= 0.0:
					var dd := n.global_position.distance_to(en.global_position)
					if dd < bd:
						bd = dd
						best = en
			if best:
				vel = vel.lerp((best.global_position - n.global_position).normalized() * vel.length(), clampf(float(p["homing"]) * delta, 0.0, 1.0))
				p["vel"] = vel
		var old := n.global_position
		n.global_position += vel * delta
		var pos := n.global_position
		if _solid(pos):
			if int(p["bounce"]) > 0:
				p["bounce"] = int(p["bounce"]) - 1
				var hx := _solid(Vector3(pos.x, pos.y, old.z))
				var hz := _solid(Vector3(old.x, pos.y, pos.z))
				if hx or not hz:
					vel.x = -vel.x
				if hz or not hx:
					vel.z = -vel.z
				p["vel"] = vel
				n.global_position = old
			else:
				_burst(pos, Color.WHITE, 2, 2.0)
				if bool(p["bomb"]):
					_nova(pos, 3.2, float(p["dmg"]) * 0.7)
				n.queue_free()
				projs.remove_at(i)
			continue
		if fp:
			var consumed := false
			for e: Dictionary in enemies:
				var en2: Node3D = e["n"]
				if not is_instance_valid(en2) or float(e["sp"]) > 0.0:
					continue
				var eid := en2.get_instance_id()
				if (p["hits"] as Array).has(eid):
					continue
				if pos.distance_to(en2.global_position) < 1.1 + 0.2 * float(p["big"]) + (1.0 if bool(e["boss"]) else 0.0):
					_hit_enemy(e, float(p["dmg"]), vel, 6.5)
					if bool(p["bomb"]):
						_nova(pos, 3.2, float(p["dmg"]) * 0.7)
					(p["hits"] as Array).append(eid)
					if int(p["pierce"]) > 0:
						p["pierce"] = int(p["pierce"]) - 1
					else:
						consumed = true
					break
			if consumed:
				n.queue_free()
				projs.remove_at(i)
		elif pos.distance_to(player.global_position) < 1.05:
			_damage(int(round(float(p["dmg"]))))
			n.queue_free()
			projs.remove_at(i)

# ───────────────────────── ИГРОК ─────────────────────────

func _unhandled_input(ev: InputEvent) -> void:
	if scr != "play":
		_menu_input(ev)
		return
	if ev.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k := int(ev.keycode)
		if k >= KEY_1 and k <= KEY_3 and k - KEY_1 < owned.size():
			wi = k - KEY_1
		elif k == KEY_H or k == KEY_Q:
			_potion()
		elif k == KEY_E:
			_try_interact()
		elif k == KEY_SHIFT:
			_dash()
		elif k == KEY_BACKSPACE:
			_end_run(false)
			return
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-ev.relative.x * SENS)
		head.rotate_x(-ev.relative.y * SENS)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-75), deg_to_rad(75))
	if ev is InputEventMouseButton and ev.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		match ev.button_index:
			MOUSE_BUTTON_LEFT: _attack()
			MOUSE_BUTTON_RIGHT: _dash()
			MOUSE_BUTTON_WHEEL_UP: wi = (wi - 1 + owned.size()) % owned.size()
			MOUSE_BUTTON_WHEEL_DOWN: wi = (wi + 1) % owned.size()

func _potion() -> void:
	if potions <= 0 or hp >= int(S.maxhp):
		return
	potions -= 1
	hp = mini(int(S.maxhp), hp + 4)
	_burst(player.global_position, Color(0.3, 1.0, 0.5), 10, 3.0)

func _dash() -> void:
	if dash_cd > 0.0 or dash_t > 0.0 or stam < DASH_COST:
		return
	stam -= DASH_COST
	dash_t = DASH_TIME
	dash_cd = 0.8 * float(S.dcd)
	if bool(S.nova):
		_nova(player.global_position, 4.5, 4.0 * float(S.dmg))

func _attack() -> void:
	if atk_cd > 0.0:
		return
	var wid := owned[wi]
	var w: Dictionary = W[wid]
	var look: Vector3 = -cam.global_transform.basis.z
	var base := (float(w["dmg"]) + float(S.bonus)) * float(S.dmg)
	if int(w["t"]) == 0:
		atk_cd = float(w["cd"]) / float(S.rate)
		vm_kick = 1.0
		var reach := float(w["rng"])
		var flat := Vector3(look.x, 0, look.z).normalized()
		_burst(player.global_position + flat * 2.2 + Vector3(0, 0.6, 0), w["c"], 5, 3.0)
		for e: Dictionary in enemies:
			var n: Node3D = e["n"]
			if not is_instance_valid(n):
				continue
			var to_e := n.global_position - player.global_position
			to_e.y = 0.0
			if to_e.length() <= reach + (0.8 if bool(e["boss"]) else 0.0) and to_e.normalized().dot(flat) >= 0.2:
				_hit_enemy(e, base, flat, float(w["push"]))
		for p: Dictionary in projs:
			if bool(p["fp"]):
				continue
			var pn: MeshInstance3D = p["n"]
			if not is_instance_valid(pn):
				continue
			var tp := pn.global_position - player.global_position
			tp.y = 0.0
			if tp.length() <= reach + 0.8 and tp.normalized().dot(flat) > 0.0:
				p["fp"] = true
				p["vel"] = flat * 26.0
				p["dmg"] = 3.0 * float(S.dmg)
				p["life"] = 2.0
				pn.material_override = _pmat(Color(0.9, 1.0, 1.0))
				_popup(pn.global_position, "ПАРИРОВАНО", Color(0.6, 1.0, 1.0))
		return
	var cost := float(w["mana"])
	if mana < cost:
		return
	mana -= cost
	atk_cd = float(w["cd"]) / float(S.rate)
	vm_kick = 0.6
	var dir := look.normalized()
	var pel := int(w["pel"]) + int(S.pel)
	var spr := float(w["spr"])
	if spr == 0.0 and pel > 1:
		spr = 6.0 * float(pel - 1)
	for i in pel:
		var d := dir
		if pel > 1 and spr > 0.0:
			d = d.rotated(Vector3.UP, deg_to_rad(((float(i) / float(pel - 1)) * 2.0 - 1.0) * spr * 0.5))
		_proj(cam.global_position + dir * 0.7, d, float(w["spd"]), true, base, w["c"], float(S.big))

func _update_viewmodel(delta: float, walk: float) -> void:
	var wid := owned[wi]
	if wid != vm_id:
		vm_id = wid
		vm.texture = _wtex(wid)
	vm_kick = maxf(0.0, vm_kick - delta * 3.0)
	vm.position = Vector3(0.34, -0.27 + sin(_t * 10.0) * 0.012 * walk + vm_kick * 0.05, -0.7 + vm_kick * 0.15)
	vm.rotation_degrees = Vector3(vm_kick * 14.0, 0.0, -6.0 + (vm_kick * 40.0 if wid == "blade" else vm_kick * 10.0))

func _update_orbs(delta: float) -> void:
	while orb_nodes.size() < int(S.orbs):
		var sp := Sprite3D.new()
		sp.texture = _shape_tex("orb")
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.modulate = Color(0.4, 0.9, 1.0)
		sp.pixel_size = 0.05
		add_child(sp)
		orb_nodes.append(sp)
	orb_a += delta * 3.2
	for i in orb_nodes.size():
		var a := orb_a + TAU * float(i) / float(orb_nodes.size())
		var o := orb_nodes[i]
		o.global_position = player.global_position + Vector3(cos(a) * 2.1, 0.1, sin(a) * 2.1)
		for e: Dictionary in enemies:
			var n: Node3D = e["n"]
			if is_instance_valid(n) and float(e["ocd"]) <= 0.0 and o.global_position.distance_to(n.global_position) < 1.4:
				e["ocd"] = 0.4
				_hit_enemy(e, 2.0 * float(S.dmg), n.global_position - player.global_position, 5.0)

func _physics_process(delta: float) -> void:
	_t += delta
	dchars += delta * 60.0
	ban_t = maxf(0.0, ban_t - delta)
	hurt = maxf(0.0, hurt - delta * 1.5)
	flash = maxf(0.0, flash - delta * 1.5)
	shake = maxf(0.0, shake - delta * 1.8)
	if scr != "play":
		return
	cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.25
	cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.25
	for i in torches.size():
		torches[i].light_energy = 2.0 + sin(_t * 11.0 + float(i) * 1.7) * 0.3
	_update_fx(delta)
	mana = minf(float(S.maxmana), mana + 16.0 * float(S.regen) * delta)
	stam = minf(MAX_STAM, stam + 24.0 * float(S.regen) * delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	atk_cd = maxf(0.0, atk_cd - delta)
	iframes = maxf(0.0, iframes - delta)
	if shield < int(S.shmax):
		shield_t -= delta
		if shield_t <= 0.0:
			shield += 1
			shield_t = 12.0
	var mi := Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	var fwd: Vector3 = -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right: Vector3 = player.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var wish: Vector3 = fwd * (-mi.y) + right * mi.x
	if wish.length() > 1.0:
		wish = wish.normalized()
	var spd := MOVE_SPEED * float(S.spd)
	if dash_t > 0.0:
		dash_t = maxf(0.0, dash_t - delta)
		spd = DASH_SPEED
		if wish.length_squared() < 0.01:
			wish = fwd
	cam.fov = lerpf(cam.fov, 86.0 + (12.0 if dash_t > 0.0 else 0.0), delta * 12.0)
	push = push.move_toward(Vector3.ZERO, 24.0 * delta)
	var vy := player.velocity.y
	if player.is_on_floor():
		vy = JUMP if Input.is_key_pressed(KEY_SPACE) else -0.5
	else:
		vy -= GRAV * delta
	player.velocity = Vector3(wish.x * spd + push.x, vy, wish.z * spd + push.z)
	player.move_and_slide()
	var pp := player.global_position
	safe_t -= delta
	if player.is_on_floor() and safe_t <= 0.0:
		var t0 := _tile_of(pp)
		var ok := true
		for d in DIRS:
			if int(grid.get(t0 + d, 3)) == 5 or int(grid.get(t0 + d, 3)) == 3:
				ok = false
		var cc := int(grid.get(t0, 3))
		if ok and (cc == 1 or cc == 4):
			last_safe = pp
			safe_t = 0.3
	if pp.y < -1.6:
		_lose_hp(int(GIRLS[gi]["pd"]))
		if scr != "play":
			return
		player.global_position = last_safe + Vector3(0, 0.4, 0)
		player.velocity = Vector3.ZERO
		push = Vector3.ZERO
		iframes = 1.0
		_say("Ты упал в %s!" % GIRLS[gi]["pn"], 1.5)
	var tl := _tile_of(pp)
	var rc2 := Vector2i(floori(float(tl.x) / float(STRIDE)), floori(float(tl.y) / float(STRIDE)))
	var lx := tl.x - rc2.x * STRIDE
	var ly := tl.y - rc2.y * STRIDE
	if rc2 != cur_room and rooms.has(rc2) and lx >= 1 and lx <= RN - 2 and ly >= 1 and ly <= RN - 2:
		_enter_room(rc2)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_attack()
	near_chest = false
	for ch: Dictionary in chests:
		var cp: Vector3 = ch["pos"]
		if not bool(ch["open"]) and Vector2(pp.x - cp.x, pp.z - cp.z).length() < 2.4:
			near_chest = true
	_update_viewmodel(delta, wish.length())
	_update_traps(delta)
	_update_pickups(delta)
	_update_projs(delta)
	if scr != "play":
		return
	_update_enemies(delta)
	_update_orbs(delta)
	if is_instance_valid(portal):
		portal.rotate_z(0.03)
		if Vector2(pp.x - portal.global_position.x, pp.z - portal.global_position.z).length() < 1.8:
			if floor_n >= FLOORS:
				score += 1500
				_end_run(true)
			else:
				score += 200
				hp = mini(int(S.maxhp), hp + 3)
				choices.clear()
				for k in 3:
					var it := _roll_item()
					if it != "":
						choices.append(it)
				if choices.is_empty():
					floor_n += 1
					_gen_floor()
				else:
					var labels: Array = []
					var ids: Array = []
					for k in choices.size():
						labels.append("%s — %s" % [ITEMS[choices[k]][0], ITEMS[choices[k]][1]])
						ids.append(str(k))
					_set_menu(labels, ids)
					dlg = "Этаж пройден! Выбери награду:"
					dchars = 0.0
					_set_scr("pick")
			return

# ───────────────────────── ОТРИСОВКА ─────────────────────────

func _txt(p: Vector2, s: String, sz: int = 18, col: Color = Color.WHITE, w: float = -1.0, al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := ThemeDB.fallback_font
	overlay.draw_multiline_string(f, p + Vector2(1.5, float(sz) + 1.5), s, al, w, sz, -1, Color(0, 0, 0, 0.85))
	overlay.draw_multiline_string(f, p + Vector2(0, float(sz)), s, al, w, sz, -1, col)

func _heart(p: Vector2, sz: float, col: Color) -> void:
	overlay.draw_circle(p + Vector2(-sz * 0.25, 0), sz * 0.28, col)
	overlay.draw_circle(p + Vector2(sz * 0.25, 0), sz * 0.28, col)
	overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(-sz * 0.5, sz * 0.08), p + Vector2(sz * 0.5, sz * 0.08), p + Vector2(0, sz * 0.62)]), col)

func _draw_bg(s: Vector2, acc: Color) -> void:
	overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.04, 0.025, 0.06))
	for i in 7:
		var a := _t * 0.15 + float(i) * 0.9
		overlay.draw_circle(Vector2(s.x * (0.5 + 0.45 * sin(a * 1.3 + float(i))), s.y * (0.5 + 0.4 * cos(a))), s.y * (0.2 + 0.05 * float(i % 3)), Color(acc.r, acc.g, acc.b, 0.045))
	overlay.draw_rect(Rect2(0, s.y - 6, s.x, 6), Color(acc.r, acc.g, acc.b, 0.5))

func _draw_menu(x: float, y: float, w: float, h: float, acc: Color, from: int = 0) -> void:
	var mp := overlay.get_local_mouse_position()
	for i in range(from, menu.size()):
		var r := Rect2(x, y + float(i - from) * h, w, h - 6.0)
		rects.append(r)
		var hov := r.has_point(mp)
		overlay.draw_rect(r, Color(acc.r * 0.3, acc.g * 0.3, acc.b * 0.3, 0.95) if hov else Color(0.07, 0.04, 0.09, 0.92))
		overlay.draw_rect(r, acc if hov else acc.darkened(0.55), false, 2.0)
		_txt(r.position + Vector2(14, (h - 6.0 - 20.0) * 0.5 - 2.0), "[%d] %s" % [i + 1, menu[i]], 18, Color.WHITE if hov else Color(0.88, 0.84, 0.92), w - 24.0)

func _draw_overlay() -> void:
	var s := overlay.size
	rects.clear()
	if scr == "play":
		_draw_hud(s)
		return
	match scr:
		"title": _draw_title(s)
		"help": _draw_help(s)
		"hub": _draw_hub(s)
		"reset": _draw_plain(s)
		_: _draw_vn(s)
	_txt(Vector2(s.x - 300, 14), "Золото: %d    День: %d" % [int(sv["gold"]), int(sv["day"])], 18, Color(1.0, 0.85, 0.3), 280.0, HORIZONTAL_ALIGNMENT_RIGHT)

func _draw_title(s: Vector2) -> void:
	_draw_bg(s, Color(1.0, 0.45, 0.7))
	_txt(Vector2(0, s.y * 0.07), "ВНУТРЕННИЕ МИРЫ", 66, Color(1.0, 0.8, 0.9), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(0, s.y * 0.07 + 84), "пять дверей  ·  пять историй  ·  один порог", 22, Color(0.8, 0.7, 0.9), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	var ps := minf(s.x / 7.0, 150.0)
	for i in 5:
		var p := Vector2(s.x * 0.5 + (float(i) - 2.0) * (ps + 24.0) - ps * 0.5, s.y * 0.3 + sin(_t * 1.5 + float(i) * 1.1) * 6.0)
		var acc: Color = GIRLS[i]["c"]
		overlay.draw_rect(Rect2(p - Vector2(5, 5), Vector2(ps + 10, ps + 10)), Color(0.06, 0.03, 0.08))
		overlay.draw_rect(Rect2(p - Vector2(5, 5), Vector2(ps + 10, ps + 10)), acc, false, 2.0)
		overlay.draw_texture_rect(portraits[i], Rect2(p, Vector2(ps, ps)), false)
	_draw_menu(s.x * 0.5 - 220.0, s.y * 0.3 + ps + 50.0, 440.0, 52.0, Color(1.0, 0.45, 0.7))
	_txt(Vector2(0, s.y - 36), "Лучший счёт: %d" % int(sv["best"]), 16, Color(0.7, 0.65, 0.8), s.x, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_help(s: Vector2) -> void:
	_draw_bg(s, Color(0.6, 0.7, 1.0))
	var t := "КАК ИГРАТЬ\n\nПРИВАЛ. Выбери одну из пяти суккуб. С каждой можно поговорить (раз в день), подарить подарок (раз в день; любимый даёт больше близости), купить у неё улучшения и войти в её внутренний мир.\n\nЗАБЕГ. Мир суккубы — подземелье из 3 этажей с комнатами, коридорами, ямами (лава, вода, кислота, пустота), мостами и платформами. Двери запираются, пока в комнате враги. На 3-м этаже ждёт её босс. Золото остаётся навсегда, предметы только на забег.\n\nОТНОШЕНИЯ. Близость открывает новые темы, лавку, вечер вместе (даёт предмет на следующий забег) и главы её личной истории — они открываются за победу над её миром. День идёт после каждого забега.\n\nУПРАВЛЕНИЕ. WASD ходьба · мышь обзор · ЛКМ атака (клинок отбивает снаряды) · Пробел прыжок · Shift/ПКМ рывок · E сундук · H зелье · 1-3 или колесо оружие · Esc курсор · Backspace прервать забег.\nВ меню: цифры, мышь, Пробел, Esc."
	_txt(Vector2(s.x * 0.12, s.y * 0.08), t, 20, Color.WHITE, s.x * 0.76)
	_draw_menu(s.x * 0.5 - 160.0, s.y - 90.0, 320.0, 52.0, Color(0.6, 0.7, 1.0))

func _draw_plain(s: Vector2) -> void:
	_draw_bg(s, Color(1.0, 0.3, 0.3))
	_txt(Vector2(0, s.y * 0.28), dlg, 28, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_menu(s.x * 0.5 - 200.0, s.y * 0.42, 400.0, 52.0, Color(1.0, 0.3, 0.3))

func _draw_hub(s: Vector2) -> void:
	_draw_bg(s, Color(0.9, 0.5, 1.0))
	_txt(Vector2(0, 26), "ПРИВАЛ — к кому подойти?", 32, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
	var cw := minf((s.x - 80.0) / 5.0, 240.0)
	var x0 := (s.x - cw * 5.0) * 0.5
	var y0 := s.y * 0.16
	var ch := s.y * 0.62
	var mp := overlay.get_local_mouse_position()
	for i in 5:
		var g := GIRLS[i]
		var acc: Color = g["c"]
		var r := Rect2(x0 + cw * float(i) + 6.0, y0, cw - 12.0, ch)
		rects.append(r)
		var hov := r.has_point(mp)
		overlay.draw_rect(r, Color(acc.r * 0.22, acc.g * 0.22, acc.b * 0.22, 0.95) if hov else Color(0.07, 0.04, 0.1, 0.94))
		overlay.draw_rect(r, acc if hov else acc.darkened(0.5), false, 3.0 if hov else 2.0)
		var ps := r.size.x - 36.0
		overlay.draw_texture_rect(portraits[i], Rect2(r.position + Vector2(18, 16 + sin(_t * 1.6 + float(i)) * 3.0), Vector2(ps, ps)), false)
		var ty := r.position.y + ps + 30.0
		_txt(Vector2(r.position.x, ty), str(g["n"]), 24, acc, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_txt(Vector2(r.position.x, ty + 30.0), str(g["t"]), 14, Color(0.8, 0.75, 0.88), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		var tier := _tier(i)
		for h in 3:
			_heart(Vector2(r.position.x + r.size.x * 0.5 + (float(h) - 1.0) * 28.0, ty + 62.0), 22.0, acc if h < tier else Color(0.2, 0.15, 0.25))
		var nxt := 99 if tier >= 3 else int(TIER_AT[tier])
		var prev := 0 if tier == 0 else int(TIER_AT[tier - 1])
		var fr := 1.0 if tier >= 3 else clampf(float(_g("aff", i) - prev) / float(nxt - prev), 0.0, 1.0)
		overlay.draw_rect(Rect2(r.position.x + 20, ty + 86.0, r.size.x - 40, 6), Color(0.15, 0.1, 0.2))
		overlay.draw_rect(Rect2(r.position.x + 20, ty + 86.0, (r.size.x - 40) * fr, 6), acc)
		_txt(Vector2(r.position.x, ty + 98.0), "%s · побед %d" % [g["world"], _g("wins", i)], 13, Color(0.75, 0.7, 0.85), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		if _talk_ready(i) or _g("gday", i) != int(sv["day"]):
			overlay.draw_circle(r.position + Vector2(r.size.x - 22, 22), 12.0, Color(1.0, 0.3, 0.4))
			_txt(r.position + Vector2(r.size.x - 29, 11), "!", 20, Color.WHITE)
	_draw_menu(s.x * 0.5 - 150.0 * 1.0, y0 + ch + 20.0, 300.0, 46.0, Color(0.9, 0.5, 1.0), 5)
	_txt(Vector2(0, s.y - 34), "«!» — сегодня можно поговорить или сделать подарок. День идёт после каждого забега.", 15, Color(0.75, 0.7, 0.85), s.x, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_vn(s: Vector2) -> void:
	var g := GIRLS[gi]
	var acc: Color = g["c"]
	_draw_bg(s, acc)
	var ps := minf(s.y * 0.46, s.x * 0.3)
	var pp := Vector2(s.x * 0.05, s.y * 0.08 + sin(_t * 1.6) * 3.0)
	overlay.draw_circle(pp + Vector2(ps, ps) * 0.5, ps * 0.66, Color(acc.r, acc.g, acc.b, 0.13))
	overlay.draw_rect(Rect2(pp - Vector2(8, 8), Vector2(ps + 16, ps + 16)), Color(0.06, 0.03, 0.08, 0.96))
	overlay.draw_rect(Rect2(pp - Vector2(8, 8), Vector2(ps + 16, ps + 16)), acc, false, 3.0)
	overlay.draw_texture_rect(portraits[gi], Rect2(pp, Vector2(ps, ps)), false)
	var ny := pp.y + ps + 24.0
	_txt(Vector2(pp.x - 8.0, ny), str(g["n"]), 30, acc, ps + 16.0, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(pp.x - 8.0, ny + 36.0), str(g["t"]), 16, Color(0.85, 0.8, 0.92), ps + 16.0, HORIZONTAL_ALIGNMENT_CENTER)
	var tier := _tier(gi)
	for h in 3:
		_heart(Vector2(pp.x + ps * 0.5 + (float(h) - 1.0) * 34.0, ny + 76.0), 28.0, acc if h < tier else Color(0.2, 0.15, 0.25))
	_txt(Vector2(pp.x - 8.0, ny + 98.0), "Близость %d  ·  Мир: %s (%s)  ·  Побед: %d" % [_g("aff", gi), g["world"], g["pn"], _g("wins", gi)], 14, Color(0.75, 0.7, 0.85), ps + 16.0, HORIZONTAL_ALIGNMENT_CENTER)
	var bx := pp.x + ps + 50.0
	var bw := s.x - bx - 40.0
	var by := s.y * 0.07
	var bh := s.y * 0.38
	overlay.draw_rect(Rect2(bx, by, bw, bh), Color(0.06, 0.03, 0.08, 0.95))
	overlay.draw_rect(Rect2(bx, by, bw, bh), acc, false, 3.0)
	_txt(Vector2(bx + 22, by + 18), dlg.substr(0, int(dchars)), 22, Color(0.97, 0.94, 1.0), bw - 44.0)
	_draw_menu(bx, by + bh + 16.0, bw, 46.0, acc)

func _draw_hud(s: Vector2) -> void:
	var c := s * 0.5
	var wc := Color(1, 1, 1, 0.85)
	overlay.draw_line(c + Vector2(-9, 0), c + Vector2(-3, 0), wc, 2.0)
	overlay.draw_line(c + Vector2(9, 0), c + Vector2(3, 0), wc, 2.0)
	overlay.draw_line(c + Vector2(0, -9), c + Vector2(0, -3), wc, 2.0)
	overlay.draw_line(c + Vector2(0, 9), c + Vector2(0, 3), wc, 2.0)
	if hurt > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0, 0, hurt * 0.35))
	if flash > 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(0.8, 0.6, 1.0, flash * 0.3))
	var g := GIRLS[gi]
	var bars := [[hp, float(S.maxhp), Color(0.9, 0.15, 0.25), 22.0, 16.0], [mana, float(S.maxmana), Color(0.25, 0.55, 1.0), 12.0, 44.0], [stam, MAX_STAM, Color(0.3, 0.85, 0.4), 12.0, 62.0]]
	for b in bars:
		overlay.draw_rect(Rect2(20, b[4], 240, b[3]), Color(0, 0, 0, 0.6))
		overlay.draw_rect(Rect2(20, b[4], 240.0 * clampf(float(b[0]) / float(b[1]), 0.0, 1.0), b[3]), b[2])
	_txt(Vector2(26, 16), "HP %d/%d" % [hp, int(S.maxhp)], 16)
	_txt(Vector2(20, 82), "%s · этаж %d/%d\nЗолото %d · Зелья [H] %d · Щит %d\nОружие: %s · Убито %d\nПрыжок — Пробел" % [g["world"], floor_n, FLOORS, int(sv["gold"]), potions, shield, W[owned[wi]]["n"], kills], 15)
	var names: Array[String] = []
	for id in items:
		names.append(str(ITEMS[id][0]))
	_txt(Vector2(20, s.y - 30.0 - 20.0 * float(names.size())), "\n".join(names), 14, Color(1, 1, 1, 0.85))
	if ban_t > 0.0:
		_txt(Vector2(0, s.y * 0.14), ban_s, 28, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
	if near_chest:
		_txt(Vector2(0, s.y * 0.62), "[E] Открыть сундук", 22, Color(1, 0.9, 0.4), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	var org := Vector2(s.x - 160.0, 40.0)
	for co: Vector2i in rooms.keys():
		var r: Dictionary = rooms[co]
		var show := bool(r["visited"]) or bool(S.map)
		if not show:
			for d in DIRS:
				if rooms.has(co + d) and bool((rooms[co + d] as Dictionary)["visited"]):
					show = true
		if not show:
			continue
		var col := Color(0.7, 0.7, 0.75) if bool(r["visited"]) else Color(0.3, 0.3, 0.38)
		match str(r["type"]):
			"boss": col = Color(0.95, 0.2, 0.25)
			"treasure": col = Color(1.0, 0.8, 0.2)
			"start": col = Color(0.4, 0.85, 0.5)
		var p := org + Vector2(co) * 18.0
		overlay.draw_rect(Rect2(p, Vector2(15, 15)), col)
		if co == cur_room:
			overlay.draw_rect(Rect2(p - Vector2(2, 2), Vector2(19, 19)), Color.WHITE, false, 2.0)
	for e: Dictionary in enemies:
		if bool(e["boss"]):
			var ratio := clampf(float(e["hp"]) / float(e["mhp"]), 0.0, 1.0)
			var bp := Vector2(c.x - 240.0, s.y - 50.0)
			overlay.draw_rect(Rect2(bp, Vector2(480, 14)), Color(0, 0, 0, 0.6))
			overlay.draw_rect(Rect2(bp, Vector2(480.0 * ratio, 14)), Color(0.9, 0.15, 0.3))

func _process(_d: float) -> void:
	overlay.queue_redraw()
