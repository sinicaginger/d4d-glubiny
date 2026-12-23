class_name SkillTreeDef
extends Resource
## ДЕРЕВО УМЕНИЙ КЛАССА: config/skills/<класс>.tres. Указано у класса: config/classes/<класс>.tres → skill_tree.
## Узел — SkillDef: где стоит (tree_pos), от чего идёт линия (needs), что делает. Добавить узел — ещё один элемент в skills.

@export var title := "Умения"
@export var branches: Array[String] = []         ## подписи веток над деревом
@export var branch_x: Array[float] = []          ## над каким столбцом стоит каждая подпись
@export var skills: Array[SkillDef] = []
