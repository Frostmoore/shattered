extends Node
# [redesign-v2 Fase 16i] Indice dei template JSON salvati dal CityBuilder.
# Scansiona res://data/cities/*.json all'avvio e categorizza per location_type:
# - capitals (city + capital=true): dict signoria_id → template
# - settlements (city non-capitale o settlement): lista
# - dungeon_entrances: lista
# - wilds_by_subtype: dict sub_type → lista
#
# Usato da WorldGenerator (placement manuale prima del procedurale) e da
# LocationRegistry (caricamento mappa locale al primo ingresso).

const TEMPLATE_DIR: String = "res://data/cities/"

var capitals_by_signoria: Dictionary = {}   # signoria_id (String) → template Dictionary
var settlements: Array          = []        # [template]
var dungeon_entrances: Array    = []        # [template]
var wilds_by_subtype: Dictionary = {        # sub_type → [template]
	"bandit_camp": [],
	"creature_lair": [],
	"surface_ruins": [],
}

# Cache path → template (per LocationRegistry quando carica al volo)
var _by_id: Dictionary = {}                 # template_id → template


func _ready() -> void:
	reload()


func reload() -> void:
	capitals_by_signoria.clear()
	settlements.clear()
	dungeon_entrances.clear()
	wilds_by_subtype = {
		"bandit_camp": [],
		"creature_lair": [],
		"surface_ruins": [],
	}
	_by_id.clear()

	var dir: DirAccess = DirAccess.open(TEMPLATE_DIR)
	if dir == null:
		print("[CustomTemplateRegistry] dir non trovata: ", TEMPLATE_DIR)
		return
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	var n_loaded: int = 0
	while fname != "":
		if fname.ends_with(".json") and not dir.current_is_dir():
			var path: String = TEMPLATE_DIR + fname
			var t: Dictionary = _load_json(path)
			if not t.is_empty():
				t["_source_path"] = path
				_index(t)
				n_loaded += 1
		fname = dir.get_next()
	dir.list_dir_end()
	print("[CustomTemplateRegistry] caricati %d template (%d capitali, %d settlements, %d dungeon, %d wild)" % [
		n_loaded, capitals_by_signoria.size(), settlements.size(), dungeon_entrances.size(),
		(wilds_by_subtype["bandit_camp"] as Array).size()
			+ (wilds_by_subtype["creature_lair"] as Array).size()
			+ (wilds_by_subtype["surface_ruins"] as Array).size(),
	])


func _load_json(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not parsed is Dictionary:
		return {}
	return parsed as Dictionary


func _index(template: Dictionary) -> void:
	var lt: String = str(template.get("location_type", "settlement"))
	var tid: String = str(template.get("id", ""))
	if tid != "":
		_by_id[tid] = template
	match lt:
		"city":
			if bool(template.get("capital", false)):
				var sig: String = str(template.get("signoria", ""))
				if sig != "":
					capitals_by_signoria[sig] = template
				else:
					push_warning("[CustomTemplateRegistry] capital '%s' senza signoria — ignorato" % tid)
			else:
				# Città non-capitale = settlement avanzato (es. città mercantili)
				settlements.append(template)
		"settlement":
			settlements.append(template)
		"dungeon_entrance":
			dungeon_entrances.append(template)
		"wild_bandit":
			(wilds_by_subtype["bandit_camp"] as Array).append(template)
		"wild_creature":
			(wilds_by_subtype["creature_lair"] as Array).append(template)
		"wild_ruins":
			(wilds_by_subtype["surface_ruins"] as Array).append(template)
		_:
			push_warning("[CustomTemplateRegistry] location_type sconosciuto '%s' su '%s'" % [lt, tid])


# ── API ───────────────────────────────────────────────────────────────────────

func has_any_capital() -> bool:
	return not capitals_by_signoria.is_empty()

func get_capital_for_signoria(sig: String) -> Dictionary:
	return capitals_by_signoria.get(sig, {}) as Dictionary

func get_all_capitals() -> Array:
	return capitals_by_signoria.values()

func get_all_settlements() -> Array:
	return settlements

func get_all_dungeon_entrances() -> Array:
	return dungeon_entrances

func get_wilds_for_subtype(sub: String) -> Array:
	return wilds_by_subtype.get(sub, []) as Array

func get_template_by_id(tid: String) -> Dictionary:
	return _by_id.get(tid, {}) as Dictionary
