extends Node

# AbilityRegistry: autoload che carica e indicizza tutte le ability dal
# filesystem `res://data/abilities/<class_id>/*.json`.
#
# I JSON con `kind: "buff"` sono ignorati (BuffRegistry se ne occupa).
# La validazione formale è delegata ad AbilityValidator + FormulaEvaluator.

const ABILITY_DATA_ROOT := "res://data/abilities/"

var _abilities:        Dictionary = {}   # id → data Dictionary
var _by_owner_class:   Dictionary = {}   # class_id → Array[Dictionary]
var _by_archetype:     Dictionary = {}   # archetype → Array[Dictionary]
var _by_unlock_level:  Dictionary = {}   # int → Array[Dictionary]
var _by_slot_type:     Dictionary = {}   # slot_type → Array[Dictionary]


func _ready() -> void:
	_scan_dir(ABILITY_DATA_ROOT)
	_validate_all()
	print("AbilityRegistry: caricate %d abilità" % _abilities.size())


# ── Loading ───────────────────────────────────────────────────────

func _scan_dir(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		# Directory ancora inesistente: stato accettabile in M1a.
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
		push_error("AbilityRegistry: impossibile aprire " + path)
		return
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("AbilityRegistry: JSON non valido in " + path)
		return
	var data: Dictionary = parsed as Dictionary
	if str(data.get("kind", "")) != "ability":
		return
	var id: String = str(data.get("id", ""))
	if id.is_empty():
		push_error("AbilityRegistry: id mancante in " + path)
		return
	if _abilities.has(id):
		push_error("AbilityRegistry: id duplicato '%s' in %s" % [id, path])
		return
	data["_path"] = path
	_abilities[id] = data

	_index(data, "owner_class", _by_owner_class)
	_index(data, "archetype",   _by_archetype)
	_index(data, "slot_type",   _by_slot_type)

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
	for id: String in _abilities:
		var d: Dictionary = _abilities[id]
		var result: Dictionary = AbilityValidator.validate_entry(d, str(d.get("_path", id)), fe)
		if not bool(result.get("ok", false)):
			for e: String in (result.get("errors", []) as Array):
				push_error("AbilityRegistry: " + e)
				total_errors += 1

	# Cross-check: ogni upgrade_of punta a un id ability esistente nella
	# stessa owner_class.
	for id: String in _abilities:
		var d: Dictionary = _abilities[id]
		var uo: Variant = d.get("upgrade_of", null)
		if uo == null or str(uo) == "":
			continue
		var base_id: String = str(uo)
		if not _abilities.has(base_id):
			push_error("AbilityRegistry: '%s' upgrade_of='%s' non esiste" % [id, base_id])
			total_errors += 1
			continue
		var base: Dictionary = _abilities[base_id]
		if str(base.get("owner_class", "")) != str(d.get("owner_class", "")):
			push_error("AbilityRegistry: '%s' upgrade_of='%s' di owner_class diverso" % [id, base_id])
			total_errors += 1

	if total_errors == 0:
		print("AbilityRegistry: validation OK")
	else:
		push_error("AbilityRegistry: %d errori di validazione" % total_errors)


# ── API pubblica ──────────────────────────────────────────────────

func get_ability(id: String) -> Dictionary:
	return _abilities.get(id, {})


func has_ability(id: String) -> bool:
	return _abilities.has(id)


func get_by_owner_class(class_id: String) -> Array:
	return (_by_owner_class.get(class_id, []) as Array).duplicate()


func get_by_archetype(arch: String) -> Array:
	return (_by_archetype.get(arch, []) as Array).duplicate()


func get_by_slot_type(slot: String) -> Array:
	return (_by_slot_type.get(slot, []) as Array).duplicate()


func get_by_unlock_level(level: int) -> Array:
	return (_by_unlock_level.get(level, []) as Array).duplicate()


# Abilità della classe sbloccate fino a `class_level` (1-10).
func get_for_class_at_level(class_id: String, class_level: int) -> Array:
	var result: Array = []
	for d: Dictionary in _by_owner_class.get(class_id, []) as Array:
		var ul: int = int(d.get("unlock_level", 0))
		if ul <= class_level:
			result.append(d)
	return result


func get_display_name(id: String) -> String:
	var raw: String = str(_abilities.get(id, {}).get("name", id))
	return LocaleManager.t_or("ABILITY_" + id.to_upper() + "_NAME", raw)


func get_display_desc(id: String) -> String:
	var raw: String = str(_abilities.get(id, {}).get("desc", ""))
	return LocaleManager.t_or("ABILITY_" + id.to_upper() + "_DESC", raw)


func get_all() -> Array:
	return _abilities.values()


func count() -> int:
	return _abilities.size()
