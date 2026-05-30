extends ClassSpecial
# Lama Antipaura: +50% danno vs nemici con max_hp > player_max_hp × 2.

const DMG_BONUS: float = 1.50
const HP_RATIO:  float = 2.0


func on_before_player_attack(ctx) -> void:
	var defender: Node = ctx.get("defender") as Node
	if not is_instance_valid(defender):
		return
	var gs: Node = _gs()
	if not gs:
		return
	var player_max: int = int(gs.get("player_stats").get("max_hp", 0))
	var enemy_max:  int = int(defender.get("max_hp"))
	if enemy_max > player_max * HP_RATIO:
		ctx.set("attack_multiplier", float(ctx.get("attack_multiplier")) * DMG_BONUS)
