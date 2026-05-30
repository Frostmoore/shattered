extends ClassSpecial
# Catena Arcana: colpisce fino a 3 nemici a catena, INT×0.5 ceil ciascuno. 8 MP.

const MP_COST:     int = 8
const MAX_TARGETS: int = 3
const DMG_RATIO: float = 0.5


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "combat"}


func compute_valid_targets(map: Node, _pp: Vector2i, _attrs: Dictionary) -> Array:
	var result: Array = []
	var w: int = int(map.get("map_width"))
	var h: int = int(map.get("map_height"))
	for y: int in range(h):
		for x: int in range(w):
			var tile := Vector2i(x, y)
			if int(map.call("is_tile_visible", tile)) == 0:
				continue
			if _enemy_at_tile(map, tile) != null:
				result.append(tile)
	return result


func use_targeted(tile: Vector2i) -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	if int(stats.get("mp", 0)) < MP_COST:
		_notify("MP insufficienti (%d MP richiesti)" % MP_COST)
		return
	var map: Node = _get_map()
	var tm: Node  = _runtime.get_node_or_null("/root/TurnManager")
	if not map or not tm:
		return
	var enemy: Node = _enemy_at_tile(map, tile)
	if not enemy:
		return
	stats["mp"] = int(stats["mp"]) - MP_COST
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	var int_v: int = int(gs.get("effective_attributes").get("int", 0))
	var dmg: int   = maxi(1, int(ceil(float(int_v) * DMG_RATIO)))
	var player: Node = _get_player()
	var chain: Array[Node] = [enemy]
	# Trova fino a MAX_TARGETS-1 nemici aggiuntivi vicini al precedente.
	for i: int in range(1, MAX_TARGETS):
		var last: Node = chain[-1]
		var lp: Vector2i = last.get("grid_position") as Vector2i
		var best: Node = null
		var best_d: int = 999
		for e: Variant in tm.get("_enemies"):
			if not is_instance_valid(e) or bool(e.get("is_dead")):
				continue
			if (e as Node) in chain:
				continue
			if int(map.call("is_tile_visible", e.get("grid_position"))) == 0:
				continue
			var ep: Vector2i = e.get("grid_position") as Vector2i
			var d: int = _manhattan(lp, ep)
			if d < best_d and d <= 4:
				best_d = d
				best = e as Node
		if best == null:
			break
		chain.append(best)
	for c: Node in chain:
		_deal_damage(player, c, dmg, true, "magic")
	_combat_log("Catena Arcana: %d nemici colpiti per %d ciascuno." % [chain.size(), dmg])
