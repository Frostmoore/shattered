extends ClassSpecial
# Lancia di Posizione: attacco a range 3 + danno ×2 se gli stack di Guardia
# sono al massimo (≥3). 1/combat. Coopera con SentinelGuard (passiva).

const MAX_STACK_BONUS: int   = 3
const RANGE_T:         int   = 3
const PERF_DMG_MULT: float   = 2.0


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "combat"}


func compute_valid_targets(map: Node, pp: Vector2i, _attrs: Dictionary) -> Array:
	var result: Array = []
	var w: int = int(map.get("map_width"))
	var h: int = int(map.get("map_height"))
	for y: int in range(h):
		for x: int in range(w):
			var tile := Vector2i(x, y)
			if int(map.call("is_tile_visible", tile)) == 0:
				continue
			if abs(tile.x - pp.x) + abs(tile.y - pp.y) > RANGE_T:
				continue
			if _enemy_at_tile(map, tile) != null:
				result.append(tile)
	return result


func use_targeted(tile: Vector2i) -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var map: Node = _get_map()
	if not map:
		return
	var enemy: Node = _enemy_at_tile(map, tile)
	if not enemy:
		return
	var atk: int = int(gs.get("player_stats").get("attack", 0))
	var dmg: int = atk
	# Bonus se la passiva ha stack massimi (Sentinella).
	var passive: Object = _runtime.get("_passive_script") if _runtime else null
	if passive and passive.has_method("get") and int(passive.get("_guard_stacks")) >= MAX_STACK_BONUS:
		dmg = int(float(dmg) * PERF_DMG_MULT)
		_combat_log("Lancia di Posizione: stack pieni — ×%.1f danno!" % PERF_DMG_MULT)
	_deal_damage(_get_player(), enemy, dmg, false, "physical")
	_combat_log("Lancia di Posizione: %d danni a %s." % [
		dmg, str(enemy.get("display_name"))])
