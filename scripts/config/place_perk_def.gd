@tool
class_name PlacePerkDef
extends Resource
## ЧЕМ ПОЛЕЗНО РАСЦВЕТШЕЕ МЕСТО. Файлы — res://config/place_perks/*.tres.
## Приюту польза назначается по имени файла: config/shelters → perk. Деревням достаются по кругу те, где стоит villages.

@export var enabled := true
@export var title := "Своя польза"                        ## как называется
@export_multiline var text := ""                          ## что показать, когда место расцвело
@export_enum("Богатый урожай", "Рецепт", "Крепкий сон", "Торговец", "Припасы в дорогу") var kind := 0
@export var villages := false                             ## бывает у деревень

@export_group("Богатый урожай")
@export var mats: Array[String] = []                      ## что ещё растёт в этом месте (id из config/materials)
@export var mats_n := Vector2i(2, 3)                      ## сколько каждого

@export_group("Рецепт")
@export var recipe := ""                                  ## имя файла рецепта из config/recipes без .tres

@export_group("Крепкий сон")
@export_range(1.0, 120.0, 1.0) var minutes := 15.0        ## сколько минут после отдыха здесь держится бодрость
@export_range(0.0, 20.0, 0.5) var stamina := 4.0          ## и сколько выносливости в секунду она добавляет

@export_group("Торговец")
@export var ask := "Покажи, что есть на продажу"          ## как это называется в разговоре

@export_group("Припасы в дорогу")
@export_range(0, 20) var torches := 3                     ## столько факелов лежит вместе с каждым урожаем
@export_range(0, 1000) var gold := 0                      ## и столько золота
