extends ClassSpecial
# Filo di Magia: ogni kill restituisce 3 MP al player.

const MP_PER_KILL: int = 3


func on_enemy_killed(_ctx) -> void:
	var gs: Node = _gs()
	if not gs:
		return
	var stats: Dictionary = gs.get("player_stats")
	var max_mp: int = int(stats.get("max_mp", 0))
	var new_mp: int = mini(int(stats.get("mp", 0)) + MP_PER_KILL, max_mp)
	if new_mp == int(stats.get("mp", 0)):
		return
	stats["mp"] = new_mp
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	_combat_log("Filo di Magia: +%d MP." % MP_PER_KILL)
