extends Node

var _templates: Dictionary = {}


func _ready() -> void:
	_load_all()


func _load_all() -> void:
	var dir: DirAccess = DirAccess.open("res://data/quests/templates/")
	if dir == null:
		push_error("QuestTemplateDB: cannot open res://data/quests/templates/")
		return
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if fname.ends_with(".json"):
			_load_file("res://data/quests/templates/" + fname)
		fname = dir.get_next()
	dir.list_dir_end()
	print("QuestTemplateDB: loaded %d templates" % _templates.size())


func _load_file(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if not file:
		push_error("QuestTemplateDB: cannot read " + path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		push_error("QuestTemplateDB: invalid JSON in " + path)
		return
	var d: Dictionary = parsed as Dictionary
	var id: String = str(d.get("id", ""))
	if id == "":
		return
	_templates[id] = d


func get_template(id: String) -> Dictionary:
	return _templates.get(id, {})


func get_all() -> Array:
	return _templates.values()
