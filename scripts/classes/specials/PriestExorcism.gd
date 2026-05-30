extends ClassSpecial
# Esorcismo: terrore 4 turni vs undead/demoni (target salta turno).
# 10 MP. Per ora il "terrore" è meccanicamente stun (Enemy salta il turno).

const MP_COST:     int = 10
const DURATION:    int = 4
const VALID_FACTIONS := ["non_morti", "demoni"]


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
			var e: Node = _enemy_at_tile(map, tile)
			if e and str(e.get("faction_id")) in VALID_FACTIONS:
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
	if not map:
		return
	var enemy: Node = _enemy_at_tile(map, tile)
	if not enemy:
		return
	if str(enemy.get("faction_id")) not in VALID_FACTIONS:
		_notify("Esorcismo funziona solo su non-morti o demoni.")
		return
	stats["mp"] = int(stats["mp"]) - MP_COST
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	if sem:
		sem.call("apply", enemy, {
			"id": "stun", "source": "sacerdote",
			"duration_turns": DURATION, "stacking": "refresh",
			"data": {"terror": true}
		})
	_combat_log("Esorcismo: %s è terrorizzato per %d turni." % [
		str(enemy.get("display_name")), DURATION])
