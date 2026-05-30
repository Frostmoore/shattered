extends ClassSpecial
# Tiro del Maestro: colpo DEX×3 a range 5. 1/combat.

const RANGE_T:   int   = 5
const DMG_MULT: float = 3.0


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
	var dex: int = int(gs.get("effective_attributes").get("dex", 0))
	var dmg: int = maxi(1, int(float(dex) * DMG_MULT))
	_deal_damage(_get_player(), enemy, dmg, true, "physical")
	_combat_log("Tiro del Maestro: %d danni a %s!" % [
		dmg, str(enemy.get("display_name"))])
