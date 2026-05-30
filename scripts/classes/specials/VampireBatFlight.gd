extends ClassSpecial
# Volo di Pipistrello: per 4 turni può attraversare tile occupate (phase walls
# + ignora entità). 10 HP costo.

const DURATION: int = 4
const HP_COST:  int = 10

var _turns_left: int = 0


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "combat"}


func use_active() -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	var hp: int = int(stats.get("hp", 0))
	if hp <= HP_COST:
		_notify("Troppo poca vita (%d HP richiesti)." % HP_COST)
		return
	stats["hp"] = hp - HP_COST
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	_turns_left = DURATION
	_notify("Volo di Pipistrello: phase per %d turni." % DURATION)
	_combat_log("Il Vampiro si trasforma in pipistrello.")


func can_phase_walls() -> bool:
	return _turns_left > 0


func on_turn_end() -> void:
	if _turns_left > 0:
		_turns_left -= 1


func on_combat_start() -> void:
	_turns_left = 0
