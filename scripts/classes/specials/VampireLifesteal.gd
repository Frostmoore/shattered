extends ClassSpecial
# Morso Vitale: lifesteal 10% (ceil) del danno inferto.

const RATIO: float = 0.10


func on_after_player_attack(ctx) -> void:
	if bool(ctx.get("cancelled")):
		return
	var dmg: int = int(ctx.get("final_damage"))
	if dmg <= 0:
		return
	var gain: int = maxi(1, int(ceil(float(dmg) * RATIO)))
	GameState.heal_player(gain)
	_combat_log("Morso Vitale: +%d HP." % gain)
