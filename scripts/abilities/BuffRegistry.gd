extends Node

# BuffRegistry: autoload che carica e indicizza tutti i buff permanenti dal
# filesystem `res://data/buffs/<class_id>/*.json`.
#
# I JSON con `kind: "ability"` sono ignorati (AbilityRegistry se ne occupa).

const BUFF_DATA_ROOT := "res://data/buffs/"

var _buffs:           Dictionary = {}   # id → data Dictionary
var _by_owner_class:  Dictionary = {}   # class_id → Array[Dictionary]
var _by_stack_group:  Dictionary = {}   # group → Array[Dictionary]
var _by_unlock_level: Dictionary = {}   # int → Array[Dictionary]


func _ready() -> void:
	_scan_dir(BUFF_DATA_ROOT)
	_validate_all()
	print("BuffRegistry: caricati %d buff" % _buffs.size())


# ── Loading ───────────────────────────────────────────────────────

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
		push_error("BuffRegistry: impossibile aprire " + path)
		return
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("BuffRegistry: JSON non valido in " + path)
		return
	var data: Dictionary = parsed as Dictionary
	if str(data.get("kind", "")) != "buff":
		return
	var id: String = str(data.get("id", ""))
	if id.is_empty():
		push_error("BuffRegistry: id mancante in " + path)
		return
	if _buffs.has(id):
		push_error("BuffRegistry: id duplicato '%s' in %s" % [id, path])
		return
	data["_path"] = path
	_buffs[id] = data

	_index(data, "owner_class", _by_owner_class)
	_index(data, "stack_group", _by_stack_group)

	var ul: int = int(data.get("unlock_level", 0))
	if not _by_unlock_level.has(ul):
		_by_unlock_level[ul] = []
	(_by_unlock_level[ul] as Array).append(data)


func _index(data: Dictionary, field: String, target: Dictionary) -> void:
	var key: String = str(data.get(field, ""))
	if key.is_empty():
		return
	if not target.has(key):
		target[key] = []
	(target[key] as Array).append(data)


# ── Validation ────────────────────────────────────────────────────

func _validate_all() -> void:
	var fe: Node = get_node_or_null("/root/FormulaEvaluator")
	var total_errors: int = 0
	for id: String in _buffs:
		var d: Dictionary = _buffs[id]
		var result: Dictionary = AbilityValidator.validate_entry(d, str(d.get("_path", id)), fe)
		if not bool(result.get("ok", false)):
			for e: String in (result.get("errors", []) as Array):
				push_error("BuffRegistry: " + e)
				total_errors += 1
	if total_errors == 0:
		print("BuffRegistry: validation OK")
	else:
		push_error("BuffRegistry: %d errori di validazione" % total_errors)


# ── API pubblica ──────────────────────────────────────────────────

func get_buff(id: String) -> Dictionary:
	return _buffs.get(id, {})


func has_buff(id: String) -> bool:
	return _buffs.has(id)


func get_by_owner_class(class_id: String) -> Array:
	return (_by_owner_class.get(class_id, []) as Array).duplicate()


func get_by_stack_group(group: String) -> Array:
	return (_by_stack_group.get(group, []) as Array).duplicate()


func get_by_unlock_level(level: int) -> Array:
	return (_by_unlock_level.get(level, []) as Array).duplicate()


# Buff della classe sbloccati fino a `class_level` (1-10).
func get_for_class_at_level(class_id: String, class_level: int) -> Array:
	var result: Array = []
	for d: Dictionary in _by_owner_class.get(class_id, []) as Array:
		var ul: int = int(d.get("unlock_level", 0))
		if ul <= class_level:
			result.append(d)
	return result


func get_display_name(id: String) -> String:
	var raw: String = str(_buffs.get(id, {}).get("name", id))
	return LocaleManager.t_or("BUFF_" + id.to_upper() + "_NAME", raw)


func get_display_desc(id: String) -> String:
	var raw: String = str(_buffs.get(id, {}).get("desc", ""))
	return LocaleManager.t_or("BUFF_" + id.to_upper() + "_DESC", raw)


func get_all() -> Array:
	return _buffs.values()


func count() -> int:
	return _buffs.size()
