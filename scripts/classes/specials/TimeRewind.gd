extends ClassSpecial
# Riavvolgimento: ripristina lo stato del player a N turni fa (max 5).
# Legge lo snapshot più vecchio dalla passiva TimeMemory. Fallback: snapshot
# salvato a inizio combat se la passiva non è caricata. 20 MP, 1/piano.

const MP_COST: int = 20

var _fallback_snapshot: Dictionary = {}


func get_usage_config() -> Dictionary:
	return {"limit": 1, "reset": "floor"}


func on_combat_start() -> void:
	_save_fallback_snapshot()


func _save_fallback_snapshot() -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	_fallback_snapshot = {
		"hp":       int(stats.get("hp", 0)),
		"mp":       int(stats.get("mp", 0)),
		"stamina":  int(stats.get("stamina", 0)),
		"position": gs.get("player_position"),
	}


func use_active() -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	if int(stats.get("mp", 0)) < MP_COST:
		_notify("MP insufficienti (%d MP richiesti)." % MP_COST)
		return

	# Preferisce la passiva TimeMemory; se assente, usa fallback combat-start.
	var snap: Dictionary = {}
	var passive: Object = _runtime.get("_passive_script") if _runtime else null
	if passive and passive.has_method("get_oldest_snapshot"):
		snap = passive.call("get_oldest_snapshot") as Dictionary
	if snap.is_empty():
		snap = _fallback_snapshot
	if snap.is_empty():
		_notify("Nessuno snapshot disponibile.")
		return

	stats["hp"]      = int(snap.get("hp",      int(stats["hp"])))
	stats["mp"]      = int(snap.get("mp",      int(stats["mp"]))) - MP_COST
	stats["stamina"] = int(snap.get("stamina", int(stats["stamina"])))
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	_notify("Tempo riavvolto!")
	_combat_log("Il Maestro del Tempo riavvolge il tempo.")


func on_floor_changed() -> void:
	_fallback_snapshot = {}
