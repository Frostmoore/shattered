extends ClassSpecial
# Velo: invisibilità 7 turni. Il colpo rompe l'invisibilità e applica ×3 danno
# (effetto "primo colpo"). 8 ST, 1/combat.

const DURATION:    int = 7
const ST_COST:     int = 8
const HIT_MULT:  float = 3.0

var _turns_left: int = 0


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
	_turns_left = DURATION
	_notify("Velo: invisibilità per %d turni." % DURATION)
	_combat_log("Il Ladro scompare nel Velo.")


# Mentre Velo è attivo i nemici non rilevano il player.
func get_detection_range_cap() -> int:
	return 0 if _turns_left > 0 else -1


func on_before_player_attack(ctx) -> void:
	if _turns_left <= 0:
		return
	# Il colpo dal Velo rompe l'invisibilità ed è un "primo colpo" ×3.
	ctx.set("attack_multiplier", float(ctx.get("attack_multiplier")) * HIT_MULT)
	_turns_left = 0
	_combat_log("Velo rotto: ×%.1f danno!" % HIT_MULT)


func on_turn_end() -> void:
	if _turns_left <= 0:
		return
	_turns_left -= 1
	if _turns_left == 0:
		_combat_log("Il Velo si dissolve.")


func on_combat_start() -> void:
	_turns_left = 0
