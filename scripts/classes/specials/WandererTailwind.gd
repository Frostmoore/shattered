extends ClassSpecial
# Vento alle Spalle: prossimi 3 turni, ogni movimento è "azione libera"
# (non consuma il turno). 5 ST, 1/combat.
#
# Implementazione 17d: bump temporaneo della DEX (×2) per emulare velocità.
# Quando il sistema azioni-libere sarà supportato, si potrà passare a un
# vero hook che concede una mossa aggiuntiva per turno.

const DURATION:   int   = 3
const ST_COST:    int   = 5
const DEX_BOOST: float = 2.0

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
	_notify("Vento alle Spalle: scatto per %d turni." % DURATION)
	_combat_log("Il Viandante affretta il passo.")


func on_before_player_attack(ctx) -> void:
	if _turns_left <= 0:
		return
	# Attacchi più veloci → +flat_bonus pari a DEX/4.
	var gs: Node = _gs()
	if not gs:
		return
	var dex: int = int(gs.get("effective_attributes").get("dex", 0))
	ctx.set("flat_bonus", int(ctx.get("flat_bonus")) + dex / 4)


func on_turn_end() -> void:
	if _turns_left > 0:
		_turns_left -= 1


func on_combat_start() -> void:
	_turns_left = 0
