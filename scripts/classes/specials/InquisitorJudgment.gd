extends ClassSpecial
# Giudizio: +30% danno vs nemici analizzati.
# La marca "analyzed" viene applicata da InquisitorAnalyze tramite status effect.

const DMG_BONUS: float = 1.30


func on_before_player_attack(ctx) -> void:
	var defender: Node = ctx.get("defender") as Node
	if not is_instance_valid(defender):
		return
	var sem: Node = _runtime.get_node_or_null("/root/StatusEffectManager")
	if sem and bool(sem.call("has_effect", defender, "analyzed")):
		ctx.set("attack_multiplier", float(ctx.get("attack_multiplier")) * DMG_BONUS)
