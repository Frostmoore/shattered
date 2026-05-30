extends ClassSpecial
# Benedizione: regen VIT/4 HP ogni 3 turni + immunità a maledizione (curse).

const REGEN_INTERVAL: int = 3

var _ticks: int = 0


func on_turn_end() -> void:
	_ticks += 1
	if _ticks < REGEN_INTERVAL:
		return
	_ticks = 0
	var gs: Node = _gs()
	if not gs:
		return
	var vit: int = int(gs.get("effective_attributes").get("vit", 0))
	var heal: int = maxi(1, vit / 4)
	var stats: Dictionary = gs.get("player_stats")
	var hp: int = int(stats.get("hp", 0))
	var max_hp: int = int(stats.get("max_hp", 1))
	if hp >= max_hp:
		return
	stats["hp"] = mini(hp + heal, max_hp)
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
	_combat_log("Benedizione: +%d HP." % heal)


# Quando un curse arriva sul player, lo blocca (durata 0).
func on_status_apply(effect: Dictionary) -> void:
	var eid: String = str(effect.get("id", ""))
	if eid == "curse":
		effect["duration_turns"] = 0
		_combat_log("Benedizione: maledizione respinta.")
