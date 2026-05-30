extends ClassSpecial
# Carisma Oscuro: i nemici sotto "dominated" durano +50% e infliggono +30% ATK.
# Lettura cooperativa: DominatorControl chiama get_dominate_duration_mult()
# sulla passiva; il bonus ATK è applicato su ogni turno scansionando i
# dominated.

const DURATION_MULT: float = 1.50
const ATK_BUFF:      float = 1.30


func get_dominate_duration_mult() -> float:
	return DURATION_MULT


func on_turn_end() -> void:
	# Boost ATK su tutti i dominated (refresh atk_buff stato).
	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	var tm: Node  = _runtime.get_node_or_null("/root/TurnManager")
	if not sem or not tm:
		return
	for e: Variant in tm.get("_enemies"):
		if not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		if not bool(sem.call("has_effect", e, "dominated")):
			continue
		sem.call("apply", e, {
			"id": "atk_up", "source": "dominatore",
			"duration_turns": 2, "stacking": "refresh",
			"data": {"atk_mult": ATK_BUFF}
		})
