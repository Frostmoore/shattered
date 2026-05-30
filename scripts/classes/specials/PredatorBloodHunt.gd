extends ClassSpecial
# Sangue di Caccia: dopo un kill, il prossimo attacco entro 3 turni +50% danno.

const WINDOW: int   = 3
const BONUS:  float = 1.50

var _window_left: int = 0


func on_enemy_killed(_ctx) -> void:
	_window_left = WINDOW
	_combat_log("Sangue di Caccia: prossimo colpo +50%% (entro %dt)." % WINDOW)


func on_before_player_attack(ctx) -> void:
	if _window_left <= 0:
		return
	ctx.set("attack_multiplier", float(ctx.get("attack_multiplier")) * BONUS)
	_window_left = 0


func on_turn_end() -> void:
	if _window_left > 0:
		_window_left -= 1
