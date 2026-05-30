extends ClassSpecial
# Tocco Spettrale: WIL×2 danno + drena 1 buff (atk_up/def_up/dex_up) dal
# nemico. 8 MP, 1/combat.

const MP_COST:   int   = 8
const DMG_MULT: float = 2.0
const BUFF_IDS := ["atk_up", "def_up", "dex_up", "shield"]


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
	if not map:
		return
	var enemy: Node = _enemy_at_tile(map, tile)
	if not enemy:
		return
	stats["mp"] = int(stats["mp"]) - MP_COST
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	var wil: int = int(gs.get("effective_attributes").get("wil", 0))
	var dmg: int = maxi(1, int(float(wil) * DMG_MULT))
	_deal_damage(_get_player(), enemy, dmg, true, "magic")
	# Drena un buff (rimuove il primo trovato).
	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	var drained: String = ""
	if sem:
		for bid: String in BUFF_IDS:
			if bool(sem.call("has_effect", enemy, bid)):
				sem.call("remove", enemy, bid)
				drained = bid
				break
	if drained.is_empty():
		_combat_log("Tocco Spettrale: %d danni a %s." % [dmg, str(enemy.get("display_name"))])
	else:
		_combat_log("Tocco Spettrale: %d danni + buff '%s' drenato da %s." % [
			dmg, drained, str(enemy.get("display_name"))])
