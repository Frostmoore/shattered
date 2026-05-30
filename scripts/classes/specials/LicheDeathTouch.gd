extends ClassSpecial
# Tocco della Morte: WIL×3 danno + se il nemico muore, lo trasforma in
# uno scheletro alleato. 20 MP, 1/combat.

const MP_COST:   int   = 20
const DMG_MULT: float = 3.0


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
	var ename: String = str(enemy.get("display_name"))
	_deal_damage(_get_player(), enemy, dmg, true, "magic")
	_combat_log("Tocco della Morte: %d danni a %s." % [dmg, ename])
	# Se il nemico è morto, evoca uno scheletro al suo posto.
	if bool(enemy.get("is_dead")):
		var am: Node = _runtime.get_node_or_null("/root/AllyManager")
		if am:
			am.call("add_ally", {
				"type":         "undead",
				"display_name": "Scheletro (%s)" % ename,
				"hp":           1,
				"max_hp":       1,
				"atk_mult":     0.6,
				"permanent":    false,
				"turns_left":   -1,
			})
		_combat_log("%s è risorto come scheletro." % ename)
