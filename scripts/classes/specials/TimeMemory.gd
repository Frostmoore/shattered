extends ClassSpecial
# Memoria del Tempo: registra stato del player (HP/MP/ST/pos) ogni turno.
# History circolare di 5 turni. TimeRewind (attiva) legge dalla history.

const MAX_HISTORY: int = 5

var _history: Array[Dictionary] = []


func on_turn_end() -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	var snapshot: Dictionary = {
		"hp":       int(stats.get("hp", 0)),
		"mp":       int(stats.get("mp", 0)),
		"stamina":  int(stats.get("stamina", 0)),
		"position": gs.get("player_position"),
	}
	_history.append(snapshot)
	if _history.size() > MAX_HISTORY:
		_history.pop_front()


func on_floor_changed() -> void:
	_history.clear()


# API per TimeRewind: ritorna lo snapshot più vecchio disponibile.
func get_oldest_snapshot() -> Dictionary:
	if _history.is_empty():
		return {}
	return _history[0]


func get_history_size() -> int:
	return _history.size()
