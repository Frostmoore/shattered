extends ClassSpecial
# Assorbimento Arcano: 25% del danno magico ricevuto convertito in MP.

const ABSORB_RATIO: float = 0.25


func on_after_player_damaged(ctx) -> void:
	if str(ctx.get("damage_type")) != "magic":
		return
	var dmg: int = int(ctx.get("final_damage"))
	if dmg <= 0:
		return
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	var max_mp: int = int(stats.get("max_mp", 0))
	var gain: int   = maxi(1, int(float(dmg) * ABSORB_RATIO))
	stats["mp"] = mini(int(stats.get("mp", 0)) + gain, max_mp)
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	_combat_log("Assorbimento Arcano: +%d MP." % gain)
