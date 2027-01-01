@tool
class_name UiLookDef
extends Resource
## ВИД МЕНЮ, ОКОН И ИГРОВОГО ЭКРАНА: чёрное прозрачное стекло с белыми буквами (или белое с тёмными), или белые буквы прямо на мире.
## Файл — config/ui_look.tres, в пульте: P → «Мир» → «Экран и звук» → «★ Вид меню и окон». Всё меняется сразу.
## Делает это scripts/ui/ui_look.gd: сами окна о новом виде не знают, их цвета переводят шейдеры scenes/ui/light_*.gdshader.
## Сам пульт (P) всегда прежний: в нём должно быть видно, даже если цвета выбраны неудачно.

## вкл — светлый вид; выкл — всё как раньше, тёмное
@export var enabled := true
@export_enum("Прежний тёмный", "Воздух — белые буквы без окон", "Молочное стекло") var menu := 1      ## ГЛАВНОЕ МЕНЮ
@export_enum("Прежний тёмный", "Воздух — белые буквы без окон", "Молочное стекло") var windows := 1   ## ОКНА: инвентарь, крафт, бестиарий, настройки, разговор
@export_enum("Прежний тёмный", "Воздух — белые буквы без окон", "Молочное стекло") var hud := 1       ## ИГРОВОЙ ЭКРАН: полоски, карта, цель, нижний ряд

@export_group("Цвета стекла")
@export var ink := Color(1, 1, 1)                     ## БУКВЫ на стекле (для белых окон — тёмно-синие: 0.1, 0.15, 0.29)
@export var paper := Color(0.02, 0.02, 0.04)          ## ЦВЕТ окон: чёрное стекло (белые окна — 0.97, 0.98, 1.0)
@export_range(0.3, 1.0, 0.01) var paper_solid := 0.6  ## насколько плотные окна: меньше — прозрачнее, но хуже читается
@export_range(0.2, 1.0, 0.01) var hud_solid := 0.5    ## то же для плашек на игровом экране
@export var accent := Color(0.42, 0.62, 0.95)         ## ромбик у выбранного
@export var gold := Color(0.6, 0.41, 0.06)            ## золото и всё жёлтое на светлом

@export_group("Цвета «Воздуха»")
@export var air_ink := Color(1, 1, 1)                 ## БУКВЫ прямо на мире
@export var air_shadow := Color(0.1, 0.16, 0.4, 0.75) ## мягкая тень под ними: гуще — читается лучше

@export_group("Яркость и свет")
@export_range(0.5, 1.5, 0.01) var bright := 1.0       ## ЯРКОСТЬ окон: больше — белее, меньше — спокойнее
@export_range(0.0, 1.5, 0.05) var glow := 0.7         ## свечение вокруг окон
@export_range(0.0, 1.0, 0.01) var veil := 0.22        ## светлая дымка на мире под окнами
@export_range(0, 200, 1) var motes := 46              ## точки света в меню и инвентаре, штук
@export_range(0.3, 3.0, 0.1) var mote_size := 1.0     ## их размер
@export_range(0, 12, 1) var feathers := 0             ## перья, штук

@export_group("Полоски HP, ST и MP")
## СТИЛЬ полосок (рисует scripts/ui/bar_styles.gd)
@export_enum("Ровные с огоньком", "Градиент с первого рисунка", "Яркий градиент", "Перелив в соседний цвет", "Из прозрачного", "Стеклянная капсула", "Скошенные", "Дольки", "Тонкая нить с ромбиком") var bar_style := 0
@export var hp := Color(0.93, 0.24, 0.4)              ## HP
@export var st := Color(0.95, 0.63, 0.1)              ## ST
@export var mp := Color(0.2, 0.5, 0.98)               ## MP
@export var xp := Color(0.35, 0.75, 0.35)             ## XP
@export_range(1.0, 14.0, 0.5) var bar := 5.0          ## толщина полосок, px (у каждого стиля своя доля от неё)
@export_range(12, 30, 1) var bar_font := 18           ## размер букв и цифр

@export_group("Главное меню: расстояния")
@export var title_line := true                        ## линия с ромбиком под названием игры (в «Воздухе»: меню и пауза)
@export_range(0, 30, 1) var menu_gap := 0             ## просвет между кнопками, px
@export_range(18, 40, 1) var menu_font := 25         ## размер букв на кнопках главного меню и паузы
@export_range(28, 70, 1) var menu_row := 40           ## высота кнопки, px
@export_range(240, 600, 10) var menu_width := 340     ## ширина окна с кнопками, px

