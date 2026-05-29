extends Node
# [redesign-v2 Fase 13] Autoload. Carica le ricette di crafting da
# `data/crafting/recipes/*.json`. Indicizzate per vendor_type per accesso
# rapido dal vendor crafter menu.

const DATA_ROOT: String = "res://data/crafting/recipes"

var _recipes: Dictionary = {}                # recipe_id → Dictionary
var _by_vendor_type: Dictionary = {}         # vendor_type → Array of recipes
var _by_category: Dictionary = {}            # "weapon"/"armor" → Array of recipes


func _ready() -> void:
	_scan_dir(DATA_ROOT)
	print("[CraftingDB] loaded %d recipes" % _recipes.size())


func _scan_dir(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		push_warning("CraftingDB: directory not found: " + path)
		return
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if dir.current_is_dir() and fname != "." and fname != "..":
			_scan_dir(path + "/" + fname)
		elif fname.ends_with(".json"):
			_load_file(path + "/" + fname)
		fname = dir.get_next()
	dir.list_dir_end()


func _load_file(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("CraftingDB: cannot open " + path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		push_error("CraftingDB: invalid JSON in " + path)
		return
	_index(parsed as Dictionary)


func _index(d: Dictionary) -> void:
	var id: String = str(d.get("id", ""))
	if id == "":
		push_error("CraftingDB: missing id")
		return
	_recipes[id] = d
	var vt: String = str(d.get("required_vendor_type", ""))
	if vt != "":
		if not _by_vendor_type.has(vt):
			_by_vendor_type[vt] = []
		(_by_vendor_type[vt] as Array).append(d)
	var cat: String = str(d.get("category", ""))
	if cat != "":
		if not _by_category.has(cat):
			_by_category[cat] = []
		(_by_category[cat] as Array).append(d)


# ── API pubblica ──────────────────────────────────────────────────────────────

func get_recipe(id: String) -> Dictionary:
	return _recipes.get(id, {})


func get_recipes_for_vendor(vendor_type: String) -> Array:
	return _by_vendor_type.get(vendor_type, [])


func get_all_recipes() -> Array:
	return _recipes.values()
