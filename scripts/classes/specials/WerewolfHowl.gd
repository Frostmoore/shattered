extends ClassSpecial
# Ululato: terrore (stun meccanico) in 3 tile per 3 turni. 8 ST, 1/combat.

const ST_COST:    int = 8
const RADIUS:     int = 3
const DURATION:   int = 3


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
	stats["stamina"] = int(stats["stamina"]) - ST_COST
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	var tm: Node = _runtime.get_node_or_null("/root/TurnManager")
	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	if not tm or not sem:
		return
	var pp: Vector2i = _player_pos()
	var hit: int = 0
	for e: Variant in tm.get("_enemies"):
		if not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		var ep: Vector2i = e.get("grid_position") as Vector2i
		if _manhattan(pp, ep) > RADIUS:
			continue
		sem.call("apply", e, {
			"id": "stun", "source": "mannaro",
			"duration_turns": DURATION, "stacking": "refresh",
			"data": {"terror": true}
		})
		hit += 1
	_combat_log("Ululato: %d nemici terrorizzati per %d turni." % [hit, DURATION])
