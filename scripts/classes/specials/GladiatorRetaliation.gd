extends ClassSpecial
# Rappresaglia: per il prossimo turno (dopo l'attivazione), ogni attacco
# subito ritorna il 50% del danno all'attaccante. 5 ST, 1/combat.

const ST_COST:     int   = 5
const REFLECT:     float = 0.50
const ACTIVE_TURNS: int  = 1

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
	_turns_left = ACTIVE_TURNS
	_notify("Rappresaglia: i prossimi attacchi ricevuti rifletteranno %d%%." %
			int(REFLECT * 100.0))
	_combat_log("Il Gladiatore prepara la Rappresaglia.")


func on_after_player_damaged(ctx) -> void:
	if _turns_left <= 0:
		return
	var attacker: Node = ctx.get("attacker") as Node
	if not is_instance_valid(attacker) or bool(attacker.get("is_dead")):
		return
	var dmg: int = int(ctx.get("final_damage"))
	if dmg <= 0:
		return
	var refl: int = maxi(1, int(float(dmg) * REFLECT))
	attacker.call("take_damage", refl)
	_combat_log("Rappresaglia: %s subisce %d danni." % [
		str(attacker.get("display_name")), refl])


func on_turn_end() -> void:
	if _turns_left > 0:
		_turns_left -= 1


func on_combat_start() -> void:
	_turns_left = 0
