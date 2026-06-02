extends Node

# MovementEffects: handler degli effect type {dash, teleport, reveal}.
# Invocato da AbilityRuntime._apply_movement_effect.
#
# Tutti i metodi ritornano true se l'effetto è stato applicato con
# successo, false con push_warning altrimenti.


func apply(etype: String, eff: Dictionary, ctx: Dictionary,
		target_info: Dictionary, fe: Node) -> bool:
	match etype:
		"dash":     return _apply_dash(eff, target_info)
		"teleport": return _apply_teleport(eff, target_info)
		"reveal":   return _apply_reveal(eff, ctx, fe)
		_:
			push_warning("MovementEffects: type sconosciuto '%s'" % etype)
			return false


# ── Dash ──────────────────────────────────────────────────────────
# Si sposta nella direzione `target_info.direction` per al massimo
# `eff.max_distance` tile, fermandosi prima di una collisione (muro o
# entity). Ritorna false se non si è mossi.

func _apply_dash(eff: Dictionary, target_info: Dictionary) -> bool:
	var max_distance: int = int(eff.get("max_distance", 1))
	var dir: Vector2i = Vector2i.ZERO
	if target_info.has("direction"):
		var d_v: Variant = target_info["direction"]
		if d_v is Vector2i:
			dir = d_v as Vector2i
	if dir == Vector2i.ZERO:
		push_warning("MovementEffects: dash senza direzione")
		return false

	var map: Node = _get_map()
	var player: Node = _get_player()
	if map == null or player == null:
		return false

	var pp: Vector2i = GameState.player_position
	var stopped_at: Vector2i = pp
	var traveled: int = 0

	for step: int in range(1, max_distance + 1):
		var next: Vector2i = pp + dir * step
		if not bool(map.call("is_walkable", next)):
			break
		var entity: Node = map.call("get_entity_at", next) as Node
		if entity != null and is_instance_valid(entity):
			# Collision col tile occupato: dash si ferma al tile prima.
			break
		stopped_at = next
		traveled += 1

	if traveled == 0:
		return false

	GameState.player_position = stopped_at
	if "grid_position" in player:
		player.set("grid_position", stopped_at)
	EventBus.player_moved.emit(stopped_at)
	return true


# ── Teleport ──────────────────────────────────────────────────────
# Mode: "tile" → target_info.tile. "random_safe" → tile walkable random.

func _apply_teleport(eff: Dictionary, target_info: Dictionary) -> bool:
	var mode: String = str(eff.get("mode", "tile"))
	var map: Node = _get_map()
	var player: Node = _get_player()
	if map == null or player == null:
		return false

	var dest: Vector2i = GameState.player_position
	match mode:
		"tile":
			if target_info.has("tile"):
				var t_v: Variant = target_info["tile"]
				if t_v is Vector2i:
					dest = t_v as Vector2i
		"random_safe":
			dest = _find_random_walkable(map)
		_:
			push_warning("MovementEffects: teleport mode sconosciuto '%s'" % mode)
			return false

	if not bool(map.call("is_walkable", dest)):
		return false
	if map.call("get_entity_at", dest) != null:
		return false

	GameState.player_position = dest
	if "grid_position" in player:
		player.set("grid_position", dest)
	EventBus.player_moved.emit(dest)
	return true


# ── Reveal ────────────────────────────────────────────────────────
# Mode: "floor" → rivela tutta la mappa. "radius" → rivela tile entro
# raggio (formula o costante).

func _apply_reveal(eff: Dictionary, ctx: Dictionary, fe: Node) -> bool:
	var mode: String = str(eff.get("mode", "radius"))
	var map: Node = _get_map()
	if map == null:
		return false

	match mode:
		"floor":
			if map.has_method("reveal_all_tiles"):
				map.call("reveal_all_tiles")
				return true
			push_warning("MovementEffects: map non supporta reveal_all_tiles")
			return false
		"radius":
			if not map.has_method("reveal_tile"):
				push_warning("MovementEffects: map non supporta reveal_tile")
				return false
			var radius: int = int(eff.get("radius", 5))
			if eff.has("radius_formula") and fe != null:
				radius = maxi(0, int(fe.call("evaluate",
					str(eff["radius_formula"]), ctx)))
			var pp: Vector2i = GameState.player_position
			var w: int = int(map.get("map_width"))
			var h: int = int(map.get("map_height"))
			var rsq: int = radius * radius
			for dy: int in range(-radius, radius + 1):
				for dx: int in range(-radius, radius + 1):
					if dx * dx + dy * dy > rsq:
						continue
					var t: Vector2i = pp + Vector2i(dx, dy)
					if t.x < 0 or t.y < 0 or t.x >= w or t.y >= h:
						continue
					map.call("reveal_tile", t)
			return true
		_:
			push_warning("MovementEffects: reveal mode sconosciuto '%s'" % mode)
			return false


# ── Helpers ───────────────────────────────────────────────────────

func _get_player() -> Node:
	var wm: Node = get_node_or_null("/root/WorldManager")
	if wm == null:
		return null
	var map: Node = wm.call("get_current_map")
	return map.call("get_player") if map else null


func _get_map() -> Node:
	var wm: Node = get_node_or_null("/root/WorldManager")
	return wm.call("get_current_map") if wm else null


func _find_random_walkable(map: Node) -> Vector2i:
	var w: int = int(map.get("map_width"))
	var h: int = int(map.get("map_height"))
	var attempts: int = 50
	for _i: int in attempts:
		var t := Vector2i(randi() % w, randi() % h)
		if bool(map.call("is_walkable", t)) and map.call("get_entity_at", t) == null:
			return t
	return GameState.player_position
