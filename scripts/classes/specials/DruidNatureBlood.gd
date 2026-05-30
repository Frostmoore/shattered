extends ClassSpecial
# Sangue di Natura: fuori combattimento, su tile natura, ogni 3 step +1 HP.

const STEPS_PER_HEAL: int = 3

const NATURE_ECOREGIONS := [
	"plains", "forest", "dense_forest", "hills",
	"riverland", "highlands", "wetlands",
]

var _step_count: int = 0


func on_player_moved() -> void:
	# Solo fuori combat.
	var tm: Node = _runtime.get_node_or_null("/root/TurnManager") if _runtime else null
	if tm and bool(tm.get("is_active")):
		_step_count = 0
		return
	# Solo su tile natura (overworld).
	var gs: Node = _gs()
	if not gs:
		return
	var eco: String = str(gs.get("current_ecoregion"))
	if eco not in NATURE_ECOREGIONS:
		_step_count = 0
		return
	_step_count += 1
	if _step_count < STEPS_PER_HEAL:
		return
	_step_count = 0
	var stats: Dictionary = gs.get("player_stats")
	var hp: int     = int(stats.get("hp", 0))
	var max_hp: int = int(stats.get("max_hp", 1))
	if hp >= max_hp:
		return
	stats["hp"] = mini(hp + 1, max_hp)
	var eb: Node = _eb()
	if eb:
		eb.player_stats_changed.emit()
