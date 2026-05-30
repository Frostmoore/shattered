extends ClassSpecial
# Tiro Doppio: 25% chance che ogni attacco ranged scocchi un secondo dardo
# (danno = ATK base).

const PROC_CHANCE: float = 0.25


func on_after_player_attack(ctx) -> void:
	if bool(ctx.get("cancelled")):
		return
	if str(ctx.get("damage_type")) != "ranged" and str(ctx.get("damage_type")) != "physical":
		return
	if randf() >= PROC_CHANCE:
		return
	var defender: Node = ctx.get("defender") as Node
	if not is_instance_valid(defender) or bool(defender.get("is_dead")):
		return
	var gs: Node = _gs()
	if not gs:
		return
	var atk: int = int(gs.get("player_stats").get("attack", 0))
	if atk <= 0:
		return
	_deal_damage(_get_player(), defender, atk, false, "physical")
	_combat_log("Tiro Doppio: secondo dardo!")
