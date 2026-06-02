extends Node

# FormRegistry: carica blueprint Transform da `res://data/forms/*.json`.

const FORM_DATA_ROOT := "res://data/forms/"

var _forms: Dictionary = {}   # id → blueprint Dictionary


func _ready() -> void:
	_scan_dir(FORM_DATA_ROOT)
	print("FormRegistry: caricati %d blueprint" % _forms.size())


func _scan_dir(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		var full: String = path + entry
		if dir.current_is_dir():
			if entry != "." and entry != "..":
				_scan_dir(full + "/")
		elif entry.ends_with(".json"):
			_load_file(full)
		entry = dir.get_next()
	dir.list_dir_end()


func _load_file(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if not file:
		push_error("FormRegistry: impossibile aprire " + path)
		return
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("FormRegistry: JSON non valido in " + path)
		return
	var d: Dictionary = parsed as Dictionary
	var id: String = str(d.get("id", ""))
	if id.is_empty():
		push_error("FormRegistry: id mancante in " + path)
		return
	_forms[id] = d


# ── API pubblica ──────────────────────────────────────────────────

func get_form(id: String) -> Dictionary:
	return _forms.get(id, {})


func has_form(id: String) -> bool:
	return _forms.has(id)


func get_all() -> Array:
	return _forms.values()


func count() -> int:
	return _forms.size()
