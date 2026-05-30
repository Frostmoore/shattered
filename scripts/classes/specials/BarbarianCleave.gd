extends ClassSpecial
# Spaccata: colpisce tutti i nemici adiacenti pari ad ATK. 1/combat, 8 ST.

const ST_COST: int = 8


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "combat"}


func use_active() -> void:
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
	var pp: Vector2i = _player_pos()
	var targets: Array[Node] = []
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var e: Node = _enemy_at_tile(map, pp + d)
		if e:
			targets.append(e)
	if targets.is_empty():
		_notify("Nessun nemico adiacente.")
		return

	stats["stamina"] = int(stats["stamina"]) - ST_COST
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()

	var atk: int = int(stats.get("attack", 0))
	var player: Node = _get_player()
	for e: Node in targets:
		_deal_damage(player, e, atk, false, "physical")
	_combat_log("Spaccata: %d nemici colpiti per %d!" % [targets.size(), atk])
