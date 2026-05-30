extends ClassSpecial
# Carica Selvaggia: dash fino a 4 tile + colpo. Danno = HP mancante / 4.
# 1/combat.

const MAX_DISTANCE: int = 4


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "combat"}


func use_active_directional(dir: Vector2i) -> void:
	if dir == Vector2i.ZERO:
		return
	var gs: Node = _gs()
	if not gs:
		return
	var map: Node = _get_map()
	var player: Node = _get_player()
	if not map or not player:
		return
	var pp: Vector2i = _player_pos()
	var landing: Vector2i = pp
	var target_enemy: Node = null
	for i: int in range(1, MAX_DISTANCE + 1):
		var step: Vector2i = pp + dir * i
		var enemy: Node = _enemy_at_tile(map, step)
		if enemy:
			target_enemy = enemy
			break
		if not bool(map.call("is_walkable", step)):
			break
		if map.call("get_entity_at", step) != null:
			break
		landing = step
	if landing == pp and target_enemy == null:
		_notify("Carica Selvaggia bloccata.")
		return
	if landing != pp:
		player.call("move_to", landing)
		(gs as Node).set("player_position", landing)
		var eb: Node = _eb()
		if eb:
			eb.player_moved.emit(landing)
	if target_enemy:
		var stats: Dictionary = gs.get("player_stats")
		var hp:     int = int(stats.get("hp",     0))
		var max_hp: int = int(stats.get("max_hp", 1))
		var missing: int = max_hp - hp
		var dmg: int = maxi(1, missing / 4 + int(stats.get("attack", 0)))
		_deal_damage(player, target_enemy, dmg, false, "physical")
		_combat_log("Carica Selvaggia: %d danni a %s." % [
			dmg, str(target_enemy.get("display_name"))])
	else:
		_combat_log("Carica Selvaggia: avanza ma nessun bersaglio.")
