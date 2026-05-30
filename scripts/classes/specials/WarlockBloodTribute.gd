extends ClassSpecial
# Tributo di Sangue: il danno magico è amplificato dell'+1% per ogni 1% HP
# mancante (cap +100%). Applicato su attacchi marcati come "magic" o quando
# l'attacco viene da una skill magica.

const MAX_BONUS: float = 1.0


func on_before_player_attack(ctx) -> void:
	# Si applica solo a colpi magici.
	if str(ctx.get("damage_type")) != "magic":
		return
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	var hp:     int = int(stats.get("hp",     1))
	var max_hp: int = int(stats.get("max_hp", 1))
	if max_hp <= 0:
		return
	var missing: float = 1.0 - float(hp) / float(max_hp)
	if missing <= 0.0:
		return
	var bonus: float = minf(missing, MAX_BONUS)
	ctx.set("attack_multiplier", float(ctx.get("attack_multiplier")) * (1.0 + bonus))
