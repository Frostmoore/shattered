extends ClassSpecial
# Manico di Vanga: colpo che stordisce 2 turni. Costo 5 ST, 1/combat.

const ST_COST:        int = 5
const STUN_DURATION:  int = 2


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "combat"}


func compute_valid_targets(map: Node, pp: Vector2i, _attrs: Dictionary) -> Array:
	var result: Array = []
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var tile: Vector2i = pp + d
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

	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	if sem:
		sem.call("apply", enemy, {
			"id": "stun", "source": "contadino",
			"duration_turns": STUN_DURATION, "stacking": "refresh",
			"data": {}
		})
	_notify("Manico di Vanga: %s stordito per %d turni!" % [
		str(enemy.get("display_name")), STUN_DURATION])
	_combat_log("Manico di Vanga colpisce %s!" % str(enemy.get("display_name")))
