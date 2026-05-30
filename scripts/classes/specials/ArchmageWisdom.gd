extends ClassSpecial
# Saggezza Magica: +50% MP max (no regen aggiuntivo).
# Applicato come bump idempotente al cambio classe / cambio piano.

const MP_BONUS: float = 0.50

var _applied: bool = false
var _base_max: int = 0


func on_combat_start() -> void:
	_apply()


func on_floor_changed() -> void:
	_apply()


func _apply() -> void:
	if _applied:
		return
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	_base_max = int(stats.get("max_mp", 0))
	if _base_max <= 0:
		return
	stats["max_mp"] = int(float(_base_max) * (1.0 + MP_BONUS))
	_applied = true
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	_combat_log("Saggezza Magica: MP max +%d%%." % int(MP_BONUS * 100.0))
