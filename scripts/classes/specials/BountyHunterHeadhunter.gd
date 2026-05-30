extends ClassSpecial
# Cacciatore di Teste: ogni kill rilascia +50% gold/loot.
# Loot drop bonus richiede hook nel LootResolver; per ora applichiamo solo il
# bonus oro (gold) tramite +50% sulla taglia del nemico (xp_reward / gold).

const GOLD_BONUS: float = 0.50


func on_enemy_killed(ctx) -> void:
	var defender: Node = ctx.get("defender") as Node
	if not is_instance_valid(defender):
		return
	var base_gold: int = int(defender.get("gold_reward"))
	if base_gold <= 0:
		# Fallback: ~5% di max_hp
		base_gold = maxi(1, int(defender.get("max_hp")) / 20)
	var bonus: int = maxi(1, int(float(base_gold) * GOLD_BONUS))
	GameState.gold += bonus
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	_combat_log("Cacciatore di Teste: +%d oro." % bonus)
