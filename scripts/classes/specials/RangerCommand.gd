extends ClassSpecial
# Comando Animale: il lupo entra in frenesia per 3 turni (+50% ATK).
# 4 ST, cooldown 5 turni.

const DURATION:    int = 3
const ATK_BOOST: float = 1.5
const ST_COST:     int = 4


func get_usage_config() -> Dictionary:
	return {"cooldown_turns": 5}


# Stato locale: turni rimasti + baseline atk_mult del lupo.
var _turns_left: int   = 0
var _base_mult: float  = 1.0


func use_active() -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	if int(stats.get("stamina", 0)) < ST_COST:
		_notify("Stamina insufficiente (%d ST richiesti)" % ST_COST)
		return
	var am: Node = _runtime.get_node_or_null("/root/AllyManager") if _runtime else null
	if not am:
		return
	var wolf: Node = _find_wolf(am)
	if not wolf:
		_notify("Nessun lupo presente.")
		return

	stats["stamina"] = int(stats["stamina"]) - ST_COST
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()

	_base_mult = float(wolf.get("atk_mult"))
	wolf.set("atk_mult", _base_mult * ATK_BOOST)
	_turns_left = DURATION
	_notify("Comando Animale: %s in frenesia per %d turni!" % [
		str(wolf.get("display_name")), DURATION])
	_combat_log("Il Ranger comanda al lupo di attaccare!")


func on_turn_end() -> void:
	if _turns_left <= 0:
		return
	_turns_left -= 1
	if _turns_left > 0:
		return
	# Ripristina atk_mult del lupo.
	var am: Node = _runtime.get_node_or_null("/root/AllyManager") if _runtime else null
	if am:
		var wolf: Node = _find_wolf(am)
		if wolf:
			wolf.set("atk_mult", _base_mult)
	_combat_log("Il lupo torna alla normalità.")


func _find_wolf(am: Node) -> Node:
	var allies: Array = am.call("get_allies")
	for a: Variant in allies:
		if is_instance_valid(a) and str((a as Node).get("ally_type")) == "wolf":
			return a as Node
	return null
