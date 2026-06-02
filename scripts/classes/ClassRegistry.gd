extends Node

const CLASS_DATA_ROOT := "res://data/classes/"
const TIER_DIRS       := ["tier0", "tier1", "tier2", "tier3", "tier4", "tier5", "tier6"]

var _classes: Dictionary = {}  # id → data Dictionary


func _ready() -> void:
	_load_all()
	ClassValidator.validate(_classes)
	# [§17] Cross-check coverage abilità/buff + reachability T5 (deferred
	# di un frame così AbilityRegistry/BuffRegistry sono pronti).
	call_deferred("_validate_coverage")


func _validate_coverage() -> void:
	ClassValidator.validate_coverage(_classes, get_tree())


func _load_all() -> void:
	for tier_dir: String in TIER_DIRS:
		var path: String = CLASS_DATA_ROOT + tier_dir + "/"
		var dir: DirAccess = DirAccess.open(path)
		if dir == null:
			push_error("ClassRegistry: directory non trovata: " + path)
			continue
		dir.list_dir_begin()
		var entry: String = dir.get_next()
		while entry != "":
			if not dir.current_is_dir() and entry.ends_with(".json"):
				_load_file(path + entry)
			entry = dir.get_next()
		dir.list_dir_end()
	print("ClassRegistry: caricate %d classi" % _classes.size())


