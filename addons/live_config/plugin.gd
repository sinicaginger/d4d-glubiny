@tool
extends EditorPlugin
# Ctrl+S сохраняет открытую сцену, а ресурсы вроде config/world.tres ни в одной сцене не открыты —
# их правки остаются только в памяти редактора, и запущенная игра их не видит.
# Этот плагин, пока игра запущена, через полсекунды после правки сам сохраняет файл ресурса из config/
# (в том числе когда правишь вложенный ресурс — например, биом внутри world.tres).

var _dirty := {}      # путь файла → true
var _t := 0.0

func _enter_tree() -> void:
	EditorInterface.get_inspector().property_edited.connect(_on_edited)

func _exit_tree() -> void:
	var insp := EditorInterface.get_inspector()
	if insp.property_edited.is_connected(_on_edited):
		insp.property_edited.disconnect(_on_edited)

func _on_edited(_prop: String) -> void:
	if not EditorInterface.is_playing_scene():
		return
	var res := EditorInterface.get_inspector().get_edited_object() as Resource
	if res == null:
		return
	var path := res.resource_path.get_slice("::", 0)   # вложенный ресурс: «world.tres::Resource_meadow»
	if path.begins_with("res://config/") and path.ends_with(".tres"):
		_dirty[path] = true
		_t = 0.5

func _process(delta: float) -> void:
	if _dirty.is_empty():
		return
	_t -= delta
	if _t > 0.0:
		return
	for path: String in _dirty.keys():
		var r := load(path)   # из кэша редактора — тот самый, что правится в инспекторе
		if r != null:
			ResourceSaver.save(r, path)
	_dirty.clear()
