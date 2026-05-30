extends ClassSpecial
# Lama Avvelenata: applica un DoT INT/3 al nemico per 3 turni. 5 ST, 1/combat.
# Riusa l'effetto "burn" (Enemy.gd già lo tickizza con data.dmg_per_turn).

const ST_COST:   int = 5
const DUR_TURNS: int = 3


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
	if int(stats.get("stamina", 0)) < ST_COST:
		_notify("Stamina insufficiente (%d ST richiesti)" % ST_COST)
		return
	var map: Node = _get_map()
	if not map:
		return
	var enemy: Node = _enemy_at_tile(map, tile)
	if not enemy:
		return
	stats["stamina"] = int(stats["stamina"]) - ST_COST
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	var int_v: int = int(gs.get("effective_attributes").get("int", 0))
	var dot: int   = maxi(1, int_v / 3)
	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	if sem:
		sem.call("apply", enemy, {
			"id": "burn", "source": "assassino",
			"duration_turns": DUR_TURNS, "stacking": "refresh",
			"data": {"dmg_per_turn": dot}
		})
	_combat_log("Lama Avvelenata: %s — veleno %d/t × %dt." % [
		str(enemy.get("display_name")), dot, DUR_TURNS])
