extends ClassSpecial
# Calore Latente: gli attacchi fisici applicano scottatura (1 dmg/t × 3t,
# stack fino a 5).
# Riusa l'effetto "burn" con stacking "stack" e dmg_per_turn fisso 1.

const BURN_DUR:   int = 3
const MAX_STACKS: int = 5


func on_after_player_attack(ctx) -> void:
	if bool(ctx.get("cancelled")):
		return
	if str(ctx.get("damage_type")) != "physical":
		return
	var defender: Node = ctx.get("defender") as Node
	if not is_instance_valid(defender) or bool(defender.get("is_dead")):
		return
	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	if not sem:
		return
	# Conta stack già presenti.
	var existing: Array = sem.call("get_effects", defender)
	var burn_count: int = 0
	for e: Variant in existing:
		if e is Dictionary and str((e as Dictionary).get("id")) == "burn":
			burn_count += 1
	if burn_count >= MAX_STACKS:
		return
	sem.call("apply", defender, {
		"id": "burn", "source": "piromante",
		"duration_turns": BURN_DUR, "stacking": "stack",
		"data": {"dmg_per_turn": 1}
	})
