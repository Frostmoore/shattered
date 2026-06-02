extends Node

# SummonRegistry: carica blueprint summon da `res://data/summons/*.json`.

const SUMMON_DATA_ROOT := "res://data/summons/"

var _summons: Dictionary = {}   # id → blueprint Dictionary


func _ready() -> void:
	_scan_dir(SUMMON_DATA_ROOT)
	print("SummonRegistry: caricati %d blueprint" % _summons.size())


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
		push_error("SummonRegistry: impossibile aprire " + path)
		return
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("SummonRegistry: JSON non valido in " + path)
		return
	var d: Dictionary = parsed as Dictionary
	var id: String = str(d.get("id", ""))
	if id.is_empty():
		push_error("SummonRegistry: id mancante in " + path)
		return
	_summons[id] = d


# ── API pubblica ──────────────────────────────────────────────────

func get_summon(id: String) -> Dictionary:
	return _summons.get(id, {})


func has_summon(id: String) -> bool:
	return _summons.has(id)


func get_all() -> Array:
	return _summons.values()


func count() -> int:
	return _summons.size()
