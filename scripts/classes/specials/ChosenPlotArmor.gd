extends ClassSpecial
# Plot Armor: reset completo HP/MP/Stamina + immunità per 3 turni. 1/run.
# (Il reset dei cooldown classe è gestito azzerando il tracker.)

const IMMUNITY_TURNS: int = 3

var _immunity_left: int = 0


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "run"}


func use_active() -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	stats["hp"]      = int(stats.get("max_hp", 0))
	stats["mp"]      = int(stats.get("max_mp", 0))
	stats["stamina"] = int(stats.get("max_stamina", 0))
	_immunity_left = IMMUNITY_TURNS
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	_notify("Plot Armor: HP/MP/ST al massimo + immunità %d turni!" % IMMUNITY_TURNS)
	_combat_log("L'Eletto è inarrestabile.")


func on_before_player_damaged(ctx) -> void:
	if _immunity_left > 0:
		ctx.set("cancelled", true)
		_combat_log("Plot Armor: invulnerabile.")


func on_turn_end() -> void:
	if _immunity_left > 0:
		_immunity_left -= 1
