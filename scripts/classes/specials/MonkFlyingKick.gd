extends ClassSpecial
# Calcio Volante: dash 2 tile in linea retta + colpo che stordisce 2 turni.
# 5 ST, 1/combat.

const MAX_DISTANCE:  int = 2
const ST_COST:       int = 5
const STUN_DURATION: int = 2


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "combat"}


func use_active_directional(dir: Vector2i) -> void:
	if dir == Vector2i.ZERO:
		return
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	if int(stats.get("stamina", 0)) < ST_COST:
		_notify("Stamina insufficiente (%d ST richiesti)" % ST_COST)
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
		_notify("Calcio Volante bloccato.")
		return

	stats["stamina"] = int(stats["stamina"]) - ST_COST
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()

	if landing != pp:
		player.call("move_to", landing)
		(gs as Node).set("player_position", landing)
		eb.player_moved.emit(landing)

	if target_enemy:
		var atk: int = int(stats.get("attack", 0))
		_deal_damage(player, target_enemy, atk, false, "physical")
		var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
		if sem:
			sem.call("apply", target_enemy, {
				"id": "stun", "source": "monaco",
				"duration_turns": STUN_DURATION, "stacking": "refresh",
				"data": {}
			})
		_combat_log("Calcio Volante: %s colpito e stordito %dt!" % [
			str(target_enemy.get("display_name")), STUN_DURATION])
	else:
		_combat_log("Calcio Volante: avanza ma nessun bersaglio.")
