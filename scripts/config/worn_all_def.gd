@tool
class_name WornAllDef
extends Resource
## НАДЕТОЕ ВИДНО НА ГЕРОЕ: общее. Отдельная вещь — config/worn/<имя модели>.tres (WornDef). Правится при запущенной игре: P → «Мир» → «Герой».

@export var enabled := true                                ## надетые вещи видны на герое (без галочки — только внешность, выбранная при создании)
@export var head := true                                   ## видно то, что на голове
@export var body := true                                   ## видно то, что на теле
@export var feet := true                                   ## видна обувь
@export var amulet := true                                 ## видно украшение на шее
@export var hair_under := true                             ## шапка приминает волосы (без галочки причёска торчит сквозь неё)
@export_range(0.8, 1.4, 0.01) var hat_size := 1.0          ## все шапки крупнее или мельче, во сколько раз
