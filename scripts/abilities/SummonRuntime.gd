extends Node

# SummonRuntime: gestisce lo spawn dei summon v5.
# Delega ad AllyManager.add_ally per il nodo concreto (riusa l'Ally
# scene esistente). Differenza vs i summon legacy 17a-e: i parametri
# sono letti dal blueprint JSON via SummonRegistry, e i valori
# (hp/attack) sono valutati da FormulaEvaluator.

const MAX_SPAWN_ATTEMPTS: int = 12


# Spawn di un summon dato il suo id (deve esistere in SummonRegistry).
# Ritorna true se spawned con successo. AI policy + lifetime sono
# riconosciute dal blueprint ma la loro logica fine è M3a+.
func spawn(summon_id: String) -> bool:
	if summon_id.is_empty():
		return false
	var reg: Node = get_node_or_null("/root/SummonRegistry")
	if reg == null:
		push_warning("SummonRuntime: SummonRegistry non disponibile")
		return false
	var bp: Dictionary = reg.call("get_summon", summon_id) as Dictionary
	if bp.is_empty():
		push_warning("SummonRuntime: blueprint '%s' non trovato" % summon_id)
		return false

	var spawn_tile: Vector2i = _find_spawn_tile(bp)
	if spawn_tile == Vector2i(-9999, -9999):
		_log_no_space(bp)
		return false

	var data: Dictionary = _build_ally_data(bp, spawn_tile)
	var am: Node = get_node_or_null("/root/AllyManager")
	if am == null:
		push_warning("SummonRuntime: AllyManager non disponibile")
		return false
	am.call("add_ally", data)
	return true


# Costruisce il Dictionary atteso da AllyManager.add_ally, valutando le
# formule scaling con FormulaEvaluator.
func _build_ally_data(bp: Dictionary, spawn_tile: Vector2i) -> Dictionary:
	var fe: Node = get_node_or_null("/root/FormulaEvaluator")
	var ctx: Dictionary = {}
	if fe != null:
		ctx = fe.call("make_ctx_from_gamestate") as Dictionary

	var scaling: Dictionary = bp.get("scaling", {}) as Dictionary
	var hp: int = 10
	var atk: int = 3
	if fe != null:
		if scaling.has("hp_formula"):
			hp = maxi(1, int(fe.call("evaluate", str(scaling["hp_formula"]), ctx)))
		if scaling.has("attack_formula"):
			atk = maxi(1, int(fe.call("evaluate", str(scaling["attack_formula"]), ctx)))

	var lifetime: Dictionary = bp.get("lifetime", {}) as Dictionary
	var turns_left: int = -1
	if str(lifetime.get("type", "")) == "turns":
		turns_left = int(lifetime.get("value", 0))

	var rules: Dictionary = bp.get("rules", {}) as Dictionary
	var persistent: bool = bool(rules.get("persists_between_floors", false))

	var data: Dictionary = {
		"ally_type":     str(bp.get("id", "summon")),
		"display_name":  str(bp.get("name", "Summon")),
		"max_hp":        hp,
		"hp":            hp,
		"attack":        atk,
		"defense":       int(scaling.get("defense", 0)),
		"position":      spawn_tile,
		"turns_left":    turns_left,
		"permanent":     persistent,
		"faction":       str(bp.get("faction", "player_summon")),
		"ai_policy":     str((bp.get("ai", {}) as Dictionary).get("type", "aggressive_protect_caster")),
	}
	return data


# Trova un tile valido secondo le regole `spawn` del blueprint.
# Modalità: "adjacent_free_tile" (default), "nearest_free_tile_within_3".
# Ritorna Vector2i(-9999, -9999) se nessuno trovato.
func _find_spawn_tile(bp: Dictionary) -> Vector2i:
	var map: Node = _get_map()
	if map == null:
		return Vector2i(-9999, -9999)
	var pp: Vector2i = GameState.player_position
	var spawn: Dictionary = bp.get("spawn", {}) as Dictionary
	var mode: String = str(spawn.get("mode", "adjacent_free_tile"))

	var found: Vector2i = _spawn_in_radius(map, pp, _radius_for_mode(mode))
	if found != Vector2i(-9999, -9999):
		return found

	var fb: String = str(spawn.get("fallback", ""))
	if not fb.is_empty():
		found = _spawn_in_radius(map, pp, _radius_for_mode(fb))
		if found != Vector2i(-9999, -9999):
			return found

	return Vector2i(-9999, -9999)


func _radius_for_mode(mode: String) -> int:
	match mode:
		"adjacent_free_tile":              return 1
		"nearest_free_tile_within_3":      return 3
		"nearest_free_tile_within_5":      return 5
		_:                                 return 1


func _spawn_in_radius(map: Node, center: Vector2i, radius: int) -> Vector2i:
	var attempts: int = 0
	for r: int in range(1, radius + 1):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if abs(dx) != r and abs(dy) != r:
					continue   # solo bordo del quadrato di raggio r
				attempts += 1
				if attempts > MAX_SPAWN_ATTEMPTS * 4:
					return Vector2i(-9999, -9999)
				var t: Vector2i = center + Vector2i(dx, dy)
				if not bool(map.call("is_walkable", t)):
					continue
				if map.call("get_entity_at", t) != null:
					continue
				return t
	return Vector2i(-9999, -9999)


func _log_no_space(bp: Dictionary) -> void:
	var name: String = str(bp.get("name", "Summon"))
	EventBus.notification_shown.emit(
		Notification.warning("Nessuno spazio libero per evocare %s." % name))


func _get_map() -> Node:
	var wm: Node = get_node_or_null("/root/WorldManager")
	return wm.call("get_current_map") if wm else null