func _load_file(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if not file:
		push_error("ClassRegistry: impossibile aprire " + path)
		return
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("ClassRegistry: JSON non valido in " + path)
		return
	var data: Dictionary = parsed as Dictionary
	var id: String = str(data.get("id", ""))
	if id == "":
		push_error("ClassRegistry: id mancante in " + path)
		return
	_classes[id] = data


# ── API pubblica ──────────────────────────────────────────────────────────────

func get_class_data(id: String) -> Dictionary:
	return _classes.get(id, {})


func get_display_name(id: String) -> String:
	var raw: String = str(_classes.get(id, {}).get("name", id))
	return LocaleManager.t_or("CLASS_" + id.to_upper() + "_NAME", raw)


func get_display_desc(id: String) -> String:
	var raw: String = str(_classes.get(id, {}).get("desc", ""))
	return LocaleManager.t_or("CLASS_" + id.to_upper() + "_DESC", raw)


# [17a] Nuovo schema dual passive+active.

func get_passive_data(id: String) -> Dictionary:
	var data: Dictionary = _classes.get(id, {}) as Dictionary
	var p: Variant = data.get("passive", {})
	return p as Dictionary if p is Dictionary else {}


func get_active_data(id: String) -> Dictionary:
	var data: Dictionary = _classes.get(id, {}) as Dictionary
	var a: Variant = data.get("active", {})
	return a as Dictionary if a is Dictionary else {}


func get_display_passive_name(id: String) -> String:
	var raw: String = str(get_passive_data(id).get("name", ""))
	return LocaleManager.t_or("CLASS_" + id.to_upper() + "_PASSIVE_NAME", raw)


func get_display_passive_desc(id: String) -> String:
	var raw: String = str(get_passive_data(id).get("desc", ""))
	return LocaleManager.t_or("CLASS_" + id.to_upper() + "_PASSIVE_DESC", raw)


func get_display_active_name(id: String) -> String:
	var raw: String = str(get_active_data(id).get("name", ""))
	return LocaleManager.t_or("CLASS_" + id.to_upper() + "_ACTIVE_NAME", raw)


func get_display_active_desc(id: String) -> String:
	var raw: String = str(get_active_data(id).get("desc", ""))
	return LocaleManager.t_or("CLASS_" + id.to_upper() + "_ACTIVE_DESC", raw)


func has_implemented_active(id: String) -> bool:
	var a: Dictionary = get_active_data(id)
	var impl: Variant = a.get("implementation", {})
	return impl is Dictionary and str((impl as Dictionary).get("status", "")) == "implemented"


func has_implemented_passive(id: String) -> bool:
	var p: Dictionary = get_passive_data(id)
	var impl: Variant = p.get("implementation", {})
	return impl is Dictionary and str((impl as Dictionary).get("status", "")) == "implemented"


# [17a] Helper formattazione cost dell'attiva.
# cost = {"stamina": 5, "mp": 0, ...} → "5 ST" oppure "" se vuoto.
func format_active_cost(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for k: String in ["stamina", "mp", "hp", "charges"]:
		var v: int = int(cost.get(k, 0))
		if v <= 0:
			continue
		match k:
			"stamina": parts.append(LocaleManager.t("CLASS_COST_STAMINA", {"value": v}))
			"mp":      parts.append(LocaleManager.t("CLASS_COST_MP",      {"value": v}))
			"hp":      parts.append(LocaleManager.t("CLASS_COST_HP",      {"value": v}))
			"charges": parts.append(LocaleManager.t("CLASS_COST_CHARGES", {"value": v}))
	if parts.is_empty():
		return ""
	return LocaleManager.t("CLASS_COST_LINE", {"parts": " + ".join(parts)})


# [17a] Helper formattazione cooldown dell'attiva.
func format_active_cooldown(cd: Dictionary) -> String:
	var t: String = str(cd.get("type", "none"))
	var v: int    = int(cd.get("value", 0))
	var label: String
	match t:
		"none":       return ""
		"per_combat": label = LocaleManager.t("CLASS_CD_PER_COMBAT")
		"per_floor":  label = LocaleManager.t("CLASS_CD_PER_FLOOR")
		"per_run":    label = LocaleManager.t("CLASS_CD_PER_RUN")
		"turns":      label = LocaleManager.t("CLASS_CD_TURNS", {"value": v})
		_:            label = "%s %d" % [t, v]
	return LocaleManager.t("CLASS_CD_LINE", {"value": label})


func get_all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for tier: int in range(0, 7):
		for data: Dictionary in _classes.values():
			if int(data.get("tier", 0)) == tier:
				result.append(data)
	return result


func get_by_tier(tier: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for data: Dictionary in _classes.values():
		if int(data.get("tier", 0)) == tier:
			result.append(data)
	return result


# [17a] Tutte le 60 classi sono "designate" e selezionabili. Lo stato di
# implementazione passive/active è informativo (mostrato nei tooltip come
# "(da implementare)") ma non gate il picker. Le fasi 17c-17e implementeranno
# gli script mancanti.
func get_implemented() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for data: Dictionary in _classes.values():
		result.append(data)
	return result


func has_class_id(id: String) -> bool:
	return _classes.has(id)


# [redesign-v2 Fase 16l] Branching tree: ogni classe ha un campo `evolves_to`
# che lista gli id delle classi successive raggiungibili. T0 (contadino) →
# tutte le T1; T6 (divinita) non ha evoluzioni.
func get_evolutions(class_id: String) -> Array[String]:
	var data: Dictionary = _classes.get(class_id, {}) as Dictionary
	var raw: Variant = data.get("evolves_to", [])
	var result: Array[String] = []
	if raw is Array:
		for v: Variant in (raw as Array):
			result.append(str(v))
	return result


# Restituisce true se `to_class` è una evoluzione legale di `from_class`.
func can_evolve(from_class: String, to_class: String) -> bool:
	return get_evolutions(from_class).has(to_class)


# [M10] Catena di evoluzione da "contadino" (T0) fino a `class_id`, inclusi.
# BFS sull'albero `evolves_to`. Ritorna [] se non raggiungibile.
func get_evolution_chain(class_id: String) -> Array[String]:
	if class_id == "contadino":
		return ["contadino"]
	var queue: Array = [["contadino"]]
	var seen: Dictionary = {"contadino": true}
	while not queue.is_empty():
		var path: Array = queue.pop_front()
		var last: String = str(path.back())
		for nxt: String in get_evolutions(last):
			if nxt == class_id:
				var result: Array[String] = []
				for p: Variant in path:
					result.append(str(p))
				result.append(class_id)
				return result
			if not seen.has(nxt):
				seen[nxt] = true
				queue.append(path + [nxt])
	# Non in catena (es. classe di partenza non-contadino): solo se stessa.
	var solo: Array[String] = [class_id]
	return solo
