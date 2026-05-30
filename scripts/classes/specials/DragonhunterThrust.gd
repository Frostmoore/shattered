extends ClassSpecial
# Affondo Cacciatore: colpo ×2 danno vs nemici grossi (max_hp > player×2).
# 6 ST, 1/combat.

const ST_COST:    int   = 6
const DMG_MULT: float   = 2.0
const HP_RATIO: float   = 2.0


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "combat"}


func compute_valid_targets(map: Node, _pp: Vector2i, _attrs: Dictionary) -> Array:
	var result: Array = []
	var pp: Vector2i = _player_pos()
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
	var player_max: int = int(stats.get("max_hp", 0))
	var enemy_max:  int = int(enemy.get("max_hp"))
	var atk: int = int(stats.get("attack", 0))
	var dmg: int = atk
	if enemy_max > player_max * HP_RATIO:
		dmg = int(float(dmg) * DMG_MULT)
	_deal_damage(_get_player(), enemy, dmg, false, "physical")
	_combat_log("Affondo Cacciatore: %d danni a %s!" % [
		dmg, str(enemy.get("display_name"))])
