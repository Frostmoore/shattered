extends ClassSpecial
# Pelle di Pietra: nei turni in cui il player non si muove, DEF +30%.

const DEF_BONUS: float = 0.30

var _moved_this_turn: bool = false


func on_player_moved() -> void:
	_moved_this_turn = true


func on_turn_end() -> void:
	_moved_this_turn = false


func on_before_player_damaged(ctx) -> void:
	if _moved_this_turn:
		return
	var gs: Node = _gs()
	if not gs:
		return
	var base_def: int = int(gs.get("player_stats").get("defense", 0))
	ctx.set("defense_bonus",
		int(ctx.get("defense_bonus")) + int(float(base_def) * DEF_BONUS))