@export_group("Вкладки сверху: расстояния")
@export_range(0, 80, 1) var tabs_top := 10            ## отступ от верхнего края, px
@export_range(0, 60, 1) var tabs_gap := 6             ## просвет между вкладками, px
@export_range(0, 80, 1) var tabs_under := 10          ## от вкладок до окна под ними, px

@export_group("Инвентарь")
@export var hero_center := true                       ## герой в своём окне, вещи по бокам, характеристики под рюкзаком (без галочки — прежние ячейки)
@export_range(0, 120, 1) var inv_gap := 16            ## между окном героя и рюкзаком, px
@export_range(10, 60, 1) var inv_pad := 24            ## отступ от края окна до ячеек, px
@export_range(2, 30, 1) var inv_cells := 10           ## между ячейками рюкзака вбок, px
@export_range(2, 30, 1) var inv_cells_down := 7       ## между рядами рюкзака, px
@export_range(28, 90, 1) var inv_worn := 60           ## между надетыми вещами сверху вниз, px (там же подпись)
@export_range(0, 10, 1) var inv_rows := 2             ## между строками характеристик, px

@export_group("Крафт и бестиарий: расстояния")
@export_range(0, 300, 1) var cards_side := 20         ## окно не ближе стольких px к бокам экрана
@export_range(0, 200, 1) var cards_bottom := 18       ## и к нижнему краю, px
@export_range(900, 1800, 10) var cards_wide := 1240   ## шире этого окно не бывает, px
@export_range(560, 1100, 10) var cards_tall := 760    ## выше этого окно не бывает, px
@export_range(4, 50, 1) var cards_pad := 16           ## отступ от края окна до карточек, px
@export_range(0, 50, 1) var cards_gap := 14           ## между карточками, px
@export_range(8, 120, 1) var cards_tabs := 34         ## между разделами над карточками, px

@export_group("Заметки: расстояния")
@export_range(900, 1500, 10) var notes_wide := 1120   ## ширина окна, px
@export_range(560, 800, 10) var notes_tall := 610     ## высота окна, px
@export_range(0, 50, 1) var notes_gap := 14           ## между карточками, px
@export_range(0, 40, 1) var notes_rows := 8           ## между темами слева, px
@export_range(0, 80, 1) var notes_side := 22          ## от тем до карточек, px

@export_group("Пауза и настройки: расстояния")
@export var pause_title := Vector2i.ZERO              ## пауза: сдвиг названия игры (вправо, вниз), px
@export var pause_move := Vector2i.ZERO               ## пауза: сдвиг кнопок, px (просвет и высота кнопок — те же, что в главном меню)
@export_range(0, 600, 1) var set_side := 40           ## настройки: отступ от правого края экрана, px
@export_range(-150, 150, 1) var set_down := 0         ## настройки: ниже (или выше, если меньше нуля), px
@export_range(560, 1000, 10) var set_wide := 640      ## настройки: ширина, px
@export_range(0, 24, 1) var set_rows := 8             ## настройки: между строками, px
@export_range(0, 40, 1) var set_tabs := 0             ## настройки: между разделами, px

@export_group("Полоски друзей")
@export var friends_move := Vector2i.ZERO             ## сдвиг только друзей (вправо, вниз), px; HP, ST и MP стоят на месте
@export_range(0.6, 2.5, 0.05) var friends_size := 1.0 ## размер: полоска, мордочка и буквы вместе (1.5 — в полтора раза больше)
@export_range(0, 60, 1) var friends_gap := 4          ## просвет между друзьями, px

@export_group("Подвинуть части экрана (вправо, вниз), px")
@export var bars_move := Vector2i.ZERO                ## HP, ST, MP и друзья вместе (только друзья — «Полоски друзей»)
@export var place_move := Vector2i.ZERO               ## время и место сверху
@export var map_move := Vector2i.ZERO                 ## мини-карта
@export var goal_move := Vector2i.ZERO                ## цель под картой
@export var hotbar_move := Vector2i.ZERO              ## нижний ряд вещей
@export var hints_move := Vector2i.ZERO               ## подсказки справа внизу
@export var title_move := Vector2i.ZERO               ## главное меню: название игры
@export var buttons_move := Vector2i.ZERO             ## главное меню: кнопки
