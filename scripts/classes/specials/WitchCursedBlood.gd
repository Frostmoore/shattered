extends ClassSpecial
# Sangue Maledetto: i nemici con stato "curse" subiscono +25% danno da
# qualsiasi fonte (compresi gli attacchi del player).

const BONUS: float = 1.25


func on_before_player_attack(ctx) -> void:
	var defender: Node = ctx.get("defender") as Node
	if not is_instance_valid(defender):
		return
	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	if sem and bool(sem.call("has_effect", defender, "curse")):
		ctx.set("attack_multiplier", float(ctx.get("attack_multiplier")) * BONUS)
