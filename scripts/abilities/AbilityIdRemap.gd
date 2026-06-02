extends Node

# AbilityIdRemap: autoload che gestisce la rimappatura degli ID di
# ability/buff cambiati tra content_version diverse. Caricato da
# `res://data/migrations/ability_id_remap.json`.
#
# Quando SaveManager carica un save con un id non più esistente, consulta
# questa mappa per redirezionarlo prima di emettere un errore. Se nessun
# remap è presente, l'id originale è restituito invariato (caller
# verifica la sua esistenza separatamente).

const REMAP_FILE := "res://data/migrations/ability_id_remap.json"

var _schema_version: int        = 0
var _remap:          Dictionary = {}   # old_id → new_id


func _ready() -> void:
	_load()


func _load() -> void:
	var file: FileAccess = FileAccess.open(REMAP_FILE, FileAccess.READ)
	if not file:
		push_warning("AbilityIdRemap: file mancante " + REMAP_FILE + " (nessun remap attivo)")
		return
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("AbilityIdRemap: JSON non valido in " + REMAP_FILE)
		return
	var d: Dictionary = parsed as Dictionary
	_schema_version = int(d.get("schema_version", 0))
	var raw: Variant = d.get("remap", {})
	if raw is Dictionary:
		for k: String in (raw as Dictionary):
			_remap[k] = str((raw as Dictionary)[k])
	print("AbilityIdRemap: %d remap entries (schema v%d)" % [_remap.size(), _schema_version])


# ── API pubblica ──────────────────────────────────────────────────

# Risolve un id eventualmente deprecato. Se l'id ha un remap, ritorna il
# nuovo; altrimenti l'id originale (può essere ancora invalido — il
# caller deve verificare l'esistenza).
func remap(old_id: String) -> String:
	return str(_remap.get(old_id, old_id))


func has_remap(old_id: String) -> bool:
	return _remap.has(old_id)


func get_schema_version() -> int:
	return _schema_version


func get_all_remaps() -> Dictionary:
	return _remap.duplicate()
